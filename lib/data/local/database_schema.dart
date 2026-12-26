import 'package:sqflite/sqflite.dart';
import 'package:book_store/data/local/tables.dart';
import 'package:book_store/features/catalog/domain/book_category.dart';

/// Owns the schema and ordered migrations for the local database.
class DatabaseSchema {
  Future<void> create(Database db, int version) async {
    await _createSettingsTables(db);
    await _createContentTables(db);
    await _createUserAndSyncTables(db);
    await _createCategoryTable(db);
  }

  Future<void> upgrade(Database db, int oldVersion, int newVersion) async {
    // Production-friendly migration: create missing tables, add missing columns,
    // and create indexes without dropping existing data.
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      await _migrateToVersion(db, version);
    }
  }

  Future<void> _migrateToVersion(Database db, int version) async {
    if (version == 20) {
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'is_complete',
        'INTEGER NOT NULL DEFAULT 0',
      );
      return;
    }
    if (version == 19) {
      await _addColumnIfMissing(db, DbTables.localBooks, 'category_id', 'TEXT');
      await _createCategoryTable(db);
      return;
    }
    if (version == 18) {
      await _addColumnIfMissing(
        db,
        DbTables.localChapters,
        'text_blocks_json',
        'TEXT',
      );
      return;
    }
    if (version == 17) {
      // Preserve the installed PDF position under its revision.
      await db.execute(
        'ALTER TABLE ${DbTables.pdfPositions} RENAME TO pdf_positions_v16',
      );
      await _createPdfTables(db);
      await db.execute('''
        INSERT INTO ${DbTables.pdfPositions} (book_id, pdf_revision, page, page_count, updated_at)
        SELECT p.book_id, COALESCE(b.pdf_download_version, b.version, 0),
          p.page, p.page_count, p.updated_at
        FROM pdf_positions_v16 p LEFT JOIN ${DbTables.localBooks} b ON b.id = p.book_id
      ''');
      await db.execute('DROP TABLE pdf_positions_v16');
      return;
    }
    if (version == 16) {
      await _addColumnIfMissing(
        db,
        DbTables.pdfPositions,
        'page_count',
        'INTEGER',
      );
      await _addColumnIfMissing(
        db,
        DbTables.readingProgress,
        'last_scroll_fraction',
        'REAL',
      );
      await db.execute('''
        UPDATE ${DbTables.readingProgress}
        SET last_scroll_fraction = chapter_progress_percent
        WHERE last_scroll_fraction IS NULL
      ''');
      await _createReadingHistoryTable(db);
      // Keep the most recent position for each book, including PDF books.
      await db.execute('''
        INSERT OR REPLACE INTO ${DbTables.readingHistory}
          (book_id, chapter_id, updated_at)
        SELECT book_id, chapter_id, updated_at FROM (
          SELECT book_id, chapter_id, updated_at FROM ${DbTables.readingProgress}
          UNION ALL
          SELECT book_id, NULL AS chapter_id, updated_at FROM ${DbTables.pdfPositions}
        ) ORDER BY julianday(updated_at) ASC
      ''');
      return;
    }
    if (version == 15) {
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'scholar_name',
        'TEXT',
      );
      return;
    }
    if (version == 14) {
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'chapter_count',
        'INTEGER',
      );
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'category_name',
        'TEXT',
      );
      await _addColumnIfMissing(db, DbTables.localBooks, 'author_name', 'TEXT');
      // Seed from cached chapter metadata. Catalog sync replaces this with
      // the authoritative count when it becomes available.
      await db.execute('''
        UPDATE ${DbTables.localBooks}
        SET chapter_count = (
          SELECT COUNT(*) FROM ${DbTables.localChapters}
          WHERE book_id = ${DbTables.localBooks}.id
        )
        WHERE EXISTS (
          SELECT 1 FROM ${DbTables.localChapters}
          WHERE book_id = ${DbTables.localBooks}.id
        )
      ''');
      return;
    }
    if (version == 13) {
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'pdf_local_path',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'pdf_download_version',
        'INTEGER',
      );
      await _createPdfTables(db);
      return;
    }
    if (version == 12) {
      await _addColumnIfMissing(db, DbTables.localBooks, 'pdf_path', 'TEXT');
      return;
    }
    if (version == 5) {
      await _migrateLegacyIds(db);
      return;
    }

    if (version == 6) {
      // v6: add chapter description and download tracking for partial content
      await _addColumnIfMissing(
        db,
        DbTables.localChapters,
        'description',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        DbTables.localChapters,
        'is_downloaded',
        'INTEGER NOT NULL DEFAULT 0',
      );
      return;
    }

    if (version == 7) {
      // v7: add book-level swipe direction for image-type readers
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'swipe_direction',
        "TEXT NOT NULL DEFAULT 'RTL'",
      );
      return;
    }

    if (version == 8) {
      // v8: reading_progress now tracks every book/chapter combination.
      // The old PK was book_id only; we need a composite PK and a progress column.
      const oldName = 'reading_progress_old';
      await _dropTableIfExists(db, oldName);
      await db.execute(
        'ALTER TABLE ${DbTables.readingProgress} RENAME TO $oldName',
      );
      await _createUserAndSyncTables(db);
      await db.execute('''
        INSERT INTO ${DbTables.readingProgress}
          (book_id, chapter_id, last_position_ms, last_page_index, chapter_progress_percent, updated_at)
        SELECT
          book_id, chapter_id, last_position_ms, last_page_index, 0.0, updated_at
        FROM $oldName
      ''');
      await _dropTableIfExists(db, oldName);
      return;
    }

    if (version == 9) {
      // v9: downloaded assets now store per-page audio timing for image books.
      await _addColumnIfMissing(
        db,
        DbTables.downloadedAssets,
        'audio_start_time',
        'REAL',
      );
      await _addColumnIfMissing(
        db,
        DbTables.downloadedAssets,
        'audio_end_time',
        'REAL',
      );
      return;
    }

    if (version == 10) {
      // v10: add favorite flags for books and chapters, and a favorite_pages table.
      await _addColumnIfMissing(
        db,
        DbTables.localBooks,
        'is_favorite',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        DbTables.localChapters,
        'is_favorite',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _createFavoritePagesTable(db);
      return;
    }

    if (version == 11) {
      await _addColumnIfMissing(
        db,
        DbTables.downloadedAssets,
        'audio_part_id',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        DbTables.downloadedAssets,
        'recording_version',
        'INTEGER',
      );
      // Older downloads have no server recording identity. Keep a stable local ID.
      await db.execute('''
        UPDATE ${DbTables.downloadedAssets}
        SET audio_part_id = 'legacy-asset:' || id, recording_version = 0
        WHERE asset_type = 'AUDIO' AND audio_part_id IS NULL
      ''');
      await _createAudioProgressTable(db);
      // A single legacy recording can safely inherit its chapter position.
      await db.execute('''
        INSERT OR IGNORE INTO ${DbTables.audioProgress}
          (part_id, recording_version, position_ms, updated_at)
        SELECT a.audio_part_id, 0, p.last_position_ms, p.updated_at
        FROM ${DbTables.downloadedAssets} a
        JOIN ${DbTables.readingProgress} p ON p.chapter_id = a.chapter_id
        WHERE a.asset_type = 'AUDIO' AND a.audio_part_id IS NOT NULL
          AND (SELECT COUNT(*) FROM ${DbTables.downloadedAssets} b
               WHERE b.chapter_id = a.chapter_id AND b.asset_type = 'AUDIO') = 1
      ''');
      return;
    }

    // All other migration steps are additive and idempotent.
    await _createSettingsTables(db);
    await _createContentTables(db);
    await _createUserAndSyncTables(db);

    if (version >= 4) {
      await _addColumnIfMissing(
        db,
        DbTables.localChapters,
        'content_segments_json',
        'TEXT',
      );
    }
  }

  /// Rebuild old INTEGER IDs as TEXT while retaining content and personal data.
  /// onUpgrade runs in a transaction: an incompatible row aborts the upgrade.
  Future<void> _migrateLegacyIds(Database db) async {
    const tables = [
      DbTables.localBooks,
      DbTables.localChapters,
      DbTables.downloadedAssets,
      DbTables.bookmarks,
      DbTables.readingProgress,
      DbTables.downloadQueue,
      DbTables.syncVersions,
    ];
    final existing = <String>[];
    for (final table in tables) {
      final found = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        [table],
      );
      if (found.isEmpty) continue;
      await db.execute(
        'CREATE TEMP TABLE legacy_$table AS SELECT * FROM $table',
      );
      existing.add(table);
    }
    for (final table in existing.reversed) {
      await db.execute('DROP TABLE $table');
    }
    await _createContentTables(db);
    await _createUserAndSyncTables(db);
    for (final table in existing) {
      final oldColumns = await db.rawQuery('PRAGMA table_info(legacy_$table)');
      final newColumns = await db.rawQuery('PRAGMA table_info($table)');
      final names = newColumns.map((row) => row['name']).toSet();
      final columns = oldColumns
          .map((row) => row['name'] as String)
          .where(names.contains)
          .map((name) => '"${name.replaceAll('"', '""')}"')
          .join(', ');
      if (columns.isEmpty) {
        throw StateError('Cannot migrate legacy table $table');
      }
      // Do not ignore conflicts: losing a bookmark or position is worse than
      // leaving the original database intact for recovery.
      await db.execute(
        'INSERT INTO $table ($columns) SELECT $columns FROM legacy_$table',
      );
      await db.execute('DROP TABLE legacy_$table');
    }
  }

  Future<void> _dropTableIfExists(Database db, String table) async {
    await db.execute('DROP TABLE IF EXISTS $table');
  }

  Future<bool> _hasColumn(Database db, String table, String column) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    return rows.any((r) => r['name'] == column);
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    if (!await _hasColumn(db, table, column)) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  Future<void> _createCategoryTable(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS book_categories (
      id TEXT PRIMARY KEY, name_am TEXT NOT NULL, name_ar TEXT NOT NULL,
      name_en TEXT NOT NULL, is_system INTEGER NOT NULL, sort_order INTEGER NOT NULL
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_local_books_category ON ${DbTables.localBooks}(category_id, id)',
    );
    final batch = db.batch();
    for (final category in BuiltInCategories.items) {
      batch.insert(
        'book_categories',
        category.toDb(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  /// System and configuration settings
  Future<void> _createSettingsTables(Database db) async {
    // General app configurations
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.appSettings} (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Author/User specific runtime preferences (e.g., Theme mode)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.userSettings} (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  /// Book content, structures, and asset metadata
  Future<void> _createContentTables(Database db) async {
    // Core book information supporting IMAGE or TEXT types
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.localBooks} (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        cover_url TEXT,
        pdf_path TEXT,
        pdf_local_path TEXT,
        pdf_download_version INTEGER,
        chapter_count INTEGER,
        category_name TEXT,
        category_id TEXT,
        author_name TEXT,
        scholar_name TEXT,
        book_type TEXT NOT NULL, -- 'IMAGE', 'TEXT', or 'PDF'
        swipe_direction TEXT NOT NULL DEFAULT 'RTL', -- 'RTL' or 'LTR'
        version INTEGER NOT NULL,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        is_complete INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Chapter definitions mapping back to parent books
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.localChapters} (
        id TEXT PRIMARY KEY,
        book_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT,
        sort_order INTEGER NOT NULL,
        content_text TEXT, -- Populated if book_type is 'TEXT' and downloaded
        content_segments_json TEXT, -- Optional karaoke timing segments
        text_blocks_json TEXT, -- Stable IDs for all formatted text blocks
        version INTEGER NOT NULL,
        is_downloaded INTEGER NOT NULL DEFAULT 0,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE
      )
    ''');

    // Filesystem pathways for local page images and audio files
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.downloadedAssets} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chapter_id TEXT NOT NULL,
        asset_type TEXT NOT NULL, -- 'IMAGE' or 'AUDIO'
        sort_order INTEGER,       -- Ordering position for IMAGE pages
        file_path TEXT NOT NULL,  -- Absolute or relative path on device storage
        audio_start_time REAL,    -- Page start time (seconds) for audio-synced image books
        audio_end_time REAL,      -- Page end time (seconds) for audio-synced image books
        audio_part_id TEXT,
        recording_version INTEGER,
        FOREIGN KEY (chapter_id) REFERENCES ${DbTables.localChapters}(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_downloadedAssets_unique
        ON ${DbTables.downloadedAssets}(chapter_id, file_path)
    ''');
  }

  /// User activity, bookmarks, queue tracking, and sync structures
  Future<void> _createUserAndSyncTables(Database db) async {
    await _createAudioProgressTable(db);
    await _createPdfTables(db);
    await _createReadingHistoryTable(db);
    // Bookmarks tracking per chapter
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.bookmarks} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL,
        chapter_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE,
        FOREIGN KEY (chapter_id) REFERENCES ${DbTables.localChapters}(id) ON DELETE CASCADE
      )
    ''');

    // Captures reader metrics, scroll layout placements, and audio playback positions
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.readingProgress} (
        book_id TEXT NOT NULL,
        chapter_id TEXT NOT NULL,
        last_position_ms INTEGER NOT NULL DEFAULT 0, -- Audio track placement tracking
        last_page_index INTEGER NOT NULL DEFAULT 0,  -- Image book page tracking
        chapter_progress_percent REAL NOT NULL DEFAULT 0.0, -- 0.0..1.0 chapter completion
        last_scroll_fraction REAL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (book_id, chapter_id),
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE,
        FOREIGN KEY (chapter_id) REFERENCES ${DbTables.localChapters}(id) ON DELETE CASCADE
      )
    ''');

    // Handles active/paused sync states and retry metrics for network failures
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.downloadQueue} (
        chapter_id TEXT PRIMARY KEY,
        book_id TEXT NOT NULL,
        progress REAL NOT NULL DEFAULT 0.0,
        status TEXT NOT NULL, -- 'PENDING', 'DOWNLOADING', 'PAUSED', 'FAILED', 'COMPLETED'
        retry_count INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE,
        FOREIGN KEY (chapter_id) REFERENCES ${DbTables.localChapters}(id) ON DELETE CASCADE
      )
    ''');

    // Granular sync matrix tracking at the chapter/book scope
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.syncVersions} (
        scope_key TEXT PRIMARY KEY, -- Pattern: 'book_{id}' or 'chapter_{id}'
        local_version INTEGER NOT NULL,
        server_version INTEGER NOT NULL,
        last_sync_timestamp TEXT NOT NULL
      )
    ''');

    await _createFavoritePagesTable(db);
  }

  Future<void> _createPdfTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.pdfPositions} (
        book_id TEXT NOT NULL,
        pdf_revision INTEGER NOT NULL,
        page INTEGER NOT NULL CHECK(page >= 1),
        page_count INTEGER,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (book_id, pdf_revision),
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.pdfAudioParts} (
        book_id TEXT NOT NULL,
        part_id TEXT NOT NULL,
        recording_version INTEGER NOT NULL,
        title TEXT NOT NULL,
        file_path TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        PRIMARY KEY (book_id, part_id),
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createReadingHistoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.readingHistory} (
        book_id TEXT PRIMARY KEY,
        chapter_id TEXT,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE,
        FOREIGN KEY (chapter_id) REFERENCES ${DbTables.localChapters}(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_reading_history_updated
      ON ${DbTables.readingHistory}(updated_at DESC)
    ''');
  }

  Future<void> _createAudioProgressTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.audioProgress} (
        part_id TEXT NOT NULL,
        recording_version INTEGER NOT NULL,
        position_ms INTEGER NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (part_id, recording_version)
      )
    ''');
  }

  Future<void> _createFavoritePagesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.favoritePages} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL,
        chapter_id TEXT NOT NULL,
        page_index INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (book_id) REFERENCES ${DbTables.localBooks}(id) ON DELETE CASCADE,
        FOREIGN KEY (chapter_id) REFERENCES ${DbTables.localChapters}(id) ON DELETE CASCADE,
        UNIQUE(book_id, chapter_id, page_index)
      )
    ''');
  }
}
