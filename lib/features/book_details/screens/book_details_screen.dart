import 'package:book_store/features/book_details/widgets/book_update_banner.dart';
import 'package:book_store/features/book_details/widgets/book_progress_bar.dart';
import 'package:book_store/features/book_details/widgets/chapter_reading_action.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/common/widgets/chapter_list_tile.dart';
import 'package:book_store/common/widgets/book_download_controls.dart';
import 'package:book_store/common/widgets/error_view.dart';
import 'package:book_store/common/widgets/loading_indicator.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/widgets/reader_audio_parts.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/features/book_details/controllers/book_details_controller.dart';
import 'package:book_store/features/book_details/widgets/book_details_hero.dart';
import 'package:book_store/features/book_details/widgets/pdf_audio_tile.dart';
import 'package:book_store/core/widgets/design/section_heading.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class BookDetailsScreen extends GetView<BookDetailsController> {
  const BookDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Obx(() {
          final title = controller.book.value?.title.trim();
          return Text(
            title == null || title.isEmpty
                ? UiCopy.text(context, 'Book details')
                : title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        }),
        actions: [
          Obx(() {
            final isFavorite = controller.isBookFavorite.value;
            return IconButton(
              icon: Icon(
                isFavorite ? Icons.bookmark : Icons.bookmark_border,
                color: isFavorite ? context.sacred.gold : null,
              ),
              onPressed: controller.toggleBookFavorite,
              tooltip: UiCopy.legacy(
                context,
                'bookDetailsFavoriteTooltip',
                AppTexts.bookDetailsFavoriteTooltip,
              ),
            );
          }),
        ],
      ),
      body: Obx(() {
        final isLoading = controller.isLoading.value;
        final book = controller.book.value;
        final error = controller.errorMessage.value;

        // ---- Handle initial screen states ----
        if (isLoading && book == null) {
          return const LoadingIndicator();
        }

        if (error != null && book == null) {
          return ErrorView(message: error, onRetry: controller.refresh);
        }

        if (book == null) {
          return const LoadingIndicator();
        }
        final pdfTracks = book.type == LocalBookType.pdf
            ? controller.availablePdfTracks
            : const <AudioTrack>[];

        // ---- Main Content ----
        return RefreshIndicator(
          onRefresh: controller.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: BookDetailsHero(book: book)),
              if (book.type != LocalBookType.pdf) ...[
                SliverToBoxAdapter(child: ChapterReadingAction(book: book)),
                const SliverToBoxAdapter(child: BookProgressBar()),
              ],

              // Update Banner
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: BookUpdateBanner(),
                ),
              ),

              SliverToBoxAdapter(
                child: Obx(() {
                  final sync = Get.find<SyncManager>();
                  if (!sync.isBookDownloading(book.id) &&
                      !sync.pausedBookIds.contains(book.id)) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: BookDownloadControls(
                      bookId: book.id,
                      onResume: controller.resumeBookDownload,
                    ),
                  );
                }),
              ),
              if (book.type == LocalBookType.pdf) ...[
                SliverToBoxAdapter(
                  child: Obx(() {
                    final sync = Get.find<SyncManager>();
                    if (sync.isBookDownloading(book.id) ||
                        sync.pausedBookIds.contains(book.id)) {
                      return const SizedBox.shrink();
                    }
                    final downloaded =
                        controller.book.value?.localPdfPath != null;
                    final page = controller.pdfPage.value;
                    final total = controller.pdfTotalPages.value;
                    final progress = page != null && total != null && total > 0
                        ? (page / total).clamp(0.0, 1.0).toDouble()
                        : null;
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                            onPressed: downloaded
                                ? controller.openPdf
                                : controller.downloadPdf,
                            icon: Icon(
                              downloaded
                                  ? Icons.menu_book_rounded
                                  : Icons.download_rounded,
                            ),
                            label: Text(
                              UiCopy.text(
                                context,
                                downloaded
                                    ? (page != null && page > 1
                                          ? 'Continue reading'
                                          : 'Read PDF')
                                    : 'Download book',
                              ),
                            ),
                          ),
                          if (downloaded && page != null) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(
                                  Icons.bookmark_outline_rounded,
                                  size: 18,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${UiCopy.text(context, 'Page')} $page${total == null ? '' : ' / $total'}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                                if (progress != null)
                                  Text(
                                    '${(progress * 100).round()}%',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                              ],
                            ),
                            if (progress != null) ...[
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: progress,
                                minHeight: 5,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ],
                        ],
                      ),
                    );
                  }),
                ),
                if (pdfTracks.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: Divider(height: 1)),
                  SliverToBoxAdapter(
                    child: SectionHeading(
                      title:
                          '${UiCopy.text(context, 'Audio parts')} (${pdfTracks.length})',
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: ReaderAudioParts(
                      tracks: pdfTracks,
                      showActions: false,
                      preferLatest: true,
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                            PdfAudioTile(tracks: pdfTracks, index: index),
                        childCount: pdfTracks.length,
                      ),
                    ),
                  ),
                ] else
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: Text(
                        UiCopy.text(context, 'No audio parts available'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
              ] else ...[
                SliverToBoxAdapter(
                  child: SectionHeading(
                    title:
                        '${UiCopy.text(context, 'Parts')} (${controller.chapters.length})',
                    action: Obx(() {
                      final sync = Get.find<SyncManager>();
                      if (sync.isBookDownloading(book.id) ||
                          sync.pausedBookIds.contains(book.id) ||
                          controller.chapters.isEmpty ||
                          controller.chapters.every((c) => c.isDownloaded)) {
                        return const SizedBox.shrink();
                      }
                      return TextButton.icon(
                        onPressed: controller.downloadWholeBook,
                        icon: const Icon(Icons.download_rounded),
                        label: Text(UiCopy.text(context, 'Download all')),
                      );
                    }),
                  ),
                ),

                // Chapters List
                Obx(() {
                  final chapters = controller.chapters;
                  if (chapters.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(
                          UiCopy.legacy(
                            context,
                            'bookDetailsEmptyChapters',
                            AppTexts.bookDetailsEmptyChapters,
                          ),
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final chapter = chapters[index];
                        return Obx(() {
                          final isOutdated = controller.outdatedChapterIds
                              .contains(chapter.id);
                          final progress =
                              controller.chapterProgress[chapter.id] ?? 0.0;
                          // Show downloading state if this chapter is currently being downloaded
                          // OR if it's in the download queue
                          final isCurrentlyDownloading =
                              controller.currentDownloadingChapterId.value ==
                              chapter.id;
                          final isInQueue = controller.queuedChapterIds
                              .contains(chapter.id);
                          final isFavorite =
                              controller.chapterFavoriteStates[chapter.id] ??
                              false;
                          final syncManager = Get.find<SyncManager>();

                          // Check if chapter has download progress (for individual chapter downloads)
                          final hasChapterProgress =
                              syncManager.chapterDownloadProgress.containsKey(
                                chapter.id,
                              ) &&
                              syncManager.chapterDownloadProgress[chapter.id]! >
                                  0 &&
                              syncManager.chapterDownloadProgress[chapter.id]! <
                                  1.0;

                          final isDownloading =
                              isCurrentlyDownloading ||
                              isInQueue ||
                              hasChapterProgress;
                          final isPaused = syncManager.pausedChapterIds
                              .contains(chapter.id);
                          final bookDownloading = syncManager.isBookDownloading(
                            book.id,
                          );

                          return ChapterListTile(
                            index: index,
                            chapter: chapter,
                            progress: progress,
                            downloadProgress: hasChapterProgress
                                ? (syncManager.chapterDownloadProgress[chapter
                                          .id] ??
                                      0.0)
                                : (isCurrentlyDownloading || isInQueue
                                      ? 0.01
                                      : 0.0),
                            downloadTransfer: syncManager.transferForChapter(
                              chapter.id,
                            ),
                            isOutdated: isOutdated,
                            isDownloading: isDownloading,
                            isPaused: isPaused,
                            onPause:
                                !bookDownloading && (isDownloading || isPaused)
                                ? () => syncManager.pauseChapter(chapter.id)
                                : null,
                            onResume:
                                !bookDownloading && (isDownloading || isPaused)
                                ? () => controller.downloadChapter(chapter)
                                : null,
                            onCancel:
                                (isDownloading || isPaused) && !bookDownloading
                                ? () => syncManager.cancelChapterDownload(
                                    chapter.id,
                                  )
                                : null,
                            isFavorite: isFavorite,
                            onFavorite: () =>
                                controller.toggleChapterFavorite(chapter.id),
                            onTap: () {
                              if (chapter.isDownloaded && !isOutdated) {
                                controller.openChapter(chapter);
                              } else {
                                controller.downloadChapter(chapter);
                              }
                            },
                          );
                        });
                      }, childCount: chapters.length),
                    ),
                  );
                }),
              ],
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Semantics(
                            label: UiCopy.text(
                              context,
                              book.isComplete ? 'Finished' : 'Unfinished',
                            ),
                            child: Text(
                              UiCopy.text(
                                context,
                                book.isComplete ? 'Finished' : 'Unfinished',
                              ),
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

// ---- Extracted Private Sub-Widgets ----
