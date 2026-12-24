import 'dart:async';

import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/services/image_page_source.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/notes/data/note_reconciler.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:get/get.dart';

/// Reconcile only after a download has completed, using the installed content.
class NoteContentUpdates extends GetxService {
  NoteContentUpdates(this.sync, this.catalog, this.notes, this.reconciler);
  final SyncManager sync;
  final BookRepository catalog;
  final NotesRepository notes;
  final NoteReconciler reconciler;
  StreamSubscription<String>? subscription;
  final timers = <String, Timer>{};
  final pending = <String, Future<void>>{};

  @override
  void onInit() {
    super.onInit();
    subscription = sync.completedDownloads.listen((bookId) {
      timers.remove(bookId)?.cancel();
      timers[bookId] = Timer(const Duration(milliseconds: 300), () {
        timers.remove(bookId);
        final previous = pending[bookId] ?? Future<void>.value();
        final task = previous.then((_) => _refresh(bookId)).catchError((
          Object error,
        ) {
          AppLog.error('note_reconciliation_failed', error);
        });
        pending[bookId] = task;
        unawaited(
          task.whenComplete(() {
            if (identical(pending[bookId], task)) pending.remove(bookId);
          }),
        );
      });
    });
  }

  Future<void> _refresh(String bookId) async {
    final book = await catalog.getBook(bookId);
    if (book == null) return;
    if (book.type == LocalBookType.pdf) {
      await reconciler.pdf(book.id, book.pdfDownloadVersion);
    } else if (book.type == LocalBookType.text ||
        book.type == LocalBookType.image) {
      final ids = {
        for (final note in await notes.forBook(bookId))
          if (note.original.kind == NoteKind.text ||
              note.original.kind == NoteKind.chapter ||
              note.original.kind == NoteKind.image)
            if (note.original.chapterId case final String id) id,
      };
      for (final chapter in await catalog.getChaptersByIds(ids)) {
        if (chapter.bookId == bookId && chapter.isDownloaded) {
          if (book.type == LocalBookType.image) {
            final pages = await ImagePageSource(catalog).load(chapter);
            await reconciler.images(book, chapter, pages.paths, pages.revision);
          } else {
            await reconciler.text(book, chapter);
          }
        }
      }
    }
  }

  @override
  void onClose() {
    for (final timer in timers.values) {
      timer.cancel();
    }
    unawaited(subscription?.cancel());
    super.onClose();
  }
}
