import 'package:book_store/features/book_details/controllers/book_details_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/core/localization/ui_copy.dart';

class ChapterReadingAction extends GetView<BookDetailsController> {
  const ChapterReadingAction({super.key, required this.book});
  final LocalBook book;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final sync = Get.find<SyncManager>();
      final chapters = controller.chapters;
      if (chapters.isEmpty ||
          sync.isBookDownloading(book.id) ||
          sync.pausedBookIds.contains(book.id)) {
        return const SizedBox.shrink();
      }
      final resumeId = controller.resumeChapterId.value;
      LocalChapter? firstDownloaded;
      LocalChapter? resumeChapter;
      for (final chapter in chapters) {
        if (!chapter.isDownloaded ||
            controller.outdatedChapterIds.contains(chapter.id)) {
          continue;
        }
        firstDownloaded ??= chapter;
        if (chapter.id == resumeId) resumeChapter = chapter;
      }
      final target = resumeChapter ?? firstDownloaded;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: target == null
              ? controller.downloadWholeBook
              : () => controller.openChapter(target),
          icon: Icon(
            target == null ? Icons.download_rounded : Icons.menu_book_rounded,
          ),
          label: Text(
            UiCopy.text(
              context,
              target == null
                  ? 'Download book'
                  : resumeChapter != null
                  ? 'Continue reading'
                  : 'Read book',
            ),
          ),
        ),
      );
    });
  }
}
