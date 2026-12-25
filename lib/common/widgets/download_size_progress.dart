import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/utils/byte_formatter.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:flutter/material.dart';

class DownloadSizeProgress extends StatelessWidget {
  const DownloadSizeProgress({super.key, required this.transfer});

  final DownloadTransfer? transfer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = transfer;
    if (current == null || current.total == null || current.total! <= 0) {
      if (current == null || current.received <= 0) {
        return Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            AppTexts.downloadCheckingFileSize,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Text(
          AppTexts.downloadSizeOnly(
            downloaded: formatBytes(current.received),
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final total = current.total!;
    final downloaded = current.received.clamp(0, total).toInt();
    final remaining = (total - downloaded).clamp(0, total).toInt();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            AppTexts.downloadCurrentFile,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            AppTexts.downloadSizeProgress(
              downloaded: formatBytes(downloaded),
              remaining: formatBytes(remaining),
              total: formatBytes(total),
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
