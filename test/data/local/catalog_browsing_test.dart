import 'package:book_store/data/local/database_schema.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('catalog pages are stable and filters apply before pagination', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    try {
      await DatabaseSchema().create(db, 17);
      final batch = db.batch();
      for (var i = 0; i < 10000; i++) {
        batch.insert('local_books', {
          'id': i.toString().padLeft(5, '0'),
          'title': i == 123 ? '100% literal' : 'Book $i',
          'book_type': 'TEXT',
          'version': 1,
          'category_name': i.isEven ? 'Fiqh' : 'Hadith',
        });
      }
      await batch.commit(noResult: true);
      final dao = BookDao(db);
      final clock = Stopwatch()..start();
      final first = await dao.getBooksPage(category: 'catalog:fiqh');
      final second = await dao.getBooksPage(
        after: first.last.id,
        category: 'catalog:fiqh',
      );
      final stats = await dao.getCatalogStats(
        ids: first.map((b) => b.id).toSet(),
      );
      clock.stop();
      expect(first, hasLength(40));
      expect(second, hasLength(40));
      expect(first.last.id.compareTo(second.first.id), lessThan(0));
      expect(stats, hasLength(40));
      expect((await dao.getBooksPage(query: '%')).single.title, '100% literal');
      expect(await dao.getBooksPage(type: LocalBookType.pdf), isEmpty);
      // Host timing is diagnostic; device budgets require profile measurements.
      print('10,000 book page and stats: ${clock.elapsedMilliseconds} ms');
    } finally {
      await db.close();
    }
  });

  test('removing downloads preserves favorites and reading history', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    try {
      await db.execute('PRAGMA foreign_keys = ON');
      await DatabaseSchema().create(db, 17);
      final dao = BookDao(db);
      const book = LocalBook(
        id: 'b',
        title: 'Book',
        type: LocalBookType.text,
        version: 1,
        isFavorite: true,
      );
      const chapter = LocalChapter(
        id: 'c',
        bookId: 'b',
        title: 'Chapter',
        sortOrder: 0,
        version: 1,
        isDownloaded: true,
        isFavorite: true,
      );
      await dao.insertBook(book);
      await dao.insertChapter(chapter);
      await dao.saveReadingProgress(
        bookId: 'b',
        chapterId: 'c',
        lastPositionMs: 0,
        lastPageIndex: 3,
      );
      await dao.insertBook(book);
      await dao.insertChapter(chapter);
      await dao.clearBookContent(bookId: 'b');
      expect((await dao.getBook('b'))!.isFavorite, isTrue);
      final saved = (await dao.getChapter('c'))!;
      expect(saved.isFavorite, isTrue);
      expect(saved.isDownloaded, isFalse);
      expect(await dao.getReadingHistory(), hasLength(1));
    } finally {
      await db.close();
    }
  });
}
