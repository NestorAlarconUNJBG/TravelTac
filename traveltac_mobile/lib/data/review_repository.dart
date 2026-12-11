import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PoiReview {
  const PoiReview({
    required this.authorName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String authorName;
  final int rating;
  final String comment;
  final DateTime createdAt;

  factory PoiReview.fromSupabase(Map<String, dynamic> row) {
    final authorName = row['nombre_autor'];
    return PoiReview(
      authorName: authorName is String && authorName.trim().isNotEmpty
          ? authorName.trim()
          : 'Visitante',
      rating: row['calificacion'] as int,
      comment: row['comentario'] as String,
      createdAt: DateTime.parse(row['fecha_creacion'] as String),
    );
  }
}

abstract interface class ReviewRepository {
  Future<List<PoiReview>> fetchApprovedReviews(String poiId);

  Future<void> submitReview({
    required String poiId,
    required String authorName,
    required int rating,
    required String comment,
  });
}

class SupabaseReviewRepository implements ReviewRepository {
  SupabaseReviewRepository(
    this._client, {
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  final SupabaseClient _client;
  final Future<Directory> Function() _directoryProvider;
  Future<String>? _deviceId;

  @override
  Future<List<PoiReview>> fetchApprovedReviews(String poiId) async {
    final id = int.tryParse(poiId);
    if (id == null) {
      throw FormatException('El identificador del punto no es válido: $poiId');
    }

    final rows = await _client
        .from('resenas')
        .select('nombre_autor, calificacion, comentario, fecha_creacion')
        .eq('poi_id', id)
        .eq('estado_moderacion', 'aprobada')
        .order('fecha_creacion', ascending: false)
        .limit(100);
    return rows
        .where((row) {
          final rating = row['calificacion'];
          final comment = row['comentario'];
          return rating is int &&
              rating >= 1 &&
              rating <= 5 &&
              comment is String &&
              comment.trim().isNotEmpty &&
              row['fecha_creacion'] is String;
        })
        .map(PoiReview.fromSupabase)
        .toList();
  }

  @override
  Future<void> submitReview({
    required String poiId,
    required String authorName,
    required int rating,
    required String comment,
  }) async {
    final id = int.tryParse(poiId);
    if (id == null) {
      throw FormatException('El identificador del punto no es válido: $poiId');
    }
    if (rating < 1 || rating > 5) {
      throw RangeError.range(rating, 1, 5, 'rating');
    }
    final normalizedAuthorName = authorName.trim();
    if (normalizedAuthorName.isEmpty ||
        normalizedAuthorName.runes.length > 80) {
      throw ArgumentError.value(
        authorName,
        'authorName',
        'Debe tener entre 1 y 80 caracteres.',
      );
    }
    final normalizedComment = comment.trim();
    if (normalizedComment.isEmpty || normalizedComment.runes.length > 500) {
      throw ArgumentError.value(
        comment,
        'comment',
        'Debe tener entre 1 y 500 caracteres.',
      );
    }

    await _client.from('resenas').insert({
      'poi_id': id,
      'dispositivo_id': await (_deviceId ??= _loadOrCreateDeviceId()),
      'nombre_autor': normalizedAuthorName,
      'calificacion': rating,
      'comentario': normalizedComment,
    });
  }

  Future<String> _loadOrCreateDeviceId() async {
    final directory = await _directoryProvider();
    final file = File(
      '${directory.path}${Platform.pathSeparator}traveltac_device_id',
    );
    if (await file.exists()) {
      final savedId = (await file.readAsString()).trim();
      if (savedId.isNotEmpty) return savedId;
    }

    await file.parent.create(recursive: true);
    final random = Random.secure();
    final deviceId = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await file.writeAsString(deviceId, flush: true);
    return deviceId;
  }
}
