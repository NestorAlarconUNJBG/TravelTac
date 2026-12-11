import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import '../models/poi.dart';
import '../utils/offline_asset_store.dart';
import 'public_catalog_repository.dart';

const openFreeMapTileJsonUrl = 'https://tiles.openfreemap.org/planet';

class OfflineMapRegion {
  const OfflineMapRegion({
    required this.latitude,
    required this.longitude,
    this.radiusKm = 3,
    this.minimumZoom = 10,
    this.maximumZoom = 14,
  });

  final double latitude;
  final double longitude;
  final double radiusKm;
  final int minimumZoom;
  final int maximumZoom;
}

class OfflineMapTile {
  const OfflineMapTile({required this.zoom, required this.x, required this.y});

  final int zoom;
  final int x;
  final int y;

  Map<String, int> toJson() => {'z': zoom, 'x': x, 'y': y};

  factory OfflineMapTile.fromJson(Map<String, dynamic> json) => OfflineMapTile(
    zoom: json['z'] as int,
    x: json['x'] as int,
    y: json['y'] as int,
  );
}

class OfflineFileVectorTileProvider extends VectorTileProvider {
  OfflineFileVectorTileProvider({
    required this.root,
    this.minimumZoom = 10,
    this.maximumZoom = 14,
  });

  final String root;

  @override
  final int minimumZoom;

  @override
  final int maximumZoom;

  @override
  TileOffset get tileOffset => TileOffset.DEFAULT;

  @override
  Future<Uint8List> provide(TileIdentity tile) async {
    final file = File(
      '$root${Platform.pathSeparator}${tile.z}'
      '${Platform.pathSeparator}${tile.x}'
      '${Platform.pathSeparator}${tile.y}.pbf',
    );
    try {
      return await file.readAsBytes();
    } on FileSystemException catch (error) {
      throw ProviderException(
        message: 'No se encontró el mosaico offline: $error',
        statusCode: 404,
        retryable: Retryable.none,
      );
    }
  }
}

class OfflinePackageManager extends ChangeNotifier {
  OfflinePackageManager({
    required this.catalogRepository,
    OfflineAssetStore? assetStore,
    Future<Directory> Function()? directoryProvider,
    HttpClient Function()? httpClientFactory,
    this.tileUrlTemplate,
    this.tileJsonUrl = openFreeMapTileJsonUrl,
    this.mapRegion,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory,
       _assetStore =
           assetStore ??
           OfflineAssetStore(
             directoryProvider:
                 directoryProvider ?? getApplicationSupportDirectory,
           ),
       _httpClientFactory = httpClientFactory ?? HttpClient.new;

  static const maximumMapTilesPerDownload = 3000;
  static const maximumMapBytesPerDownload = 50 * 1024 * 1024;
  static const _maximumConcurrentTileRequests = 4;
  static const _manifestFileName = 'manifest.json';

  final CatalogRepository? catalogRepository;
  final OfflineAssetStore _assetStore;
  final Future<Directory> Function() _directoryProvider;
  final HttpClient Function() _httpClientFactory;
  final String? tileUrlTemplate;
  final String tileJsonUrl;
  final OfflineMapRegion? mapRegion;

  List<Poi> _offlinePois = const [];
  List<OfflineMapTile> _micullaTiles = const [];
  bool _isLoaded = false;
  bool _isDownloading = false;
  bool _isCancelling = false;
  bool _hasMicullaMap = false;
  int _completedAssets = 0;
  int _totalAssets = 0;
  int _completedTiles = 0;
  int _totalTiles = 0;
  String? _errorMessage;
  HttpClient? _activeClient;

  List<Poi> get offlinePois => List.unmodifiable(_offlinePois);
  bool get isLoaded => _isLoaded;
  bool get isDownloading => _isDownloading;
  bool get isCancelling => _isCancelling;
  bool get hasMicullaMap => _hasMicullaMap;
  bool get canDownload => catalogRepository != null;
  int get completedAssets => _completedAssets;
  int get totalAssets => _totalAssets;
  int get completedTiles => _completedTiles;
  int get totalTiles => _totalTiles;
  String? get errorMessage => _errorMessage;
  bool get hasPackage => _offlinePois.isNotEmpty;
  double get progress {
    final total = _totalAssets + _totalTiles;
    if (total == 0) return 0;
    return (_completedAssets + _completedTiles) / total;
  }

  Future<String> get micullaTileRoot async {
    final directory = await _packageDirectory;
    return '${directory.path}${Platform.pathSeparator}map';
  }

  Future<Directory> get _packageDirectory async {
    final appDirectory = await _directoryProvider();
    return Directory(
      '${appDirectory.path}${Platform.pathSeparator}traveltac'
      '${Platform.pathSeparator}offline',
    );
  }

  Future<void> load() async {
    if (_isLoaded) return;
    try {
      final packageDirectory = await _packageDirectory;
      final manifestFile = File(
        '${packageDirectory.path}${Platform.pathSeparator}$_manifestFileName',
      );
      if (await manifestFile.exists()) {
        final decoded = jsonDecode(await manifestFile.readAsString());
        if (decoded is Map<String, dynamic>) {
          final poiRows = decoded['pois'];
          if (poiRows is List) {
            _offlinePois = poiRows
                .whereType<Map<String, dynamic>>()
                .map(Poi.fromOfflineJson)
                .toList();
          }
          final tileRows = decoded['micullaTiles'];
          if (tileRows is List) {
            _micullaTiles = tileRows
                .whereType<Map<String, dynamic>>()
                .map(OfflineMapTile.fromJson)
                .toList();
          }
          _hasMicullaMap = await _allMapTilesExist();
        }
      }
      _isLoaded = true;
      notifyListeners();
    } catch (error) {
      _errorMessage = 'No se pudo leer el paquete offline: $error';
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> downloadPackage() async {
    if (_isDownloading) return;
    final repository = catalogRepository;
    if (repository == null) {
      _errorMessage = 'Configura el catálogo para descargar contenido offline.';
      notifyListeners();
      return;
    }

    _isDownloading = true;
    _isCancelling = false;
    _errorMessage = null;
    _completedAssets = 0;
    _completedTiles = 0;
    notifyListeners();

    try {
      final catalog = await repository.fetchCatalog();
      if (_isCancelling) throw const _OfflineDownloadCancelled();
      final micullaPoi = _findMiculla(catalog.pois);
      final tiles = tilesForRegion(
        mapRegion ??
            OfflineMapRegion(
              latitude: micullaPoi.latitude,
              longitude: micullaPoi.longitude,
            ),
      );
      if (tiles.length > maximumMapTilesPerDownload) {
        throw StateError(
          'El área del mapa requiere ${tiles.length} mosaicos; '
          'el límite permitido por descarga es $maximumMapTilesPerDownload.',
        );
      }
      final assetsByUrl = <String, PoiMediaAsset>{};
      for (final poi in catalog.pois) {
        for (final asset in poi.downloadableAssets) {
          assetsByUrl.putIfAbsent(asset.url, () => asset);
        }
      }
      _totalAssets = assetsByUrl.length;
      _totalTiles = tiles.length;
      notifyListeners();
      if (_isCancelling) throw const _OfflineDownloadCancelled();

      final client = _httpClientFactory();
      _activeClient = client;
      try {
        final localPathsByUrl = await _downloadAssets(
          catalog.pois,
          assetsByUrl,
          client,
        );
        if (_isCancelling) throw const _OfflineDownloadCancelled();

        await _downloadTiles(tiles, client);
        if (_isCancelling) throw const _OfflineDownloadCancelled();

        _offlinePois = catalog.pois
            .map(
              (poi) => poi.copyWith(
                localAssetPaths: {
                  for (final asset in poi.downloadableAssets)
                    if (localPathsByUrl[asset.url] != null)
                      asset.url: localPathsByUrl[asset.url]!,
                },
              ),
            )
            .toList();
        _micullaTiles = tiles;
        _hasMicullaMap = await _allMapTilesExist();
        if (!_hasMicullaMap) {
          throw StateError('No se completó el mapa offline de Miculla.');
        }
        await _saveManifest();
      } finally {
        client.close(force: _isCancelling);
        _activeClient = null;
      }
    } on _OfflineDownloadCancelled {
      _errorMessage = 'Descarga cancelada. Puedes reanudarla cuando quieras.';
    } catch (error) {
      _errorMessage = _isCancelling
          ? 'Descarga cancelada. Puedes reanudarla cuando quieras.'
          : 'No se pudo completar la descarga offline: $error';
    } finally {
      _isDownloading = false;
      _isCancelling = false;
      await load();
      notifyListeners();
    }
  }

  Future<void> cancelDownload() async {
    if (!_isDownloading) return;
    _isCancelling = true;
    _activeClient?.close(force: true);
    notifyListeners();
  }

  Future<Map<String, String>> _downloadAssets(
    List<Poi> pois,
    Map<String, PoiMediaAsset> assetsByUrl,
    HttpClient client,
  ) async {
    final poiIdByUrl = <String, String>{};
    for (final poi in pois) {
      for (final asset in poi.downloadableAssets) {
        poiIdByUrl.putIfAbsent(asset.url, () => poi.id);
      }
    }
    final paths = <String, String>{};
    for (final entry in assetsByUrl.entries) {
      if (_isCancelling) throw const _OfflineDownloadCancelled();
      final file = await _assetStore.download(
        entry.key,
        poiId: poiIdByUrl[entry.key],
        client: client,
        onProgress: (_, _) {},
      );
      paths[entry.key] = file.path;
      _completedAssets++;
      notifyListeners();
    }
    return paths;
  }

  Future<String> _resolveTileUrlTemplate(HttpClient client) async {
    final configuredTemplate = tileUrlTemplate;
    if (configuredTemplate != null) return configuredTemplate;

    final manifestRequest = await client.getUrl(
      Uri.parse(tileJsonUrl),
    );
    manifestRequest.headers.set(
      HttpHeaders.userAgentHeader,
      'TravelTac/1.0 (NestorAlarconUNJBG/TravelTac)',
    );
    final response = await manifestRequest.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.drain<void>();
      throw HttpException(
        'OpenFreeMap respondió ${response.statusCode} al consultar el catálogo de mosaicos.',
        uri: Uri.parse(tileJsonUrl),
      );
    }

    final manifest = jsonDecode(await utf8.decoder.bind(response).join());
    if (manifest is! Map<String, dynamic> ||
        manifest['tiles'] is! List ||
        (manifest['tiles'] as List).isEmpty) {
      throw const FormatException(
        'OpenFreeMap no entregó una plantilla de mosaicos válida.',
      );
    }
    final urlTemplate = (manifest['tiles'] as List).first;
    if (urlTemplate is! String ||
        !urlTemplate.contains('{z}') ||
        !urlTemplate.contains('{x}') ||
        !urlTemplate.contains('{y}')) {
      throw const FormatException(
        'La plantilla de mosaicos de OpenFreeMap está incompleta.',
      );
    }
    return urlTemplate;
  }

  Future<void> _downloadTiles(
    List<OfflineMapTile> tiles,
    HttpClient client,
  ) async {
    final root = await micullaTileRoot;
    final urlTemplate = await _resolveTileUrlTemplate(client);
    var downloadedBytes = 0;
    for (final tile in tiles) {
      final tileFile = _tileFile(root, tile);
      if (!await tileFile.exists()) continue;
      downloadedBytes += await tileFile.length();
      if (downloadedBytes > maximumMapBytesPerDownload) {
        throw StateError(
          'El mapa supera el límite de '
          '${maximumMapBytesPerDownload ~/ (1024 * 1024)} MB por descarga.',
        );
      }
    }
    Object? firstError;
    var nextIndex = 0;

    Future<void> worker() async {
      while (!_isCancelling && firstError == null) {
        final index = nextIndex++;
        if (index >= tiles.length) return;
        final tile = tiles[index];
        try {
          final tileFile = _tileFile(root, tile);
          if (await tileFile.exists()) {
            _completedTiles++;
            notifyListeners();
            continue;
          }

          final url = urlTemplate
              .replaceAll('{z}', tile.zoom.toString())
              .replaceAll('{x}', tile.x.toString())
              .replaceAll('{y}', tile.y.toString());
          final request = await client.getUrl(Uri.parse(url));
          request.headers.set(
            HttpHeaders.userAgentHeader,
            'TravelTac/1.0 (NestorAlarconUNJBG/TravelTac)',
          );
          final response = await request.close();
          if (response.statusCode < 200 || response.statusCode >= 300) {
            throw HttpException(
              'El servidor de mapas respondió ${response.statusCode}.',
              uri: Uri.parse(url),
            );
          }
          final bytesBuilder = BytesBuilder(copy: false);
          await for (final chunk in response) {
            bytesBuilder.add(chunk);
          }
          final bytes = bytesBuilder.takeBytes();
          if (downloadedBytes + bytes.length > maximumMapBytesPerDownload) {
            throw StateError(
              'El mapa supera el límite de '
              '${maximumMapBytesPerDownload ~/ (1024 * 1024)} MB por descarga.',
            );
          }
          downloadedBytes += bytes.length;
          await tileFile.parent.create(recursive: true);
          await tileFile.writeAsBytes(bytes, flush: true);
          _completedTiles++;
          notifyListeners();
        } catch (error) {
          firstError ??= error;
        }
      }
    }

    await Future.wait(
      List.generate(
        math.min(_maximumConcurrentTileRequests, tiles.length),
        (_) => worker(),
      ),
    );
    if (_isCancelling) throw const _OfflineDownloadCancelled();
    if (firstError != null) {
      throw StateError('Error al descargar el mapa de Miculla: $firstError');
    }
  }

  Future<void> _saveManifest() async {
    final directory = await _packageDirectory;
    await directory.create(recursive: true);
    final manifestFile = File(
      '${directory.path}${Platform.pathSeparator}$_manifestFileName',
    );
    final manifest = {
      'version': 1,
      'pois': _offlinePois.map((poi) => poi.toOfflineJson()).toList(),
      'micullaTiles': _micullaTiles.map((tile) => tile.toJson()).toList(),
    };
    await manifestFile.writeAsString(jsonEncode(manifest), flush: true);
  }

  Future<bool> _allMapTilesExist() async {
    if (_micullaTiles.isEmpty) return false;
    final root = await micullaTileRoot;
    for (final tile in _micullaTiles) {
      final file = _tileFile(root, tile);
      if (!await file.exists()) return false;
    }
    return true;
  }

  static File _tileFile(String root, OfflineMapTile tile) => File(
    '$root${Platform.pathSeparator}${tile.zoom}'
    '${Platform.pathSeparator}${tile.x}'
    '${Platform.pathSeparator}${tile.y}.pbf',
  );

  static Poi _findMiculla(List<Poi> pois) {
    for (final poi in pois) {
      if (poi.name.toLowerCase().contains('miculla')) return poi;
    }
    throw StateError(
      'El catálogo no contiene un punto de interés publicado de Miculla.',
    );
  }

  static List<OfflineMapTile> tilesForRegion(OfflineMapRegion region) {
    if (!region.latitude.isFinite ||
        !region.longitude.isFinite ||
        region.latitude < -85 ||
        region.latitude > 85 ||
        region.longitude < -180 ||
        region.longitude > 180 ||
        region.radiusKm <= 0 ||
        region.minimumZoom < 0 ||
        region.maximumZoom < region.minimumZoom ||
        region.maximumZoom > 22) {
      throw ArgumentError.value(region, 'region', 'Invalid map region.');
    }

    final latitudeDelta = region.radiusKm / 110.574;
    final longitudeDelta =
        region.radiusKm /
        (111.32 * math.cos(region.latitude * math.pi / 180).abs());
    final tiles = <String, OfflineMapTile>{};
    for (var zoom = region.minimumZoom; zoom <= region.maximumZoom; zoom++) {
      final north = _tileY(
        (region.latitude + latitudeDelta).clamp(-85.05112878, 85.05112878),
        zoom,
      );
      final south = _tileY(
        (region.latitude - latitudeDelta).clamp(-85.05112878, 85.05112878),
        zoom,
      );
      final west = _tileX(
        (region.longitude - longitudeDelta).clamp(-180.0, 180.0),
        zoom,
      );
      final east = _tileX(
        (region.longitude + longitudeDelta).clamp(-180.0, 180.0),
        zoom,
      );
      for (var x = west; x <= east; x++) {
        for (var y = north; y <= south; y++) {
          final tile = OfflineMapTile(zoom: zoom, x: x, y: y);
          tiles['$zoom/$x/$y'] = tile;
          if (tiles.length > maximumMapTilesPerDownload) {
            throw StateError(
              'El área del mapa requiere más de '
              '$maximumMapTilesPerDownload mosaicos por descarga.',
            );
          }
        }
      }
    }
    return tiles.values.toList(growable: false);
  }

  static int _tileX(double longitude, int zoom) =>
      (((longitude + 180) / 360) * (1 << zoom)).floor();

  static int _tileY(double latitude, int zoom) {
    final latitudeRadians = latitude * math.pi / 180;
    final value =
        (1 -
            math.log(
                  math.tan(latitudeRadians) + 1 / math.cos(latitudeRadians),
                ) /
                math.pi) /
        2 *
        (1 << zoom);
    return value.floor();
  }
}

class _OfflineDownloadCancelled implements Exception {
  const _OfflineDownloadCancelled();
}
