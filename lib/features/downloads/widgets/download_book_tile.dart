import 'package:book_store/common/widgets/book_download_controls.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/features/downloads/controllers/downloads_controller.dart';
import 'package:book_store/features/downloads/widgets/download_components.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DownloadBookTile extends StatelessWidget {
  const DownloadBookTile({
    super.key,
    required this.controller,
    required this.sync,
    required this.book,
    this.live,
  });
  final DownloadsController controller;
  final SyncManager sync;
  final LocalBook book;
  final double? live;

  @override
  Widget build(BuildContext context) {
    final total = controller.chapterCounts[book.id] ?? 0;
    final downloaded = controller.downloadedCounts[book.id] ?? 0;
    final stored = book.type == LocalBookType.pdf
        ? (book.localPdfPath != null ? 1.0 : 0.0)
        : total == 0
        ? 0.0
        : downloaded / total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          children: [
            ListTile(
              leading: DownloadAssetIcon(type: book.type.name),
              title: Text(book.title),
              subtitle: Text(
                book.type == LocalBookType.pdf
                    ? (book.localPdfPath != null ? 'PDF • Downloaded' : 'PDF')
                    : AppTexts.downloadsBookProgress(
                        book.type.name,
                        downloaded,
                        total,
                      ),
              ),
              trailing: controller.isBundledBook(book.id)
                  ? null
                  : IconButton(
                      tooltip: UiCopy.legacy(
                        context,
                        'downloadsRemoveTooltip',
                        AppTexts.downloadsRemoveTooltip,
                      ),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => controller.deleteBook(book),
                    ),
            ),
            Obx(() {
              if (sync.isBookDownloading(book.id)) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DownloadBar(
                  value: sync.bookDownloadProgress[book.id] ?? live ?? stored,
                ),
              );
            }),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: BookDownloadControls(
                bookId: book.id,
                onResume: () async {
                  try {
                    await sync.resumeBook(book.id);
                  } finally {
                    await controller.loadData();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
