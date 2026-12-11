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
    this.audioMultimediaId,
    this.audioUrls = const [],
    this.imageUrls = const [],
    this.mediaAssets = const [],
    this.localAssetPaths = const {},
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
    String? audioMultimediaId;
    final audioUrls = <String>[];
    final imageUrls = <String>[];
    final mediaAssets = <PoiMediaAsset>[];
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
        if (!audioUrls.contains(url)) {
          audioUrls.add(url);
          audioMultimediaId ??= _optionalText(media['id']);
          mediaAssets.add(PoiMediaAsset(url: url, type: PoiMediaType.audio));
        }
      } else if (isCover || isImage) {
        if (!imageUrls.contains(url)) {
          imageUrls.add(url);
          mediaAssets.add(PoiMediaAsset(url: url, type: PoiMediaType.image));
        }
        if (isCover) {
          coverImageUrl ??= url;
        } else if (!supplementaryImageUrls.contains(url)) {
          supplementaryImageUrls.add(url);
        }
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
      audioUrl: audioUrls.isEmpty ? null : audioUrls.first,
      audioMultimediaId: audioMultimediaId,
      audioUrls: audioUrls,
      imageUrls: imageUrls,
      mediaAssets: mediaAssets,
      supplementaryImageUrls: supplementaryImageUrls,
      icon: _categoryIcon(category),
      color: _categoryColor(category),
      latitude: latitude,
      longitude: longitude,
      geofenceRadiusMeters: geofenceRadiusMeters,
    );
  }

  factory Poi.fromOfflineJson(Map<String, dynamic> json) {
    return Poi(
      id: _requiredText(json['id'], 'id'),
      name: _requiredText(json['name'], 'name'),
      category: _requiredText(json['category'], 'category'),
      location: _requiredText(json['location'], 'location'),
      description: _requiredText(json['description'], 'description'),
      icon: _categoryIcon(json['category'].toString()),
      color: _categoryColor(json['category'].toString()),
      latitude: _coordinate(json['latitude'], 'latitude', -90, 90),
      longitude: _coordinate(json['longitude'], 'longitude', -180, 180),
      geofenceRadiusMeters: _geofenceRadius(json['geofenceRadiusMeters']),
      featured: json['featured'] == true,
      story: _optionalText(json['story']),
      coverImageUrl: _optionalText(json['coverImageUrl']),
      audioUrl: _optionalText(json['audioUrl']),
      audioMultimediaId: _optionalText(json['audioMultimediaId']),
      audioUrls: _textList(json['audioUrls']),
      imageUrls: _textList(json['imageUrls']),
      mediaAssets: _mediaAssetList(json['mediaAssets']),
      localAssetPaths: _stringMap(json['localAssetPaths']),
      supplementaryImageUrls: _textList(json['supplementaryImageUrls']),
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
  final String? audioMultimediaId;
  final List<String> audioUrls;
  final List<String> imageUrls;
  final List<PoiMediaAsset> mediaAssets;
  final Map<String, String> localAssetPaths;
  final List<String> supplementaryImageUrls;

  List<PoiMediaAsset> get downloadableAssets {
    if (mediaAssets.isNotEmpty) return mediaAssets;
    return [
      ...allAudioUrls.map(
        (url) => PoiMediaAsset(url: url, type: PoiMediaType.audio),
      ),
      ...allImageUrls.map(
        (url) => PoiMediaAsset(url: url, type: PoiMediaType.image),
      ),
    ];
  }

  List<String> get allAudioUrls =>
      audioUrls.isNotEmpty ? audioUrls : [?audioUrl];

  List<String> get allImageUrls => imageUrls.isNotEmpty
      ? imageUrls
      : [?coverImageUrl, ...supplementaryImageUrls];

  Poi copyWith({Map<String, String>? localAssetPaths}) => Poi(
    id: id,
    name: name,
    category: category,
    location: location,
    description: description,
    icon: icon,
    color: color,
    latitude: latitude,
    longitude: longitude,
    geofenceRadiusMeters: geofenceRadiusMeters,
    featured: featured,
    story: story,
    coverImageUrl: coverImageUrl,
    audioUrl: audioUrl,
    audioMultimediaId: audioMultimediaId,
    audioUrls: audioUrls,
    imageUrls: imageUrls,
    mediaAssets: mediaAssets,
    localAssetPaths: localAssetPaths ?? this.localAssetPaths,
    supplementaryImageUrls: supplementaryImageUrls,
  );

  Map<String, Object?> toOfflineJson() => {
    'id': id,
    'name': name,
    'category': category,
    'location': location,
    'description': description,
    'latitude': latitude,
    'longitude': longitude,
    'geofenceRadiusMeters': geofenceRadiusMeters,
    'featured': featured,
    'story': story,
    'coverImageUrl': coverImageUrl,
    'audioUrl': audioUrl,
    'audioMultimediaId': audioMultimediaId,
    'audioUrls': audioUrls,
    'imageUrls': imageUrls,
    'mediaAssets': mediaAssets.map((asset) => asset.toJson()).toList(),
    'localAssetPaths': localAssetPaths,
    'supplementaryImageUrls': supplementaryImageUrls,
  };
}

enum PoiMediaType { audio, image }

class PoiMediaAsset {
  const PoiMediaAsset({required this.url, required this.type});

  final String url;
  final PoiMediaType type;

  Map<String, String> toJson() => {'url': url, 'type': type.name};
}

List<String> _textList(dynamic value) {
  if (value is! Iterable) return const [];
  return value
      .map((item) => item?.toString().trim() ?? '')
      .where((item) => item.isNotEmpty)
      .toList();
}

List<PoiMediaAsset> _mediaAssetList(dynamic value) {
  if (value is! Iterable) return const [];
  final assets = <PoiMediaAsset>[];
  for (final item in value) {
    if (item is! Map) continue;
    final url = _optionalText(item['url']);
    final typeName = _optionalText(item['type']);
    if (url == null || typeName == null) continue;
    for (final type in PoiMediaType.values) {
      if (type.name == typeName) {
        assets.add(PoiMediaAsset(url: url, type: type));
        break;
      }
    }
  }
  return assets;
}

Map<String, String> _stringMap(dynamic value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.key is String && entry.value is String)
        entry.key as String: entry.value as String,
  };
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
