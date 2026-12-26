import 'package:book_store/core/logging/app_log.dart';
import 'dart:async';
import 'dart:io';

import 'package:book_store/common/utils/snackbar_helper.dart';
import 'package:book_store/core/exceptions/storage_exceptions.dart';
import 'package:book_store/core/services/reading_progress_service.dart';
import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/utils/reader_audio_tracks.dart';
import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/core/utils/download_error_message.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/models/remote_book.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/book_details/presentation/arguments/book_details_args.dart';
import 'package:book_store/features/chapter_reader/presentation/arguments/chapter_reader_args.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:book_store/features/reader/screens/pdf_reader_screen.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

class BookDetailsController extends GetxController {
  final BookRepository _repository = Get.find<BookRepository>();
  final SyncManager _syncManager = Get.find<SyncManager>();
  final ReadingProgressService _progressService =
      Get.find<ReadingProgressService>();

  late final LocalBook initialBook;

  final book = Rxn<LocalBook>();
  final chapters = <LocalChapter>[].obs;
  final pdfTracks = <AudioTrack>[].obs;
  final pdfPage = Rxn<int>();
  final pdfTotalPages = Rxn<int>();

  List<AudioTrack> get availablePdfTracks {
    final local = pdfTracks.toList();
    final remote = remoteBook.value;
    final current = book.value;
    if (remote == null || current == null) return local;
    final localById = {for (final track in local) track.partId: track};
    return [
      for (final part in remote.audioParts)
        if (part.id.isNotEmpty && part.audioPath.isNotEmpty)
          if (localById[part.id]?.recordingVersion == part.version)
            localById[part.id]!
          else
            AudioTrack(
              id: '${part.id}:${part.version}',
              title: part.title.isEmpty
                  ? 'Part ${remote.audioParts.indexOf(part) + 1}'
                  : part.title,
              subtitle: current.title,
              remoteUrl: resolveAssetUrl(part.audioPath),
              coverUrl: coverArtUri(current),
              metadata: {
                'partId': part.id,
                'recordingVersion': part.version,
                'bookId': current.id,
              },
            ),
    ];
  }

  final isLoading = true.obs;
  final errorMessage = Rxn<String>();
  final remoteBook = Rxn<RemoteBook>();
  final hasUpdate = false.obs;
  final isPdfDownloading = false.obs;
  final outdatedChapterIds = <String>[].obs;
  // was: final downloadingChapterId = Rxn<String>();
  final downloadingChapterIds = <String>{}.obs;
  final isOffline = false.obs;
  final bookProgressPercent = 0.0.obs;
  final resumeChapterId = Rxn<String>();
  final chapterProgress = <String, double>{}.obs;
  final isBookFavorite = false.obs;
  final chapterFavoriteStates = <String, bool>{}.obs;

  /// Set of chapter IDs currently in the download queue.
  final queuedChapterIds = <String>{}.obs;

  /// The chapter ID currently being downloaded (for UI display).
  final currentDownloadingChapterId = Rxn<String>();

  Worker? _catalogSyncWorker;
  Worker? _currentDownloadWorker;
  Worker? _downloadQueueWorker;
  StreamSubscription<ReadingProgressUpdate>? _progressSubscription;

  @override
  Future<void> onInit() async {
    super.onInit();
    final args = Get.arguments as BookDetailsArgs?;
    if (args == null) {
      errorMessage.value = 'No book provided';
      isLoading.value = false;
      return;
    }
    initialBook = args.book;
    if (Get.isRegistered<NotificationService>()) {
      unawaited(
        Get.find<NotificationService>().cancelGroupedNotificationsForBook(
          initialBook.id,
        ),
      );
    }
    book.value = args.book;
    await loadData();
    _bindReactiveListeners();
    _bindDownloadQueueWorker();
  }

  Future<void> loadData({bool silent = false}) async {
    try {
      if (!silent) isLoading.value = true;
      errorMessage.value = null;

      final localBook = await _repository.getBook(initialBook.id);
      final localChapters = await _repository.getChapters(initialBook.id);

      if (localBook != null) book.value = localBook;
      chapters.value = localChapters;
      if (book.value?.type == LocalBookType.pdf) {
        final parts = await _repository.getPdfAudioParts(initialBook.id);
        pdfTracks.assignAll(pdfAudioTracks(parts, book.value));
      } else {
        pdfTracks.clear();
      }
      await _loadProgress();
      await _loadFavoriteStates();

      // Skip the remote round-trip during silent background refreshes.
      if (!silent) {
        final online = await _syncManager.isOnline();
        isOffline.value = !online;

        if (online) {
          RemoteBook? fetchedRemoteBook;
          try {
            fetchedRemoteBook = await _syncManager.fetchAndSyncBookMetadata(
              initialBook.id,
            );
          } catch (e) {
            debugPrint('Remote fetch failed, using offline source:  ');
            isOffline.value = true;
          }

          if (fetchedRemoteBook != null) {
            remoteBook.value = fetchedRemoteBook;

            final updatedBook = await _repository.getBook(initialBook.id);
            final updatedChapters = await _repository.getChapters(
              initialBook.id,
            );
            if (updatedBook != null) book.value = updatedBook;
            chapters.value = updatedChapters;
            await _loadProgress();

            outdatedChapterIds.value = _findOutdatedChapterIds(
              fetchedRemoteBook,
              chapters,
            );
            hasUpdate.value =
                fetchedRemoteBook.version > book.value!.version ||
                outdatedChapterIds.isNotEmpty;
          }
        }
      }

      if (!silent) isLoading.value = false;
    } catch (e) {
      if (!silent) isLoading.value = false;
      if (book.value == null && !silent) {
        errorMessage.value = 'Failed to load book details: $e';
      }
      AppLog.error('bookdetailscontroller_loaddata_error', e);
    }
  }

  Future<void> _loadProgress() async {
    bookProgressPercent.value = await _repository.getBookProgressPercent(
      initialBook.id,
    );
    if (book.value?.type == LocalBookType.pdf) {
      final info = await _repository.getPdfReadingInfo(initialBook.id);
      pdfPage.value = info?.page;
      pdfTotalPages.value = info?.totalPages;
    } else {
      resumeChapterId.value = await _repository.getLastDownloadedChapterId(
        initialBook.id,
      );
    }
    chapterProgress.assignAll(
      await _repository.getChaptersProgressPercent(initialBook.id),
    );
  }

  Future<void> _loadFavoriteStates() async {
    isBookFavorite.value = await _repository.isBookFavorite(initialBook.id);
    chapterFavoriteStates.assignAll({
      for (final chapter in chapters) chapter.id: chapter.isFavorite,
    });
  }

  Future<void> toggleBookFavorite() async {
    final newValue = !isBookFavorite.value;
    final bookId = book.value?.id ?? initialBook.id;
    await _repository.setBookFavorite(bookId, newValue);
    isBookFavorite.value = newValue;
  }

  Future<void> toggleChapterFavorite(String chapterId) async {
    final newValue = !(chapterFavoriteStates[chapterId] ?? false);
    await _repository.setChapterFavorite(chapterId, newValue);
    chapterFavoriteStates[chapterId] = newValue;
  }

  List<String> _findOutdatedChapterIds(
    RemoteBook remote,
    List<LocalChapter> localChapters,
  ) {
    final localMap = {for (final c in localChapters) c.id: c};
    final outdated = <String>[];
    for (final summary in remote.chapters) {
      final local = localMap[summary.id];
      if (local != null && summary.version > local.version) {
        outdated.add(summary.id);
      }
    }
    return outdated;
  }

  Future<void> updateBook() async {
    isLoading.value = true;
    try {
      await _syncManager.updateBook(book.value!.id);
      await loadData();
      SnackbarHelper.show(AppTexts.bookDetailsUpdateSuccess);
    } on StorageFullException {
      // DownloadManager already presented the storage warning.
    } on DownloadRetryScheduledException {
      // The interrupted chapter remains queued for automatic retry.
    } catch (e) {
      SnackbarHelper.show(
        DownloadErrorMessage.forError(
          e,
          fallback: AppTexts.bookDetailsUpdateError,
        ),
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> downloadChapter(LocalChapter chapter) async {
    if (downloadingChapterIds.contains(chapter.id)) return;
    downloadingChapterIds.add(chapter.id);
    try {
      await _syncManager.downloadChapter(chapter.id);
      if (_syncManager.interruptedChapterIds.remove(chapter.id)) return;
      SnackbarHelper.show(AppTexts.bookDetailsChapterDownloaded(chapter.title));
    } on StorageFullException {
      // DownloadManager already presented the storage warning.
    } on DownloadRetryScheduledException {
      // The interrupted chapter remains queued for automatic retry.
    } catch (e) {
      SnackbarHelper.show(
        DownloadErrorMessage.forError(
          e,
          fallback: AppTexts.bookDetailsDownloadError,
        ),
      );
    } finally {
      downloadingChapterIds.remove(chapter.id);
      await loadData();
    }
  }

  Future<void> downloadPdf() => downloadWholeBook();

  Future<void> downloadWholeBook() async {
    final current = book.value;
    if (current == null || isPdfDownloading.value) return;
    isPdfDownloading.value = true;
    try {
      if (_syncManager.pausedBookIds.contains(current.id)) {
        await _syncManager.resumeBook(current.id);
      } else {
        await _syncManager.downloadBook(current.id);
      }
      await loadData(silent: true);
    } on StorageFullException {
      // DownloadManager already presented the storage warning.
    } on DownloadRetryScheduledException {
      // The interrupted chapter remains queued for automatic retry.
    } on DioException catch (e) {
      if (!CancelToken.isCancel(e)) {
        SnackbarHelper.show(
          DownloadErrorMessage.forError(
            e,
            fallback: AppTexts.bookDetailsDownloadError,
          ),
        );
      }
    } catch (_) {
      SnackbarHelper.show(AppTexts.bookDetailsDownloadError);
    } finally {
      isPdfDownloading.value = false;
    }
  }

  Future<void> resumeBookDownload() async {
    final current = book.value;
    if (current == null) return;
    try {
      await _syncManager.resumeBook(current.id);
      await loadData(silent: true);
    } on StorageFullException {
      // DownloadManager already presented the storage warning.
    } on DownloadRetryScheduledException {
      // The interrupted chapter remains queued for automatic retry.
    } on DioException catch (e) {
      if (!CancelToken.isCancel(e)) {
        SnackbarHelper.show(
          DownloadErrorMessage.forError(
            e,
            fallback: AppTexts.bookDetailsDownloadError,
          ),
        );
      }
    } catch (_) {
      SnackbarHelper.show(AppTexts.bookDetailsDownloadError);
    }
  }

  Future<void> openPdf() async {
    final current = book.value;
    final path = current?.localPdfPath;
    if (current == null || path == null || !await File(path).exists()) {
      await downloadPdf();
      return;
    }
    try {
      final page = await _repository.getPdfPosition(current.id);
      Get.toNamed(
        Routes.pdfReader,
        arguments: PdfReaderArgs(
          bookId: current.id,
          pdfPath: path,
          initialPage: page,
        ),
      );
    } catch (_) {
      SnackbarHelper.show('Could not open the saved reading position.');
    }
  }

  Future<void> openChapter(LocalChapter chapter) async {
    if (!chapter.isDownloaded) {
      SnackbarHelper.show(AppTexts.bookDetailsChapterNotDownloaded);
      return;
    }
    final latest = await _repository.getChapter(chapter.id) ?? chapter;
    if (book.value == null) return;
    Get.toNamed(
      Routes.chapterReader,
      arguments: ChapterReaderArgs(book: book.value!, chapter: latest),
    );
  }

  @override
  Future<void> refresh() => loadData();

  void _bindReactiveListeners() {
    _catalogSyncWorker = ever(
      _syncManager.lastCatalogSyncAt,
      (_) => loadData(silent: true),
    );
    _progressSubscription = _progressService.progressUpdates.listen(
      _onProgressUpdate,
      onError: (e) =>
          AppLog.error('bookdetailscontroller_progress_stream_error', e),
    );
  }

  /// Binds a worker to listen for changes in the SyncManager's download queue
  /// and updates the UI state accordingly.
  void _bindDownloadQueueWorker() {
    _downloadQueueWorker = ever(
      _syncManager.queuedChapterIds,
      (_) => _syncDownloadStateFromManager(),
    );
    _currentDownloadWorker = ever(
      _syncManager.currentDownloadingChapterId,
      (_) => _syncDownloadStateFromManager(),
    );
  }

  void _syncDownloadStateFromManager() {
    final bookChapterIds = chapters.map((c) => c.id).toSet();

    queuedChapterIds.assignAll(
      _syncManager.queuedChapterIds.where((id) => bookChapterIds.contains(id)),
    );

    final currentChapterId = _syncManager.currentDownloadingChapterId.value;
    currentDownloadingChapterId.value =
        (currentChapterId != null && bookChapterIds.contains(currentChapterId))
        ? currentChapterId
        : null;
  }

  void _onProgressUpdate(ReadingProgressUpdate update) {
    if (update.bookId != initialBook.id) return;

    // Instantly update the affected chapter and overall book progress.
    chapterProgress[update.chapterId] = update.chapterProgressPercent;
    resumeChapterId.value = update.chapterId;
    bookProgressPercent.value = update.bookProgressPercent;
  }

  @override
  Future<void> onClose() async {
    _catalogSyncWorker?.dispose();
    _downloadQueueWorker?.dispose();
    _currentDownloadWorker?.dispose();
    await _progressSubscription?.cancel();
    super.onClose();
  }
}
