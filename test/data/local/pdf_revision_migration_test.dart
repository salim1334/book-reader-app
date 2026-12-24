import 'package:book_store/data/local/database_schema.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'v16 positions migrate and stay separate across PDF revisions',
    () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        final schema = DatabaseSchema();
        await schema.create(db, 16);
        await db.execute('DROP TABLE pdf_positions');
        await db.execute('''CREATE TABLE pdf_positions (
        book_id TEXT PRIMARY KEY, page INTEGER NOT NULL,
        page_count INTEGER, updated_at TEXT NOT NULL)''');
        final dao = BookDao(db);
        await dao.insertBook(
          const LocalBook(
            id: 'book',
            title: 'Book',
            type: LocalBookType.pdf,
            version: 4,
            pdfDownloadVersion: 3,
          ),
        );
        await db.insert('pdf_positions', {
          'book_id': 'book',
          'page': 12,
          'page_count': 40,
          'updated_at': '2026-01-01',
        });
        await schema.upgrade(db, 16, 17);
        expect(await dao.getPdfPosition('book', revision: 3), 12);
        expect(await dao.getPdfPosition('book', revision: 4), 1);
        await dao.savePdfPosition('book', 2, revision: 4);
        expect(await dao.getPdfPosition('book', revision: 3), 12);
        expect(await dao.getPdfPosition('book', revision: 4), 2);
      } finally {
        await db.close();
      }
    },
  );
}
