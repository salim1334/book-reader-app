import 'package:book_store/data/local/database_schema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'legacy integer IDs retain content and personal state on upgrade',
    () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.execute('''CREATE TABLE local_books (id INTEGER PRIMARY KEY,
        title TEXT NOT NULL, book_type TEXT NOT NULL, version INTEGER NOT NULL,
        is_favorite INTEGER NOT NULL DEFAULT 0)''');
        await db.execute(
          '''CREATE TABLE local_chapters (id INTEGER PRIMARY KEY,
        book_id INTEGER NOT NULL REFERENCES local_books(id) ON DELETE CASCADE,
        title TEXT NOT NULL, sort_order INTEGER NOT NULL, version INTEGER NOT NULL)''',
        );
        await db.execute('''CREATE TABLE reading_progress (
        book_id INTEGER PRIMARY KEY REFERENCES local_books(id) ON DELETE CASCADE,
        chapter_id INTEGER NOT NULL REFERENCES local_chapters(id) ON DELETE CASCADE,
        last_position_ms INTEGER NOT NULL, last_page_index INTEGER NOT NULL,
        updated_at TEXT NOT NULL)''');
        await db.insert('local_books', {
          'id': 1,
          'title': 'Book',
          'book_type': 'TEXT',
          'version': 1,
          'is_favorite': 1,
        });
        await db.insert('local_chapters', {
          'id': 2,
          'book_id': 1,
          'title': 'Part',
          'sort_order': 0,
          'version': 1,
        });
        await db.insert('reading_progress', {
          'book_id': 1,
          'chapter_id': 2,
          'last_position_ms': 90000,
          'last_page_index': 12,
          'updated_at': '2026-01-01',
        });
        await DatabaseSchema().upgrade(db, 4, 17);
        expect(
          (await db.query('local_books')).single,
          containsPair('is_favorite', 1),
        );
        expect((await db.query('local_chapters')).single['id'], '2');
        expect(
          (await db.query('reading_progress')).single['last_position_ms'],
          90000,
        );
        expect((await db.query('reading_history')).single['chapter_id'], '2');
        expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      } finally {
        await db.close();
      }
    },
  );
}
