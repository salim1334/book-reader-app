import 'dart:io';

import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/database_schema.dart';
import 'package:book_store/features/notes/data/note_database.dart';
import 'package:book_store/features/notes/data/note_reconciler.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late NoteDatabase storage;
  late NotesRepository notes;
  late NoteReconciler reconcile;
  const book = LocalBook(
    id: 'book',
    title: 'Book',
    type: LocalBookType.text,
    version: 1,
  );

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('local-notes-test-');
    storage = NoteDatabase(directory: () async => directory.path);
    notes = NotesRepository(storage);
    reconcile = NoteReconciler(notes);
  });
  tearDown(() async {
    await storage.close();
    for (final entry in directory.listSync()) {
      if (entry is File) await entry.delete();
    }
    await directory.delete();
  });

  test(
    'notes survive independently, search Unicode and preserve original citation',
    () async {
      final anchor = pdfNoteAnchor(book, 12, 1);
      final note = await notes.save(
        body: 'نص عربي ማስታወሻ 100%_ test',
        anchor: anchor,
      );
      expect((await notes.list(query: '100%_')).single.id, note.id);
      expect(
        (await notes.list(query: 'ማስታወሻ')).single.body,
        contains('نص عربي'),
      );
      await reconcile.pdf(book.id, 2);
      var saved = (await notes.list()).single;
      expect(saved.anchor, isNull);
      expect(saved.original.page, 12);
      expect(saved.original.revision, 1);
      await notes.attach(saved, pdfNoteAnchor(book, 15, 2));
      saved = (await notes.list()).single;
      expect(saved.anchor!.page, 15);
      expect(saved.original.page, 12);
      await notes.save(body: 'Edited', anchor: saved.anchor!, existing: saved);
      await storage.close();
      expect((await notes.list()).single.body, 'Edited');
      await notes.delete(note.id);
      expect(await notes.list(), isEmpty);
      await notes.restore(saved);
      expect((await notes.list()).single.id, note.id);
    },
  );

  test('text moves only on a unique exact fingerprint', () async {
    const originalBlock = TextBlock(
      id: 'a',
      content: 'A paragraph',
      version: 1,
    );
    const chapter = LocalChapter(
      id: 'chapter',
      bookId: 'book',
      title: 'Chapter',
      sortOrder: 0,
      version: 1,
      textBlocks: [originalBlock],
    );
    final note = await notes.save(
      body: 'Reflection',
      anchor: textNoteAnchor(book, chapter, originalBlock),
    );
    const changed = LocalChapter(
      id: 'chapter',
      bookId: 'book',
      title: 'Chapter',
      sortOrder: 0,
      version: 2,
      textBlocks: [
        TextBlock(id: 'a', content: 'Changed paragraph', version: 2),
        TextBlock(id: 'b', content: 'A paragraph', version: 2),
        TextBlock(id: 'c', content: 'A paragraph', version: 2),
      ],
    );
    await reconcile.text(book, changed);
    expect((await notes.list()).single.anchor, isNull);
    const unique = LocalChapter(
      id: 'chapter',
      bookId: 'book',
      title: 'Chapter',
      sortOrder: 0,
      version: 3,
      textBlocks: [TextBlock(id: 'b', content: 'A paragraph', version: 3)],
    );
    await reconcile.text(book, unique);
    final saved = (await notes.list()).single;
    expect(saved.id, note.id);
    expect(saved.anchor!.blockId, 'b');
    expect(saved.anchor!.revision, 3);
    expect(saved.original.blockId, 'a');
  });

  test('PDF revisions never reuse page numbers automatically', () async {
    await notes.save(body: 'One', anchor: pdfNoteAnchor(book, 12, 1));
    await notes.save(body: 'Two', anchor: pdfNoteAnchor(book, 12, 1));
    await reconcile.pdf(book.id, 2);
    expect((await notes.list()).every((n) => n.anchor == null), isTrue);
    await reconcile.pdf(book.id, 1);
    expect((await notes.list()).every((n) => n.anchor?.page == 12), isTrue);
  });

  test('catalog migration and deletion do not remove notes', () async {
    final anchor = pdfNoteAnchor(book, 12, 1);
    await notes.save(body: 'Keep this', anchor: anchor);
    final path = '${directory.path}/catalog.db';
    var catalog = await openDatabase(
      path,
      version: 17,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE local_chapters (id TEXT PRIMARY KEY, content_text TEXT)',
      ),
    );
    await catalog.insert('local_chapters', {
      'id': 'chapter',
      'content_text': 'Old text',
    });
    await catalog.close();
    catalog = await openDatabase(
      path,
      version: 18,
      onUpgrade: DatabaseSchema().upgrade,
    );
    expect(
      (await catalog.query('local_chapters')).single['content_text'],
      'Old text',
    );
    await catalog.delete('local_chapters');
    await catalog.close();
    expect((await notes.list()).single.body, 'Keep this');
  });

  test('storage failures are reported and opening can be retried', () async {
    var available = false;
    final retryStorage = NoteDatabase(
      directory: () async {
        if (!available) throw FileSystemException('Storage unavailable');
        return directory.path;
      },
    );
    final retryNotes = NotesRepository(retryStorage);
    await expectLater(
      retryNotes.save(body: 'Draft', anchor: pdfNoteAnchor(book, 1, 1)),
      throwsA(isA<FileSystemException>()),
    );
    available = true;
    await retryNotes.save(body: 'Saved', anchor: pdfNoteAnchor(book, 1, 1));
    expect((await retryNotes.list()).single.body, 'Saved');
    await retryStorage.close();
  });

  test('chapter lookups use the index with a large local collection', () async {
    final sample = await notes.save(
      body: 'Reflection',
      anchor: textNoteAnchor(
        book,
        const LocalChapter(
          id: 'chapter',
          bookId: 'book',
          title: 'Chapter',
          sortOrder: 0,
          version: 1,
        ),
        const TextBlock(id: 'block', content: 'Paragraph', version: 1),
      ),
    );
    final db = await storage.database;
    final batch = db.batch();
    for (var i = 0; i < 1000; i++) {
      batch.insert('notes', {...sample.toRow(), 'id': 'sample-$i'});
    }
    await batch.commit(noResult: true);
    final plan = await db.rawQuery(
      'EXPLAIN QUERY PLAN SELECT * FROM notes WHERE book_id = ? AND original_chapter_id = ?',
      ['book', 'chapter'],
    );
    expect(plan.toString(), contains('notes_original_chapter'));
    expect(await notes.forChapter('book', 'chapter'), hasLength(1001));
  });
}
