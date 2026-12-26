import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/models/remote_book.dart';
import 'package:book_store/data/remote/models/remote_chapter.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_setup.dart';

void main() {
  setupTestBinding();
  registerFallbackValue(<LocalBook>[]);

  late FakeBookRemoteSource bookRemote;
  late FakeChapterRemoteSource chapterRemote;
  late FakeDownloadManager downloadManager;
  late MockBookDao dao;
  late MockNotificationService notificationService;
  late SettingsRepository settings;
  late FakeSyncManager syncManager;

  setUp(() async {
    resetGetX();
    bookRemote = FakeBookRemoteSource();
    chapterRemote = FakeChapterRemoteSource();
    downloadManager = FakeDownloadManager();
    dao = MockBookDao();
    notificationService = MockNotificationService();

    final settingsDao = MockSettingsDao();
    when(() => settingsDao.getString(any())).thenAnswer((_) async => null);
    when(
      () => settingsDao.getString('theme_mode'),
    ).thenAnswer((_) async => null);
    for (final key in [
      'font_size',
      'font_size_slider',
      'auto_scroll',
      'default_speed',
      'auto_play_next',
      'offline_mode',
      'auto_download',
      'notify_new_books',
      'notify_updates',
    ]) {
      when(() => settingsDao.getString(key)).thenAnswer((_) async => null);
    }
    when(
      () =>
          settingsDao.getBool(any(), defaultValue: any(named: 'defaultValue')),
    ).thenAnswer((_) async => false);
    when(() => settingsDao.getDouble(any())).thenAnswer((_) async => null);
    settings = SettingsRepository(dao: settingsDao);
    await settings.onInit();
    settings.offlineMode.value = false;

    Get.put<SettingsRepository>(settings, permanent: true);
    Get.put<NotificationService>(notificationService, permanent: true);

    syncManager = FakeSyncManager(
      bookRemote,
      chapterRemote,
      downloadManager,
      dao: dao,
    );
    syncManager.isOnlineResult = true;
    syncManager.delegateSyncCatalog = true;

    // Default stubbing for dao
    when(() => dao.getBook(any())).thenAnswer((_) async => null);
    when(() => dao.getBooksByIds(any())).thenAnswer((_) async => []);
    when(() => dao.saveCatalogPage(any(), any())).thenAnswer((_) async {});
    when(() => dao.getChapter(any())).thenAnswer((_) async => null);
    when(() => dao.insertBook(any())).thenAnswer((_) async {});
    when(() => dao.updateBookInfo(any())).thenAnswer((_) async {});
    when(() => dao.updateBookMetadata(any())).thenAnswer((_) async {});
    when(() => dao.insertChapter(any())).thenAnswer((_) async {});
    when(() => dao.updateChapterInfo(any())).thenAnswer((_) async {});
    when(() => dao.updateChapterMetadata(any())).thenAnswer((_) async {});
    when(() => dao.updateBookCover(any(), any())).thenAnswer((_) async {});
    when(
      () => dao.updateChapterContent(
        any(),
        contentText: any(named: 'contentText'),
        contentSegmentsJson: any(named: 'contentSegmentsJson'),
        textBlocksJson: any(named: 'textBlocksJson'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => dao.markChapterDownloaded(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => dao.getDownloadedAssets(any(), assetType: any(named: 'assetType')),
    ).thenAnswer((_) async => []);
    when(() => dao.deleteQueueItem(any())).thenAnswer((_) async {});
    when(() => dao.deleteDownloadedAssets(any())).thenAnswer((_) async {});
    when(
      () => dao.insertDownloadedAsset(
        chapterId: any(named: 'chapterId'),
        assetType: any(named: 'assetType'),
        filePath: any(named: 'filePath'),
        sortOrder: any(named: 'sortOrder'),
        audioStartTime: any(named: 'audioStartTime'),
        audioEndTime: any(named: 'audioEndTime'),
        audioPartId: any(named: 'audioPartId'),
        recordingVersion: any(named: 'recordingVersion'),
      ),
    ).thenAnswer((_) async {});
    when(() => dao.getQueueItem(any())).thenAnswer((_) async => null);
    when(
      () => dao.insertQueueItem(
        chapterId: any(named: 'chapterId'),
        bookId: any(named: 'bookId'),
        status: any(named: 'status'),
        progress: any(named: 'progress'),
        retryCount: any(named: 'retryCount'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => dao.updateQueueStatus(
        chapterId: any(named: 'chapterId'),
        status: any(named: 'status'),
        progress: any(named: 'progress'),
      ),
    ).thenAnswer((_) async {});
    when(() => dao.incrementRetryCount(any())).thenAnswer((_) async {});

    when(
      () => notificationService.showNewBookNotification(
        any(),
        bookId: any(named: 'bookId'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => notificationService.showUpdateNotification(
        any(),
        bookId: any(named: 'bookId'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => notificationService.cancelGroupedNotificationsForBook(any()),
    ).thenAnswer((_) async {});
  });

  group('SyncManager.syncCatalog', () {
    test('downloads metadata and inserts new books and chapters', () async {
      bookRemote.addBook(
        RemoteBook(
          id: 'b1',
          title: 'New Book',
          type: 'TEXT',
          version: 1,
          author: RemoteAuthor(id: 'a1', name: 'Author'),
          published: true,
          chapters: [
            RemoteChapterSummary(
              id: 'c1',
              title: 'Chapter 1',
              orderIndex: 0,
              version: 1,
            ),
          ],
        ),
      );

      await syncManager.syncCatalog();

      verify(() => dao.insertBook(any())).called(1);
      verify(() => dao.insertChapter(any())).called(1);
      expect(syncManager.syncState.value, SyncState.idle);
    });

    test('shows notification for new books when notify is true', () async {
      bookRemote.addBook(
        RemoteBook(
          id: 'b1',
          title: 'New Book',
          type: 'TEXT',
          version: 1,
          author: RemoteAuthor(id: 'a1', name: 'Author'),
          published: true,
        ),
      );
      settings.notifyNewBooks.value = true;

      await syncManager.syncCatalog();

      verify(
        () => notificationService.showNewBookNotification(
          'New Book',
          bookId: 'b1',
        ),
      ).called(1);
    });
  });

  group('SyncManager.downloadBook', () {
    setUp(() {
      syncManager.delegateDownloadChapter = true;
      when(() => dao.getChapter('c1')).thenAnswer(
        (_) async => const LocalChapter(
          id: 'c1',
          bookId: 'b1',
          title: 'Chapter 1',
          sortOrder: 0,
          version: 1,
        ),
      );
    });

    test('downloads cover and a single text chapter', () async {
      bookRemote.addBook(
        RemoteBook(
          id: 'b1',
          title: 'Book',
          type: 'TEXT',
          version: 1,
          author: RemoteAuthor(id: 'a1', name: 'Author'),
          coverImage: '/uploads/cover.jpg',
          published: true,
          chapters: [
            RemoteChapterSummary(
              id: 'c1',
              title: 'Chapter 1',
              orderIndex: 0,
              version: 1,
            ),
          ],
        ),
      );

      chapterRemote.addChapter(
        RemoteChapter(
          id: 'c1',
          bookId: 'b1',
          title: 'Chapter 1',
          orderIndex: 0,
          version: 1,
          texts: [
            RemoteTextPage(
              id: 't1',
              chapterId: 'c1',
              content: 'Hello world',
              orderIndex: 0,
              version: 1,
            ),
          ],
        ),
      );

      await syncManager.downloadBook('b1');

      verify(() => dao.updateBookCover('b1', any())).called(1);
      verify(
        () => dao.updateChapterContent(
          'c1',
          contentText: any(named: 'contentText'),
          contentSegmentsJson: any(named: 'contentSegmentsJson'),
          textBlocksJson: any(named: 'textBlocksJson'),
        ),
      ).called(1);
      verify(() => dao.markChapterDownloaded('c1', true)).called(1);
      expect(syncManager.bookDownloadProgress['b1'], 1.0);
    });

    test(
      'stores the local cover path, not the remote URL, in the database',
      () async {
        bookRemote.addBook(
          RemoteBook(
            id: 'b1',
            title: 'Book',
            type: 'TEXT',
            version: 1,
            author: RemoteAuthor(id: 'a1', name: 'Author'),
            coverImage: '/uploads/cover.jpg',
            published: true,
            chapters: [
              RemoteChapterSummary(
                id: 'c1',
                title: 'Chapter 1',
                orderIndex: 0,
                version: 1,
              ),
            ],
          ),
        );

        chapterRemote.addChapter(
          RemoteChapter(
            id: 'c1',
            bookId: 'b1',
            title: 'Chapter 1',
            orderIndex: 0,
            version: 1,
            texts: [
              RemoteTextPage(
                id: 't1',
                chapterId: 'c1',
                content: 'Hello world',
                orderIndex: 0,
                version: 1,
              ),
            ],
          ),
        );

        await syncManager.downloadBook('b1');

        final captured = verify(
          () => dao.insertBook(captureAny<LocalBook>()),
        ).captured;
        expect(captured, hasLength(1));
        expect((captured.first as LocalBook).coverUrl, isNull);
        verify(() => dao.updateBookCover('b1', any())).called(1);
      },
    );

    test('throws if book is not published', () async {
      bookRemote.addBook(
        RemoteBook(
          id: 'b1',
          title: 'Book',
          type: 'TEXT',
          version: 1,
          author: RemoteAuthor(id: 'a1', name: 'Author'),
          published: false,
        ),
      );

      expect(() => syncManager.downloadBook('b1'), throwsA(isA<Exception>()));
    });
  });

  group('SyncManager.downloadChapter', () {
    setUp(() {
      syncManager.delegateDownloadChapter = true;
      when(() => dao.getChapter('c1')).thenAnswer(
        (_) async => const LocalChapter(
          id: 'c1',
          bookId: 'b1',
          title: 'Chapter 1',
          sortOrder: 0,
          version: 1,
        ),
      );
    });

    test('downloads images and audio assets', () async {
      chapterRemote.addChapter(
        RemoteChapter(
          id: 'c1',
          bookId: 'b1',
          title: 'Chapter 1',
          orderIndex: 0,
          version: 1,
          pages: [
            RemotePage(
              id: 'p1',
              chapterId: 'c1',
              imagePath: '/uploads/images/b1/c1/page.jpg',
              orderIndex: 0,
              version: 1,
            ),
          ],
          audios: [
            RemoteAudio(
              id: 'a1',
              chapterId: 'c1',
              audioPath: '/uploads/audio/b1/c1/audio.mp3',
              duration: 120,
              version: 1,
            ),
          ],
        ),
      );

      await syncManager.downloadChapter('c1');

      verify(
        () => dao.insertDownloadedAsset(
          chapterId: 'c1',
          assetType: 'IMAGE',
          filePath: any(named: 'filePath'),
          sortOrder: any(named: 'sortOrder'),
          audioStartTime: any(named: 'audioStartTime'),
          audioEndTime: any(named: 'audioEndTime'),
          audioPartId: any(named: 'audioPartId'),
          recordingVersion: any(named: 'recordingVersion'),
        ),
      ).called(1);
      verify(
        () => dao.insertDownloadedAsset(
          chapterId: 'c1',
          assetType: 'AUDIO',
          filePath: any(named: 'filePath'),
          sortOrder: any(named: 'sortOrder'),
          audioStartTime: any(named: 'audioStartTime'),
          audioEndTime: any(named: 'audioEndTime'),
          audioPartId: any(named: 'audioPartId'),
          recordingVersion: any(named: 'recordingVersion'),
        ),
      ).called(1);
    });

    test('downloads cover when stored cover is still remote', () async {
      when(() => dao.getBook('b1')).thenAnswer(
        (_) async => const LocalBook(
          id: 'b1',
          title: 'Book',
          coverUrl: '/uploads/cover.jpg',
          type: LocalBookType.text,
          version: 1,
        ),
      );
      chapterRemote.addChapter(
        const RemoteChapter(
          id: 'c1',
          bookId: 'b1',
          title: 'Chapter 1',
          orderIndex: 0,
          version: 1,
        ),
      );

      await syncManager.downloadChapter('c1');

      verify(() => dao.updateBookCover('b1', any())).called(1);
    });

    test(
      'keeps offline queue items pending for automatic retry',
      () async {
        syncManager.isOnlineResult = false;

        await expectLater(
          syncManager.downloadChapter('c1'),
          throwsA(isA<DownloadRetryScheduledException>()),
        );

        verify(
          () => dao.insertQueueItem(
            chapterId: 'c1',
            bookId: 'b1',
            status: 'PENDING',
            progress: any(named: 'progress'),
            retryCount: any(named: 'retryCount'),
          ),
        ).called(1);
        verify(() => dao.incrementRetryCount('c1')).called(1);
        verify(
          () => dao.updateQueueStatus(
            chapterId: 'c1',
            status: 'PENDING_RETRY',
            progress: 0.0,
          ),
        ).called(1);
        expect(syncManager.pendingRetryChapterIds, contains('c1'));
        await syncManager.cancelDownload('c1');
      },
    );

    test('marks the chapter failed after three automatic retries', () async {
      syncManager.isOnlineResult = false;
      when(() => dao.getQueueItem('c1')).thenAnswer(
        (_) async => {
          'chapter_id': 'c1',
          'book_id': 'b1',
          'status': 'DOWNLOADING',
          'retry_count': 3,
        },
      );

      await expectLater(
        syncManager.downloadChapter('c1'),
        throwsA(isA<Exception>()),
      );

      verify(
        () => dao.updateQueueStatus(
          chapterId: 'c1',
          status: 'FAILED',
          progress: 0.0,
        ),
      ).called(1);
      expect(syncManager.failedChapterIds, contains('c1'));
    });

    test(
      'joins an in-progress chapter download instead of starting a second one',
      () async {
        chapterRemote.addChapter(
          const RemoteChapter(
            id: 'c1',
            bookId: 'b1',
            title: 'Chapter 1',
            orderIndex: 0,
            version: 1,
          ),
        );

        final first = syncManager.downloadChapter('c1');
        final second = syncManager.downloadChapter('c1');

        await Future.wait([first, second]);

        verify(() => dao.markChapterDownloaded('c1', true)).called(1);
      },
    );
  });
}
