import 'package:book_store/data/local/database_schema.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/models/remote_book.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'PDF path maps from API JSON through SQLite and survives metadata updates',
    () async {
      final remote = RemoteBook.fromJson({
        'id': 'book1',
        'title': 'Book',
        'type': 'PDF',
        'pdfPath': '/uploads/books/book1/book.pdf',
        'version': 1,
      });
      final local = LocalBook(
        id: remote.id,
        title: remote.title,
        type: LocalBookTypeX.fromDb(remote.type),
        pdfPath: remote.pdfPath,
        version: remote.version,
      );
      expect(local.type, LocalBookType.pdf);
      expect(local.type.dbValue, 'PDF');
      expect(LocalBook.fromDb(local.toDb()).pdfPath, remote.pdfPath);

      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await DatabaseSchema().create(db, 16);
        final dao = BookDao(db);
        await dao.insertBook(local);
        expect((await dao.getBook('book1'))?.pdfPath, remote.pdfPath);
        final updated = LocalBook(
          id: 'book1',
          title: 'Book',
          type: LocalBookType.pdf,
          pdfPath: '/uploads/books/book1/new.pdf',
          version: 2,
        );
        await dao.updateBookInfo(updated);
        expect((await dao.getBook('book1'))?.pdfPath, updated.pdfPath);
        await dao.updateBookMetadata(updated);
        expect((await dao.getBook('book1'))?.version, 2);
      } finally {
        await db.close();
      }
    },
  );
}
