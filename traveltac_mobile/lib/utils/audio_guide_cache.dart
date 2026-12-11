import 'dart:io';

import 'package:path_provider/path_provider.dart';

class AudioGuideCache {
  AudioGuideCache({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directoryProvider;

  Future<File?> findCachedFile(String poiId, String audioUrl) async {
    final file = await _fileFor(poiId, audioUrl);
    return await file.exists() ? file : null;
  }

  Future<File> download(
    String poiId,
    String audioUrl, {
    required HttpClient client,
    required void Function(int downloadedBytes, int? totalBytes) onProgress,
  }) async {
    final file = await _fileFor(poiId, audioUrl);
    if (await file.exists()) return file;

    final uri = Uri.parse(audioUrl);
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw FormatException('La URL de la audioguía no es válida: $audioUrl');
    }

    await file.parent.create(recursive: true);
    final partialFile = File('${file.path}.part');
    if (await partialFile.exists()) await partialFile.delete();

    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'El servidor respondió ${response.statusCode} al descargar el audio.',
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
          'La descarga de la audioguía quedó incompleta.',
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

  Future<File> _fileFor(String poiId, String audioUrl) async {
    final appDirectory = await _directoryProvider();
    final safeId = poiId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final extension =
        RegExp(
          r'\.([A-Za-z0-9]{2,5})$',
        ).firstMatch(Uri.parse(audioUrl).path)?.group(1)?.toLowerCase() ??
        'audio';
    final urlHash = _stableHash(audioUrl).toRadixString(16);
    return File(
      '${appDirectory.path}${Platform.pathSeparator}audioguides'
      '${Platform.pathSeparator}${safeId}_$urlHash.$extension',
    );
  }

  int _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}
