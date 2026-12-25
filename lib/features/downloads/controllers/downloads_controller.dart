import 'dart:async';

import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/common/utils/snackbar_helper.dart';
import 'package:book_store/core/exceptions/storage_exceptions.dart';
import 'package:book_store/core/utils/download_error_message.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/services/bundled_content_seeder.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';

class DownloadsController extends GetxController {
  final BookRepository _repository = Get.find<BookRepository>();
  final SyncManager _syncManager = Get.find<SyncManager>();

  final books = <LocalBook>[].obs;
  final chapterCounts = <String, int>{}.obs;
  final downloadedCounts = <String, int>{}.obs;
  final queue = <Map<String, Object?>>[].obs;
  final queueChapterTitles = <String, String>{}.obs;
  final queueBookTitles = <String, String>{}.obs;
  final isLoading = true.obs;
  final errorMessage = Rxn<String>();
  StreamSubscription<String>? _completedDownloadsSubscription;

  @override
  Future<void> onInit() async {
    super.onInit();
    _completedDownloadsSubscription = _syncManager.completedDownloads.listen((_) {
      unawaited(loadData());
    });
    await loadData();
  }

  @override
  void onClose() {
    final subscription = _completedDownloadsSubscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.onClose();
  }

  Future<void> loadData() async {
    try {
      isLoading.value = true;
      errorMessage.value = null;

      final loadedBooks = await _repository.getBooks();
      final counts = await _repository.getChapterCounts();
      final loadedQueue = (await _repository.getDownloadQueue())
          .where((item) => item['status'] != 'COMPLETED')
          .toList();
      final chapterIds = {
        for (final item in loadedQueue)
          if (item['chapter_id'] case final String id) id,
      };
      final chapters = await _repository.getChaptersByIds(chapterIds);
      final chapterTitles = {
        for (final chapter in chapters) chapter.id: chapter.title,
      };
      final bookTitles = {for (final book in loadedBooks) book.id: book.title};

      books.value = loadedBooks;
      chapterCounts.assignAll({
        for (final entry in counts.entries) entry.key: entry.value.total,
      });
      downloadedCounts.assignAll({
        for (final entry in counts.entries) entry.key: entry.value.downloaded,
      });
      queue.value = loadedQueue;
      queueChapterTitles.assignAll(chapterTitles);
      queueBookTitles.assignAll(bookTitles);
      isLoading.value = false;
    } catch (e) {
      isLoading.value = false;
      errorMessage.value = AppTexts.downloadsLoadError;
      debugPrint('DownloadsController.loadData error:  ');
    }
  }

  Future<void> retryChapter(String chapterId) async {
    try {
      await _syncManager.downloadChapter(chapterId);
    } on StorageFullException {
      // DownloadManager already presented the storage warning.
    } on DownloadRetryScheduledException {
      // The chapter remains queued and will resume automatically.
    } catch (e) {
      SnackbarHelper.show(
        DownloadErrorMessage.forError(
          e,
          fallback: AppTexts.downloadsChapterError,
        ),
      );
    } finally {
      await loadData();
    }
  }

  Future<void> cancelQueueItem(String chapterId) async {
    try {
      await _syncManager.cancelChapterDownload(chapterId);
    } finally {
      await loadData();
    }
  }

  Future<void> pauseQueueItem(String chapterId) async {
    await _syncManager.pauseChapter(chapterId);
    await loadData();
  }

  Future<void> deleteBook(LocalBook book) async {
    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text(AppTexts.downloadsDeleteBookDialogTitle),
        content: Text(AppTexts.downloadsDeleteBookBody(book.title)),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text(AppTexts.downloadsDeleteBookCancel),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text(AppTexts.downloadsDeleteBookConfirm),
          ),
        ],
      ),
    );

    if (confirm == true) {
      _syncManager.beginBookDeletion(book.id);
      queue.removeWhere((item) => item['book_id'] == book.id);
      try {
        final items = await _repository.getDownloadQueue(bookId: book.id);
        final chapterIds = <String>{};
        for (final item in items) {
          final chapterId = item['chapter_id'] as String?;
          if (chapterId != null && chapterId.isNotEmpty) {
            chapterIds.add(chapterId);
          }
        }
        await Future.wait(chapterIds.map(_syncManager.cancelDownload));
        await _syncManager.waitForBookDownloadCancellation(book.id);
        await _repository.deleteBookQueue(book.id);
        await _syncManager.forgetPausedBook(book.id);
        await _repository.deleteBook(book.id);
      } catch (e) {
        AppLog.error('could_not_delete_book', e);
        SnackbarHelper.show(AppTexts.downloadsLoadError);
      } finally {
        _syncManager.endBookDeletion(book.id);
        await loadData();
      }
    }
  }

  int get queueSectionCount => queue.isNotEmpty ? queue.length + 1 : 0;
  int get booksSectionCount => books.isNotEmpty ? books.length + 1 : 0;

  bool isBundledBook(String bookId) =>
      BundledContentSeeder.bundledBookIds.contains(bookId);

  String queueStatusLabel(String status) {
    return switch (status) {
      'COMPLETED' => AppTexts.downloadsStatusCompleted,
      'FAILED' => AppTexts.downloadsStatusFailed,
      'DOWNLOADING' => AppTexts.downloadsStatusDownloading,
      'PENDING_RETRY' => 'Waiting for network...',
      'PENDING' => AppTexts.downloadsStatusPending,
      _ => status,
    };
  }

  Widget queueIcon(String status) {
    final colors = Get.theme.colorScheme;
    return switch (status) {
      'COMPLETED' => Icon(Icons.download_done, color: colors.primary),
      'FAILED' => Icon(Icons.error, color: colors.error),
      'DOWNLOADING' => const Icon(Icons.downloading),
      'PENDING' => const Icon(Icons.pending),
      _ => const Icon(Icons.download),
    };
  }
}
