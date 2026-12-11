import 'package:flutter/material.dart';

class Poi {
  const Poi({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    required this.description,
    required this.icon,
    required this.color,
    required this.latitude,
    required this.longitude,
    this.geofenceRadiusMeters = 50,
    this.featured = false,
    this.story,
    this.coverImageUrl,
    this.audioUrl,
    this.supplementaryImageUrls = const [],
  });

  factory Poi.fromSupabase(
    Map<String, dynamic> row, {
    required String categoryName,
    Iterable<Map<String, dynamic>> mediaRows = const [],
  }) {
    final latitude = _coordinate(row['latitud'], 'latitud', -90, 90);
    final longitude = _coordinate(row['longitud'], 'longitud', -180, 180);
    final geofenceRadiusMeters = _geofenceRadius(row['radio_geocerca_m']);
    final category = categoryName.isEmpty ? 'Sin categoría' : categoryName;
    String? coverImageUrl;
    String? audioUrl;
    final supplementaryImageUrls = <String>[];

    for (final media in mediaRows) {
      final url = _optionalText(media['url_storage']);
      if (url == null) continue;

      final type = _normalizedMediaValue(media['tipo']);
      final title = _normalizedMediaValue(media['titulo']);
      final isAudio = type.contains('audio');
      final isCover =
          !isAudio && (type.contains('portada') || title == 'portada');
      final isImage =
          type.contains('imagen') ||
          type.contains('image') ||
          type.contains('foto') ||
          type.contains('photo') ||
          type.contains('complementaria');

      if (isAudio) {
        audioUrl ??= url;
      } else if (isCover) {
        coverImageUrl ??= url;
      } else if (isImage) {
        supplementaryImageUrls.add(url);
      }
    }

    return Poi(
      id: _requiredText(row['id'], 'id'),
      name: _requiredText(row['nombre'], 'nombre'),
      category: category,
      location:
          '(${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)})',
      description:
          _optionalText(row['descripcion_corta']) ??
          'Este atractivo aún no tiene una descripción publicada.',
      story: _optionalText(row['historia_completa']),
      coverImageUrl: coverImageUrl,
      audioUrl: audioUrl,
      supplementaryImageUrls: supplementaryImageUrls,
      icon: _categoryIcon(category),
      color: _categoryColor(category),
      latitude: latitude,
      longitude: longitude,
      geofenceRadiusMeters: geofenceRadiusMeters,
    );
  }

  final String id;
  final String name;
  final String category;
  final String location;
  final String description;
  final IconData icon;
  final Color color;
  final double latitude;
  final double longitude;
  final double geofenceRadiusMeters;
  final bool featured;
  final String? story;
  final String? coverImageUrl;
  final String? audioUrl;
  final List<String> supplementaryImageUrls;
}

double _geofenceRadius(dynamic value) {
  if (value == null) return 50;

  final radius = double.tryParse(value.toString());
  if (radius == null || !radius.isFinite || radius <= 0) {
    throw const FormatException('El radio de geocerca no es válido.');
  }
  return radius;
}

String _requiredText(dynamic value, String fieldName) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) {
    throw FormatException(
      'El campo "$fieldName" está vacío en un punto de interés.',
    );
  }
  return text;
}

String? _optionalText(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

String _normalizedMediaValue(dynamic value) => (value?.toString() ?? '')
    .trim()
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

double _coordinate(dynamic value, String fieldName, double min, double max) {
  final coordinate = double.tryParse(value.toString());
  if (coordinate == null ||
      !coordinate.isFinite ||
      coordinate < min ||
      coordinate > max) {
    throw FormatException('La coordenada "$fieldName" no es válida.');
  }
  return coordinate;
}

IconData _categoryIcon(String category) => switch (category.toLowerCase()) {
  'arqueología' => Icons.account_balance_rounded,
  'historia' => Icons.history_edu_rounded,
  'arquitectura' => Icons.church_rounded,
  _ => Icons.place_rounded,
};

Color _categoryColor(String category) => switch (category.toLowerCase()) {
  'arqueología' => const Color(0xFFA94F32),
  'historia' => const Color(0xFFC18A35),
  'arquitectura' => const Color(0xFF773A2B),
  _ => const Color(0xFF786858),
};
