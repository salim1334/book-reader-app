import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/data/local/catalog_metadata_store.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/database_helper.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/book_details/presentation/arguments/book_details_args.dart';
import 'package:book_store/features/reader/screens/pdf_reader_screen.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

/// Channel configuration for local notifications.
class _NotificationChannels {
  static const String newBooks = 'new_books_channel';
  static const String updates = 'updates_channel';
  static const String test = 'test_channel';
}

const _readNowActionId = 'read_now';
const _groupUpdateNotificationId = 94721;
const _groupUpdateBookIdsKey = 'active_group_update_book_ids';

class _NotificationDestination {
  const _NotificationDestination({
    required this.bookId,
    required this.readNow,
  });

  final String bookId;
  final bool readNow;
}

/// Central service for showing local "New Books" / "Updates" notifications.
class NotificationService extends GetxService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  _NotificationDestination? _pendingDestination;

  bool get updateNotificationsEnabled => _shouldNotifyUpdates();

  Future<NotificationService> init() async {
    if (_initialized) return this;

    const android = AndroidInitializationSettings('@mipmap/launcher_icon');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: android, iOS: ios);

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    _initialized = true;
    try {
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp ?? false) {
        _pendingDestination = _destinationFromResponse(
          launchDetails?.notificationResponse,
        );
      }
    } catch (error) {
      AppLog.error('notification_launch_details_failed', error);
    }
    return this;
  }

  void _onNotificationTapped(NotificationResponse response) {
    final destination = _destinationFromResponse(response);
    if (destination == null) return;
    if (Get.context == null ||
        Get.currentRoute.isEmpty ||
        Get.currentRoute == Routes.splash ||
        !Get.isRegistered<BookRepository>()) {
      _pendingDestination = destination;
      return;
    }
    unawaited(_openNotificationDestination(destination));
  }

  _NotificationDestination? _destinationFromResponse(
    NotificationResponse? response,
  ) {
    final payload = response?.payload;
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return null;
      final type = decoded['type'];
      final bookId = decoded['bookId'];
      final groupedIds = decoded['bookIds'];
      final isGrouped = type == 'book_update_group';
      final selectedBookId = isGrouped &&
              groupedIds is List &&
              groupedIds.whereType<String>().isNotEmpty
          ? groupedIds.whereType<String>().first
          : bookId;
      if ((type != 'new_book' && type != 'book_update' && !isGrouped) ||
          selectedBookId is! String ||
          selectedBookId.isEmpty) {
        return null;
      }
      return _NotificationDestination(
        bookId: selectedBookId,
        readNow: response?.actionId == _readNowActionId,
      );
    } catch (error) {
      AppLog.error('notification_payload_invalid', error);
      return null;
    }
  }

  /// Opens a notification tapped while the app was terminated after bootstrap.
  Future<bool> openPendingLaunchNotification() async {
    final destination = _pendingDestination;
    _pendingDestination = null;
    if (destination == null) return false;
    return _openNotificationDestination(destination);
  }

  Future<bool> _openNotificationDestination(
    _NotificationDestination destination,
  ) async {
    if (!Get.isRegistered<BookRepository>()) return false;
    try {
      await cancelGroupedNotificationsForBook(destination.bookId);
      final book = await Get.find<BookRepository>().getBook(destination.bookId);
      if (book == null) return false;

      final pdfPath = book.pdfPath;
      if (destination.readNow &&
          book.type == LocalBookType.pdf &&
          pdfPath != null &&
          pdfPath.isNotEmpty) {
        await Get.offAllNamed<void>(
          Routes.pdfReader,
          arguments: PdfReaderArgs(bookId: book.id, pdfPath: pdfPath),
        );
      } else {
        await Get.offAllNamed<void>(
          Routes.bookDetails,
          arguments: BookDetailsArgs(book: book),
        );
      }
      return true;
    } catch (error) {
      AppLog.error('notification_navigation_failed', error);
      return false;
    }
  }

  /// Requests notification permission (required on Android 13+ and iOS).
  Future<bool> requestPermission() async {
    if (Platform.isIOS) {
      final result = await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      return result ?? false;
    }

    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin == null) return false;

      final enabled = await androidPlugin.areNotificationsEnabled() ?? false;
      if (enabled) return true;

      final result =
          await androidPlugin.requestNotificationsPermission() ?? false;
      return result;
    }

    return true;
  }

  /// Checks whether notification permission has already been granted.
  Future<bool> isPermissionGranted() async {
    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      return await androidPlugin?.areNotificationsEnabled() ?? false;
    }
    return true;
  }

  /// Shows a test notification so the user can verify the channel works.
  Future<void> showTestNotification() async {
    final allowed = await isPermissionGranted();
    if (!allowed) {
      debugPrint('Notification permission not granted.');
      return;
    }

    const androidDetails = AndroidNotificationDetails(
      _NotificationChannels.test,
      AppTexts.notificationChannelTest,
      channelDescription: AppTexts.notificationChannelTestDesc,
      importance: Importance.max,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(
      0,
      AppTexts.notificationTestTitle,
      AppTexts.notificationTestBody,
      details,
      payload: 'test',
    );
  }

  /// Shows a notification when a new book is added to the catalog.
  Future<void> showNewBookNotification(
    String bookTitle, {
    String? bookId,
  }) async {
    if (!_shouldNotifyNewBooks()) return;
    await _showNotification(
      id: bookTitle.hashCode,
      channelId: _NotificationChannels.newBooks,
      channelName: AppTexts.notificationChannelNewBooks,
      channelDescription: AppTexts.notificationChannelNewBooksDesc,
      title: AppTexts.notificationNewBookTitle,
      body: AppTexts.notificationNewBookBody(bookTitle),
      type: 'new_book',
      bookId: bookId ?? '',
    );
  }

  /// Shows a notification when existing content is updated.
  Future<void> showUpdateNotification(
    String bookTitle, {
    String? bookId,
  }) async {
    if (!_shouldNotifyUpdates()) return;
    await _showNotification(
      id: ('update_$bookTitle').hashCode,
      channelId: _NotificationChannels.updates,
      channelName: AppTexts.notificationChannelUpdates,
      channelDescription: AppTexts.notificationChannelUpdatesDesc,
      title: AppTexts.notificationUpdateTitle,
      body: AppTexts.notificationUpdateBody(bookTitle),
      type: 'book_update',
      bookId: bookId ?? '',
    );
  }

  Future<void> showUpdateGroupNotification(
    List<CatalogNotificationBook> books,
  ) async {
    if (!_shouldNotifyUpdates() || books.length <= 2) return;
    final titles = books.map((book) => book.title).toList();
    final count = books.length;
    final shown = await _showNotification(
      id: _groupUpdateNotificationId,
      channelId: _NotificationChannels.updates,
      channelName: AppTexts.notificationChannelUpdates,
      channelDescription: AppTexts.notificationChannelUpdatesDesc,
      title: AppTexts.notificationGroupedUpdateTitle(count),
      body: titles.take(3).join(', '),
      type: 'book_update_group',
      bookId: books.first.bookId,
      bookIds: books.map((book) => book.bookId).toList(),
      inboxStyle: InboxStyleInformation(
        titles,
        contentTitle: AppTexts.notificationGroupedUpdateTitle(count),
        summaryText: AppTexts.notificationGroupedUpdateSummary,
      ),
    );
    if (!shown) return;
    final dao = BookDao(await DatabaseHelper.instance.database);
    await dao.setAppValue(
      _groupUpdateBookIdsKey,
      jsonEncode(books.map((book) => book.bookId).toList()),
    );
  }

  /// Removes the grouped update card when the user opens one of its books.
  Future<void> cancelGroupedNotificationsForBook(String bookId) async {
    try {
      final dao = BookDao(await DatabaseHelper.instance.database);
      final rawIds = await dao.getAppValue(_groupUpdateBookIdsKey);
      if (rawIds == null) return;
      final decoded = jsonDecode(rawIds);
      if (decoded is! List || !decoded.whereType<String>().contains(bookId)) {
        return;
      }
      await _plugin.cancel(_groupUpdateNotificationId);
      await dao.setAppValue(_groupUpdateBookIdsKey, '[]');
    } catch (error) {
      AppLog.error('group_notification_cancel_failed', error);
    }
  }

  /// Removes the current group card after a user manually refreshes the catalog.
  Future<void> cancelPendingGroupedNotifications() async {
    try {
      final dao = BookDao(await DatabaseHelper.instance.database);
      final rawIds = await dao.getAppValue(_groupUpdateBookIdsKey);
      if (rawIds == null) return;
      final decoded = jsonDecode(rawIds);
      if (decoded is! List || decoded.isEmpty) return;
      await _plugin.cancel(_groupUpdateNotificationId);
      await dao.setAppValue(_groupUpdateBookIdsKey, '[]');
    } catch (error) {
      AppLog.error('group_notification_cancel_failed', error);
    }
  }

  bool _shouldNotifyNewBooks() {
    if (!_initialized) return false;
    final settings = Get.find<SettingsRepository>();
    return settings.notifyNewBooks.value;
  }

  bool _shouldNotifyUpdates() {
    if (!_initialized || !Get.isRegistered<SettingsRepository>()) return false;
    final settings = Get.find<SettingsRepository>();
    return settings.notifyUpdates.value;
  }

  Future<bool> _showNotification({
    required int id,
    required String channelId,
    required String channelName,
    required String channelDescription,
    required String title,
    required String body,
    required String type,
    required String bookId,
    List<String>? bookIds,
    InboxStyleInformation? inboxStyle,
  }) async {
    final allowed = await isPermissionGranted();
    if (!allowed ||
        ((type == 'book_update' || type == 'book_update_group') &&
            !_shouldNotifyUpdates())) {
      return false;
    }

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      styleInformation: inboxStyle,
      actions: const [
        AndroidNotificationAction(
          _readNowActionId,
          AppTexts.notificationActionReadNow,
          showsUserInterface: true,
        ),
      ],
    );
    const iosDetails = DarwinNotificationDetails();
    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(
      id,
      title,
      body,
      details,
      payload: jsonEncode({
        'type': type,
        'bookId': bookId,
        if (bookIds != null) 'bookIds': bookIds,
      }),
    );
    return true;
  }
}
