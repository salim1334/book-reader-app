import 'package:book_store/common/widgets/book_card_metadata.dart';
import 'package:book_store/common/widgets/cover_image.dart';
import 'package:book_store/common/widgets/unfinished_book_badge.dart';
import 'package:book_store/core/widgets/design/status_pill.dart';
import 'package:book_store/features/home/domain/entities/continue_reading.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ReadingHistoryCover extends StatelessWidget {
  const ReadingHistoryCover({
    super.key,
    required this.reading,
    this.width = 64,
  });
  final ContinueReading reading;
  final double width;

  @override
  Widget build(BuildContext context) {
    final progress = reading.progress?.clamp(0.0, 1.0).toDouble();
    return SizedBox(
      width: width,
      height: width * 1.35,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CoverImage(coverUrl: reading.book.coverUrl, borderRadius: 10),
            if (!reading.book.isComplete)
              const Positioned(
                left: 2,
                right: 2,
                bottom: 3,
                child: UnfinishedBookBadge(),
              ),
            if (progress != null)
              Center(
                child: Container(
                  width: 38,
                  height: 38,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Color(0xB3000000),
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 3,
                        color: Theme.of(context).colorScheme.primaryContainer,
                        backgroundColor: Colors.white24,
                      ),
                      Text(
                        '${(progress * 100).round()}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ContinueReadingCard extends StatelessWidget {
  const ContinueReadingCard({
    super.key,
    required this.reading,
    required this.onTap,
  });
  final ContinueReading reading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final scholar = reading.book.scholarName?.trim().isNotEmpty == true
        ? reading.book.scholarName
        : reading.book.authorName;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ReadingHistoryCover(reading: reading),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      reading.book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (scholar != null && scholar.isNotEmpty)
                      Text(
                        scholar,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        StatusPill(
                          label: BookCardMetadata.parts(
                            context,
                            reading.book.chapterCount,
                          ),
                        ),
                        Obx(
                          () => StatusPill(
                            label: BookCardMetadata.category(
                              context,
                              reading.book,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
