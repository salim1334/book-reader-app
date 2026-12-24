import 'dart:io';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/services/image_page_source.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/data/note_reconciler.dart';
import 'package:book_store/features/notes/data/image_fingerprint.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:book_store/features/notes/presentation/note_citation.dart';
import 'package:book_store/features/chapter_reader/presentation/arguments/chapter_reader_args.dart';
import 'package:book_store/features/book_details/presentation/arguments/book_details_args.dart';
import 'package:book_store/features/reader/screens/pdf_reader_screen.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pdfx/pdfx.dart';

class NoteLocationActions {
  final catalog = Get.find<BookRepository>();
  final notes = Get.find<NotesRepository>();

  Future<void> openBook(BuildContext context, LocalNote note) async {
    final book = await catalog.getBook(note.original.bookId);
    if (!context.mounted) return;
    if (book == null) {
      unavailable(context);
      return;
    }
    await Get.toNamed(
      Routes.bookDetails,
      arguments: BookDetailsArgs(book: book),
    );
  }

  void unavailable(BuildContext context) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            UiCopy.text(context, 'This book is not available offline.'),
          ),
        ),
      );
    }
  }

  Future<void> open(BuildContext context, LocalNote note) async {
    final book = await catalog.getBook(note.original.bookId);
    if (!context.mounted) return;
    if (book == null) {
      unavailable(context);
      return;
    }
    final reconciler = Get.find<NoteReconciler>();
    ImagePages? imagePages;
    if (note.original.kind == NoteKind.pdf &&
        _pdfRevision(book) != null &&
        book.localPdfPath != null &&
        await File(book.localPdfPath!).exists()) {
      await reconciler.pdf(book.id, _pdfRevision(book));
    } else if (note.original.chapterId != null) {
      final chapter = await catalog.getChapter(note.original.chapterId!);
      if (chapter != null &&
          chapter.bookId == book.id &&
          chapter.isDownloaded) {
        if (note.original.kind == NoteKind.image) {
          imagePages = await ImagePageSource(catalog).load(chapter);
          await reconciler.images(
            book,
            chapter,
            imagePages.paths,
            imagePages.revision,
          );
        } else {
          await reconciler.text(book, chapter);
        }
      }
    }
    final refreshed = await notes.get(note.id);
    if (!context.mounted) return;
    final anchor = refreshed?.anchor;
    if (anchor == null) {
      unavailable(context);
      return;
    }
    if (anchor.kind == NoteKind.pdf) {
      final path = book.localPdfPath;
      if (path == null ||
          !await File(path).exists() ||
          _pdfRevision(book) != anchor.revision ||
          anchor.page == null) {
        if (context.mounted) unavailable(context);
        return;
      }
      if (context.mounted) {
        await Get.toNamed(
          Routes.pdfReader,
          arguments: PdfReaderArgs(
            bookId: book.id,
            pdfPath: path,
            initialPage: anchor.page!,
          ),
        );
      }
      return;
    }
    final chapter = anchor.chapterId == null
        ? null
        : await catalog.getChapter(anchor.chapterId!);
    if (!context.mounted) return;
    if (chapter == null || !chapter.isDownloaded || chapter.bookId != book.id) {
      unavailable(context);
      return;
    }
    if (anchor.kind == NoteKind.image) {
      final page = anchor.page;
      if (page == null ||
          imagePages == null ||
          page < 1 ||
          page > imagePages.paths.length ||
          await imageFingerprint(imagePages.paths[page - 1]) !=
              anchor.fingerprint) {
        if (context.mounted) unavailable(context);
        return;
      }
      if (context.mounted) {
        await Get.toNamed(
          Routes.chapterReader,
          arguments: ChapterReaderArgs(
            book: book,
            chapter: chapter,
            initialPageIndex: page - 1,
            useInitialPage: true,
          ),
        );
      }
      return;
    }
    if (anchor.kind == NoteKind.chapter &&
        (chapter.version > 0 ? chapter.version : null) != anchor.revision) {
      unavailable(context);
      return;
    }
    if (anchor.kind == NoteKind.text &&
        !(chapter.textBlocks ?? const <TextBlock>[]).any(
          (b) =>
              b.id == anchor.blockId &&
              blockFingerprint(b.content) == anchor.fingerprint,
        )) {
      unavailable(context);
      return;
    }
    await Get.toNamed(
      Routes.chapterReader,
      arguments: ChapterReaderArgs(
        book: book,
        chapter: chapter,
        initialBlockId: anchor.blockId,
      ),
    );
  }

  int? _pdfRevision(LocalBook book) {
    final revision = book.pdfDownloadVersion;
    return revision != null && revision > 0 ? revision : null;
  }

  Future<void> reattach(BuildContext context, LocalNote note) async {
    final book = await catalog.getBook(note.original.bookId);
    if (!context.mounted) return;
    if (book == null) {
      unavailable(context);
      return;
    }
    NoteAnchor? selected;
    try {
      if (note.original.kind == NoteKind.pdf) {
        final path = book.localPdfPath;
        if (path == null || !await File(path).exists()) {
          if (context.mounted) unavailable(context);
          return;
        }
        final doc = await PdfDocument.openFile(path);
        final count = doc.pagesCount;
        await doc.close();
        if (!context.mounted) return;
        final page = await _choose(
          context,
          count,
          (i) => '${UiCopy.text(context, 'Page')} ${i + 1}',
        );
        if (page != null) {
          selected = pdfNoteAnchor(book, page + 1, _pdfRevision(book));
        }
      } else {
        final id = note.original.chapterId;
        final chapter = id == null ? null : await catalog.getChapter(id);
        if (!context.mounted) return;
        if (chapter == null ||
            chapter.bookId != book.id ||
            !chapter.isDownloaded) {
          unavailable(context);
          return;
        }
        if (note.original.kind == NoteKind.image) {
          final pages = await ImagePageSource(catalog).load(chapter);
          if (!context.mounted) return;
          final index = await _choose(
            context,
            pages.paths.length,
            (i) => '${UiCopy.text(context, 'Page')} ${i + 1}',
          );
          if (index != null) {
            selected = imageNoteAnchor(
              book,
              chapter,
              index + 1,
              pages.revision,
              await imageFingerprint(pages.paths[index]),
            );
          }
        } else if (note.original.kind == NoteKind.chapter) {
          selected = textNoteAnchor(book, chapter);
        } else {
          final blocks = chapter.textBlocks ?? const <TextBlock>[];
          if (blocks.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  UiCopy.text(context, 'No downloaded text blocks available.'),
                ),
              ),
            );
            return;
          }
          final index = await _choose(
            context,
            blocks.length,
            (i) => blocks[i].content,
            text: true,
          );
          if (index != null) {
            selected = textNoteAnchor(book, chapter, blocks[index]);
          }
        }
      }
      if (selected != null && context.mounted) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(UiCopy.text(dialog, 'Reattach note')),
            content: Text(noteCitation(dialog, selected!)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(UiCopy.text(dialog, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(UiCopy.text(dialog, 'Save')),
              ),
            ],
          ),
        );
        if (confirmed == true) await notes.attach(note, selected);
      }
    } catch (_) {
      if (context.mounted) unavailable(context);
    }
  }

  Future<int?> _choose(
    BuildContext context,
    int count,
    String Function(int) label, {
    bool text = false,
  }) => showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheet) => FractionallySizedBox(
      heightFactor: .7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              UiCopy.text(
                sheet,
                text ? 'Choose a text block' : 'Choose a page',
              ),
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: count,
              itemBuilder: (_, i) => ListTile(
                title: Text(
                  label(i),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(sheet, i),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
