part of 'book_dao.dart';

mixin _FavoriteStore on _DatabaseAccess {
  Future<bool> isBookFavorite(String bookId) async {
    final rows = await _db.query(
      DbTables.localBooks,
      columns: ['is_favorite'],
      where: 'id = ?',
      whereArgs: [bookId],
      limit: 1,
    );
    return (rows.isEmpty ? null : rows.first['is_favorite'] as num?)?.toInt() ==
        1;
  }

  Future<void> setBookFavorite(String bookId, bool favorite) async {
    await _db.update(
      DbTables.localBooks,
      {'is_favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  Future<bool> isChapterFavorite(String chapterId) async {
    final rows = await _db.query(
      DbTables.localChapters,
      columns: ['is_favorite'],
      where: 'id = ?',
      whereArgs: [chapterId],
      limit: 1,
    );
    return (rows.isEmpty ? null : rows.first['is_favorite'] as num?)?.toInt() ==
        1;
  }

  Future<void> setChapterFavorite(String chapterId, bool favorite) async {
    await _db.update(
      DbTables.localChapters,
      {'is_favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [chapterId],
    );
  }

  Future<List<LocalBook>> getFavoriteBooks() async {
    final rows = await _db.query(
      DbTables.localBooks,
      where: 'is_favorite = 1',
      orderBy: 'id ASC',
    );
    return rows.map((e) => LocalBook.fromDb(e)).toList();
  }

  Future<List<LocalChapter>> getFavoriteChapters({String? bookId}) async {
    String? where;
    List<Object?>? whereArgs;
    if (bookId != null) {
      where = 'is_favorite = 1 AND book_id = ?';
      whereArgs = [bookId];
    } else {
      where = 'is_favorite = 1';
    }
    final rows = await _db.query(
      DbTables.localChapters,
      where: where,
      whereArgs: whereArgs,
      orderBy: 'book_id ASC, sort_order ASC',
    );
    return rows.map((e) => LocalChapter.fromDb(e)).toList();
  }

  Future<bool> isPageFavorite({
    required String bookId,
    required String chapterId,
    required int pageIndex,
  }) async {
    final rows = await _db.query(
      DbTables.favoritePages,
      where: 'book_id = ? AND chapter_id = ? AND page_index = ?',
      whereArgs: [bookId, chapterId, pageIndex],
      limit: 1,
    );

    return rows.isNotEmpty;
  }

  Future<void> setPageFavorite({
    required String bookId,
    required String chapterId,
    required int pageIndex,
    required bool favorite,
  }) async {
    if (!favorite) {
      await _db.delete(
        DbTables.favoritePages,
        where: 'book_id = ? AND chapter_id = ? AND page_index = ?',
        whereArgs: [bookId, chapterId, pageIndex],
      );
      return;
    }
    await _db.insert(DbTables.favoritePages, {
      'book_id': bookId,
      'chapter_id': chapterId,
      'page_index': pageIndex,
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<Map<String, Object?>>> getFavoritePages({String? bookId}) async {
    final where = bookId == null ? '' : 'WHERE fp.book_id = ?';
    final args = bookId == null ? <Object?>[] : <Object?>[bookId];
    return _db.rawQuery('''
      SELECT fp.*, b.title as book_title, c.title as chapter_title
      FROM ${DbTables.favoritePages} fp
      JOIN ${DbTables.localBooks} b ON fp.book_id = b.id
      JOIN ${DbTables.localChapters} c ON fp.chapter_id = c.id
      $where
      ORDER BY fp.created_at DESC
    ''', args);
  }
}
