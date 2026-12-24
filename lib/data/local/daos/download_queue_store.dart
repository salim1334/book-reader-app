part of 'book_dao.dart';

mixin _DownloadQueueStore on _DatabaseAccess {
  Future<void> insertQueueItem({
    required String chapterId,
    required String bookId,
    required String status,
    double progress = 0.0,
    int retryCount = 0,
  }) async {
    await _db.insert(DbTables.downloadQueue, {
      'chapter_id': chapterId,
      'book_id': bookId,
      'status': status,
      'progress': progress,
      'retry_count': retryCount,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateQueueStatus({
    required String chapterId,
    required String status,
    double? progress,
    int? retryCount,
  }) async {
    final values = <String, Object?>{
      'status': status,
      'progress': progress,
      'retry_count': retryCount,
    }..removeWhere((_, v) => v == null);
    await _db.update(
      DbTables.downloadQueue,
      values,
      where: 'chapter_id = ?',
      whereArgs: [chapterId],
    );
  }

  Future<void> incrementRetryCount(String chapterId) async {
    await _db.rawUpdate(
      'UPDATE ${DbTables.downloadQueue} SET retry_count = retry_count + 1 WHERE chapter_id = ?',
      [chapterId],
    );
  }

  Future<Map<String, Object?>?> getQueueItem(String chapterId) async {
    final rows = await _db.query(
      DbTables.downloadQueue,
      where: 'chapter_id = ?',
      whereArgs: [chapterId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<List<Map<String, Object?>>> getQueue({
    String? status,
    String? bookId,
  }) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (status != null) {
      clauses.add('status = ?');
      args.add(status);
    }
    if (bookId != null) {
      clauses.add('book_id = ?');
      args.add(bookId);
    }
    return _db.query(
      DbTables.downloadQueue,
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : args,
      orderBy: 'chapter_id ASC',
    );
  }

  Future<void> deleteBookQueue(String bookId) async {
    await _db.delete(
      DbTables.downloadQueue,
      where: 'book_id = ?',
      whereArgs: [bookId],
    );
  }

  Future<void> deleteQueueItem(String chapterId) async {
    await _db.delete(
      DbTables.downloadQueue,
      where: 'chapter_id = ?',
      whereArgs: [chapterId],
    );
  }
}
