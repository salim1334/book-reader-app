import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/features/catalog/application/catalog_service.dart';
import 'package:book_store/features/catalog/application/category_catalog.dart';
import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/core/services/reading_progress_service.dart';
import 'package:book_store/data/remote/book_remote_source.dart';
import 'package:book_store/data/remote/chapter_remote_source.dart';
import 'package:book_store/data/remote/download_manager.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/favorites/controllers/favorites_controller.dart';
import 'package:book_store/features/notes/data/note_database.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/data/note_reconciler.dart';
import 'package:book_store/features/notes/data/note_content_updates.dart';
import 'package:get/get.dart';

abstract final class AppBinding {
  /// Synchronous registrations the app shell needs before the first frame.
  /// Register dependencies needed before the first frame.
  static void preInit() {
    final notes = Get.put(NotesRepository(NoteDatabase()), permanent: true);
    Get.put(NoteReconciler(notes), permanent: true);
    Get.put(SettingsRepository(), permanent: true);
    Get.put(BookRemoteSource(), permanent: true);
    Get.put(ChapterRemoteSource(), permanent: true);
    Get.put(DownloadManager(), permanent: true);
    Get.put(NotificationService(), permanent: true);
  }

  static Future<void> initAudio() async {
    await Get.putAsync<BookRepository>(
      () async => BookRepository().init(),
      permanent: true,
    );
    final audio = Get.put(AudioController(), permanent: true);
    await audio.init();
  }

  /// Asynchronous initializations that run behind the splash screen.
  static Future<void> asyncInit() async {
    await Get.putAsync<CategoryCatalog>(() => CategoryCatalog().init(), permanent: true);
    Get.put(ReadingProgressService(), permanent: true);
    Get.put(FavoritesController(Get.find<BookRepository>()), permanent: true);
    await Get.find<NotificationService>().init();
    await Get.putAsync<SyncManager>(
      () async => SyncManager.init(),
      permanent: true,
    );
    Get.put(NoteContentUpdates(Get.find<SyncManager>(), Get.find<BookRepository>(),
      Get.find<NotesRepository>(), Get.find<NoteReconciler>()), permanent: true);
    Get.put(CatalogService(Get.find<BookRepository>(), Get.find<SyncManager>(),
        Get.find<SettingsRepository>()), permanent: true);
  }
}
