import 'package:book_store/core/logging/app_log.dart';
import 'dart:async';
import 'dart:io';

import 'package:book_store/common/utils/snackbar_helper.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/core/services/reading_progress_service.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/services/bundled_content_seeder.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/catalog/application/catalog_service.dart';
import 'package:book_store/features/chapter_reader/presentation/arguments/chapter_reader_args.dart';
import 'package:book_store/features/main_navigation/controllers/main_navigation_controller.dart';
import 'package:book_store/features/home/domain/entities/continue_reading.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:book_store/features/reader/screens/pdf_reader_screen.dart';
import 'package:get/get.dart';

class HomeController extends GetxController {
  final BookRepository _bookRepository = Get.find<BookRepository>();
  final SyncManager _syncManager = Get.find<SyncManager>();
  final SettingsRepository _settings = Get.find<SettingsRepository>();
  final ReadingProgressService _progressService =
      Get.find<ReadingProgressService>();

  CatalogService get catalog => Get.find<CatalogService>();
  RxList<LocalBook> get books => catalog.books;
  final readingHistory = <ContinueReading>[].obs;
  final historyHasMore = false.obs;
  final historyLoading = false.obs;
  int _historyLimit = 6;
  int _historyRequest = 0;
  final isLoading = true.obs;
  final errorMessage = Rxn<String>();
  final isOffline = false.obs;
  final isCheckingForBooks = false.obs;

  /// True when the library only contains bundled offline content, meaning the
  /// remote catalog has never been synced and more books may exist online.
  final showMoreBooksHint = false.obs;
  RxBool get offlineMode => _settings.offlineMode;
  final downloadingBookId = Rxn<String>();
  RxMap<String, bool> get downloadedBooks => catalog.downloadedBooks;
  RxMap<String, double> get bookProgress => catalog.bookProgress;
  RxMap<String, bool> get bookFavorites => catalog.bookFavorites;

  Worker? _offlineModeWorker;
  Worker? _autoDownloadWorker;
  Worker? _catalogSyncWorker;
  Worker? _selectedIndexWorker;
  StreamSubscription<ReadingProgressUpdate>? _progressSubscription;
  StreamSubscription<String>? _downloadSubscription;
  @override
  Future<void> onInit() async {
    super.onInit();
    await initialize();
    _bindSettingWorkers();
    _bindReactiveListeners();
    _bindTabWorker();

    // Instead of calling onInit(), just refresh favorites
    ever(_bookRepository.favoriteVersion, (_) => _refreshFavorites());
  }

  Future<void> _refreshFavorites() async {
    try {
      await catalog.refresh(offlineOnly: _settings.offlineMode.value);
    } catch (e) {
      AppLog.error('homecontroller_refreshfavorites_error', e);
    }
  }

  // if there's anychange in progress the home page will notify the screen to refresh
  // isMinifyEnabled = true isShrinkResources = true
  // void checkContinueReading() {
  //   _onProgressUpdate(_progressService.getCurrentProgress());
  // }

  void _bindSettingWorkers() {
    _offlineModeWorker = ever(_settings.offlineMode, (_) => loadBooks());
    _autoDownloadWorker = ever(_settings.autoDownload, (_) {
      if (_settings.autoDownload.value) autoSync();
    });
  }

  void _bindReactiveListeners() {
    _downloadSubscription = _syncManager.completedDownloads.listen(
      (bookId) => unawaited(_refreshDownloadedBook(bookId)),
    );
    _catalogSyncWorker = ever(
      _syncManager.lastCatalogSyncAt,
      (_) => loadBooks(silent: true),
    );
    _progressSubscription = _progressService.progressUpdates.listen(
      _onProgressUpdate,
      onError: (e) => AppLog.error('homecontroller_progress_stream_error', e),
    );
  }

  void _bindTabWorker() {
    try {
      final mainNav = Get.find<MainNavigationController>();
      _selectedIndexWorker = ever(mainNav.selectedIndex, (index) {
        if (index == 0) {
          refreshContinueReading();
        }
      });
    } catch (_) {
      // Main navigation may not be available in all environments.
    }
  }

  @override
  Future<void> onClose() async {
    _offlineModeWorker?.dispose();
    _autoDownloadWorker?.dispose();
    _catalogSyncWorker?.dispose();
    _selectedIndexWorker?.dispose();
    await _progressSubscription?.cancel();
    await _downloadSubscription?.cancel();
    super.onClose();
  }

  Future<void> initialize() async {
    await loadBooks();
    // Catalog sync is handled by SyncManager (startup, periodic, app resume).
    // The home screen simply reacts via lastCatalogSyncAt.
  }

  Future<void> loadBooks({bool silent = false}) async {
    try {
      if (!silent) {
        isLoading.value = true;
        errorMessage.value = null;
      }
      final offlineOnly = _settings.offlineMode.value;

      final loadedBooks = await catalog.refresh(offlineOnly: offlineOnly);
      await refreshContinueReading();
      _updateMoreBooksHint(loadedBooks);
      if (!silent) isLoading.value = false;
    } catch (e) {
      if (!silent) {
        isLoading.value = false;
        errorMessage.value = 'Failed to load books: $e';
      }
      AppLog.error('homecontroller_loadbooks_error', e);
    }
  }

  void _updateMoreBooksHint(List<LocalBook> loadedBooks) {
    final bundledIds = BundledContentSeeder.bundledBookIds;
    showMoreBooksHint.value =
        loadedBooks.isNotEmpty &&
        bundledIds.isNotEmpty &&
        loadedBooks.every((book) => bundledIds.contains(book.id));
  }

  /// Manual refresh always requests the configured catalog when online mode is enabled.
  Future<void> checkForBooks() async {
    if (isCheckingForBooks.value) return;
    if (_settings.offlineMode.value) {
      SnackbarHelper.show(AppTexts.homeNoInternetMessage);
      return;
    }
    isCheckingForBooks.value = true;
    try {
      if (Get.isRegistered<NotificationService>()) {
        await Get.find<NotificationService>()
            .cancelPendingGroupedNotifications();
      }
      await _syncManager.syncCatalog();
      isOffline.value = false;
      await loadBooks(silent: true);
    } catch (e) {
      SnackbarHelper.show(AppTexts.homeRefreshCatalogError);
      AppLog.error('homecontroller_checkforbooks_error', e);
    } finally {
      isCheckingForBooks.value = false;
    }
  }

  Future<bool> _isBookDownloaded(LocalBook book) async {
    if (book.type == LocalBookType.pdf) {
      final current = await _bookRepository.getBook(book.id);
      return current?.localPdfPath != null;
    }
    final chapters = await _bookRepository.getChapters(book.id);
    return chapters.isNotEmpty && chapters.every((c) => c.isDownloaded);
  }

  Future<void> _refreshDownloadedBook(String bookId) async {
    try {
      final book = await _bookRepository.getBook(bookId);
      if (book != null) {
        downloadedBooks[bookId] = await _isBookDownloaded(book);
      }
    } catch (error) {
      AppLog.error('could_not_refresh_downloaded_book', error);
    }
  }

  void _onProgressUpdate(ReadingProgressUpdate update) {
    // Update the affected book's progress instantly.
    bookProgress[update.bookId] = update.bookProgressPercent;

    unawaited(refreshContinueReading());
  }

  Future<void> refreshContinueReading() async {
    final request = ++_historyRequest;
    try {
      final rows = <Map<String, Object?>>[];
      while (rows.length <= _historyLimit) {
        final remaining = _historyLimit + 1 - rows.length;
        final size = remaining > 100 ? 100 : remaining;
        final page = await _bookRepository.getReadingHistory(
          limit: size,
          offset: rows.length,
        );
        if (request != _historyRequest || isClosed) return;
        rows.addAll(page);
        if (page.length < size) break;
      }
      if (request != _historyRequest || isClosed) return;
      readingHistory.assignAll(
        rows.take(_historyLimit).map(ContinueReading.fromRow),
      );
      historyHasMore.value = rows.length > _historyLimit;
    } catch (error) {
      AppLog.error('could_not_load_reading_history', error);
    }
  }

  Future<void> expandReadingHistory() async {
    if (historyLoading.value) return;
    historyLoading.value = true;
    try {
      _historyLimit = _historyLimit < 50 ? 50 : _historyLimit + 50;
      await refreshContinueReading();
    } finally {
      historyLoading.value = false;
    }
  }

  Future<void> showReadingHistory() async {
    if (_historyLimit < 50) _historyLimit = 50;
    await refreshContinueReading();
  }

  Future<void> removeFromReadingHistory(ContinueReading entry) async {
    await _bookRepository.removeReadingHistory(entry.book.id);
    await refreshContinueReading();
  }

  Future<void> autoSync() async {
    final online = await _syncManager.isOnline();
    isOffline.value = !online || _settings.offlineMode.value;
    if (!online || _settings.offlineMode.value) return;

    try {
      await _syncManager.syncCatalog();
      await loadBooks();

      if (_settings.autoDownload.value) {
        final allBooks = await _bookRepository.getBooks();
        for (final book in allBooks) {
          if (!(downloadedBooks[book.id] ?? false)) {
            await downloadBook(book);
          }
        }
      }
    } catch (e) {
      SnackbarHelper.show(AppTexts.homeRefreshCatalogError);
    }
  }

  Future<void> downloadBook(LocalBook book) async {
    await catalog.downloadBook(book);
  }

  Future<void> toggleBookFavorite(LocalBook book) async {
    await catalog.toggleFavorite(book);
  }

  void openBook(LocalBook book) {
    catalog.openBook(book);
  }

  Future<void> openContinueReading(ContinueReading entry) async {
    try {
      if (entry.isPdf) {
        final path = entry.book.localPdfPath;
        if (path == null || !await File(path).exists()) {
          openBook(entry.book);
          return;
        }
        await Get.toNamed(
          Routes.pdfReader,
          arguments: PdfReaderArgs(
            bookId: entry.book.id,
            pdfPath: path,
            initialPage: entry.pageIndex,
          ),
        );
      } else {
        final id = entry.chapterId;
        final chapter = id == null
            ? null
            : await _bookRepository.getChapter(id);
        if (chapter == null ||
            !chapter.isDownloaded ||
            chapter.bookId != entry.book.id) {
          openBook(entry.book);
          return;
        }
        await Get.toNamed(
          Routes.chapterReader,
          arguments: ChapterReaderArgs(
            book: entry.book,
            chapter: chapter,
            initialPageIndex: entry.pageIndex,
            initialPositionMs: entry.positionMs,
            initialProgress: entry.scrollFraction,
          ),
        );
      }
    } finally {
      await refreshContinueReading();
    }
  }
}
