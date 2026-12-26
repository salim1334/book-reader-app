import 'package:book_store/common/widgets/cover_image.dart';
import 'package:book_store/common/widgets/book_card_metadata.dart';
import 'package:book_store/common/widgets/book_download_controls.dart';
import 'package:book_store/common/widgets/unfinished_book_badge.dart';
import 'package:book_store/common/widgets/download_size_preview.dart';
import 'package:book_store/core/widgets/design/status_pill.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class BookCard extends StatelessWidget {
  const BookCard({
    super.key,
    required this.book,
    required this.isDownloaded,
    required this.isDownloading,
    this.isPaused = false,
    this.progressPercent = 0,
    this.isFavorite = false,
    required this.onTap,
    required this.onDownload,
    required this.onFavorite,
  });

  final LocalBook book;
  final bool isDownloaded, isDownloading, isPaused, isFavorite;
  final double progressPercent;
  final VoidCallback onTap, onFavorite;
  final Future<void> Function() onDownload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.outlineVariant.withValues(alpha: .55)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  color: c.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      CoverImage(
                        coverUrl: book.coverUrl ?? '',
                        width: 66,
                        aspectRatio: 2 / 3,
                        borderRadius: 8,
                      ),
                      if (!book.isComplete)
                        const Positioned(
                          left: 2,
                          right: 2,
                          bottom: 4,
                          child: UnfinishedBookBadge(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      if ((book.scholarName?.trim().isNotEmpty ?? false) ||
                          (book.authorName?.trim().isNotEmpty ?? false)) ...[
                        const SizedBox(height: 3),
                        Text(
                          book.scholarName?.trim().isNotEmpty == true
                              ? book.scholarName!.trim()
                              : book.authorName!.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatusPill(
                            label: BookCardMetadata.parts(
                              context,
                              book.chapterCount,
                            ),
                          ),
                          Obx(
                            () => StatusPill(
                              label: BookCardMetadata.category(context, book),
                            ),
                          ),
                        ],
                      ),
                      if (!isDownloaded && !isDownloading && !isPaused)
                        DownloadSizePreview(bookId: book.id),
                      if (isDownloaded && progressPercent > 0) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progressPercent.clamp(0.0, 1.0),
                            minHeight: 4,
                            backgroundColor: c.surfaceContainerHighest,
                          ),
                        ),
                      ],
                      if (isDownloading || isPaused)
                        BookDownloadControls(
                          bookId: book.id,
                          onResume: onDownload,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: UiCopy.text(
                        context,
                        isFavorite
                            ? 'Remove from favorites'
                            : 'Add to favorites',
                      ),
                      onPressed: onFavorite,
                      icon: Icon(
                        isFavorite ? Icons.bookmark : Icons.bookmark_border,
                        color: isFavorite ? c.primary : c.onSurfaceVariant,
                      ),
                    ),
                    if (!isDownloaded && !isDownloading && !isPaused)
                      IconButton(
                        tooltip: UiCopy.text(context, 'Download book'),
                        onPressed: onDownload,
                        icon: const Icon(Icons.cloud_download_outlined),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
