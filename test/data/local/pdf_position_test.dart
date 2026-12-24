import 'package:book_store/data/local/database_schema.dart';
import 'dart:io';

import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('PDF page survives reopening and audio part changes', () async {
    final directory = await Directory.systemTemp.createTemp('pdf-position-');
    final path = '${directory.path}/reader.db';
    var db = await databaseFactoryFfi.openDatabase(path);
    try {
      await DatabaseSchema().create(db, 16);
      final dao = BookDao(db);
      expect(await dao.getPdfPosition('book-1'), 1);
      await dao.savePdfPosition('book-1', 12);
      await dao.saveAudioPosition('part-1', 1, 90000);
      await dao.saveAudioPosition('part-2', 1, 15000);
      expect(await dao.getPdfPosition('book-1'), 12);
      await db.close();
      db = await databaseFactoryFfi.openDatabase(path);
      final reopened = BookDao(db);
      expect(await reopened.getPdfPosition('book-1'), 12);
      expect(await reopened.getPdfPosition('book-2'), 1);
      await reopened.savePdfPosition('book-1', 3);
      expect(await reopened.getPdfPosition('book-1'), 3);
      expect(await reopened.getAudioPosition('part-1', 1), 90000);
    } finally {
      if (db.isOpen) await db.close();
      await directory.delete(recursive: true);
    }
  });

  test('downloaded PDF and parts survive book metadata refresh', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    try {
      await DatabaseSchema().create(db, 16);
      final dao = BookDao(db);
      const book = LocalBook(
        id: 'b',
        title: 'Book',
        type: LocalBookType.pdf,
        version: 1,
      );
      await dao.insertBook(book);
      await dao.savePdfDownload('b', '/local/book.pdf', 1, const [
        LocalPdfAudioPart(
          id: 'p',
          title: 'Part',
          filePath: '/local/p.mp3',
          version: 1,
          order: 0,
        ),
      ]);
      await dao.updateBookInfo(book);
      expect((await dao.getBook('b'))?.localPdfPath, '/local/book.pdf');
      expect((await dao.getPdfAudioParts('b')).single.id, 'p');
    } finally {
      await db.close();
    }
  });
}
