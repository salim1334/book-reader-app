import 'package:book_store/common/utils/snackbar_helper.dart';
import 'package:book_store/common/widgets/download_size_progress.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/exceptions/storage_exceptions.dart';
import 'package:book_store/core/utils/download_error_message.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class BookDownloadControls extends StatelessWidget {
  const BookDownloadControls({
    super.key,
    required this.bookId,
    required this.onResume,
  });

  final String bookId;
  final Future<void> Function() onResume;

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on StorageFullException {
      // DownloadManager already presented the storage warning.
    } on DownloadRetryScheduledException {
      // The interrupted chapter remains queued for automatic retry.
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) return;
      SnackbarHelper.show(
        DownloadErrorMessage.forError(
          error,
          fallback: AppTexts.bookDetailsDownloadError,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncManager>();
    return Obx(() {
      final paused = sync.pausedBookIds.contains(bookId);
      final downloading = sync.isBookDownloading(bookId);
      if (!paused && !downloading) return const SizedBox.shrink();
      final progress = sync.bookDownloadProgress[bookId];
      final transfer = sync.transferForBook(bookId);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!paused)
            LinearProgressIndicator(
              value: progress != null && progress > 0 ? progress : null,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          if (!paused) DownloadSizeProgress(transfer: transfer),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(paused ? 'Paused' : 'Downloading')),
              IconButton(
                tooltip: paused ? 'Resume download' : 'Pause download',
                icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                onPressed: () =>
                    _run(paused ? onResume : () => sync.pauseBook(bookId)),
              ),
              IconButton(
                tooltip: 'Cancel download',
                icon: const Icon(Icons.close),
                onPressed: () => _run(() => sync.cancelBookDownload(bookId)),
              ),
            ],
          ),
        ],
      );
    });
  }
}
