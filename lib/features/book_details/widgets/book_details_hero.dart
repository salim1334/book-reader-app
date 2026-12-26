import 'dart:ui';

import 'package:book_store/common/widgets/cover_image.dart';
import 'package:book_store/common/widgets/unfinished_book_badge.dart';
import 'package:book_store/common/widgets/book_card_metadata.dart';
import 'package:get/get.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/core/widgets/design/status_pill.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter/material.dart';

class BookDetailsHero extends StatefulWidget {
  const BookDetailsHero({super.key, required this.book});
  final LocalBook book;

  @override
  State<BookDetailsHero> createState() => _BookDetailsHeroState();
}

class _BookDetailsHeroState extends State<BookDetailsHero> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final book = widget.book;
    final image = coverImageProvider(book.coverUrl);
    final scholar = book.scholarName?.trim().isNotEmpty == true
        ? book.scholarName!.trim()
        : book.authorName?.trim();
    final description = book.description?.trim() ?? '';
    final (format, formatIcon) = switch (book.type) {
      LocalBookType.pdf => ('PDF', Icons.picture_as_pdf_outlined),
      LocalBookType.text => ('Text', Icons.text_snippet_outlined),
      LocalBookType.image => ('Image', Icons.collections_outlined),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 218,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: colors.primaryContainer),
                if (image != null)
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Image(
                      image: image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.surface.withValues(alpha: .20),
                        colors.surface.withValues(alpha: .55),
                        colors.surface,
                      ],
                    ),
                  ),
                ),
                Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .22),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        CoverImage(
                          coverUrl: book.coverUrl,
                          width: 116,
                          height: 164,
                          borderRadius: 14,
                        ),
                        if (!book.isComplete)
                          const Positioned(
                            left: 4,
                            right: 4,
                            bottom: 6,
                            child: UnfinishedBookBadge(),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusPill(
                    label: UiCopy.text(context, format),
                    icon: formatIcon,
                  ),
                  Obx(
                    () => StatusPill(
                      label: BookCardMetadata.category(context, book),
                      icon: Icons.category_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                book.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (scholar != null && scholar.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.mic_none_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        scholar,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (description.isNotEmpty &&
                  description != book.title.trim()) ...[
                const SizedBox(height: 14),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  maxLines: expanded ? null : 3,
                  overflow: expanded ? null : TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                if (description.length > 140)
                  TextButton(
                    onPressed: () => setState(() => expanded = !expanded),
                    child: Text(
                      UiCopy.text(
                        context,
                        expanded ? 'Show less' : 'Read description',
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
