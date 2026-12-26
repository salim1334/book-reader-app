import 'package:book_store/app.dart';
import 'package:book_store/core/bindings/app_binding.dart';
import 'package:book_store/core/config/app_config.dart';
import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/catalog_metadata_store.dart';
import 'package:book_store/data/local/database_helper.dart';
import 'package:book_store/data/remote/book_remote_source.dart';
import 'package:book_store/data/remote/catalog_sync_service.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:workmanager/workmanager.dart';

const _catalogSyncTaskName = 'syncCatalog';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, _) async {
    if (taskName != _catalogSyncTaskName) return true;

    try {
      WidgetsFlutterBinding.ensureInitialized();
      AppConfig.validate();

      final settings = Get.put(SettingsRepository(), permanent: true);
      await settings.ready;
      if (settings.offlineMode.value) return true;

      final notifications = Get.put(NotificationService(), permanent: true);
      await notifications.init();

      final bookRemoteSource = BookRemoteSource();
      final dao = BookDao(await DatabaseHelper.instance.database);
      final catalogStore = CatalogMetadataStore(
        dao,
        (title, update) async {
          if (update) {
            await notifications.showUpdateNotification(title);
          } else {
            await notifications.showNewBookNotification(title);
          }
        },
        notifyWithBookId: (bookId, title, update) async {
          if (update) {
            await notifications.showUpdateNotification(
              title,
              bookId: bookId,
            );
          } else {
            await notifications.showNewBookNotification(
              title,
              bookId: bookId,
            );
          }
        },
        notifyUpdateGroup: notifications.showUpdateGroupNotification,
        canNotifyUpdates: () => notifications.updateNotificationsEnabled,
      );

      final catalogSync = CatalogSyncService(
        bookRemoteSource,
        catalogStore.savePage,
        onRefreshStarted: catalogStore.beginNotificationBatch,
        onRefreshCompleted: catalogStore.finishNotificationBatch,
      );
      await catalogSync.refresh();
      return true;
    } catch (error) {
      AppLog.error('background_catalog_sync_failed', error);
      return false;
    }
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AppConfig.validate();
  await Workmanager().initialize(
    callbackDispatcher,
    isInDebugMode: kDebugMode,
  );
  if (defaultTargetPlatform == TargetPlatform.android) {
    await Workmanager().registerPeriodicTask(
      'catalog_sync',
      _catalogSyncTaskName,
      frequency: const Duration(hours: 4),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  AppBinding.preInit();
  await Get.find<SettingsRepository>().ready;
  await Get.find<NotificationService>().init();
  await AppBinding.initAudio();

  runApp(const App());
}
