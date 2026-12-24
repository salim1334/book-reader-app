import 'package:book_store/data/local/catalog_metadata_store.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/database_schema.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/models/remote_book.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'catalog pages preserve downloaded content and personal state',
    () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await DatabaseSchema().create(db, 17);
        final dao = BookDao(db);
        await dao.insertBook(
          const LocalBook(
            id: 'old',
            title: 'Old',
            type: LocalBookType.pdf,
            version: 2,
            coverUrl: '/local/cover.jpg',
            localPdfPath: '/local/book.pdf',
            pdfDownloadVersion: 2,
            isFavorite: true,
          ),
        );
        final notices = <bool>[];
        final store = CatalogMetadataStore(
          dao,
          (_, update) async => notices.add(update),
        );
        await store.savePage([
          const RemoteBook(
            id: 'old',
            title: 'Updated',
            type: 'PDF',
            version: 3,
            author: RemoteAuthor(id: 'a', name: 'Scholar'),
            coverImage: '/uploads/cover.jpg',
          ),
          const RemoteBook(
            id: 'new',
            title: 'New',
            type: 'TEXT',
            version: 1,
            author: RemoteAuthor(id: 'a', name: 'Scholar'),
          ),
        ]);
        final old = (await dao.getBook('old'))!;
        expect(old.title, 'Updated');
        expect(old.coverUrl, '/local/cover.jpg');
        expect(old.localPdfPath, '/local/book.pdf');
        expect(old.pdfDownloadVersion, 2);
        expect(old.isFavorite, isTrue);
        expect(old.version, 2);
        expect((await dao.getBook('new'))!.title, 'New');
        expect(notices, [true, false]);
      } finally {
        await db.close();
      }
    },
  );
}
