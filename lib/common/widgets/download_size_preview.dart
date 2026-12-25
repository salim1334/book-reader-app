import 'package:book_store/core/utils/byte_formatter.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Displays the estimated transfer size before the user starts a download.
class DownloadSizePreview extends StatelessWidget {
  const DownloadSizePreview({super.key, required this.bookId, this.chapterId});

  final String bookId;
  final String? chapterId;

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncManager>();
    return FutureBuilder(
      future: sync.downloadSizeEstimate(bookId),
      builder: (context, snapshot) {
        final estimate = snapshot.data;
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _PreviewLabel(text: 'Checking download size...');
        }
        if (estimate == null) return const SizedBox.shrink();

        final isBook = chapterId == null;
        final bytes = isBook
            ? estimate.bookBytes
            : estimate.chapterBytes[chapterId];
        if (bytes == null || bytes <= 0) return const SizedBox.shrink();
        final complete = isBook
            ? estimate.isComplete
            : estimate.chapterCompleteness[chapterId] ?? false;
        return _PreviewLabel(
          text:
              '${complete ? 'Download size' : 'At least'}: ${formatBytes(bytes)}',
        );
      },
    );
  }
}

class _PreviewLabel extends StatelessWidget {
  const _PreviewLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}
