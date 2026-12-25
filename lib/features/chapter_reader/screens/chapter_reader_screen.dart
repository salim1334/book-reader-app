import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/widgets/reader_audio_parts.dart';
import 'package:book_store/core/widgets/app_shell.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/chapter_reader/controllers/chapter_reader_controller.dart';
import 'package:book_store/features/chapter_reader/widgets/image_reader.dart';
import 'package:book_store/features/chapter_reader/widgets/text_reader.dart';
import 'package:book_store/features/chapter_reader/widgets/reader_outline.dart';
import 'package:book_store/features/notes/presentation/notes_scope.dart';
import 'package:book_store/features/notes/presentation/note_button.dart';
import 'package:book_store/features/notes/presentation/image_page_note_button.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ChapterReaderScreen extends StatefulWidget {
  const ChapterReaderScreen({super.key});

  @override
  State<ChapterReaderScreen> createState() => _ChapterReaderScreenState();
}

class _ChapterReaderScreenState extends State<ChapterReaderScreen> {
  late final ChapterReaderController controller;
  Orientation? _lastOrientation;
  int _orientationRevision = 0;

  @override
  void initState() {
    super.initState();
    controller = Get.find<ChapterReaderController>();
    controller.enableReaderOrientations();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orientation = MediaQuery.orientationOf(context);
    if (_lastOrientation == orientation) return;
    _lastOrientation = orientation;
    final revision = ++_orientationRevision;
    // Updating GetX state during dependency changes can mark the reader's
    // Obx widgets dirty while Flutter is building them on rotation.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || controller.isClosed || revision != _orientationRevision) {
        return;
      }
      controller.setImmersiveMode(orientation == Orientation.landscape);
    });
  }

  @override
  void dispose() {
    controller.resetOrientations();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      controller.chapterKey.value;
      final immersive = controller.isImmersiveMode.value;
      final settings = Get.find<SettingsRepository>();
      final isImageBook = controller.bookType.value == LocalBookType.image;

      final reader = controller.bookType.value == LocalBookType.text
          ? TextReader(key: ValueKey(controller.chapter.id))
          : const ImageReader();

      return AppShell(
        readerPlayer: true,
        hidePlayer: immersive,
        child: NotesScope(
          bookId: controller.book.id,
          child: Scaffold(
            backgroundColor: Theme.of(context).colorScheme.surface,
            appBar: immersive
                ? null
                : AppBar(
                    title: Text(controller.chapterTitle.value),
                    actions: [
                      if (controller.bookType.value == LocalBookType.text)
                        const ReaderOutlineButton(),
                      if (controller.bookType.value == LocalBookType.text)
                        NoteButton(
                          tooltip: 'Chapter note',
                          anchor: textNoteAnchor(
                            controller.book,
                            controller.chapter,
                          ),
                        ),
                      if (isImageBook) const ImagePageNoteButton(),
                      if (isImageBook)
                        IconButton(
                          tooltip: AppTexts.chapterReaderImmersiveTooltip,
                          onPressed: controller.toggleImmersiveMode,
                          icon: const Icon(Icons.fullscreen_rounded),
                        ),
                      Obx(() {
                        final isFavorite = controller.isPageFavorite.value;
                        return IconButton(
                          icon: Icon(
                            isFavorite ? Icons.bookmark : Icons.bookmark_border,
                            color: isFavorite ? context.sacred.gold : null,
                          ),
                          onPressed: controller.togglePageFavorite,
                        );
                      }),
                      IconButton(
                        icon: Icon(
                          isImageBook
                              ? (settings.imagePageVerticalScroll.value
                                    ? Icons.swipe_up_alt_rounded
                                    : Icons.swipe_left_alt_rounded)
                              : (immersive
                                    ? Icons.fullscreen_exit
                                    : Icons.fullscreen),
                        ),
                        onPressed: isImageBook
                            ? () => settings.setImagePageVerticalScroll(
                                !settings.imagePageVerticalScroll.value,
                              )
                            : controller.toggleImmersiveMode,
                        tooltip: isImageBook
                            ? AppTexts.chapterReaderScrollDirectionTooltip
                            : AppTexts.chapterReaderImmersiveTooltip,
                      ),
                    ],
                  ),
            body: Column(
              children: [
                if (!immersive)
                  ReaderAudioParts(
                    tracks: controller.audioTracks.toList(),
                    chapterBook: controller.book,
                  ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: isImageBook ? null : controller.toggleImmersiveMode,
                    // Keep SafeArea in the tree at all times and only toggle its
                    // insets. Swapping the wrapper widget itself would recreate
                    // the reader subtree and reset the current page/scroll.
                    child: SafeArea(
                      bottom: false,
                      top: !(immersive && isImageBook),
                      left: !(immersive && isImageBook),
                      right: !(immersive && isImageBook),
                      child: reader,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
