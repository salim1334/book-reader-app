import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/tables.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('catalog stats include PDF downloads and average chapter progress', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    try {
      await db.execute(
        'CREATE TABLE ${DbTables.localBooks} (id TEXT, book_type TEXT, pdf_local_path TEXT, is_favorite INTEGER)',
      );
      await db.execute(
        'CREATE TABLE ${DbTables.localChapters} (id TEXT, book_id TEXT, is_downloaded INTEGER)',
      );
      await db.execute(
        'CREATE TABLE ${DbTables.readingProgress} (book_id TEXT, chapter_id TEXT, chapter_progress_percent REAL)',
      );
      await db.insert(DbTables.localBooks, {
        'id': 'pdf',
        'book_type': 'PDF',
        'pdf_local_path': '/book.pdf',
        'is_favorite': 1,
      });
      await db.insert(DbTables.localBooks, {
        'id': 'text',
        'book_type': 'TEXT',
        'is_favorite': 0,
      });
      await db.insert(DbTables.localChapters, {
        'id': 'a',
        'book_id': 'text',
        'is_downloaded': 1,
      });
      await db.insert(DbTables.localChapters, {
        'id': 'b',
        'book_id': 'text',
        'is_downloaded': 0,
      });
      await db.insert(DbTables.readingProgress, {
        'book_id': 'text',
        'chapter_id': 'a',
        'chapter_progress_percent': 0.5,
      });
      final stats = await BookDao(db).getCatalogStats();
      expect(stats['pdf'], (downloaded: true, progress: 0.0, favorite: true));
      expect(stats['text'], (
        downloaded: false,
        progress: 0.25,
        favorite: false,
      ));
    } finally {
      await db.close();
    }
  });
}
