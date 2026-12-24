import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/downloads/controllers/downloads_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_setup.dart';

class _CancelSync extends FakeSyncManager {
  _CancelSync(this.cancel)
    : super(
        FakeBookRemoteSource(),
        FakeChapterRemoteSource(),
        FakeDownloadManager(),
      );
  final Future<void> Function(String) cancel;
  @override
  Future<void> cancelChapterDownload(String chapterId) => cancel(chapterId);
}

class _RecordingSync extends FakeSyncManager {
  _RecordingSync()
    : super(
        FakeBookRemoteSource(),
        FakeChapterRemoteSource(),
        FakeDownloadManager(),
      );

  final events = <String>[];

  @override
  void beginBookDeletion(String bookId) => events.add('begin:$bookId');

  @override
  Future<void> cancelDownload(String chapterId) async =>
      events.add('cancel:$chapterId');

  @override
  Future<void> waitForBookDownloadCancellation(String bookId) async =>
      events.add('wait:$bookId');

  @override
  Future<void> forgetPausedBook(String bookId) async {}

  @override
  void endBookDeletion(String bookId) => events.add('end:$bookId');
}

void main() {
  setupTestBinding();

  late MockBookRepository repository;
  late FakeSyncManager syncManager;

  setUp(() {
    resetGetX();
    repository = MockBookRepository();
    when(() => repository.getChapterCounts()).thenAnswer((_) async => {});
    when(() => repository.getChaptersByIds(any())).thenAnswer((_) async => []);
    syncManager = FakeSyncManager(
      FakeBookRemoteSource(),
      FakeChapterRemoteSource(),
      FakeDownloadManager(),
    );

    Get.put<BookRepository>(repository, permanent: true);
    Get.put<SyncManager>(syncManager, permanent: true);
  });

  group('DownloadsController', () {
    test('loadData populates books, counts and queue', () async {
      const books = [
        LocalBook(
          id: 'b1',
          title: 'Book',
          type: LocalBookType.text,
          version: 1,
        ),
      ];
      const chapters = [
        LocalChapter(
          id: 'c1',
          bookId: 'b1',
          title: 'Ch1',
          sortOrder: 0,
          version: 1,
        ),
      ];
      const queue = [
        <String, Object?>{
          'chapter_id': 'c1',
          'book_id': 'b1',
          'status': 'PENDING',
          'progress': 0.0,
        },
      ];

      when(() => repository.getBooks()).thenAnswer((_) async => books);
      when(
        () => repository.getChapterCounts(),
      ).thenAnswer((_) async => {'b1': (total: 1, downloaded: 0)});
      when(
        () => repository.getChaptersByIds(any()),
      ).thenAnswer((_) async => chapters);
      when(() => repository.getDownloadQueue()).thenAnswer((_) async => queue);
      when(
        () => repository.getChapter('c1'),
      ).thenAnswer((_) async => chapters.first);
      when(() => repository.getBook('b1')).thenAnswer((_) async => books.first);

      final controller = DownloadsController();
      Get.put(controller);
      await controller.loadData();

      expect(controller.books.length, 1);
      expect(controller.chapterCounts['b1'], 1);
      expect(controller.downloadedCounts['b1'], 0);
      expect(controller.queue.length, 1);
      expect(controller.isLoading.value, false);
    });

    test('cancelQueueItem removes the queue entry and refreshes', () async {
      when(() => repository.getBooks()).thenAnswer((_) async => []);
      when(() => repository.getDownloadQueue()).thenAnswer((_) async => []);
      when(() => repository.deleteQueueItem('c1')).thenAnswer((_) async {});

      Get.replace<SyncManager>(_CancelSync(repository.deleteQueueItem));
      final controller = DownloadsController();
      Get.put(controller);
      await controller.cancelQueueItem('c1');

      verify(() => repository.deleteQueueItem('c1')).called(1);
      expect(controller.isLoading.value, false);
    });

    testWidgets('deleting a book cancels its queue before deleting files', (
      tester,
    ) async {
      final recording = _RecordingSync();
      Get.replace<SyncManager>(recording);
      const book = LocalBook(
        id: 'b1',
        title: 'Book',
        type: LocalBookType.pdf,
        version: 1,
      );
      const items = [
        <String, Object?>{
          'chapter_id': 'c1',
          'book_id': 'b1',
          'status': 'DOWNLOADING',
        },
        <String, Object?>{
          'chapter_id': 'c2',
          'book_id': 'b1',
          'status': 'PENDING',
        },
      ];
      when(
        () => repository.getDownloadQueue(bookId: 'b1'),
      ).thenAnswer((_) async => items);
      when(() => repository.deleteBookQueue('b1')).thenAnswer((_) async {
        recording.events.add('queue:b1');
      });
      when(() => repository.deleteBook('b1')).thenAnswer((_) async {
        recording.events.add('book:b1');
      });
      when(() => repository.getBooks()).thenAnswer((_) async => []);
      when(() => repository.getDownloadQueue()).thenAnswer((_) async => []);
      await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
      final controller = DownloadsController();
      controller.queue.assignAll(items);
      final deletion = controller.deleteBook(book);
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppTexts.downloadsDeleteBookConfirm));
      await tester.pumpAndSettle();
      await deletion;
      expect(controller.queue, isEmpty);
      expect(recording.events, [
        'begin:b1',
        'cancel:c1',
        'cancel:c2',
        'wait:b1',
        'queue:b1',
        'book:b1',
        'end:b1',
      ]);
    });

    test('queueIcon returns correct icons', () {
      final controller = DownloadsController();
      expect(controller.queueIcon('COMPLETED'), isA<Icon>());
      expect(controller.queueIcon('FAILED'), isA<Icon>());
      expect(controller.queueIcon('DOWNLOADING'), isA<Icon>());
      expect(controller.queueIcon('PENDING'), isA<Icon>());
      expect(controller.queueIcon('UNKNOWN'), isA<Icon>());
    });

    test('retryChapter delegates to sync manager', () async {
      const book = LocalBook(
        id: 'b1',
        title: 'Book',
        type: LocalBookType.text,
        version: 1,
      );

      when(() => repository.getBooks()).thenAnswer((_) async => [book]);
      when(() => repository.getChapters('b1')).thenAnswer((_) async => []);
      when(() => repository.getDownloadQueue()).thenAnswer((_) async => []);

      final controller = DownloadsController();
      Get.put(controller);
      await controller.loadData();

      await controller.retryChapter('c1');

      expect(syncManager.downloadedChapters, ['c1']);
    });
  });
}
