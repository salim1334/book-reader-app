import 'package:book_store/features/chapter_reader/controllers/image_reader_controller.dart';
import 'package:book_store/features/notes/data/image_fingerprint.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:book_store/features/notes/presentation/note_button.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ImagePageNoteButton extends StatelessWidget {
  const ImagePageNoteButton({super.key});

  @override
  Widget build(BuildContext context) {
    final reader = Get.find<ImageReaderController>();
    return Obx(() {
      final media = reader.media.value;
      final index = reader.currentPageIndex.value;
      if (media == null || index < 0 || index >= media.images.length) {
        return const SizedBox.shrink();
      }
      final book = reader.chapterReader.book;
      final chapter = reader.chapterReader.chapter;
      final path = media.images[index];
      return NoteButton(
        anchor: imageNoteAnchor(book, chapter, index + 1, media.revision),
        prepareAnchor: () async => imageNoteAnchor(
          book,
          chapter,
          index + 1,
          media.revision,
          await imageFingerprint(path),
        ),
      );
    });
  }
}
