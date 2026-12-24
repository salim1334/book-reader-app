import 'dart:convert';
import 'dart:math';

import 'package:book_store/features/notes/data/note_database.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:get/get.dart';

class NotesRepository {
  NotesRepository(this._storage);
  final NoteDatabase _storage;
  final changes = 0.obs;

  String _id() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return [
      hex.substring(0, 8),
      hex.substring(8, 12),
      hex.substring(12, 16),
      hex.substring(16, 20),
      hex.substring(20),
    ].join('-');
  }

  Future<LocalNote> save({
    required String body,
    required NoteAnchor anchor,
    LocalNote? existing,
  }) async {
    final text = body.trim();
    if (text.isEmpty) throw ArgumentError('Note cannot be empty');
    final now = DateTime.now().toUtc();
    final note = LocalNote(
      id: existing?.id ?? _id(),
      body: text,
      original: existing?.original ?? anchor,
      anchor: existing == null ? anchor : existing.anchor,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    final db = await _storage.database;
    await db.transaction((txn) async {
      if (existing == null) {
        await txn.insert('notes', note.toRow());
      } else {
        final row = note.toRow();
        final count = await txn.update(
          'notes',
          {
            'body': row['body'],
            'search_text': row['search_text'],
            'updated_at': row['updated_at'],
          },
          where: 'id = ?',
          whereArgs: [note.id],
        );
        if (count != 1) throw StateError('Note no longer exists');
      }
    });
    changes.value++;
    return note;
  }

  Future<void> delete(String id) async {
    final db = await _storage.database;
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
    changes.value++;
  }

  Future<void> restore(LocalNote note) async {
    final db = await _storage.database;
    await db.insert('notes', note.toRow());
    changes.value++;
  }

  Future<LocalNote?> get(String id) async {
    final db = await _storage.database;
    final rows = await db.query(
      'notes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : LocalNote.fromRow(rows.single);
  }

  Future<List<LocalNote>> list({
    String query = '',
    String? bookId,
    NoteKind? kind,
    int limit = 40,
    int offset = 0,
    bool oldest = false,
  }) async {
    final db = await _storage.database;
    final clauses = <String>[];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      final escaped = query
          .trim()
          .toLowerCase()
          .replaceAll('!', '!!')
          .replaceAll('%', '!%')
          .replaceAll('_', '!_');
      clauses.add("search_text LIKE ? ESCAPE '!'");
      args.add('%$escaped%');
    }
    if (bookId != null) {
      clauses.add('book_id = ?');
      args.add(bookId);
    }
    if (kind != null) {
      clauses.add('kind = ?');
      args.add(kind.name);
    }
    final rows = await db.query(
      'notes',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args,
      orderBy: 'updated_at ${oldest ? 'ASC' : 'DESC'}, id ASC',
      limit: limit,
      offset: offset,
    );
    return rows.map(LocalNote.fromRow).toList();
  }

  Future<List<LocalNote>> forBook(String bookId) async {
    final db = await _storage.database;
    return (await db.query(
      'notes',
      where: 'book_id = ?',
      whereArgs: [bookId],
    )).map(LocalNote.fromRow).toList();
  }

  Future<List<LocalNote>> forChapter(String bookId, String chapterId) async {
    final db = await _storage.database;
    return (await db.query(
      'notes',
      where: 'book_id = ? AND original_chapter_id = ?',
      whereArgs: [bookId, chapterId],
    )).map(LocalNote.fromRow).toList();
  }

  Future<List<({String id, String title})>> books() async {
    final db = await _storage.database;
    final rows = await db.rawQuery(
      'SELECT book_id, book_title FROM notes GROUP BY book_id ORDER BY book_title COLLATE NOCASE',
    );
    return [
      for (final row in rows)
        (id: row['book_id'] as String, title: row['book_title'] as String),
    ];
  }

  Future<void> attach(LocalNote note, NoteAnchor? anchor) async {
    if (anchor != null &&
        (anchor.bookId != note.original.bookId ||
            anchor.kind != note.original.kind)) {
      throw ArgumentError('Invalid note attachment');
    }
    final db = await _storage.database;
    await db.update(
      'notes',
      {
        'anchor_json': anchor == null ? null : _encode(anchor),
        'chapter_id': anchor?.chapterId,
        'block_id': anchor?.blockId,
        'page': anchor?.page,
        'revision': anchor?.revision,
      },
      where: 'id = ?',
      whereArgs: [note.id],
    );
    changes.value++;
  }

  String _encode(NoteAnchor anchor) => jsonEncode(anchor.toJson());
}
