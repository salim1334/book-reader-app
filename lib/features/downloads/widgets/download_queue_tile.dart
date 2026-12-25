import 'package:book_store/common/widgets/book_download_controls.dart';
import 'package:book_store/common/widgets/chapter_download_controls.dart';
import 'package:book_store/common/widgets/download_size_progress.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/byte_formatter.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/features/downloads/controllers/downloads_controller.dart';
import 'package:book_store/features/downloads/widgets/download_components.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DownloadQueueTile extends StatelessWidget {
  const DownloadQueueTile({
    super.key,
    required this.controller,
    required this.entry,
    required this.book,
    required this.transfer,
    required this.paused,
    required this.active,
  });
  final DownloadsController controller;
  final DownloadQueueEntry entry;
  final LocalBook? book;
  final DownloadTransfer? transfer;
  final bool paused, active;

  @override
  Widget build(BuildContext context) {
    final downloading =
        !paused &&
        (transfer != null || active || entry.status == 'DOWNLOADING');
    final waitingForNetwork =
        entry.retryCount > 0 || entry.status == 'PENDING_RETRY';
    final type = transfer?.assetType ?? book?.type.name ?? '';
    final chapterTitle = entry.chapterId == null
        ? null
        : controller.queueChapterTitles[entry.chapterId];
    final title =
        book?.title ??
        controller.queueBookTitles[entry.bookId] ??
        'Loading book info...';
    final detail = entry.chapterId == null
        ? null
        : chapterTitle ?? 'Loading chapter info...';
    final total = transfer?.total;
    final fraction = total != null && total > 0
        ? (transfer!.received / total).clamp(0.0, 1.0)
        : null;
    final status = downloading
        ? total != null
              ? 'Downloading: ${formatBytes(transfer!.received)} / ${formatBytes(total)}'
              : 'Downloading...'
        : paused
        ? 'Paused'
        : entry.status == 'PENDING_RETRY'
        ? 'Waiting for network...'
        : controller.queueStatusLabel(entry.status);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          children: [
            ListTile(
              leading: DownloadAssetIcon(type: type),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (waitingForNetwork)
                    Tooltip(
                      message: 'Waiting for network...',
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 20,
                          color: Colors.amber.shade800,
                        ),
                      ),
                    ),
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (detail != null)
                    Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(status),
                  if (downloading) DownloadSizeProgress(transfer: transfer),
                ],
              ),
              trailing: entry.chapterId == null || downloading || paused
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (entry.status == 'FAILED')
                          IconButton(
                            tooltip: UiCopy.legacy(
                              context,
                              'downloadsRetryTooltip',
                              AppTexts.downloadsRetryTooltip,
                            ),
                            icon: const Icon(Icons.replay),
                            onPressed: () =>
                                controller.retryChapter(entry.chapterId!),
                          ),
                        IconButton(
                          tooltip: downloading
                              ? UiCopy.legacy(
                                  context,
                                  'downloadsCancelTooltip',
                                  AppTexts.downloadsCancelTooltip,
                                )
                              : UiCopy.legacy(
                                  context,
                                  'downloadsRemoveTooltip',
                                  AppTexts.downloadsRemoveTooltip,
                                ),
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              controller.cancelQueueItem(entry.chapterId!),
                        ),
                      ],
                    ),
            ),
            if (entry.chapterId != null && (downloading || paused))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ChapterDownloadControls(
                  paused: paused,
                  onPause: () => controller.pauseQueueItem(entry.chapterId!),
                  onResume: () => controller.retryChapter(entry.chapterId!),
                  onCancel: () => controller.cancelQueueItem(entry.chapterId!),
                ),
              ),
            if (entry.chapterId == null && downloading)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: BookDownloadControls(
                  bookId: entry.bookId,
                  onResume: () =>
                      Get.find<SyncManager>().resumeBook(entry.bookId),
                ),
              ),
            if (downloading)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DownloadBar(value: fraction),
              ),
          ],
        ),
      ),
    );
  }
}
