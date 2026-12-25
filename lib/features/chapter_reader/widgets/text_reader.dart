import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/chapter_reader/controllers/text_reader_controller.dart';
import 'package:book_store/features/chapter_reader/domain/rich_document.dart';
import 'package:book_store/features/chapter_reader/widgets/rich_page_view.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:book_store/features/notes/presentation/note_button.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class TextReader extends GetView<TextReaderController> {
  const TextReader({super.key});

  @override
  Widget build(BuildContext context) {
    final segments = controller.chapterReader.chapter.contentSegments;
    final contentText = controller.chapterReader.chapter.contentText;
    final settings = Get.find<SettingsRepository>();

    return Obx(() {
      final orientation = MediaQuery.of(context).orientation;
      final isLandscape = orientation == Orientation.landscape;
      // final immersive = chapterController.isImmersiveMode.value;

      final scale = settings.fontSizeScale.value;

      final baseStyle = Theme.of(context).textTheme.bodyLarge;
      final scaledStyle = baseStyle?.copyWith(
        fontSize: (baseStyle.fontSize ?? 16.0) * scale,
        height: 1.65,
      ) ?? TextStyle(fontSize: 16 * scale, height: 1.65);

      final blocks = controller.chapterReader.chapter.textBlocks;
      final hasRich = blocks?.any((block) => block.documentJson != null) ?? false;

      // Build content items
      final items = hasRich ? <Widget>[] : _buildItems(
        context: context,
        segments: segments,
        blocks: controller.chapterReader.chapter.textBlocks,
        contentText: contentText,
        baseStyle: scaledStyle,
        scale: scale,
        segmentKeys: controller.segmentKeys,
      );

      final isSegmented = (segments != null && segments.isNotEmpty) ||
          controller.chapterReader.initialBlockId != null;

      // Dynamic padding only
      // final contentPadding = immersive || isLandscape
      //     ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
      //     : const EdgeInsets.all(20);

      // IMPORTANT: ONE scrollable instance only
      final Widget scrollable = hasRich
          ? ListView.builder(
              controller: controller.scrollController,
              padding: const EdgeInsets.all(20),
              itemCount: blocks!.length,
              itemBuilder: (context, index) {
                final page = blocks[index];
                final doc = parseRichDocument(page.documentJson);
                final key = index < controller.segmentKeys.length ? controller.segmentKeys[index] : null;
                if (doc == null) {
                  return _buildPageBlock(block: page, content: page.content,
                    isLast: index == blocks.length - 1, baseStyle: scaledStyle,
                    scale: scale, theme: Theme.of(context), key: key);
                }
                return Container(
                  key: key,
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    RichPageView(
                      root: doc, page: page, baseStyle: scaledStyle,
                      keyForBlock: (id) => controller.keyForBlock(page.id, id),
                    ),
                    Align(alignment: AlignmentDirectional.centerEnd, child: NoteButton(
                      compact: true, tooltip: UiCopy.text(context, 'Page notes'),
                      anchor: textNoteAnchor(controller.chapterReader.book,
                        controller.chapterReader.chapter, page),
                    )),
                  ]),
                );
              },
            )
          : isSegmented
          ? SingleChildScrollView(
              controller: controller.scrollController,
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: items,
              ),
            )
          : ListView(
              controller: controller.scrollController,
              padding: EdgeInsets.all(20),
              children: items,
            );

      // Constrain width in landscape for readability
      final Widget readerContent = Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isLandscape ? 720 : double.infinity,
          ),
          child: scrollable,
        ),
      );

      // SINGLE widget tree for all modes
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        margin: isLandscape
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: isLandscape
            ? null
            : BoxDecoration(
                border: Border.all(
                  color: Theme.of(
                    context,
                  ).colorScheme.outline.withValues(alpha: 0.3),
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(12),
                color: Theme.of(context).colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(
                      context,
                    ).colorScheme.shadow.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
        child: Column(
          children: [
            Expanded(child: readerContent),

            // Hide only the indicator, not the scrollable
            _buildPageIndicator(context, hasRich ? blocks!.length : items.length),
          ],
        ),
      );
    });
  }

  List<Widget> _buildItems({
    required BuildContext context,
    required List<TextSegment>? segments,
    required List<TextBlock>? blocks,
    required String? contentText,
    required TextStyle? baseStyle,
    required double scale,
    required List<GlobalKey> segmentKeys,
  }) {
    final theme = Theme.of(context);

    // Build a list of page contents. Each audio segment is a page; otherwise
    // split the full contentText on double newlines to recover pages.
    final List<String> pages;
    if (blocks != null && blocks.isNotEmpty) {
      pages = blocks.map((b) => b.content).toList();
    } else if (segments != null && segments.isNotEmpty) {
      pages = segments.map((s) => s.content).toList();
    } else {
      final normalized = (contentText ?? '').replaceAll('\r\n', '\n');
      final splitPages = normalized
          .split('\n\n')
          .where((p) => p.trim().isNotEmpty)
          .toList();
      pages = splitPages.isEmpty ? [normalized] : splitPages;
    }

    final items = <Widget>[];
    for (var i = 0; i < pages.length; i++) {
      items.add(
        _buildPageBlock(
          block: blocks != null && i < blocks.length ? blocks[i] : null,
          content: pages[i],
          isLast: i == pages.length - 1,
          baseStyle: baseStyle,
          scale: scale,
          theme: theme,
          key: i < segmentKeys.length ? segmentKeys[i] : null,
        ),
      );
    }
    return items;
  }

  Widget _buildPageBlock({
    required TextBlock? block,
    required String content,
    required bool isLast,
    required TextStyle? baseStyle,
    required double scale,
    required ThemeData theme,
    GlobalKey? key,
  }) {
    final normalized = content.replaceAll('\r\n', '\n');
    final lines = normalized
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .toList();

    final children = lines
        .map(
          (line) => _buildLine(
            content: line,
            baseStyle: baseStyle,
            scale: scale,
            theme: theme,
          ),
        )
        .toList();

    if (!isLast) {
      children.add(const Divider(height: 24, thickness: 1));
    }

    final contentWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
    return Container(
      key: key,
      width: double.infinity,
      child: block == null || block.id.isEmpty
          ? contentWidget
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: contentWidget),
                NoteButton(compact: true, anchor: textNoteAnchor(
                  controller.chapterReader.book, controller.chapterReader.chapter, block,
                )),
              ],
            ),
    );
  }

  Widget _buildLine({
    required String content,
    required TextStyle? baseStyle,
    required double scale,
    required ThemeData theme,
  }) {
    final trimmed = content.trimLeft();
    final isTitle = trimmed.startsWith('# ');
    final isSubtitle = trimmed.startsWith('## ');

    TextStyle style = baseStyle ?? const TextStyle();

    if (isTitle) {
      style = style.copyWith(
        fontSize: (baseStyle?.fontSize ?? 16.0) * 1.6,
        fontWeight: FontWeight.bold,
        color: theme.colorScheme.onSurface,
      );
    } else if (isSubtitle) {
      style = style.copyWith(
        fontSize: (baseStyle?.fontSize ?? 16.0) * 1.3,
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.9),
      );
    }

    String displayText = content;
    if (isTitle) {
      displayText = trimmed.substring(2).trim();
    } else if (isSubtitle) {
      displayText = trimmed.substring(3).trim();
    }

    double verticalPad = 8.0;
    if (isTitle) {
      verticalPad = 16.0;
    } else if (isSubtitle) {
      verticalPad = 12.0;
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: verticalPad),
      child: Text(displayText, style: style),
    );
  }

  Widget _buildPageIndicator(BuildContext context, int pageCount) {
    // Rebuild whenever the ScrollController notifies (scroll position changes).
    return AnimatedBuilder(
      animation: controller.scrollController,
      builder: (context, child) {
        final scroll = controller.scrollController;

        // Rotation can briefly detach or reattach the scrollable. `position`
        // requires exactly one attached position.
        if (scroll.positions.length != 1 ||
            !scroll.position.hasViewportDimension ||
            !scroll.position.hasContentDimensions) {
          return const SizedBox.shrink();
        }

        final position = controller.scrollController.position;
        final viewportHeight = position.viewportDimension;
        final maxScroll = position.maxScrollExtent;
        final offset = position.pixels;

        if (maxScroll <= 0 || viewportHeight <= 0) {
          return const SizedBox.shrink();
        }

        final totalPages = pageCount;
        final raw = (offset / maxScroll) * totalPages;
        final currentPage = raw.floor() + 1;
        final displayPage = currentPage.clamp(1, totalPages);
        final progress = maxScroll > 0
            ? (offset / maxScroll * 100).clamp(0, 100).toInt()
            : 0;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppTexts.textReaderProgressPercent(progress),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              Text(
                AppTexts.textReaderPageIndicator(displayPage, totalPages),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
