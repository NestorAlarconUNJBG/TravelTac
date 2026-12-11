import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

class OfflineAssetStore {
  OfflineAssetStore({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directoryProvider;

  Future<File?> findCachedAsset(String url, {String? poiId}) async {
    final file = await _fileFor(url);
    if (await file.exists()) return file;

    if (poiId != null) {
      final legacyFile = await _legacyAudioFile(poiId, url);
      if (await legacyFile.exists()) return legacyFile;
    }
    return null;
  }

  Future<File> download(
    String url, {
    String? poiId,
    required HttpClient client,
    required void Function(int downloadedBytes, int? totalBytes) onProgress,
  }) async {
    final cachedFile = await findCachedAsset(url, poiId: poiId);
    if (cachedFile != null) return cachedFile;

    final uri = Uri.parse(url);
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw FormatException('La URL del recurso no es válida: $url');
    }

    final file = await _fileFor(url);
    await file.parent.create(recursive: true);
    final partialFile = File('${file.path}.part');
    if (await partialFile.exists()) await partialFile.delete();

    final response = await (await client.getUrl(uri)).close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.drain<void>();
      throw HttpException(
        'El servidor respondió ${response.statusCode} al descargar el recurso.',
        uri: uri,
      );
    }

    final totalBytes = response.contentLength > 0
        ? response.contentLength
        : null;
    final output = partialFile.openWrite();
    var downloadedBytes = 0;
    var outputClosed = false;
    try {
      await for (final chunk in response) {
        output.add(chunk);
        downloadedBytes += chunk.length;
        onProgress(downloadedBytes, totalBytes);
      }
      await output.flush();
      await output.close();
      outputClosed = true;

      if (downloadedBytes == 0 ||
          (totalBytes != null && downloadedBytes != totalBytes)) {
        throw HttpException(
          'La descarga del recurso quedó incompleta.',
          uri: uri,
        );
      }
      return await partialFile.rename(file.path);
    } catch (_) {
      if (!outputClosed) await output.close();
      if (await partialFile.exists()) await partialFile.delete();
      rethrow;
    }
  }

  Future<File> _fileFor(String url) async {
    final appDirectory = await _directoryProvider();
    final uri = Uri.parse(url);
    final extension =
        RegExp(r'\.([A-Za-z0-9]{2,5})$')
            .firstMatch(uri.path)
            ?.group(1)
            ?.toLowerCase() ??
        'bin';
    final urlHash = sha256.convert(utf8.encode(url));
    return File(
      '${appDirectory.path}${Platform.pathSeparator}traveltac'
      '${Platform.pathSeparator}offline${Platform.pathSeparator}assets'
      '${Platform.pathSeparator}$urlHash.$extension',
    );
  }

  Future<File> _legacyAudioFile(String poiId, String url) async {
    final appDirectory = await _directoryProvider();
    final safeId = poiId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    var hash = 0x811c9dc5;
    for (final codeUnit in url.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0xffffffff;
    }
    final extension =
        RegExp(r'\.([A-Za-z0-9]{2,5})$')
            .firstMatch(Uri.parse(url).path)
            ?.group(1)
            ?.toLowerCase() ??
        'audio';
    return File(
      '${appDirectory.path}${Platform.pathSeparator}audioguides'
      '${Platform.pathSeparator}${safeId}_${hash.toRadixString(16)}.$extension',
    );
  }
}
