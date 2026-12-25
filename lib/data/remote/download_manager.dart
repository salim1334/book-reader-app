import 'dart:async';
import 'dart:io';

import 'package:book_store/common/utils/snackbar_helper.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/exceptions/storage_exceptions.dart';
import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/data/remote/api_client.dart';
import 'package:book_store/data/remote/asset_transfer_client.dart';
import 'package:book_store/data/remote/asset_cleanup_service.dart';
import 'package:book_store/data/remote/download_scheduler.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Downloads assets to app storage. Incomplete files use a .part suffix and
/// are published to the destination only after a successful transfer.
class DownloadManager {
  DownloadManager({Dio? dio, Future<Directory> Function()? documentsDirectory})
    : _dioOverride = dio,
      _documentsDirectory =
          documentsDirectory ?? getApplicationDocumentsDirectory;

  final Dio? _dioOverride;
  final Future<Directory> Function() _documentsDirectory;
  Dio get _dio => _dioOverride ?? ApiClient.instance.dio;

  final _slots = DownloadScheduler(2);
  final _jobs = <String, _DownloadJob>{};
  final _deletingBooks = <String>{};
  bool _clearing = false;

  late final AssetCleanupService _cleanup = AssetCleanupService(
    _documentsDirectory,
  );
  String _segment(String value) => AssetCleanupService.segment(value);

  Future<String> _localPath(
    String assetType,
    String bookId,
    String chapterId,
    String remotePath,
  ) async {
    final root = await _documentsDirectory();
    final uri = Uri.parse(remotePath);
    final name = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
    final folder = Directory(
      p.join(
        root.path,
        'downloads',
        _segment(assetType),
        _segment(bookId),
        _segment(chapterId),
      ),
    );
    return p.join(folder.path, _segment(name));
  }

  /// Shares transfers targeting the same file and limits all asset requests
  /// through this manager to two concurrent downloads.
  Future<String> downloadAsset({
    required String assetType,
    required String bookId,
    required String chapterId,
    required String remotePath,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    if (_clearing || _deletingBooks.contains(bookId)) {
      throw StateError('Book is being deleted');
    }
    final path = await _localPath(assetType, bookId, chapterId, remotePath);
    if (_clearing || _deletingBooks.contains(bookId)) {
      throw StateError('Book is being deleted');
    }
    final existing = _jobs[path];
    if (existing != null) {
      if (existing.remotePath != remotePath) {
        throw StateError('Conflicting downloads for the same file');
      }
      if (onProgress != null) existing.listeners.add(onProgress);
      try {
        return await _waitForJob(existing.future, cancelToken);
      } finally {
        if (onProgress != null) existing.listeners.remove(onProgress);
      }
    }

    final job = _DownloadJob(bookId, remotePath);
    if (onProgress != null) job.listeners.add(onProgress);
    if (cancelToken != null) {
      if (cancelToken.isCancelled) {
        job.token.cancel(cancelToken.cancelError);
      } else {
        cancelToken.whenCancel.then((error) {
          if (!job.finished) job.token.cancel(error);
        });
      }
    }
    _jobs[path] = job;
    job.future = _runJob(path, remotePath, job);
    return job.future;
  }

  Future<String> _waitForJob(Future<String> future, CancelToken? token) {
    if (token == null) return future;
    if (token.isCancelled) return Future.error(token.cancelError!);
    return Future.any([
      future,
      token.whenCancel.then<String>((error) => throw error),
    ]);
  }

  Future<String> _runJob(
    String path,
    String remotePath,
    _DownloadJob job,
  ) async {
    var acquired = false;
    try {
      await _slots.acquire(job.token);
      acquired = true;
      if (job.token.isCancelled) throw job.token.cancelError!;
      await Directory(p.dirname(path)).create(recursive: true);
      final url =
          remotePath.startsWith('https://') || remotePath.startsWith('http://')
          ? remotePath
          : resolveAssetUrl(remotePath);
      return await AssetTransferClient(
        _dio,
      ).download(path, url, job.token, job.progress);
    } catch (error) {
      if (_isStorageFullError(error)) {
        if (!job.token.isCancelled) job.token.cancel('Storage is full');
        try {
          await _cleanup.deletePartial(path);
        } catch (_) {
          // Preserve the storage error for the caller if cleanup also fails.
        }
        try {
          SnackbarHelper.show(AppTexts.storageFullMessage);
        } catch (_) {
          // A missing UI binding must not mask the storage exception.
        }
        throw const StorageFullException(AppTexts.storageFullMessage);
      }
      rethrow;
    } finally {
      job.finished = true;
      _jobs.remove(path);
      if (acquired) _slots.release();
    }
  }

  bool _isStorageFullError(Object error) {
    if (error is FileSystemException) {
      final code = error.osError?.errorCode;
      if (code == 28 || code == 39 || code == 112 || code == 122) return true;
    }
    final text = error.toString().toLowerCase();
    const patterns = [
      'no space left',
      'not enough space',
      'storage full',
      'disk full',
      'insufficient storage',
      'disk quota exceeded',
      'enospc',
      'error 112',
      'error code 112',
      'error code: 112',
      'errno = 28',
      'errno: 28',
    ];
    if (patterns.any(text.contains)) return true;
    if (error is DioException && error.error != null) {
      return _isStorageFullError(error.error!);
    }
    if (error is FileSystemException && error.osError != null) {
      return _isStorageFullError(error.osError!);
    }
    return false;
  }

  Future<void> deleteAsset(String localPath) => _cleanup.deleteAsset(localPath);

  Future<void> deleteBookPartials(String bookId, {String? chapterId}) =>
      _cleanup.deleteBookPartials(bookId, chapterId: chapterId);

  /// Cancels active transfers for the book before removing every asset type.
  Future<void> deleteBookAssets(String bookId) async {
    _segment(bookId);
    if (_clearing) throw StateError('Download cleanup already in progress');
    if (!_deletingBooks.add(bookId)) {
      throw StateError('Book deletion already in progress');
    }
    try {
      final jobs = _jobs.values.where((job) => job.bookId == bookId).toList();
      for (final job in jobs) {
        job.token.cancel('Book deleted');
      }
      await Future.wait(
        jobs.map((job) async {
          try {
            await job.future;
          } catch (_) {
            /* Transfer stopped. */
          }
        }),
      );
      await _cleanup.deleteBook(bookId);
    } finally {
      _deletingBooks.remove(bookId);
    }
  }

  Future<void> clearDownloads() async {
    if (_clearing || _deletingBooks.isNotEmpty) {
      throw StateError('Download cleanup already in progress');
    }
    _clearing = true;
    try {
      final jobs = _jobs.values.toList();
      for (final job in jobs) {
        job.token.cancel('Downloads cleared');
      }
      await Future.wait(
        jobs.map((job) async {
          try {
            await job.future;
          } catch (_) {
            /* Transfer stopped. */
          }
        }),
      );
      await _cleanup.clear();
    } finally {
      _clearing = false;
    }
  }

  Future<void> deleteChapterAssets(String chapterId) =>
      _cleanup.deleteChapter(chapterId);
}

class _DownloadJob {
  _DownloadJob(this.bookId, this.remotePath);
  final String bookId;
  final String remotePath;
  final token = CancelToken();
  final listeners = <void Function(int, int)>[];
  late final Future<String> future;
  bool finished = false;

  void progress(int received, int total) {
    for (final listener in List.of(listeners)) {
      listener(received, total);
    }
  }
}
