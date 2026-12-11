import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:traveltac_mobile/data/offline_package_manager.dart';
import 'package:traveltac_mobile/data/public_catalog_repository.dart';
import 'package:traveltac_mobile/models/poi.dart';

void main() {
  late Directory tempDirectory;
  late HttpServer server;
  late List<String> requestedPaths;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp(
      'traveltac-offline-package-',
    );
    requestedPaths = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requestedPaths.add(request.uri.path);
      final bytes = request.uri.path == '/planet'
          ? utf8.encode(
              jsonEncode({
                'tiles': [
                  'http://127.0.0.1:${server.port}/versioned/{z}/{x}/{y}.pbf',
                ],
              }),
            )
          : request.uri.path.endsWith('.pbf')
          ? <int>[]
          : List<int>.generate(256, (index) => index % 256);
      request.response
        ..headers.contentLength = bytes.length
        ..add(bytes);
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await tempDirectory.delete(recursive: true);
  });

  test('downloads and restores the complete published package', () async {
    final catalog = _catalog(server.port);
    final repository = _FakeCatalogRepository(catalog);
    final region = OfflineMapRegion(
      latitude: -17.94,
      longitude: -70.11,
      radiusKm: 0.1,
      minimumZoom: 1,
      maximumZoom: 1,
    );
    final manager = OfflinePackageManager(
      catalogRepository: repository,
      directoryProvider: () async => tempDirectory,
      tileJsonUrl: 'http://127.0.0.1:${server.port}/planet',
      mapRegion: region,
    );

    await manager.downloadPackage();

    expect(manager.errorMessage, isNull);
    expect(manager.offlinePois, hasLength(2));
    expect(manager.offlinePois.first.allAudioUrls, hasLength(2));
    expect(manager.offlinePois.first.allImageUrls, hasLength(2));
    expect(
      manager.offlinePois.first.localAssetPaths.keys,
      containsAll([
        'http://127.0.0.1:${server.port}/guide-one.mp3',
        'http://127.0.0.1:${server.port}/guide-two.mp3',
        'http://127.0.0.1:${server.port}/cover.jpg',
        'http://127.0.0.1:${server.port}/photo.jpg',
      ]),
    );
    expect(manager.hasMicullaMap, isTrue);
    expect(manager.completedAssets, manager.totalAssets);
    expect(manager.completedTiles, manager.totalTiles);
    expect(requestedPaths, contains('/planet'));
    expect(
      requestedPaths.any((path) => path.startsWith('/versioned/')),
      isTrue,
    );
    expect(requestedPaths.where((path) => path.endsWith('.mp3')).length, 2);
    expect(requestedPaths.where((path) => path.endsWith('.jpg')).length, 2);

    final restoredManager = OfflinePackageManager(
      catalogRepository: null,
      directoryProvider: () async => tempDirectory,
      mapRegion: region,
    );
    await restoredManager.load();

    expect(restoredManager.offlinePois, hasLength(2));
    expect(restoredManager.hasMicullaMap, isTrue);
    expect(
      restoredManager.offlinePois.first.localAssetPaths.keys,
      contains('http://127.0.0.1:${server.port}/guide-two.mp3'),
    );
  });

  test('rejects a map area above the provider tile limit', () async {
    final manager = OfflinePackageManager(
      catalogRepository: _FakeCatalogRepository(_catalog(server.port)),
      directoryProvider: () async => tempDirectory,
      mapRegion: const OfflineMapRegion(
        latitude: -17.94,
        longitude: -70.11,
        radiusKm: 1000,
        minimumZoom: 0,
        maximumZoom: 14,
      ),
    );

    await manager.downloadPackage();

    expect(manager.errorMessage, contains('3000'));
    expect(requestedPaths, isEmpty);
  });
}

PublicCatalog _catalog(int port) {
  final firstPoi = Poi.fromSupabase(
    {
      'id': 1,
      'nombre': 'Complejo Arqueológico de Miculla',
      'latitud': -17.941,
      'longitud': -70.112,
      'radio_geocerca_m': 50,
    },
    categoryName: 'Arqueología',
    mediaRows: [
      {'tipo': 'audio', 'url_storage': 'http://127.0.0.1:$port/guide-one.mp3'},
      {'tipo': 'audio', 'url_storage': 'http://127.0.0.1:$port/guide-two.mp3'},
      {'tipo': 'portada', 'url_storage': 'http://127.0.0.1:$port/cover.jpg'},
      {
        'tipo': 'imagen',
        'titulo': 'Detalle',
        'url_storage': 'http://127.0.0.1:$port/photo.jpg',
      },
    ],
  );
  final secondPoi = Poi.fromSupabase({
    'id': 2,
    'nombre': 'Petroglifo cercano',
    'latitud': -17.942,
    'longitud': -70.113,
    'radio_geocerca_m': 50,
  }, categoryName: 'Arqueología');
  return PublicCatalog(
    categories: const ['Arqueología'],
    pois: [firstPoi, secondPoi],
  );
}

class _FakeCatalogRepository implements CatalogRepository {
  const _FakeCatalogRepository(this.catalog);

  final PublicCatalog catalog;

  @override
  Future<PublicCatalog> fetchCatalog() async => catalog;
}
