import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

/// Transfers one asset, validating ranges and publishing only complete files.
class AssetTransferClient {
  AssetTransferClient(this._dio);
  final Dio _dio;

  Future<_RemoteFileInfo> _inspect(String url, CancelToken token) async {
    try {
      final response = await _dio.head<void>(
        url,
        cancelToken: token,
        options: Options(
          headers: {HttpHeaders.acceptEncodingHeader: 'identity'},
        ),
      );
      return _RemoteFileInfo.fromHeaders(response.headers);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      // Some servers do not implement HEAD. GET can still resume the file.
      return const _RemoteFileInfo();
    }
  }

  Future<String> download(
    String path,
    String url,
    CancelToken token,
    void Function(int, int) onProgress,
  ) async {
    final destination = File(path);
    final partial = File('$path.part');
    final partialMeta = File('$path.part.meta');
    final completeMeta = File('$path.meta');
    final remote = await _inspect(url, token);
    final savedComplete = await _readInfo(completeMeta, url);
    if (await destination.exists()) {
      final length = await destination.length();
      if (length > 0 &&
          remote.length == length &&
          !_changed(savedComplete, remote)) {
        onProgress(length, length);
        return path;
      }
      // Recover partial files left by older versions of the app.
      if (!await partial.exists() &&
          length > 0 &&
          (remote.length == null || length < remote.length!) &&
          !_changed(savedComplete, remote)) {
        await destination.rename(partial.path);
        if (await completeMeta.exists()) {
          await completeMeta.rename(partialMeta.path);
        }
      }
    }

    var saved = await _readInfo(partialMeta, url);
    // File length is metadata only; a synchronous stat avoids another async
    // hop before choosing whether to issue a Range request.
    var offset = partial.existsSync() ? partial.lengthSync() : 0;
    if (_changed(saved, remote) ||
        (remote.length != null && offset > remote.length!)) {
      await _remove(partial);
      await _remove(partialMeta);
      offset = 0;
      saved = null;
    }

    // Publish the server's size after HEAD and before requesting the body so
    // cards can show the expected and remaining bytes at the start of a file.
    if (remote.length != null && remote.length! > 0) {
      onProgress(offset, remote.length!);
    }

    // A process may have stopped after the last byte but before the rename.
    if (offset > 0 && offset == remote.length && saved != null) {
      await partial.rename(destination.path);
      await partialMeta.rename(completeMeta.path);
      onProgress(offset, offset);
      return destination.path;
    }

    Future<void> transfer(int start) async {
      final headers = <String, dynamic>{
        HttpHeaders.acceptEncodingHeader: 'identity',
      };
      if (start > 0) {
        headers[HttpHeaders.rangeHeader] = 'bytes=$start-';
        final validator = saved?.validator ?? remote.validator;
        if (validator != null) headers[HttpHeaders.ifRangeHeader] = validator;
      }
      int? expected;
      await _dio.download(
        url,
        (Headers responseHeaders) async {
          if (start > 0) {
            final range = _ContentRange.parse(
              responseHeaders.value('content-range'),
            );
            if (range == null || range.start != start) {
              throw const _InvalidRange();
            }
            expected = range.total;
            if (remote.length != null && remote.length != expected) {
              throw const _InvalidRange();
            }
          } else {
            expected = int.tryParse(
              responseHeaders.value('content-length') ?? '',
            );
          }
          final actual = _RemoteFileInfo.fromHeaders(
            responseHeaders,
            length: expected,
          );
          if (start > 0 && _changed(saved ?? remote, actual)) {
            throw const _InvalidRange();
          }
          await _writeInfo(
            partialMeta,
            url,
            _RemoteFileInfo(
              length: actual.length,
              validator:
                  actual.validator ??
                  (start > 0 ? saved?.validator ?? remote.validator : null),
            ),
          );
          return partial.path;
        },
        cancelToken: token,
        deleteOnError: false,
        fileAccessMode: start > 0
            ? FileAccessMode.append
            : FileAccessMode.write,
        options: Options(
          headers: headers,
          receiveDataWhenStatusError: false,
          validateStatus: (status) => status == (start > 0 ? 206 : 200),
        ),
        onReceiveProgress: (received, total) {
          final full = expected ?? (total > 0 ? start + total : -1);
          if (full > 0) onProgress(start + received, full);
        },
      );
      final length = await partial.length();
      if (length == 0 || (expected != null && length != expected)) {
        throw StateError('Incomplete download');
      }
    }

    if (offset > 0) {
      try {
        await transfer(offset);
      } catch (error) {
        final status = error is DioException
            ? error.response?.statusCode
            : null;
        // A server may ignore Range, reject it, or return a mismatched range.
        // Never append a full response or an unverified range.
        if (error is! _InvalidRange &&
            status != 200 &&
            status != 416 &&
            !(error is DioException && error.error is _InvalidRange)) {
          rethrow;
        }
        await _remove(partial);
        await _remove(partialMeta);
        saved = null;
        await transfer(0);
      }
    } else {
      await transfer(0);
    }

    await partial.rename(destination.path);
    if (await partialMeta.exists()) {
      await partialMeta.rename(completeMeta.path);
    }
    final length = await destination.length();
    onProgress(length, length);
    return destination.path;
  }

  bool _changed(_RemoteFileInfo? old, _RemoteFileInfo current) {
    if (old == null) return false;
    if (old.invalid) return true;
    if (old.validator != null &&
        current.validator != null &&
        old.validator != current.validator) {
      return true;
    }
    return old.length != null &&
        current.length != null &&
        old.length != current.length;
  }

  Future<_RemoteFileInfo?> _readInfo(File file, String url) async {
    try {
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      if (data['url'] != url) return const _RemoteFileInfo(invalid: true);
      return _RemoteFileInfo(
        length: data['length'] as int?,
        validator: data['validator'] as String?,
      );
    } on FileSystemException {
      return null;
    } on FormatException {
      return const _RemoteFileInfo(invalid: true);
    } on TypeError {
      return const _RemoteFileInfo(invalid: true);
    }
  }

  Future<void> _writeInfo(File file, String url, _RemoteFileInfo info) async {
    await file.writeAsString(
      jsonEncode({
        'url': url,
        'length': info.length,
        'validator': info.validator,
      }),
      flush: true,
    );
  }

  Future<void> _remove(File file) async {
    if (await file.exists()) await file.delete();
  }
}

class _RemoteFileInfo {
  const _RemoteFileInfo({this.length, this.validator, this.invalid = false});
  final int? length;
  final String? validator;
  final bool invalid;

  factory _RemoteFileInfo.fromHeaders(Headers headers, {int? length}) {
    final etag = headers.value('etag');
    return _RemoteFileInfo(
      length: length ?? int.tryParse(headers.value('content-length') ?? ''),
      validator: etag != null && !etag.startsWith('W/')
          ? etag
          : headers.value('last-modified'),
    );
  }
}

class _ContentRange {
  const _ContentRange(this.start, this.total);
  final int start;
  final int total;

  static _ContentRange? parse(String? value) {
    final match = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(value ?? '');
    if (match == null) return null;
    final start = int.parse(match[1]!);
    final end = int.parse(match[2]!);
    final total = int.parse(match[3]!);
    if (start > end || end >= total) return null;
    return _ContentRange(start, total);
  }
}

class _InvalidRange implements Exception {
  const _InvalidRange();
}
