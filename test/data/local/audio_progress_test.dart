import 'dart:io';

import 'package:book_store/core/services/audio_player_service.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'parts and recording versions retain independent positions after reopening',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'audio-progress-',
      );
      final path = '${directory.path}/progress.db';
      var db = await databaseFactoryFfi.openDatabase(path);
      try {
        await db.execute('''
        CREATE TABLE audio_progress (
          part_id TEXT NOT NULL, recording_version INTEGER NOT NULL,
          position_ms INTEGER NOT NULL, updated_at TEXT NOT NULL,
          PRIMARY KEY (part_id, recording_version)
        )
      ''');
        var dao = BookDao(db);
        await dao.saveAudioPosition('part-1', 1, 90000);
        await dao.saveAudioPosition('part-2', 1, 15000);
        await dao.saveAudioPosition('part-1', 2, 3000);
        await db.close();
        db = await databaseFactoryFfi.openDatabase(path);
        dao = BookDao(db);
        expect(await dao.getAudioPosition('part-1', 1), 90000);
        expect(await dao.getAudioPosition('part-2', 1), 15000);
        expect(await dao.getAudioPosition('part-1', 2), 3000);
        expect(await dao.getAudioPosition('part-1', 3), isNull);
        await dao.saveAudioPosition('part-1', 1, 1000);
        expect(await dao.getAudioPosition('part-1', 1), 1000);
      } finally {
        if (db.isOpen) await db.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test('downloaded audio keeps the server part identity and version', () {
    const book = LocalBook(
      id: 'b',
      title: 'Book',
      type: LocalBookType.text,
      version: 1,
    );
    const chapter = LocalChapter(
      id: 'c',
      bookId: 'b',
      title: 'Chapter',
      sortOrder: 0,
      version: 1,
    );
    final items = audioItemsForChapter(
      [
        {'file_path': '/a.mp3', 'audio_part_id': 'a', 'recording_version': 2},
        {'file_path': '/b.mp3', 'audio_part_id': 'b', 'recording_version': 1},
      ],
      book,
      chapter,
    );
    expect(items.map((item) => item.partId), ['a', 'b']);
    expect(items.map((item) => item.recordingVersion), [2, 1]);
  });
}
