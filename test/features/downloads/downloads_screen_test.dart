import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/downloads/controllers/downloads_controller.dart';
import 'package:book_store/features/downloads/screens/downloads_screen.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_setup.dart';

class _StaticController extends DownloadsController {
  @override
  // This test supplies the screen data directly.
  // ignore: must_call_super
  Future<void> onInit() async {
    isLoading.value = false;
  }
}

void main() {
  setupTestBinding();
  late _StaticController controller;
  late FakeSyncManager sync;

  setUp(() {
    resetGetX();
    Get.put<BookRepository>(MockBookRepository());
    sync =
        Get.put<SyncManager>(
              FakeSyncManager(
                FakeBookRemoteSource(),
                FakeChapterRemoteSource(),
                FakeDownloadManager(),
              ),
            )
            as FakeSyncManager;
    controller = Get.put(_StaticController());
    // The view resolves the base controller type.
    Get.put<DownloadsController>(controller);
  });

  tearDown(resetGetX);

  testWidgets('shows byte progress and distinct asset icons', (tester) async {
    controller.books.assignAll([
      const LocalBook(
        id: 'p',
        title: 'PDF book',
        type: LocalBookType.pdf,
        version: 1,
      ),
      const LocalBook(
        id: 'a',
        title: 'Audio book',
        type: LocalBookType.text,
        version: 1,
      ),
      const LocalBook(
        id: 'i',
        title: 'Image book',
        type: LocalBookType.image,
        version: 1,
      ),
    ]);
    controller.queue.assignAll([
      {'book_id': 'a', 'chapter_id': 'a1', 'status': 'DOWNLOADING'},
      {'book_id': 'i', 'chapter_id': 'i1', 'status': 'DOWNLOADING'},
      {
        'book_id': 'a',
        'chapter_id': 't1',
        'status': 'PENDING_RETRY',
        'retry_count': 1,
      },
    ]);
    sync.activeTransfers.assignAll({
      'book:p': const DownloadTransfer('pdf', 2202009, 4823449),
      'chapter:a1': const DownloadTransfer('audio', 1024, 2048),
      'chapter:i1': const DownloadTransfer('images', 512, 1024),
    });
    await tester.pumpWidget(const GetMaterialApp(home: DownloadsScreen()));
    await tester.pump();
    expect(find.text('Downloading: 2.1 MB / 4.6 MB'), findsOneWidget);
    expect(find.byIcon(Icons.picture_as_pdf), findsWidgets);
    expect(find.byIcon(Icons.audiotrack), findsOneWidget);
    expect(find.byIcon(Icons.image), findsWidgets);
    expect(find.byIcon(Icons.article), findsOneWidget);
    expect(find.text('Loading chapter info...'), findsNWidgets(3));
    expect(find.byTooltip('Waiting for network...'), findsOneWidget);
    expect(find.text('Waiting for network...'), findsOneWidget);
    expect(find.text('a1'), findsNothing);
    expect(find.text('i1'), findsNothing);
    expect(find.byTooltip('Waiting for network...'), findsOneWidget);
    for (final indicator in tester.widgetList<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    )) {
      expect(indicator.minHeight, 6);
      expect(indicator.borderRadius, BorderRadius.circular(3));
    }
    sync.failedChapterIds.add('t1');
    await tester.pump();
    expect(find.byTooltip(AppTexts.downloadsRetryTooltip), findsOneWidget);
  });

  testWidgets('empty state opens the library', (tester) async {
    controller.books.add(
      const LocalBook(
        id: 'catalog',
        title: 'Not downloaded',
        type: LocalBookType.text,
        version: 1,
      ),
    );
    await tester.pumpWidget(
      GetMaterialApp(
        home: const DownloadsScreen(),
        getPages: [
          GetPage(
            name: Routes.main,
            page: () => const Scaffold(body: Text('Library')),
          ),
        ],
      ),
    );
    await tester.pump();
    expect(find.text('No Downloads Yet'), findsOneWidget);
    final emptyIcon = tester.widget<Icon>(
      find.byIcon(Icons.cloud_download_outlined),
    );
    expect(
      emptyIcon.color,
      Theme.of(tester.element(find.byType(DownloadsScreen)))
          .colorScheme
          .primary
          .withValues(alpha: 0.5),
    );
    await tester.tap(find.text('Go to Library'));
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsOneWidget);
  });
}
