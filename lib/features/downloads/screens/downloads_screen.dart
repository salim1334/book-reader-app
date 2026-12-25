import 'package:book_store/features/downloads/widgets/download_components.dart';
import 'package:book_store/features/downloads/widgets/download_queue_tile.dart';
import 'package:book_store/features/downloads/widgets/download_book_tile.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/common/widgets/error_view.dart';
import 'package:book_store/common/widgets/loading_indicator.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/features/downloads/controllers/downloads_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DownloadsScreen extends GetView<DownloadsController> {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncManager>();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          UiCopy.legacy(
            context,
            'downloadsAppBarTitle',
            AppTexts.downloadsAppBarTitle,
          ),
        ),
      ),
      body: Column(
        children: [
          SyncProgressHeader(sync: sync),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) return const LoadingIndicator();
              final error = controller.errorMessage.value;
              if (error != null) {
                return ErrorView(message: error, onRetry: controller.loadData);
              }

              final catalog = controller.books.toList();
              final booksById = {for (final book in catalog) book.id: book};
              final transfers = Map<String, DownloadTransfer>.of(
                sync.activeTransfers,
              );
              final bookProgress = Map<String, double>.of(
                sync.bookDownloadProgress,
              );
              final pausedChapters = sync.pausedChapterIds.toSet();
              final activeChapters = sync.queuedChapterIds.toSet();
              final currentChapter = sync.currentDownloadingChapterId.value;
              if (currentChapter != null) activeChapters.add(currentChapter);
              final queuedBookIds = {
                for (final item in controller.queue) item['book_id'] as String?,
              };
              final books = [
                for (final book in catalog)
                  if ((controller.downloadedCounts[book.id] ?? 0) > 0 ||
                      book.localPdfPath != null ||
                      queuedBookIds.contains(book.id) ||
                      sync.pausedBookIds.contains(book.id) ||
                      bookProgress.containsKey(book.id))
                    book,
              ];
              final entries = [
                for (final item in controller.queue)
                  DownloadQueueEntry(
                    bookId: item['book_id'] as String? ?? '',
                    chapterId: item['chapter_id'] as String? ?? '',
                    status: sync.failedChapterIds.contains(item['chapter_id'])
                        ? 'FAILED'
                        : sync.pendingRetryChapterIds.contains(
                            item['chapter_id'],
                          )
                        ? 'PENDING_RETRY'
                        : item['status'] as String? ?? '',
                    retryCount: (item['retry_count'] as num?)?.toInt() ?? 0,
                    transferKey: 'chapter:${item['chapter_id']}',
                  ),
                // PDF books download at book level and have no chapter queue row.
                for (final book in catalog)
                  if (transfers.containsKey('book:${book.id}'))
                    DownloadQueueEntry(
                      bookId: book.id,
                      status: 'DOWNLOADING',
                      transferKey: 'book:${book.id}',
                    ),
              ];
              if (entries.isEmpty && books.isEmpty) {
                return const DownloadsEmptyState();
              }

              return RefreshIndicator(
                onRefresh: controller.loadData,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount:
                      (entries.isEmpty ? 0 : entries.length + 1) +
                      (books.isEmpty ? 0 : books.length + 1),
                  itemBuilder: (context, index) {
                    if (entries.isNotEmpty) {
                      if (index == 0) {
                        return DownloadSectionTitle(
                          UiCopy.legacy(
                            context,
                            'downloadsQueueHeader',
                            AppTexts.downloadsQueueHeader,
                          ),
                        );
                      }
                      if (index <= entries.length) {
                        final entry = entries[index - 1];
                        return DownloadQueueTile(
                          key: ValueKey(entry.transferKey),
                          controller: controller,
                          entry: entry,
                          book: booksById[entry.bookId],
                          transfer: transfers[entry.transferKey],
                          paused: pausedChapters.contains(entry.chapterId),
                          active: activeChapters.contains(entry.chapterId),
                        );
                      }
                      index -= entries.length + 1;
                    }
                    if (index == 0) {
                      return DownloadSectionTitle(
                        UiCopy.legacy(
                          context,
                          'downloadsAppBarTitle',
                          AppTexts.downloadsAppBarTitle,
                        ),
                      );
                    }
                    final book = books[index - 1];
                    return DownloadBookTile(
                      key: ValueKey(book.id),
                      controller: controller,
                      sync: sync,
                      book: book,
                      live: bookProgress[book.id],
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
