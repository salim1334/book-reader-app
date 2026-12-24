import 'package:book_store/data/local/database_schema.dart';
import 'dart:async';

import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/book_remote_source.dart';
import 'package:book_store/data/remote/chapter_remote_source.dart';
import 'package:book_store/data/remote/download_manager.dart';
import 'package:book_store/data/remote/models/remote_book.dart';
import 'package:book_store/data/remote/models/remote_chapter.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Settings extends SettingsRepository {
  @override
  // Avoid loading persistent settings in this isolated test.
  // ignore: must_call_super
  Future<void> onInit() async {}
}

class _Books extends BookRemoteSource {
  final books = <String, RemoteBook>{};

  @override
  Future<RemoteBook> fetchBook(
    String bookId, {
    CancelToken? cancelToken,
  }) async => books[bookId]!;
}

class _Chapters extends ChapterRemoteSource {
  final started = Completer<void>();

  @override
  Future<RemoteChapter> fetchPages(
    String chapterId, {
    CancelToken? cancelToken,
  }) async {
    if (!started.isCompleted) started.complete();
    throw await cancelToken!.whenCancel;
  }
}

class _Sync extends SyncManager {
  _Sync(_Books books, _Chapters chapters, BookDao dao)
    : super(books, chapters, DownloadManager(), dao: dao);

  @override
  Future<bool> isOnline() async => true;
}

class _ProgressSync extends _Sync {
  _ProgressSync(super.books, super.chapters, super.dao);
  final started = <String>{};
  final release = Completer<void>();

  @override
  Future<void> downloadChapter(
    String chapterId, {
    void Function(double)? onProgress,
  }) async {
    started.add(chapterId);
    onProgress?.call(0.5);
    await release.future;
  }
}

Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 500; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Condition was not reached');
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late BookDao dao;
  late _Books books;
  late _Chapters chapters;

  setUp(() async {
    Get.testMode = true;
    Get.put<SettingsRepository>(_Settings());
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await DatabaseSchema().create(db, 16);
    dao = BookDao(db);
    books = _Books();
    chapters = _Chapters();
  });

  tearDown(() async {
    Get.reset();
    await db.close();
  });

  Future<void> seed(String bookId, List<String> ids) async {
    await dao.insertBook(
      LocalBook(
        id: bookId,
        title: bookId,
        type: LocalBookType.text,
        version: 1,
      ),
    );
    for (var i = 0; i < ids.length; i++) {
      await dao.insertChapter(
        LocalChapter(
          id: ids[i],
          bookId: bookId,
          title: ids[i],
          sortOrder: i,
          version: 1,
        ),
      );
    }
    books.books[bookId] = RemoteBook(
      id: bookId,
      title: bookId,
      type: 'TEXT',
      version: 1,
      author: const RemoteAuthor(id: 'a', name: 'Author'),
      chapters: [
        for (var i = 0; i < ids.length; i++)
          RemoteChapterSummary(
            id: ids[i],
            title: ids[i],
            orderIndex: i,
            version: 1,
          ),
      ],
    );
  }

  test('book progress is weighted by chapter count', () async {
    await seed('a', ['a1', 'a2', 'a3', 'a4']);
    await seed('b', ['b1']);
    final sync = _ProgressSync(books, chapters, dao);
    final a = sync.downloadBook('a');
    final b = sync.downloadBook('b');
    await _until(() => sync.started.length == 2);
    // Half of one chapter in each book is 1/5 of the total chapters.
    expect(sync.activeDownloadProgress, closeTo(0.2, 0.0001));
    sync.release.complete();
    await Future.wait([a, b]);
    expect(sync.activeDownloadProgress, isNull);
  });

  test(
    'cancels active and pending chapters for one book without affecting another',
    () async {
      await seed('a', ['a1', 'a2']);
      await seed('b', ['b1']);
      final sync = _Sync(books, chapters, dao);
      final active = sync.downloadChapter('a1');
      await chapters.started.future.timeout(const Duration(seconds: 5));
      final pending = sync.downloadChapter('a2');
      final other = sync.downloadChapter('b1');
      await _until(() => sync.queuedChapterIds.length == 2);
      for (
        var i = 0;
        i < 100 && (await dao.getQueue(bookId: 'a')).length < 2;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      final items = await dao.getQueue(bookId: 'a');
      expect(items.map((e) => e['chapter_id']), unorderedEquals(['a1', 'a2']));
      sync.beginBookDeletion('a');
      await Future.wait([
        for (final item in items)
          sync.cancelDownload(item['chapter_id'] as String),
        sync.waitForBookDownloadCancellation('a'),
      ]);
      await dao.deleteBookQueue('a');
      await dao.deleteBook('a');
      sync.endBookDeletion('a');
      await Future.wait([active, pending]);
      expect(await dao.getQueue(bookId: 'a'), isEmpty);
      expect(sync.queuedChapterIds, isNot(contains('a2')));
      expect(sync.currentDownloadingChapterId.value, isNot('a1'));
      await sync.cancelDownload('b1');
      await other;
    },
  );
}
