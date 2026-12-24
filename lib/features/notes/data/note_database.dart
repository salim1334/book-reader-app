import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// No fallback to the catalog directory: it is included in device backups.
class NoteDatabase {
  NoteDatabase({Future<String> Function()? directory})
    : _directory = directory ?? _privateDirectory;
  final Future<String> Function() _directory;
  Database? _database;
  Future<Database>? _opening;
  static const _channel = MethodChannel(
    'com.alarmtech.sadatkemal/private_notes',
  );

  static Future<String> _privateDirectory() async {
    final path = await _channel.invokeMethod<String>('directory');
    if (path == null || path.isEmpty) {
      throw StateError('Private notes directory unavailable');
    }
    return path;
  }

  Future<Database> get database =>
      _opening ??= _open().catchError((Object error) {
        _opening = null;
        throw error;
      });

  Future<Database> _open() async {
    final directory = await _directory();
    final db = await openDatabase(
      p.join(directory, 'notes.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE notes (
          id TEXT PRIMARY KEY, body TEXT NOT NULL, book_id TEXT NOT NULL,
          book_title TEXT NOT NULL, kind TEXT NOT NULL, original_json TEXT NOT NULL,
          anchor_json TEXT, original_chapter_id TEXT, chapter_id TEXT, block_id TEXT, page INTEGER,
          revision INTEGER, search_text TEXT NOT NULL,
          created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL
        )''');
        await db.execute(
          'CREATE INDEX notes_updated ON notes(updated_at DESC, id)',
        );
        await db.execute('CREATE INDEX notes_book ON notes(book_id, kind)');
        await db.execute(
          'CREATE INDEX notes_original_chapter ON notes(book_id, original_chapter_id)',
        );
        await db.execute(
          'CREATE INDEX notes_anchor ON notes(book_id, chapter_id, block_id, page, revision)',
        );
      },
    );
    _database = db;
    return db;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
    _opening = null;
  }
}
