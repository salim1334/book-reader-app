import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/tables.dart';
import 'package:sqflite/sqflite.dart';

part 'audio_position_store.dart';
part 'favorite_store.dart';
part 'reading_store.dart';
part 'download_queue_store.dart';

abstract class _DatabaseAccess {
  Database get _db;
}

/// Offline local DAO for the template schema.
class BookDao extends _DatabaseAccess
    with
        _AudioPositionStore,
        _FavoriteStore,
        _ReadingStore,
        _DownloadQueueStore {
  BookDao(this._db);

  @override
  final Database _db;

  Future<String?> getAppValue(String key) async {
    final rows = await _db.query(
      DbTables.appSettings,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setAppValue(String key, String value) async {
    await _db.insert(DbTables.appSettings, {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Set<String>> getPausedDownloads() async {
    final rows = await _db.query(
      DbTables.appSettings,
      columns: ['key'],
      where: 'key GLOB ?',
      whereArgs: ['download_paused:*'],
    );
    return {
      for (final row in rows)
        (row['key'] as String).substring('download_paused:'.length),
    };
  }

  Future<void> setDownloadPaused(String id, bool paused) async {
    final key = 'download_paused:$id';
    if (paused) {
      await _db.insert(DbTables.appSettings, {
        'key': key,
        'value': '1',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await _db.delete(
        DbTables.appSettings,
        where: 'key = ?',
        whereArgs: [key],
      );
    }
  }

  Future<int> _pdfRevision(DatabaseExecutor db, String bookId) async {
    final rows = await db.query(
      DbTables.localBooks,
      columns: ['pdf_download_version', 'version'],
      where: 'id = ?',
      whereArgs: [bookId],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['pdf_download_version'] as num?)?.toInt() ??
        (rows.first['version'] as num?)?.toInt() ??
        0;
  }

  Future<int> getPdfPosition(String bookId, {int? revision}) async =>
      (await getPdfReadingInfo(bookId, revision: revision))?.page ?? 1;

  Future<({int page, int? totalPages})?> getPdfReadingInfo(
    String bookId, {
    int? revision,
  }) async {
    final resolved = revision ?? await _pdfRevision(_db, bookId);
    final rows = await _db.query(
      DbTables.pdfPositions,
      columns: ['page', 'page_count'],
      where: 'book_id = ? AND pdf_revision = ?',
      whereArgs: [bookId, resolved],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (
      page: (rows.first['page'] as num).toInt(),
      totalPages: (rows.first['page_count'] as num?)?.toInt(),
    );
  }

  Future<void> savePdfPosition(
    String bookId,
    int page, {
    int? pageCount,
    int? revision,
  }) async {
    if (page < 1 || (revision != null && revision < 0)) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction((txn) async {
      final activeRevision = await _pdfRevision(txn, bookId);
      final savedRevision = revision ?? activeRevision;
      await txn.insert(DbTables.pdfPositions, {
        'book_id': bookId,
        'pdf_revision': savedRevision,
        'page': page,
        if (pageCount != null && pageCount > 0) 'page_count': pageCount,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      // An older open reader must not replace the active revision's history.
      if (savedRevision == activeRevision) {
        await txn.insert(DbTables.readingHistory, {
          'book_id': bookId,
          'chapter_id': null,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<LocalPdfAudioPart>> getPdfAudioParts(String bookId) async {
    final rows = await _db.query(
      DbTables.pdfAudioParts,
      where: 'book_id = ?',
      whereArgs: [bookId],
      orderBy: 'sort_order ASC, part_id ASC',
    );
    return rows
        .map(
          (row) => LocalPdfAudioPart(
            id: row['part_id'] as String,
            title: row['title'] as String,
            filePath: row['file_path'] as String,
            version: (row['recording_version'] as num).toInt(),
            order: (row['sort_order'] as num).toInt(),
          ),
        )
        .toList();
  }

  Future<void> savePdfDownload(
    String bookId,
    String path,
    int version,
    List<LocalPdfAudioPart> parts,
  ) async {
    await _db.transaction((txn) async {
      await txn.update(
        DbTables.localBooks,
        {'pdf_local_path': path, 'pdf_download_version': version},
        where: 'id = ?',
        whereArgs: [bookId],
      );
      await txn.delete(
        DbTables.pdfAudioParts,
        where: 'book_id = ?',
        whereArgs: [bookId],
      );
      for (final part in parts) {
        await txn.insert(DbTables.pdfAudioParts, {
          'book_id': bookId,
          'part_id': part.id,
          'recording_version': part.version,
          'title': part.title,
          'file_path': part.filePath,
          'sort_order': part.order,
        });
      }
    });
  }

  Future<bool> hasContent() async {
    final result = await _db.rawQuery(
      'SELECT COUNT(*) as c FROM ${DbTables.localBooks}',
    );
    return (result.first['c'] as int) > 0;
  }

  Future<void> fillMissingScholarName(String bookId, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await _db.update(
      DbTables.localBooks,
      {'scholar_name': trimmed},
      where: "id = ? AND (scholar_name IS NULL OR TRIM(scholar_name) = '')",
      whereArgs: [bookId],
    );
  }

  /// Remove downloaded files' references while retaining personal state.
  Future<void> clearBookContent({String? bookId}) async {
    await _db.transaction((txn) async {
      final chapterFilter = bookId == null
          ? null
          : 'chapter_id IN (SELECT id FROM ${DbTables.localChapters} WHERE book_id = ?)';
      final args = bookId == null ? null : <Object?>[bookId];
      await txn.delete(
        DbTables.downloadedAssets,
        where: chapterFilter,
        whereArgs: args,
      );
      await txn.delete(
        DbTables.downloadQueue,
        where: bookId == null ? null : 'book_id = ?',
        whereArgs: args,
      );
      await txn.delete(
        DbTables.pdfAudioParts,
        where: bookId == null ? null : 'book_id = ?',
        whereArgs: args,
      );
      await txn.update(
        DbTables.localBooks,
        {
          'pdf_local_path': null,
          'pdf_download_version': null,
          'cover_url': null,
        },
        where: bookId == null ? null : 'id = ?',
        whereArgs: args,
      );
      await txn.update(
        DbTables.localChapters,
        {
          'is_downloaded': 0,
          'content_text': null,
          'content_segments_json': null,
        },
        where: bookId == null ? null : 'book_id = ?',
        whereArgs: args,
      );
      if (bookId == null) await txn.delete(DbTables.syncVersions);
    });
  }

  Future<void> deleteBook(String bookId) async {
    // Foreign keys are enabled, so deleting the book cascades to chapters,
    // bookmarks, reading progress, downloaded assets, and queue entries.
    await _db.delete(DbTables.localBooks, where: 'id = ?', whereArgs: [bookId]);
  }

  Future<void> insertBooksAndChapters({
    required LocalBook book,
    required List<LocalChapter> chapters,
  }) async {
    final existingBook = await _db.query(
      DbTables.localBooks,
      columns: ['is_favorite'],
      where: 'id = ?',
      whereArgs: [book.id],
      limit: 1,
    );
    final isBookFavorite = existingBook.isEmpty
        ? book.isFavorite
        : (existingBook.first['is_favorite'] as num?)?.toInt() == 1;
    final bookValues = Map<String, Object?>.from(book.toDb());
    bookValues['is_favorite'] = isBookFavorite ? 1 : 0;

    final batch = _db.batch();
    batch.insert(
      DbTables.localBooks,
      bookValues,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (existingBook.isNotEmpty) {
      final metadata = Map<String, Object?>.from(bookValues)
        ..remove('id')
        ..remove('is_favorite')
        ..remove('pdf_local_path')
        ..remove('pdf_download_version');
      batch.update(
        DbTables.localBooks,
        metadata,
        where: 'id = ?',
        whereArgs: [book.id],
      );
    }
    for (final ch in chapters) {
      final existingChapter = await _db.query(
        DbTables.localChapters,
        columns: ['is_favorite', 'is_downloaded'],
        where: 'id = ?',
        whereArgs: [ch.id],
        limit: 1,
      );
      final isChapterFavorite = existingChapter.isEmpty
          ? ch.isFavorite
          : (existingChapter.first['is_favorite'] as num?)?.toInt() == 1;
      final isChapterDownloaded = existingChapter.isEmpty
          ? ch.isDownloaded
          : (existingChapter.first['is_downloaded'] as num?)?.toInt() == 1;
      final chapterValues = Map<String, Object?>.from(ch.toDb());
      chapterValues['is_favorite'] = isChapterFavorite ? 1 : 0;
      chapterValues['is_downloaded'] = isChapterDownloaded ? 1 : 0;
      batch.insert(
        DbTables.localChapters,
        chapterValues,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      if (existingChapter.isNotEmpty) {
        final metadata = Map<String, Object?>.from(chapterValues)
          ..remove('id')
          ..remove('is_favorite')
          ..remove('is_downloaded')
          ..remove('content_text')
          ..remove('content_segments_json')
          ..remove('text_blocks_json');
        batch.update(
          DbTables.localChapters,
          metadata,
          where: 'id = ?',
          whereArgs: [ch.id],
        );
      }
    }
    await batch.commit(noResult: true);
  }

  Future<void> insertChapter(LocalChapter chapter) async {
    final existing = await _db.query(
      DbTables.localChapters,
      columns: ['is_favorite', 'is_downloaded'],
      where: 'id = ?',
      whereArgs: [chapter.id],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await updateChapterMetadata(chapter);
      return;
    }
    final isFavorite = existing.isEmpty
        ? chapter.isFavorite
        : (existing.first['is_favorite'] as num?)?.toInt() == 1;
    final isDownloaded = existing.isEmpty
        ? chapter.isDownloaded
        : (existing.first['is_downloaded'] as num?)?.toInt() == 1;
    final values = Map<String, Object?>.from(chapter.toDb());
    values['is_favorite'] = isFavorite ? 1 : 0;
    values['is_downloaded'] = isDownloaded ? 1 : 0;
    await _db.insert(
      DbTables.localChapters,
      values,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> updateBookCover(String bookId, String coverUrl) async {
    await _db.update(
      DbTables.localBooks,
      {'cover_url': coverUrl},
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  Future<void> insertBook(LocalBook book) async {
    final existing = await _db.query(
      DbTables.localBooks,
      columns: ['is_favorite'],
      where: 'id = ?',
      whereArgs: [book.id],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await updateBookMetadata(book);
      return;
    }
    final isFavorite = existing.isEmpty
        ? book.isFavorite
        : (existing.first['is_favorite'] as num?)?.toInt() == 1;
    final values = Map<String, Object?>.from(book.toDb());
    values['is_favorite'] = isFavorite ? 1 : 0;
    await _db.insert(
      DbTables.localBooks,
      values,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> updateBookMetadata(LocalBook book) async {
    await _db.update(
      DbTables.localBooks,
      {
        'title': book.title,
        'description': book.description,
        'cover_url': book.coverUrl,
        'pdf_path': book.pdfPath,
        'chapter_count': book.chapterCount,
        'category_name': book.categoryName,
        'author_name': book.authorName,
        'scholar_name': book.scholarName,
        'book_type': book.type.dbValue,
        'swipe_direction': book.swipeDirection.dbValue,
        'version': book.version,
      },
      where: 'id = ?',
      whereArgs: [book.id],
    );
  }

  Future<void> updateBookInfo(LocalBook book) async {
    await _db.update(
      DbTables.localBooks,
      {
        'title': book.title,
        'description': book.description,
        'cover_url': book.coverUrl,
        'pdf_path': book.pdfPath,
        'chapter_count': book.chapterCount,
        'category_name': book.categoryName,
        'author_name': book.authorName,
        'scholar_name': book.scholarName,
        'book_type': book.type.dbValue,
        'swipe_direction': book.swipeDirection.dbValue,
      },
      where: 'id = ?',
      whereArgs: [book.id],
    );
  }

  /// Commit a catalog page in one platform batch. Existing content paths,
  /// versions and personal flags are owned by the download and user stores.
  Future<void> saveCatalogPage(
    List<LocalBook> books,
    Set<String> existing,
  ) async {
    if (books.isEmpty) return;
    final batch = _db.batch();
    for (final book in books) {
      if (existing.contains(book.id)) {
        batch.update(
          DbTables.localBooks,
          {
            'title': book.title,
            'description': book.description,
            'cover_url': book.coverUrl,
            'pdf_path': book.pdfPath,
            'chapter_count': book.chapterCount,
            'category_name': book.categoryName,
            'author_name': book.authorName,
            'scholar_name': book.scholarName,
            'book_type': book.type.dbValue,
            'swipe_direction': book.swipeDirection.dbValue,
          },
          where: 'id = ?',
          whereArgs: [book.id],
        );
      } else {
        batch.insert(
          DbTables.localBooks,
          book.toDb(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateBookVersion(String bookId, int version) async {
    await _db.update(
      DbTables.localBooks,
      {'version': version},
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  Future<void> updateChapterMetadata(LocalChapter chapter) async {
    await _db.update(
      DbTables.localChapters,
      {
        'title': chapter.title,
        'description': chapter.description,
        'sort_order': chapter.sortOrder,
        'version': chapter.version,
      },
      where: 'id = ?',
      whereArgs: [chapter.id],
    );
  }

  Future<void> updateChapterInfo(LocalChapter chapter) async {
    await _db.update(
      DbTables.localChapters,
      {
        'title': chapter.title,
        'description': chapter.description,
        'sort_order': chapter.sortOrder,
      },
      where: 'id = ?',
      whereArgs: [chapter.id],
    );
  }

  Future<void> updateChapterContent(
    String chapterId, {
    String? contentText,
    String? contentSegmentsJson,
    String? textBlocksJson,
    bool? isDownloaded,
  }) async {
    final values = <String, Object?>{
      'content_text': contentText,
      'content_segments_json': contentSegmentsJson,
      'text_blocks_json': textBlocksJson,
      if (isDownloaded != null) 'is_downloaded': isDownloaded ? 1 : 0,
    }..removeWhere((_, v) => v == null);
    await _db.update(
      DbTables.localChapters,
      values,
      where: 'id = ?',
      whereArgs: [chapterId],
    );
  }

  Future<void> saveTextBlocks(String chapterId, String blocksJson) async {
    await _db.update(DbTables.localChapters, {'text_blocks_json': blocksJson},
      where: 'id = ?', whereArgs: [chapterId]);
  }

  Future<void> markChapterDownloaded(String chapterId, bool downloaded) async {
    await _db.update(
      DbTables.localChapters,
      {'is_downloaded': downloaded ? 1 : 0},
      where: 'id = ?',
      whereArgs: [chapterId],
    );
  }

  Future<List<LocalBook>> getBooks() async {
    final rows = await _db.query(DbTables.localBooks, orderBy: 'id ASC');
    return rows.map((e) => LocalBook.fromDb(e)).toList();
  }

  /// Browse in stable ID order without loading the entire catalog.
  Future<List<LocalBook>> getBooksPage({
    String? after,
    String? query,
    LocalBookType? type,
    String? category,
    bool downloadedOnly = false,
    int limit = 40,
  }) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (after != null) {
      clauses.add('b.id > ?');
      args.add(after);
    }
    if (query != null && query.isNotEmpty) {
      clauses.add("b.title LIKE ? ESCAPE '\\'");
      final escaped = query
          .replaceAll('\\', '\\\\')
          .replaceAll('%', '\\%')
          .replaceAll('_', '\\_');
      args.add('%$escaped%');
    }
    if (type != null) {
      clauses.add('b.book_type = ?');
      args.add(type.dbValue);
    }
    if (category != null) {
      if (category.startsWith('catalog:')) {
        clauses.add('LOWER(TRIM(b.category_name)) = ?');
        args.add(category.substring(8));
      } else {
        clauses.add("(b.category_name IS NULL OR TRIM(b.category_name) = '')");
      }
    }
    if (downloadedOnly) {
      clauses.add("""((b.book_type = 'PDF' AND b.pdf_local_path IS NOT NULL)
        OR (b.book_type != 'PDF'
          AND EXISTS (SELECT 1 FROM ${DbTables.localChapters} c WHERE c.book_id = b.id)
          AND NOT EXISTS (SELECT 1 FROM ${DbTables.localChapters} c
            WHERE c.book_id = b.id AND c.is_downloaded = 0)))""");
    }
    final where = clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}';
    final rows = await _db.rawQuery(
      'SELECT b.* FROM ${DbTables.localBooks} b $where ORDER BY b.id ASC LIMIT ?',
      [...args, limit.clamp(1, 101)],
    );
    return rows.map(LocalBook.fromDb).toList();
  }

  Future<List<String?>> getCatalogCategories() async {
    final rows = await _db.rawQuery(
      'SELECT DISTINCT category_name FROM ${DbTables.localBooks} ORDER BY category_name COLLATE NOCASE',
    );
    return [for (final row in rows) row['category_name'] as String?];
  }

  /// One aggregate query for collection cards, including books without chapters.
  Future<Map<String, ({bool downloaded, double progress, bool favorite})>>
  getCatalogStats({Set<String>? ids}) async {
    if (ids != null && ids.isEmpty) return {};
    final values = ids?.toList();
    if (values != null && values.length > 500) {
      final result =
          <String, ({bool downloaded, double progress, bool favorite})>{};
      for (var i = 0; i < values.length; i += 500) {
        result.addAll(
          await getCatalogStats(ids: values.skip(i).take(500).toSet()),
        );
      }
      return result;
    }
    final filter = values == null
        ? ''
        : 'WHERE b.id IN (${List.filled(values.length, '?').join(',')})';
    final rows = await _db.rawQuery('''
      SELECT b.id, b.book_type, b.pdf_local_path, b.is_favorite,
        COUNT(c.id) AS chapters,
        SUM(CASE WHEN c.is_downloaded = 1 THEN 1 ELSE 0 END) AS downloaded,
        COALESCE(SUM(r.chapter_progress_percent), 0.0) AS progress
      FROM ${DbTables.localBooks} b
      LEFT JOIN ${DbTables.localChapters} c ON c.book_id = b.id
      LEFT JOIN ${DbTables.readingProgress} r
        ON r.book_id = b.id AND r.chapter_id = c.id
      $filter GROUP BY b.id
    ''', values ?? const []);
    return {
      for (final row in rows)
        row['id'] as String: (
          downloaded: row['book_type'] == 'PDF'
              ? row['pdf_local_path'] != null
              : (row['chapters'] as num) > 0 &&
                    row['downloaded'] == row['chapters'],
          progress: (row['chapters'] as num) > 0
              ? ((row['progress'] as num) / (row['chapters'] as num))
                    .clamp(0.0, 1.0)
                    .toDouble()
              : 0.0,
          favorite: row['is_favorite'] == 1,
        ),
    };
  }

  Future<LocalBook?> getBook(String id) async {
    final rows = await _db.query(
      DbTables.localBooks,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LocalBook.fromDb(rows.first);
  }

  Future<List<LocalBook>> getBooksByIds(Set<String> ids) async {
    final result = <LocalBook>[];
    final values = ids.toList();
    // Stay below SQLite's variable limit on older Android versions.
    for (var start = 0; start < values.length; start += 500) {
      final batch = values.skip(start).take(500).toList();
      final placeholders = List.filled(batch.length, '?').join(',');
      final rows = await _db.query(
        DbTables.localBooks,
        where: 'id IN ($placeholders)',
        whereArgs: batch,
      );
      result.addAll(rows.map(LocalBook.fromDb));
    }
    return result;
  }

  /// Counts all chapters in one query for download lists.
  Future<Map<String, ({int total, int downloaded})>> getChapterCounts() async {
    final rows = await _db.rawQuery('''
        SELECT book_id, COUNT(*) AS total, SUM(is_downloaded) AS downloaded
        FROM ${DbTables.localChapters} GROUP BY book_id
    ''');
    return {
      for (final row in rows)
        row['book_id'] as String: (
          total: (row['total'] as num).toInt(),
          downloaded: (row['downloaded'] as num?)?.toInt() ?? 0,
        ),
    };
  }

  Future<List<LocalChapter>> getChaptersByIds(Set<String> ids) async {
    final result = <LocalChapter>[];
    final values = ids.toList();
    for (var start = 0; start < values.length; start += 500) {
      final batch = values.skip(start).take(500).toList();
      final placeholders = List.filled(batch.length, '?').join(',');
      final rows = await _db.query(
        DbTables.localChapters,
        where: 'id IN ($placeholders)',
        whereArgs: batch,
      );
      result.addAll(rows.map(LocalChapter.fromDb));
    }
    return result;
  }

  Future<List<LocalChapter>> getChapters(String bookId) async {
    final rows = await _db.query(
      DbTables.localChapters,
      where: 'book_id = ?',
      whereArgs: [bookId],
      orderBy: 'sort_order ASC',
    );
    return rows.map((e) => LocalChapter.fromDb(e)).toList();
  }

  Future<LocalChapter?> getChapter(String id) async {
    final rows = await _db.query(
      DbTables.localChapters,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LocalChapter.fromDb(rows.first);
  }

  Future<List<LocalBook>> searchBooks(String query) async {
    final pattern = '%$query%';
    final rows = await _db.query(
      DbTables.localBooks,
      where: 'title LIKE ?',
      whereArgs: [pattern],
      orderBy: 'id ASC',
    );
    return rows.map((e) => LocalBook.fromDb(e)).toList();
  }

  Future<List<LocalChapter>> searchChapters(String query) async {
    final pattern = '%$query%';
    final rows = await _db.query(
      DbTables.localChapters,
      where: 'title LIKE ?',
      whereArgs: [pattern],
      orderBy: 'book_id ASC, sort_order ASC',
    );
    return rows.map((e) => LocalChapter.fromDb(e)).toList();
  }

  Future<int> countBooks() async {
    final r = await _db.rawQuery(
      'SELECT COUNT(*) as c FROM ${DbTables.localBooks}',
    );
    return r.first['c'] as int;
  }

  Future<int> countChapters() async {
    final r = await _db.rawQuery(
      'SELECT COUNT(*) as c FROM ${DbTables.localChapters}',
    );
    return r.first['c'] as int;
  }

  Future<void> insertDownloadedAsset({
    required String chapterId,
    required String assetType,
    required String filePath,
    int? sortOrder,
    double? audioStartTime,
    double? audioEndTime,
    String? audioPartId,
    int? recordingVersion,
  }) async {
    await _db.insert(DbTables.downloadedAssets, {
      'chapter_id': chapterId,
      'asset_type': assetType,
      'sort_order': sortOrder,
      'file_path': filePath,
      'audio_start_time': audioStartTime,
      'audio_end_time': audioEndTime,
      'audio_part_id': audioPartId,
      'recording_version': recordingVersion,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, Object?>>> getDownloadedAssets(
    String chapterId, {
    String? assetType,
  }) async {
    String? where;
    List<Object?>? whereArgs;
    if (assetType != null) {
      where = 'chapter_id = ? AND asset_type = ?';
      whereArgs = [chapterId, assetType];
    } else {
      where = 'chapter_id = ?';
      whereArgs = [chapterId];
    }
    return _db.query(
      DbTables.downloadedAssets,
      where: where,
      whereArgs: whereArgs,
      orderBy: 'sort_order ASC, id ASC',
    );
  }

  /// Audio for a book in reading order, without loading chapter text or images.
  Future<List<Map<String, Object?>>> getBookChapterAudioAssets(String bookId) =>
      _db.rawQuery('''
        SELECT a.*, c.title AS chapter_title, c.sort_order AS chapter_order,
          c.version AS chapter_version
        FROM ${DbTables.downloadedAssets} a
        JOIN ${DbTables.localChapters} c ON c.id = a.chapter_id
        WHERE c.book_id = ? AND c.is_downloaded = 1 AND a.asset_type = 'AUDIO'
        ORDER BY c.sort_order ASC, c.id ASC, a.sort_order ASC, a.id ASC
      ''', [bookId]);

  Future<void> deleteDownloadedAssets(
    String chapterId, {
    String? assetType,
    String? filePath,
  }) async {
    String? where;
    List<Object?>? whereArgs;
    if (assetType != null) {
      where = 'chapter_id = ? AND asset_type = ?';
      whereArgs = [chapterId, assetType];
    } else {
      where = 'chapter_id = ?';
      whereArgs = [chapterId];
    }
    if (filePath != null) {
      where = '$where AND file_path = ?';
      whereArgs.add(filePath);
    }
    await _db.delete(
      DbTables.downloadedAssets,
      where: where,
      whereArgs: whereArgs,
    );
  }
}
