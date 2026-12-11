import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:traveltac_mobile/utils/offline_asset_store.dart';

void main() {
  late Directory tempDirectory;
  late HttpServer server;
  late HttpClient client;
  late List<int> audioBytes;
  var requestCount = 0;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('traveltac-audio-');
    audioBytes = List<int>.generate(4096, (index) => index % 256);
    requestCount = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requestCount++;
      request.response
        ..headers.contentLength = audioBytes.length
        ..add(audioBytes);
      await request.response.close();
    });
    client = HttpClient();
  });

  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
    await tempDirectory.delete(recursive: true);
  });

  test('downloads an asset once and reuses its local cached file', () async {
    final store = OfflineAssetStore(
      directoryProvider: () async => tempDirectory,
    );
    final assetUrl = 'http://127.0.0.1:${server.port}/guide.mp3';
    final reportedBytes = <int>[];

    final downloadedFile = await store.download(
      assetUrl,
      client: client,
      onProgress: (downloaded, _) => reportedBytes.add(downloaded),
    );

    expect(await downloadedFile.readAsBytes(), audioBytes);
    expect(reportedBytes, isNotEmpty);
    expect(reportedBytes.last, audioBytes.length);
    expect(
      (await store.findCachedAsset(assetUrl))?.path,
      downloadedFile.path,
    );

    final reusedFile = await store.download(
      assetUrl,
      client: client,
      onProgress: (_, _) {},
    );

    expect(reusedFile.path, downloadedFile.path);
    expect(requestCount, 1);
  });
}
