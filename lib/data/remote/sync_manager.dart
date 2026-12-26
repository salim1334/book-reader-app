import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/core/config/app_config.dart';
import 'package:book_store/features/chapter_reader/domain/rich_document.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/catalog_metadata_store.dart';
import 'package:book_store/data/local/database_helper.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/book_remote_source.dart';
import 'package:book_store/data/remote/catalog_sync_service.dart';
import 'package:book_store/data/remote/chapter_remote_source.dart';
import 'package:book_store/data/remote/download_manager.dart';
import 'package:book_store/data/remote/models/remote_book.dart';
import 'package:book_store/data/remote/models/download_size_estimate.dart';
import 'package:book_store/data/remote/models/remote_chapter.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/catalog/application/category_catalog.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Coordinates fetching remote books, comparing versions, and updating local DB.
class SyncManager extends GetxService with WidgetsBindingObserver {
  final BookRemoteSource _bookRemoteSource;
  final ChapterRemoteSource _chapterRemoteSource;
  final DownloadManager _downloadManager;
  BookDao? _dao;
  final BookDao? _providedDao;

  SyncManager(
    this._bookRemoteSource,
    this._chapterRemoteSource,
    this._downloadManager, {
    BookDao? dao,
  }) : _providedDao = dao;

  static const _defaultSyncInterval = Duration(minutes: 15);
  static const _resumeDebounce = Duration(seconds: 3);
  static const _startupUpdateNotificationSuppression = Duration(seconds: 30);
  static const _maxRetries = 3;
  static const _networkRetryPollInterval = Duration(seconds: 5);

  /// Monotonic launch age used to avoid update alerts during startup refreshes.
  final Stopwatch _sinceLaunch = Stopwatch()..start();

  Timer? _periodicSyncTimer;
  Timer? _resumeSyncTimer;

  /// Tracks in-flight book/chapter downloads to prevent duplicate work.
  final _activeDownloads = <String, Future<void>>{};

  /// Tokens for cancelling in-flight chapter downloads.
  final _cancelTokens = <String, CancelToken>{};
  final _chapterProgressListeners = <String, Set<void Function(double)>>{};
  final _downloadSizeRequests = <String, Future<DownloadSizeEstimate?>>{};
  final _retryTimers = <String, Timer>{};

  Future<void> _chapterTail = Future<void>.value();
  final _chapterBooks = <String, String>{}.obs;
  final _deletingBooks = <String>{};
  final _activeBookWeights = <String, int>{}.obs;
  final pausedBookIds = <String>{}.obs;
  final pausedChapterIds = <String>{}.obs;
  final pendingRetryChapterIds = <String>{}.obs;
  final failedChapterIds = <String>{}.obs;
  final _completedDownloads = StreamController<String>.broadcast();
  Stream<String> get completedDownloads => _completedDownloads.stream;
  final interruptedChapterIds = <String>{};
  final _stoppingBooks = <String, Future<void>>{};
  bool _clearingDownloads = false;

  /// Block new work and drain existing jobs before clearing files and records.
  Future<void> clearAllDownloads(Future<void> Function() cleanup) async {
    if (_clearingDownloads) throw StateError('Downloads are being cleared');
    _clearingDownloads = true;
    try {
      for (final timer in _retryTimers.values) {
        timer.cancel();
      }
      _retryTimers.clear();
      pendingRetryChapterIds.clear();
      failedChapterIds.clear();
      for (final token in _cancelTokens.values.toList()) {
        if (!token.isCancelled) token.cancel('Downloads cleared');
      }
      await Future.wait(
        _activeDownloads.values.toList().map((task) async {
          try {
            await task;
          } catch (_) {
            // Canceled jobs are expected to finish with an error.
          }
        }),
      );
      await cleanup();
      pausedBookIds.clear();
      pausedChapterIds.clear();
      queuedChapterIds.clear();
      activeTransfers.clear();
    } finally {
      _clearingDownloads = false;
    }
  }

  bool isBookDownloading(String bookId) =>
      _activeBookWeights.containsKey(bookId) && !pausedBookIds.contains(bookId);

  /// Reactive flag showing when the last catalog-only background sync completed.
  final lastCatalogSyncAt = Rxn<DateTime>();

  /// Reactive flag indicating a background sync is currently running.
  final isBackgroundSyncing = false.obs;

  /// Reactive set of chapter IDs currently in the download queue.
  final queuedChapterIds = <String>{}.obs;

  /// The chapter ID currently being downloaded (for UI display).
  final currentDownloadingChapterId = Rxn<String>();

  static Future<SyncManager> init() async {
    final manager = SyncManager(
      Get.find<BookRemoteSource>(),
      Get.find<ChapterRemoteSource>(),
      Get.find<DownloadManager>(),
    );
    await manager._ensureDb();
    final paused = await manager._dao!.getPausedDownloads();
    manager.pausedBookIds.assignAll(
      paused.where((id) => id.startsWith('book:')).map((id) => id.substring(5)),
    );
    final pausedChapters = await manager._dao!.getQueue(status: 'PAUSED');
    manager.pausedChapterIds.assignAll(
      pausedChapters.map((item) => item['chapter_id'] as String),
    );
    return manager;
  }

  Future<void> _stopBookDownload(String bookId) {
    final existing = _stoppingBooks[bookId];
    if (existing != null) return existing;
    final token = _cancelTokens['book:$bookId'];
    if (token != null && !token.isCancelled) token.cancel('Download stopped');
    activeTransfers.remove('book:$bookId');
    final future = waitForBookDownloadCancellation(bookId).whenComplete(() {
      _stoppingBooks.remove(bookId);
    });
    _stoppingBooks[bookId] = future;
    return future;
  }

  Future<void> pauseBook(String bookId) async {
    pausedBookIds.add(bookId);
    final stopped = _stopBookDownload(bookId);
    await _ensureDb();
    await _dao!.setDownloadPaused('book:$bookId', true);
    await stopped;
  }

  Future<void> resumeBook(String bookId) async {
    await _stoppingBooks[bookId];
    await _ensureDb();
    await _dao!.setDownloadPaused('book:$bookId', false);
    pausedBookIds.remove(bookId);
    try {
      await updateBook(bookId);
    } catch (error) {
      if (error is! DownloadRetryScheduledException &&
          (error is! DioException || !CancelToken.isCancel(error))) {
        pausedBookIds.add(bookId);
        await _dao!.setDownloadPaused('book:$bookId', true);
      }
      rethrow;
    }
  }

  Future<void> cancelBookDownload(String bookId) async {
    await _stopBookDownload(bookId);
    await _ensureDb();
    for (final chapter in await _dao!.getChapters(bookId)) {
      _retryTimers.remove(chapter.id)?.cancel();
      pendingRetryChapterIds.remove(chapter.id);
      failedChapterIds.remove(chapter.id);
    }
    await _dao!.deleteBookQueue(bookId);
    await forgetPausedBook(bookId);
    await _downloadManager.deleteBookPartials(bookId);
    _activeBookWeights.remove(bookId);
    bookDownloadProgress.remove(bookId);
  }

  Future<void> forgetPausedBook(String bookId) async {
    await _ensureDb();
    await _dao!.setDownloadPaused('book:$bookId', false);
    pausedBookIds.remove(bookId);
    for (final chapter in await _dao!.getChapters(bookId)) {
      pausedChapterIds.remove(chapter.id);
    }
  }

  Future<void> pauseChapter(String chapterId) async {
    await _ensureDb();
    final chapter = await _dao!.getChapter(chapterId);
    if (chapter == null) return;
    if (isBookDownloading(chapter.bookId)) {
      await pauseBook(chapter.bookId);
      return;
    }
    await cancelDownload(chapterId);
    await _dao!.insertQueueItem(
      chapterId: chapterId,
      bookId: chapter.bookId,
      status: 'PAUSED',
    );
    pausedChapterIds.add(chapterId);
  }

  Future<void> resumeChapter(String chapterId) async {
    await _ensureDb();
    pausedChapterIds.remove(chapterId);
    await downloadChapter(chapterId);
  }

  Future<void> cancelChapterDownload(String chapterId) async {
    await _ensureDb();
    final chapter = await _dao!.getChapter(chapterId);
    if (chapter != null && isBookDownloading(chapter.bookId)) {
      await cancelBookDownload(chapter.bookId);
      return;
    }
    await cancelDownload(chapterId);
    await _dao!.deleteQueueItem(chapterId);
    pausedChapterIds.remove(chapterId);
    if (chapter != null) {
      await _downloadManager.deleteBookPartials(
        chapter.bookId,
        chapterId: chapterId,
      );
    }
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _startPeriodicSync();
    unawaited(backgroundCatalogSync());
  }

  @override
  void onClose() {
    _stopPeriodicSync();
    _resumeSyncTimer?.cancel();
    for (final timer in _retryTimers.values) {
      timer.cancel();
    }
    _retryTimers.clear();
    pendingRetryChapterIds.clear();
    failedChapterIds.clear();
    unawaited(_completedDownloads.close());
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPeriodicSync();
      // Debounce to avoid multiple rapid syncs when the OS flutters lifecycle.
      _resumeSyncTimer?.cancel();
      _resumeSyncTimer = Timer(_resumeDebounce, backgroundCatalogSync);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _resumeSyncTimer?.cancel();
      _stopPeriodicSync();
    }
  }

  void _startPeriodicSync() {
    _stopPeriodicSync();
    _periodicSyncTimer = Timer.periodic(_defaultSyncInterval, (_) {
      backgroundCatalogSync();
    });
  }

  void _stopPeriodicSync() {
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;
  }

  /// Lightweight catalog-only sync suitable for background/periodic refresh.
  /// Also retries PENDING or FAILED queue items and will not show user-facing errors.
  Future<void> backgroundCatalogSync() async {
    if (isBackgroundSyncing.value) return;

    final online = await isOnline();
    if (!online) return;

    final settings = Get.find<SettingsRepository>();
    if (settings.offlineMode.value) return;

    isBackgroundSyncing.value = true;
    try {
      await syncCatalog();
      lastCatalogSyncAt.value = DateTime.now();
      await _processDownloadQueue();
    } catch (e) {
      AppLog.error('syncmanager_backgroundcatalogsync_error', e);
    } finally {
      isBackgroundSyncing.value = false;
    }
  }

  Future<void> _ensureDb() async {
    _dao ??= _providedDao ?? BookDao(await DatabaseHelper.instance.database);
  }

  /// Check the configured backend, including LAN and USB forwarded addresses.
  /// An unrelated public DNS lookup can fail even when the backend is reachable.
  Future<bool> isOnline() async {
    Socket? socket;
    try {
      final uri = Uri.parse(AppConfig.apiBaseUrl);
      if (uri.host.isEmpty || !const ['http', 'https'].contains(uri.scheme)) {
        return false;
      }
      socket = await Socket.connect(
        uri.host,
        uri.port,
        timeout: const Duration(seconds: 4),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  /// Ensures the device is online and the user has not enabled offline mode.
  Future<void> _guardOnlineAndOfflineMode() async {
    if (!await isOnline()) {
      throw Exception('No internet connection');
    }
    final settings = Get.find<SettingsRepository>();
    if (settings.offlineMode.value) {
      throw Exception('Offline mode is enabled');
    }
  }

  /// Runs [task] with a single-flight key, so only one concurrent download
  /// per book or chapter is active at a time.
  Future<void> _runSingleFlight(
    String key,
    Future<void> Function(CancelToken cancelToken) task,
  ) async {
    if (_clearingDownloads) throw StateError('Downloads are being cleared');
    if (_activeDownloads.containsKey(key)) {
      return await _activeDownloads[key]!;
    }
    final token = CancelToken();
    _cancelTokens[key] = token;
    final future = task(token);
    _activeDownloads[key] = future;
    try {
      await future;
    } finally {
      _activeDownloads.remove(key);
      _cancelTokens.remove(key);
    }
  }

  final Rx<SyncState> syncState = SyncState.idle.obs;
  final RxString? currentDownload = RxString('');
  final RxMap<String, double> bookDownloadProgress = <String, double>{}.obs;
  final RxMap<String, double> chapterDownloadProgress = <String, double>{}.obs;
  final activeTransfers = <String, DownloadTransfer>{}.obs;

  Future<String> _downloadTracked({
    required String key,
    required String assetType,
    required String bookId,
    required String chapterId,
    required String remotePath,
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled == true) throw cancelToken!.cancelError!;
    final clock = Stopwatch()..start();
    var lastUpdateMs = -100;
    activeTransfers[key] = DownloadTransfer(
      assetType,
      0,
      null,
      bookId: bookId,
      chapterId: chapterId,
    );
    return _downloadManager.downloadAsset(
      assetType: assetType,
      bookId: bookId,
      chapterId: chapterId,
      remotePath: remotePath,
      cancelToken: cancelToken,
      onProgress: (received, total) {
        if (cancelToken?.isCancelled == true) return;
        final now = clock.elapsedMilliseconds;
        if (now - lastUpdateMs < 100 && received < total) return;
        lastUpdateMs = now;
        activeTransfers[key] = DownloadTransfer(
          assetType,
          received,
          total > 0 ? total : null,
          bookId: bookId,
          chapterId: chapterId,
        );
      },
    );
  }

  Future<RemoteChapter> _fetchChapterTracked(
    String chapterId,
    String bookId,
    CancelToken cancelToken,
  ) {
    final key = 'chapter:$chapterId';
    final clock = Stopwatch()..start();
    var lastUpdateMs = -100;
    activeTransfers[key] = DownloadTransfer(
      'text',
      0,
      null,
      bookId: bookId,
      chapterId: chapterId,
    );
    return _chapterRemoteSource.fetchPages(
      chapterId,
      cancelToken: cancelToken,
      onProgress: (received, total) {
        if (cancelToken.isCancelled) return;
        final now = clock.elapsedMilliseconds;
        if (now - lastUpdateMs < 100 && received < total) return;
        lastUpdateMs = now;
        activeTransfers[key] = DownloadTransfer(
          'text',
          received,
          total > 0 ? total : null,
          bookId: bookId,
          chapterId: chapterId,
        );
      },
    );
  }

  DownloadTransfer? transferForBook(String bookId) {
    final direct = activeTransfers['book:$bookId'];
    if (direct != null) return direct;
    for (final transfer in activeTransfers.values) {
      if (transfer.bookId == bookId) return transfer;
    }
    return null;
  }

  DownloadTransfer? transferForChapter(String chapterId) =>
      activeTransfers['chapter:$chapterId'];

  /// Returns one cached estimate containing the full book and per-chapter sizes.
  /// Cards share the same request while the preview is visible.
  Future<DownloadSizeEstimate?> downloadSizeEstimate(String bookId) {
    return _downloadSizeRequests.putIfAbsent(bookId, () async {
      try {
        return await _bookRemoteSource.fetchDownloadSize(bookId);
      } catch (error) {
        AppLog.error('download_size_estimate_failed', error);
        return null;
      }
    });
  }

  /// Bytes received by all currently tracked asset transfers.
  int get receivedBytes => activeTransfers.values.fold(
    0,
    (sum, transfer) => sum + transfer.received,
  );

  /// Expected bytes for the currently tracked transfers, when all are known.
  /// A null total means at least one server has not reported a content length.
  int? get totalBytes {
    final transfers = activeTransfers.values;
    if (transfers.isEmpty ||
        transfers.any(
          (transfer) => transfer.total == null || transfer.total! <= 0,
        )) {
      return null;
    }
    return transfers.fold<int>(0, (sum, transfer) => sum + transfer.total!);
  }

  /// Global transfer progress is based on bytes, so a large asset contributes
  /// proportionally more than a small one.
  double? get activeDownloadProgress {
    final total = totalBytes;
    if (total == null) return null;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }

  /// Prevent new work for this book while its queue and files are removed.
  void beginBookDeletion(String bookId) {
    _deletingBooks.add(bookId);
    activeTransfers.remove('book:$bookId');
    final bookToken = _cancelTokens['book:$bookId'];
    if (bookToken != null && !bookToken.isCancelled) {
      bookToken.cancel('Book deleted');
    }
    for (final entry in _chapterBooks.entries.toList()) {
      if (entry.value == bookId) {
        activeTransfers.remove('chapter:${entry.key}');
        final token = _cancelTokens['chapter:${entry.key}'];
        if (token != null && !token.isCancelled) token.cancel('Book deleted');
      }
    }
    _activeBookWeights.remove(bookId);
    bookDownloadProgress.remove(bookId);
  }

  Future<void> waitForBookDownloadCancellation(String bookId) async {
    await _ensureDb();
    final chapters = await _dao!.getChapters(bookId);
    await Future.wait(chapters.map((chapter) => cancelDownload(chapter.id)));
    final future = _activeDownloads['book:$bookId'];
    if (future != null) {
      try {
        await future;
      } catch (_) {
        /* Canceled book download. */
      }
    }
  }

  void endBookDeletion(String bookId) => _deletingBooks.remove(bookId);

  void _checkBookActive(String bookId, CancelToken token) {
    if (_deletingBooks.contains(bookId) && !token.isCancelled) {
      token.cancel('Book deleted');
    }
    if (token.isCancelled) throw token.cancelError!;
  }

  /// Fetches the list of published remote books for this author.
  Future<List<RemoteBook>> fetchRemoteBooks() async {
    return _bookRemoteSource.fetchBooks();
  }

  late final CatalogSyncService _catalogSync = CatalogSyncService(
    _bookRemoteSource,
    (books) => _catalogStore.savePage(books),
    onRefreshStarted: _catalogStore.beginNotificationBatch,
    onRefreshCompleted: _catalogStore.finishNotificationBatch,
  );

  /// Refreshes catalog metadata without downloading content or media.
  Future<void> syncCatalog() async {
    await _ensureDb();
    syncState.value = SyncState.syncing;
    try {
      try {
        await Get.find<CategoryCatalog>().refresh();
      } catch (error) {
        // Older servers and offline failures must not block book metadata sync.
        AppLog.error('category_catalog_refresh_failed', error);
      }
      await _catalogSync.refresh();
    } finally {
      syncState.value = SyncState.idle;
    }
  }

  /// Fetches the latest book metadata and chapter list without downloading
  /// any chapter content.
  Future<RemoteBook> fetchAndSyncBookMetadata(String bookId) async {
    await _ensureDb();
    syncState.value = SyncState.syncing;
    try {
      final remoteBook = await _bookRemoteSource.fetchBook(bookId);
      await _syncBookMetadata(remoteBook);
      return remoteBook;
    } finally {
      syncState.value = SyncState.idle;
    }
  }

  /// Downloads an entire book (metadata, cover, and every chapter).
  Future<void> downloadBook(String bookId) async {
    await _ensureDb();
    if (pausedBookIds.contains(bookId) || _stoppingBooks.containsKey(bookId)) {
      throw StateError('Resume the paused download first');
    }
    await _runSingleFlight('book:$bookId', (token) async {
      _checkBookActive(bookId, token);
      await _guardOnlineAndOfflineMode();
      _checkBookActive(bookId, token);

      syncState.value = SyncState.downloading;
      _activeBookWeights[bookId] = 1;
      // Set initial progress to a small value to trigger UI loading indicator
      bookDownloadProgress[bookId] = 0.01;
      try {
        final remoteBook = await _bookRemoteSource.fetchBook(
          bookId,
          cancelToken: token,
        );
        _checkBookActive(bookId, token);
        _activeBookWeights[bookId] = remoteBook.type.toUpperCase() == 'PDF'
            ? 1
            : (remoteBook.chapters.isEmpty ? 1 : remoteBook.chapters.length);
        if (!remoteBook.isPublished) {
          throw Exception('Book $bookId is not published');
        }
        await _syncBookMetadata(
          remoteBook,
          downloadCover: true,
          updateVersions:
              LocalBookTypeX.fromDb(remoteBook.type) != LocalBookType.pdf,
        );
        _checkBookActive(bookId, token);

        await _downloadCover(bookId, remoteBook.coverImage, cancelToken: token);

        if (LocalBookTypeX.fromDb(remoteBook.type) == LocalBookType.pdf) {
          await _downloadPdfBook(remoteBook, token);
          await _dao!.updateBookVersion(bookId, remoteBook.version);
          bookDownloadProgress[bookId] = 1.0;
          return;
        }

        final totalChapters = remoteBook.chapters.length;
        for (var i = 0; i < totalChapters; i++) {
          _checkBookActive(bookId, token);
          final summary = remoteBook.chapters[i];
          bookDownloadProgress[bookId] = (i / totalChapters).clamp(0.01, 0.99);
          await downloadChapter(
            summary.id,
            onProgress: (chapterProgress) {
              if (token.isCancelled) return;
              bookDownloadProgress[bookId] =
                  ((i + chapterProgress) / totalChapters).clamp(0.01, 0.99);
            },
          );
          _checkBookActive(bookId, token);
        }
        bookDownloadProgress[bookId] = 1.0;
      } finally {
        activeTransfers.remove('book:$bookId');
        _activeBookWeights.remove(bookId);
        if (token.isCancelled || bookDownloadProgress[bookId] != 1.0) {
          bookDownloadProgress.remove(bookId);
        }
        syncState.value = SyncState.idle;
        currentDownload?.value = '';
      }
    });
  }

  /// Re-downloads only chapters whose version is newer than the local copy,
  /// along with any updated book metadata and cover image.
  Future<void> updateBook(String bookId) async {
    await _ensureDb();
    if (Get.isRegistered<NotificationService>()) {
      await Get.find<NotificationService>()
          .cancelGroupedNotificationsForBook(bookId);
    }
    if (pausedBookIds.contains(bookId) || _stoppingBooks.containsKey(bookId)) {
      throw StateError('Resume the paused download first');
    }
    await _runSingleFlight('book:$bookId', (token) async {
      _checkBookActive(bookId, token);
      await _guardOnlineAndOfflineMode();
      _checkBookActive(bookId, token);

      syncState.value = SyncState.downloading;
      _activeBookWeights[bookId] = 1;
      // Set initial progress to a small value to trigger UI loading indicator
      bookDownloadProgress[bookId] = 0.01;
      try {
        final remoteBook = await _bookRemoteSource.fetchBook(
          bookId,
          cancelToken: token,
        );
        _checkBookActive(bookId, token);
        _activeBookWeights[bookId] = remoteBook.type.toUpperCase() == 'PDF'
            ? 1
            : (remoteBook.chapters.isEmpty ? 1 : remoteBook.chapters.length);
        if (!remoteBook.isPublished) {
          throw Exception('Book $bookId is not published');
        }
        await _syncBookMetadata(
          remoteBook,
          downloadCover: true,
          updateVersions: false,
        );
        _checkBookActive(bookId, token);

        if (LocalBookTypeX.fromDb(remoteBook.type) == LocalBookType.pdf) {
          await _downloadPdfBook(remoteBook, token);
          await _dao!.updateBookVersion(bookId, remoteBook.version);
          bookDownloadProgress[bookId] = 1.0;
          return;
        }

        final localChapters = await _dao!.getChapters(bookId);
        final localChapterMap = {for (final c in localChapters) c.id: c};

        final totalChapters = remoteBook.chapters.length;
        var processedChapters = 0;
        for (final summary in remoteBook.chapters) {
          _checkBookActive(bookId, token);
          final local = localChapterMap[summary.id];
          if (local == null ||
              !local.isDownloaded ||
              summary.version > local.version) {
            await downloadChapter(
              summary.id,
              onProgress: (chapterProgress) {
                if (token.isCancelled) return;
                bookDownloadProgress[bookId] =
                    ((processedChapters + chapterProgress) / totalChapters)
                        .clamp(0.01, 0.99);
              },
            );
            _checkBookActive(bookId, token);
          }
          processedChapters++;
          bookDownloadProgress[bookId] = (processedChapters / totalChapters)
              .clamp(0.01, 0.99);
        }

        await _downloadCover(bookId, remoteBook.coverImage, cancelToken: token);
        _checkBookActive(bookId, token);
        await _dao!.updateBookVersion(bookId, remoteBook.version);
        bookDownloadProgress[bookId] = 1.0;
      } finally {
        activeTransfers.remove('book:$bookId');
        _activeBookWeights.remove(bookId);
        if (token.isCancelled || bookDownloadProgress[bookId] != 1.0) {
          bookDownloadProgress.remove(bookId);
        }
        syncState.value = SyncState.idle;
        currentDownload?.value = '';
      }
    });
  }

  Future<void> _downloadPdfBook(RemoteBook book, CancelToken token) async {
    final path = book.pdfPath;
    if (path == null || path.isEmpty) throw Exception('PDF is missing');
    final localPath = await _downloadTracked(
      key: 'book:${book.id}',
      assetType: 'pdf',
      bookId: book.id,
      chapterId: 'v${book.version}',
      remotePath: path,
      cancelToken: token,
    );
    final parts = <LocalPdfAudioPart>[];
    for (var i = 0; i < book.audioParts.length; i++) {
      final part = book.audioParts[i];
      if (part.id.isEmpty || part.audioPath.isEmpty) {
        throw Exception('Invalid PDF audio part');
      }
      final audioPath = await _downloadTracked(
        key: 'book:${book.id}',
        assetType: 'audio',
        bookId: book.id,
        chapterId: 'pdf-${book.version}-$i',
        remotePath: part.audioPath,
        cancelToken: token,
      );
      parts.add(
        LocalPdfAudioPart(
          id: part.id,
          title: part.title,
          filePath: audioPath,
          version: part.version,
          order: i,
        ),
      );
    }
    _checkBookActive(book.id, token);
    await _dao!.savePdfDownload(book.id, localPath, book.version, parts);
    _completedDownloads.add(book.id);
  }

  /// Queues each chapter once and processes chapters in submission order.
  Future<void> downloadChapter(
    String chapterId, {
    void Function(double progress)? onProgress,
  }) {
    if (_clearingDownloads) {
      return Future.error(StateError('Downloads are being cleared'));
    }
    final key = 'chapter:$chapterId';
    _retryTimers.remove(chapterId)?.cancel();
    pendingRetryChapterIds.remove(chapterId);
    failedChapterIds.remove(chapterId);
    interruptedChapterIds.remove(chapterId);
    pausedChapterIds.remove(chapterId);
    final existingTask = _activeDownloads[key];
    if (onProgress != null) {
      (_chapterProgressListeners[chapterId] ??= {}).add(onProgress);
    }
    if (existingTask != null) return existingTask;
    final token = CancelToken();
    _cancelTokens[key] = token;
    queuedChapterIds.add(chapterId);
    final previous = _chapterTail;
    void reportProgress(double progress) {
      for (final listener
          in _chapterProgressListeners[chapterId]?.toList() ?? []) {
        listener(progress);
      }
    }

    final task = _runQueuedChapter(chapterId, token, previous, reportProgress)
        .whenComplete(() {
          _activeDownloads.remove(key);
          _cancelTokens.remove(key);
          _chapterProgressListeners.remove(chapterId);
          activeTransfers.remove(key);
          _chapterBooks.remove(chapterId);
          queuedChapterIds.remove(chapterId);
          chapterDownloadProgress.remove(chapterId);
        });
    _activeDownloads[key] = task;
    // A canceled waiter must not release the next chapter ahead of its predecessor.
    _chapterTail = previous.then((_) => task).catchError((Object _) {});
    return task;
  }

  Future<void> _runQueuedChapter(
    String chapterId,
    CancelToken token,
    Future<void> previous,
    void Function(double progress)? onProgress,
  ) async {
    await _ensureDb();
    try {
      final existing = await _dao!.getChapter(chapterId);
      if (existing == null) {
        if (token.isCancelled) return;
        throw Exception('Chapter $chapterId not found');
      }
      _chapterBooks[chapterId] = existing.bookId;
      if (_deletingBooks.contains(existing.bookId) && !token.isCancelled) {
        token.cancel('Book deleted');
      }
      if (token.isCancelled) return;
      final item = await _dao!.getQueueItem(chapterId);
      if (token.isCancelled) return;
      if (item == null) {
        await _dao!.insertQueueItem(
          chapterId: chapterId,
          bookId: existing.bookId,
          status: 'PENDING',
        );
      }
      await Future.any<void>([previous, token.whenCancel.then((_) {})]);
      if (token.isCancelled) return;
      queuedChapterIds.remove(chapterId);
      await _downloadChapterNow(chapterId, existing, token, onProgress);
    } finally {
      if (token.isCancelled) await _dao!.deleteQueueItem(chapterId);
    }
  }

  Future<void> _downloadChapterNow(
    String chapterId,
    LocalChapter existing,
    CancelToken cancelToken,
    void Function(double progress)? onProgress,
  ) async {
    currentDownloadingChapterId.value = chapterId;
    syncState.value = SyncState.downloading;
    currentDownload?.value = 'Fetching chapter...';
    chapterDownloadProgress[chapterId] = 0.01;
    var retryCount = 0;
    try {
      final queueItem = await _dao!.getQueueItem(chapterId);
      if (cancelToken.isCancelled) return;
      retryCount = queueItem?['status'] == 'FAILED'
          ? 0
          : (queueItem?['retry_count'] as num?)?.toInt() ?? 0;
      await _dao!.insertQueueItem(
        chapterId: chapterId,
        bookId: existing.bookId,
        status: 'DOWNLOADING',
        progress: 0,
        retryCount: retryCount,
      );
      await _guardOnlineAndOfflineMode();
      if (cancelToken.isCancelled) return;
      await _dao!.updateQueueStatus(
        chapterId: chapterId,
        status: 'DOWNLOADING',
        progress: 0,
      );
      final chapter = await _fetchChapterTracked(
        chapterId,
        existing.bookId,
        cancelToken,
      );
      if (cancelToken.isCancelled) return;
      final previousAssets = await _dao!.getDownloadedAssets(chapterId);
      if (cancelToken.isCancelled) return;
      // An image chapter without pages is not a successful download. Some
      // older installs already have a downloaded flag for these chapters.
      final pages = chapter.pages;
      if (pages == null || pages.isEmpty) {
        final type =
            chapter.bookType ??
            (await _dao!.getBook(existing.bookId))?.type.dbValue;
        if (type?.toUpperCase() == 'IMAGE') {
          if (!previousAssets.any((asset) => asset['asset_type'] == 'IMAGE')) {
            await _dao!.markChapterDownloaded(chapterId, false);
          }
          throw const FormatException('Image chapter has no pages');
        }
      } else if (pages.any((page) => page.imagePath.trim().isEmpty)) {
        throw const FormatException('Image chapter contains an invalid page');
      }
      final textAssetPaths = <String, String>{};
      final totalAssets =
          (chapter.pages?.length ?? 0) +
          (chapter.audios?.length ?? 0) +
          {
            for (final page in chapter.texts ?? const <RemoteTextPage>[])
              ...managedImageSources(page.documentJson),
          }.length;
      var completedAssets = 0;
      void report() {
        final progress = totalAssets == 0 ? 0.5 : completedAssets / totalAssets;
        chapterDownloadProgress[chapterId] = progress;
        onProgress?.call(progress);
      }

      report();
      final currentPaths = await _downloadMedia(
        chapter,
        textAssetPaths: textAssetPaths,
        onAssetComplete: () {
          completedAssets++;
          report();
        },
        cancelToken: cancelToken,
      );
      if (cancelToken.isCancelled) return;
      await _persistTextContent(chapter, textAssetPaths);
      if (cancelToken.isCancelled) return;
      for (final asset in previousAssets) {
        final path = asset['file_path'] as String?;
        if (path == null || currentPaths.contains(path)) continue;
        await _dao!.deleteDownloadedAssets(chapterId, filePath: path);
        await _downloadManager.deleteAsset(path);
      }
      if (cancelToken.isCancelled) return;
      chapterDownloadProgress[chapterId] = 1;
      onProgress?.call(1);
      await _dao!.updateChapterMetadata(
        LocalChapter(
          id: chapter.id,
          bookId: chapter.bookId,
          title: chapter.title,
          sortOrder: chapter.orderIndex,
          version: chapter.version,
        ),
      );
      await _dao!.markChapterDownloaded(chapterId, true);
      await _dao!.deleteQueueItem(chapterId);
      _completedDownloads.add(existing.bookId);
      pendingRetryChapterIds.remove(chapterId);
      failedChapterIds.remove(chapterId);
      if (!cancelToken.isCancelled) {
        try {
          await _ensureBookCoverDownloaded(
            existing.bookId,
            cancelToken: cancelToken,
          );
        } catch (e) {
          AppLog.error('could_not_download_book_cover', e);
        }
      }
    } catch (e) {
      if (cancelToken.isCancelled ||
          (e is DioException && e.type == DioExceptionType.cancel)) {
        await _dao!.deleteQueueItem(chapterId);
        return;
      }
      final nextRetryCount = retryCount + 1;
      await _dao!.incrementRetryCount(chapterId);
      final willRetry =
          _isRetryableNetworkError(e) && nextRetryCount <= _maxRetries;
      await _dao!.updateQueueStatus(
        chapterId: chapterId,
        status: willRetry ? 'PENDING_RETRY' : 'FAILED',
        progress: 0,
      );
      if (willRetry) {
        failedChapterIds.remove(chapterId);
        pendingRetryChapterIds.add(chapterId);
        _scheduleChapterRetry(chapterId, nextRetryCount);
        throw DownloadRetryScheduledException(chapterId);
      }
      pendingRetryChapterIds.remove(chapterId);
      failedChapterIds.add(chapterId);
      rethrow;
    } finally {
      currentDownloadingChapterId.value = null;
      syncState.value = SyncState.idle;
      currentDownload?.value = '';
    }
  }

  /// Signals cancellation immediately and completes after the worker has stopped.
  Future<void> cancelDownload(String chapterId) async {
    _retryTimers.remove(chapterId)?.cancel();
    pendingRetryChapterIds.remove(chapterId);
    failedChapterIds.remove(chapterId);
    final key = 'chapter:$chapterId';
    final token = _cancelTokens[key];
    if (token != null) interruptedChapterIds.add(chapterId);
    if (token != null && !token.isCancelled) token.cancel('Download canceled');
    queuedChapterIds.remove(chapterId);
    chapterDownloadProgress.remove(chapterId);
    activeTransfers.remove(key);
    if (currentDownloadingChapterId.value == chapterId) {
      currentDownloadingChapterId.value = null;
    }
    final task = _activeDownloads[key];
    if (task != null) {
      try {
        await task;
      } catch (_) {
        /* The caller can remove the queue entry. */
      }
    }
  }

  bool _isRetryableNetworkError(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException) {
      return true;
    }
    if (error is DioException) {
      if (CancelToken.isCancel(error)) return false;
      if (const {
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
      }.contains(error.type)) {
        return true;
      }
      final status = error.response?.statusCode;
      if (status == 408 ||
          status == 425 ||
          status == 429 ||
          (status != null && status >= 500)) {
        return true;
      }
      if (error.error != null) return _isRetryableNetworkError(error.error!);
    }
    final message = error.toString().toLowerCase();
    return message.contains('no internet connection') ||
        message.contains('socketexception') ||
        message.contains('network is unreachable') ||
        message.contains('connection reset') ||
        message.contains('connection aborted') ||
        message.contains('connection closed') ||
        message.contains('incomplete download') ||
        message.contains('connection closed before') ||
        message.contains('failed host lookup') ||
        message.contains('timed out') ||
        message.contains('timeout');
  }

  void _scheduleChapterRetry(
    String chapterId,
    int retryCount, {
    bool pollingNetwork = false,
  }) {
    if (retryCount > _maxRetries || _retryTimers.containsKey(chapterId)) {
      return;
    }
    final exponent = retryCount < 1 ? 1 : retryCount;
    final delay = pollingNetwork
        ? _networkRetryPollInterval
        : Duration(seconds: 1 << exponent);
    _retryTimers[chapterId] = Timer(delay, () {
      _retryTimers.remove(chapterId);
      unawaited(_retryChapterWhenOnline(chapterId));
    });
  }

  Future<void> _retryChapterWhenOnline(String chapterId) async {
    if (_clearingDownloads) return;
    try {
      await _ensureDb();
      final item = await _dao!.getQueueItem(chapterId);
      if (item == null || item['status'] != 'PENDING_RETRY') {
        pendingRetryChapterIds.remove(chapterId);
        return;
      }
      final retryCount = (item['retry_count'] as num?)?.toInt() ?? 0;
      final bookId = item['book_id'] as String? ?? '';
      if (retryCount > _maxRetries) {
        pendingRetryChapterIds.remove(chapterId);
        failedChapterIds.add(chapterId);
        await _dao!.updateQueueStatus(
          chapterId: chapterId,
          status: 'FAILED',
          progress: 0,
        );
        return;
      }
      if (_deletingBooks.contains(bookId) ||
          pausedBookIds.contains(bookId) ||
          pausedChapterIds.contains(chapterId)) {
        return;
      }
      final offlineMode =
          Get.isRegistered<SettingsRepository>() &&
          Get.find<SettingsRepository>().offlineMode.value;
      if (offlineMode || !await isOnline()) {
        _scheduleChapterRetry(chapterId, retryCount, pollingNetwork: true);
        return;
      }
      try {
        await downloadChapter(chapterId);
      } on DownloadRetryScheduledException {
        // A later retry has already been scheduled with a longer delay.
      } catch (error) {
        AppLog.error('automatic_chapter_retry_failed', error);
      }
    } catch (error) {
      AppLog.error('could_not_schedule_chapter_retry', error);
      _scheduleChapterRetry(chapterId, _maxRetries, pollingNetwork: true);
    }
  }

  /// Restores pending work and schedules retryable chapters after a catalog sync.
  Future<void> _processDownloadQueue() async {
    await _ensureDb();
    final queue = await _dao!.getQueue();
    for (final item in queue) {
      final status = item['status'] as String? ?? '';
      final chapterId = item['chapter_id'] as String? ?? '';
      final bookId = item['book_id'] as String? ?? '';
      final retries = (item['retry_count'] as num?)?.toInt() ?? 0;
      if (chapterId.isEmpty ||
          _deletingBooks.contains(bookId) ||
          pausedBookIds.contains(bookId) ||
          pausedChapterIds.contains(chapterId)) {
        continue;
      }
      if (status == 'PENDING_RETRY') {
        if (retries <= _maxRetries) {
          pendingRetryChapterIds.add(chapterId);
          _scheduleChapterRetry(chapterId, retries);
        } else {
          pendingRetryChapterIds.remove(chapterId);
          failedChapterIds.add(chapterId);
          await _dao!.updateQueueStatus(
            chapterId: chapterId,
            status: 'FAILED',
            progress: 0,
          );
        }
      } else if (status == 'PENDING' || status == 'DOWNLOADING') {
        unawaited(
          downloadChapter(chapterId).catchError((Object e) {
            AppLog.error('could_not_restore_chapter_download', e);
          }),
        );
      }
    }
  }

  CatalogMetadataStore? _metadataStore;
  CatalogMetadataStore get _catalogStore =>
      _metadataStore ??= CatalogMetadataStore(
        _dao!,
        (title, update) async {
          final notifications = Get.find<NotificationService>();
          if (update) {
            await notifications.showUpdateNotification(title);
          } else {
            await notifications.showNewBookNotification(title);
          }
        },
        notifyWithBookId: (bookId, title, update) async {
          final notifications = Get.find<NotificationService>();
          if (update) {
            await notifications.showUpdateNotification(
              title,
              bookId: bookId,
            );
          } else {
            await notifications.showNewBookNotification(
              title,
              bookId: bookId,
            );
          }
        },
        notifyUpdateGroup: (books) => Get.find<NotificationService>()
            .showUpdateGroupNotification(books),
        canNotifyUpdates: () =>
            _sinceLaunch.elapsed >= _startupUpdateNotificationSuppression &&
            Get.isRegistered<NotificationService>() &&
            Get.find<NotificationService>().updateNotificationsEnabled,
      );

  Future<void> _syncBookMetadata(
    RemoteBook book, {
    bool downloadCover = false,
    bool updateVersions = false,
    bool notify = false,
  }) async {
    await _ensureDb();
    await _catalogStore.save(
      book,
      downloadCover: downloadCover,
      updateVersions: updateVersions,
      notify: notify,
    );
  }

  Future<void> _downloadCover(
    String bookId,
    String? coverImage, {
    CancelToken? cancelToken,
  }) async {
    if (coverImage == null || coverImage.isEmpty) return;
    final localPath = await _downloadManager.downloadAsset(
      assetType: 'images',
      bookId: bookId,
      chapterId: 'cover',
      remotePath: coverImage,
      cancelToken: cancelToken,
    );
    await _dao!.updateBookCover(bookId, localPath);
  }

  /// Downloads and stores the cover locally when the stored [coverUrl] is still
  /// a remote path. This is used when a single chapter is downloaded so a book
  /// that becomes fully downloaded can still show its cover while offline.
  Future<void> _ensureBookCoverDownloaded(
    String bookId, {
    CancelToken? cancelToken,
  }) async {
    await _ensureDb();
    final book = await _dao!.getBook(bookId);
    if (book == null) return;

    final cover = book.coverUrl;
    if (cover == null || cover.isEmpty) return;
    if (!isRemoteCoverUrl(cover)) return;

    final localPath = await _downloadManager.downloadAsset(
      assetType: 'images',
      bookId: bookId,
      chapterId: 'cover',
      remotePath: cover,
      cancelToken: cancelToken,
    );
    await _dao!.updateBookCover(bookId, localPath);
  }

  Future<void> _persistTextContent(
    RemoteChapter chapter,
    Map<String, String> assetPaths,
  ) async {
    if (chapter.texts == null) return;

    final contentText = chapter.texts!.map((t) => t.content).join('\n\n');

    final segments = chapter.texts!
        .where((t) => t.audioStartTime != null && t.audioEndTime != null)
        .map(
          (t) => TextSegment(
            content: t.content,
            startSeconds: t.audioStartTime,
            endSeconds: t.audioEndTime,
          ),
        )
        .toList();

    final segmentsJson = segments.isNotEmpty
        ? jsonEncode(segments.map((s) => s.toJson()).toList())
        : null;

    await _dao!.updateChapterContent(
      chapter.id,
      contentText: contentText,
      contentSegmentsJson: segmentsJson,
      textBlocksJson: jsonEncode([
        for (final text in chapter.texts!)
          TextBlock(
            id: text.id,
            content: text.content,
            version: text.version,
            documentJson: text.documentJson,
            assetPaths: {
              for (final src in managedImageSources(text.documentJson))
                if (assetPaths.containsKey(src)) src: assetPaths[src]!,
            },
          ).toJson(),
      ]),
    );
  }

  /// Upgrade legacy cached text only when the server describes the exact
  /// installed content. A newer edition must go through the normal update.
  Future<void> refreshLegacyTextBlocks(LocalChapter local) async {
    if (local.textBlocks?.isNotEmpty == true || !await isOnline()) return;
    final remote = await _chapterRemoteSource.fetchPages(local.id);
    final blocks = remote.texts;
    if (remote.bookId != local.bookId ||
        remote.version != local.version ||
        blocks == null ||
        blocks.isEmpty ||
        blocks.any((b) => b.id.isEmpty || b.documentJson != null) ||
        blocks.map((b) => b.content).join('\n\n') != local.contentText) {
      return;
    }
    await _ensureDb();
    final latest = await _dao!.getChapter(local.id);
    if (latest == null ||
        latest.version != local.version ||
        latest.contentText != local.contentText)
      return;
    await _dao!.saveTextBlocks(
      local.id,
      jsonEncode([
        for (final block in blocks)
          TextBlock(
            id: block.id,
            content: block.content,
            version: block.version,
          ).toJson(),
      ]),
    );
  }

  Future<Set<String>> _downloadMedia(
    RemoteChapter chapter, {
    required Map<String, String> textAssetPaths,
    void Function()? onAssetComplete,
    CancelToken? cancelToken,
  }) async {
    final bookId = chapter.bookId;
    final paths = <String>{};

    for (final page in chapter.texts ?? const <RemoteTextPage>[]) {
      for (final source in managedImageSources(page.documentJson)) {
        if (textAssetPaths.containsKey(source)) continue;
        final localPath = await _downloadTracked(
          key: 'chapter:${chapter.id}',
          assetType: 'text_images',
          bookId: bookId,
          chapterId: chapter.id,
          remotePath: source,
          cancelToken: cancelToken,
        );
        textAssetPaths[source] = localPath;
        paths.add(localPath);
        await _dao!.insertDownloadedAsset(
          chapterId: chapter.id,
          assetType: 'TEXT_IMAGE',
          filePath: localPath,
        );
        onAssetComplete?.call();
      }
    }

    if (chapter.pages != null) {
      for (final page in chapter.pages!) {
        final localPath = await _downloadImage(
          bookId,
          chapter.id,
          page.imagePath,
          cancelToken: cancelToken,
        );
        paths.add(localPath);
        await _dao!.insertDownloadedAsset(
          chapterId: chapter.id,
          assetType: 'IMAGE',
          filePath: localPath,
          sortOrder: page.orderIndex,
          audioStartTime: page.audioStartTime,
          audioEndTime: page.audioEndTime,
        );
        onAssetComplete?.call();
      }
    }

    if (chapter.audios != null) {
      for (final audio in chapter.audios!) {
        final localPath = await _downloadAudio(
          bookId,
          chapter.id,
          audio.audioPath,
          cancelToken: cancelToken,
        );
        paths.add(localPath);
        await _dao!.insertDownloadedAsset(
          chapterId: chapter.id,
          assetType: 'AUDIO',
          filePath: localPath,
          audioPartId: audio.id.isNotEmpty
              ? audio.id
              : 'legacy-path:$localPath',
          recordingVersion: audio.version,
        );
        onAssetComplete?.call();
      }
    }
    return paths;
  }

  Future<String> _downloadImage(
    String bookId,
    String chapterId,
    String remotePath, {
    CancelToken? cancelToken,
  }) async {
    currentDownload?.value = 'Downloading image...';
    return _downloadTracked(
      key: 'chapter:$chapterId',
      assetType: 'images',
      bookId: bookId,
      chapterId: chapterId,
      remotePath: remotePath,
      cancelToken: cancelToken,
    );
  }

  Future<String> _downloadAudio(
    String bookId,
    String chapterId,
    String remotePath, {
    CancelToken? cancelToken,
  }) async {
    currentDownload?.value = 'Downloading audio...';
    return _downloadTracked(
      key: 'chapter:$chapterId',
      assetType: 'audio',
      bookId: bookId,
      chapterId: chapterId,
      remotePath: remotePath,
      cancelToken: cancelToken,
    );
  }
}

enum SyncState { idle, syncing, downloading, error }

class DownloadRetryScheduledException implements Exception {
  const DownloadRetryScheduledException(this.chapterId);
  final String chapterId;
}

/// Byte progress for the current asset of a book or chapter download.
class DownloadTransfer {
  const DownloadTransfer(
    this.assetType,
    this.received,
    this.total, {
    this.bookId,
    this.chapterId,
  });

  final String assetType;
  final int received;
  final int? total;
  final String? bookId;
  final String? chapterId;
}
