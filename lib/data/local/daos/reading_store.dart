part of 'book_dao.dart';

mixin _ReadingStore on _DatabaseAccess {
  Future<void> saveReadingProgress({
    required String bookId,
    required String chapterId,
    required int lastPositionMs,
    required int lastPageIndex,
    double chapterProgressPercent = 0.0,
  }) async {
    await _db.transaction((txn) async {
      final existing = await txn.query(
        DbTables.readingProgress,
        where: 'book_id = ? AND chapter_id = ?',
        whereArgs: [bookId, chapterId],
        limit: 1,
      );

      final current = existing.isEmpty ? null : existing.first;
      final storedProgress =
          (current?['chapter_progress_percent'] as num?)?.toDouble() ?? 0.0;
      final now = DateTime.now().toUtc().toIso8601String();

      await txn.insert(DbTables.readingProgress, {
        'book_id': bookId,
        'chapter_id': chapterId,
        'last_position_ms': lastPositionMs,
        'last_page_index': lastPageIndex,
        'last_scroll_fraction': chapterProgressPercent.clamp(0.0, 1.0),
        'chapter_progress_percent':
            chapterProgressPercent.clamp(0.0, 1.0) > storedProgress
            ? chapterProgressPercent.clamp(0.0, 1.0)
            : storedProgress,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert(DbTables.readingHistory, {
        'book_id': bookId,
        'chapter_id': chapterId,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<bool> hasReadingProgress() async {
    final rows = await _db.query(DbTables.readingProgress, limit: 1);
    return rows.isNotEmpty;
  }

  Future<Map<String, Object?>?> getLastReadingProgress() async {
    final rows = await _db.query(
      DbTables.readingProgress,
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<String?> getLastDownloadedChapterId(String bookId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT r.chapter_id
      FROM ${DbTables.readingProgress} r
      JOIN ${DbTables.localChapters} c
        ON c.id = r.chapter_id AND c.book_id = r.book_id
      WHERE r.book_id = ? AND c.is_downloaded = 1
      ORDER BY julianday(r.updated_at) DESC, r.chapter_id ASC
      LIMIT 1
    ''',
      [bookId],
    );
    return rows.isEmpty ? null : rows.first['chapter_id'] as String?;
  }

  Future<List<Map<String, Object?>>> getReadingHistory({
    int limit = 6,
    int offset = 0,
  }) async {
    return _db.rawQuery(
      '''
      SELECT b.*, h.chapter_id AS history_chapter_id,
        c.title AS history_chapter_title,
        r.last_page_index AS history_page_index,
        r.last_position_ms AS history_position_ms,
        r.last_scroll_fraction AS history_scroll_fraction,
        p.page AS history_pdf_page,
        h.updated_at AS history_updated_at,
        CASE WHEN h.chapter_id IS NULL THEN
          CASE WHEN p.page_count > 0 THEN MIN(1.0, p.page * 1.0 / p.page_count)
          ELSE NULL END
        ELSE (
          SELECT AVG(COALESCE(r2.chapter_progress_percent, 0.0))
          FROM ${DbTables.localChapters} c2
          LEFT JOIN ${DbTables.readingProgress} r2
            ON r2.book_id = c2.book_id AND r2.chapter_id = c2.id
          WHERE c2.book_id = h.book_id
        ) END AS history_progress
      FROM ${DbTables.readingHistory} h
      JOIN ${DbTables.localBooks} b ON b.id = h.book_id
      LEFT JOIN ${DbTables.localChapters} c ON c.id = h.chapter_id
      LEFT JOIN ${DbTables.readingProgress} r
        ON r.book_id = h.book_id AND r.chapter_id = h.chapter_id
      LEFT JOIN ${DbTables.pdfPositions} p ON p.book_id = h.book_id
        AND p.pdf_revision = COALESCE(b.pdf_download_version, b.version, 0)
      ORDER BY julianday(h.updated_at) DESC, h.book_id ASC LIMIT ? OFFSET ?
    ''',
      [limit.clamp(1, 100), offset < 0 ? 0 : offset],
    );
  }

  /// Remove the shortcut only; keep the book's saved reading position.
  Future<void> removeReadingHistory(String bookId) async {
    await _db.delete(
      DbTables.readingHistory,
      where: 'book_id = ?',
      whereArgs: [bookId],
    );
  }

  Future<Map<String, Object?>?> getReadingProgress({
    required String bookId,
    required String chapterId,
  }) async {
    final rows = await _db.query(
      DbTables.readingProgress,
      where: 'book_id = ? AND chapter_id = ?',
      whereArgs: [bookId, chapterId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<double> getBookProgressPercent(String bookId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(r.chapter_progress_percent), 0.0) / NULLIF(COUNT(c.id), 0) as book_progress
      FROM ${DbTables.localChapters} c
      LEFT JOIN ${DbTables.readingProgress} r ON c.id = r.chapter_id
      WHERE c.book_id = ?
    ''',
      [bookId],
    );
    return (rows.first['book_progress'] as num?)?.toDouble() ?? 0.0;
  }

  Future<Map<String, double>> getChaptersProgressPercent(String bookId) async {
    final rows = await _db.query(
      DbTables.readingProgress,
      columns: ['chapter_id', 'chapter_progress_percent'],
      where: 'book_id = ?',
      whereArgs: [bookId],
    );
    return {
      for (final row in rows)
        row['chapter_id']!.toString():
            (row['chapter_progress_percent'] as num?)?.toDouble() ?? 0.0,
    };
  }

  Future<void> clearReadingProgress() async {
    await _db.transaction((txn) async {
      await txn.delete(DbTables.readingHistory);
      await txn.delete(DbTables.readingProgress);
      await txn.delete(DbTables.pdfPositions);
    });
  }

  Future<bool> isBookmarked({
    required String bookId,
    required String chapterId,
  }) async {
    final rows = await _db.query(
      DbTables.bookmarks,
      where: 'book_id = ? AND chapter_id = ?',
      whereArgs: [bookId, chapterId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> toggleBookmark({
    required String bookId,
    required String chapterId,
  }) async {
    final exists = await isBookmarked(bookId: bookId, chapterId: chapterId);
    if (exists) {
      await _db.delete(
        DbTables.bookmarks,
        where: 'book_id = ? AND chapter_id = ?',
        whereArgs: [bookId, chapterId],
      );
    } else {
      await _db.insert(DbTables.bookmarks, {
        'book_id': bookId,
        'chapter_id': chapterId,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }
}
