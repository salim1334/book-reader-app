import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/models/remote_book.dart';

/// Writes catalog metadata without replacing downloaded content.
class CatalogMetadataStore {
  CatalogMetadataStore(
    this.dao,
    this.notify, {
    bool Function()? canNotifyUpdates,
    this.notifyWithBookId,
    this.notifyUpdateGroup,
  }) : canNotifyUpdates = canNotifyUpdates ?? _alwaysAllowUpdates;

  static bool _alwaysAllowUpdates() => true;

  final BookDao dao;
  final Future<void> Function(String title, bool update) notify;
  final Future<void> Function(String bookId, String title, bool update)?
  notifyWithBookId;
  final Future<void> Function(List<CatalogNotificationBook> books)?
  notifyUpdateGroup;
  final bool Function() canNotifyUpdates;
  final _notifiedNewBookIds = <String>{};
  final _pendingNewBooks = <String, RemoteBook>{};
  final _pendingUpdatedBooks = <String, _PendingCatalogUpdate>{};
  bool _notificationBatchActive = false;

  Future<bool> _notify(String title, bool update, {String? bookId}) async {
    try {
      final notifyWithBookId = this.notifyWithBookId;
      if (bookId != null && notifyWithBookId != null) {
        await notifyWithBookId(bookId, title, update);
      } else {
        await notify(title, update);
      }
      return true;
    } catch (error) {
      AppLog.error('catalog_notification_failed', error);
      return false;
    }
  }

  static const _notifiedUpdateVersionKey = 'catalog_notified_update_version:';

  void beginNotificationBatch() {
    _notificationBatchActive = true;
    _pendingNewBooks.clear();
    _pendingUpdatedBooks.clear();
  }

  Future<void> finishNotificationBatch(bool succeeded) async {
    if (!_notificationBatchActive) return;
    _notificationBatchActive = false;
    final newBooks = _pendingNewBooks.values.toList();
    final updatedBooks = _pendingUpdatedBooks.values.toList();
    _pendingNewBooks.clear();
    _pendingUpdatedBooks.clear();
    if (succeeded) await _emitChanges(newBooks, updatedBooks);
  }

  /// Classifies each catalog entry against its persisted SQLite version.
  Future<CatalogPageDiff> classifyPage(List<RemoteBook> books) async {
    final localBooks = {
      for (final book in await dao.getBooksByIds(
        books.map((book) => book.id).toSet(),
      ))
        book.id: book,
    };
    final newBooks = <RemoteBook>[];
    final updatedBooks = <RemoteBook>[];
    final unchangedBooks = <RemoteBook>[];
    for (final book in books) {
      final local = localBooks[book.id];
      if (local == null) {
        newBooks.add(book);
      } else if (book.version > local.version) {
        updatedBooks.add(book);
      } else {
        unchangedBooks.add(book);
      }
    }
    return CatalogPageDiff(
      localBooks: localBooks,
      newBooks: newBooks,
      updatedBooks: updatedBooks,
      unchangedBooks: unchangedBooks,
    );
  }

  Future<void> _notifyChanges(CatalogPageDiff diff) async {
    final updates = [
      for (final book in diff.updatedBooks)
        _PendingCatalogUpdate(book, diff.localBooks[book.id]!.version),
    ];
    if (_notificationBatchActive) {
      for (final book in diff.newBooks) {
        _pendingNewBooks.putIfAbsent(book.id, () => book);
      }
      for (final update in updates) {
        final previous = _pendingUpdatedBooks[update.book.id];
        if (previous == null || update.book.version > previous.book.version) {
          _pendingUpdatedBooks[update.book.id] = update;
        }
      }
      return;
    }
    await _emitChanges(diff.newBooks, updates);
  }

  Future<void> _emitChanges(
    List<RemoteBook> newBooks,
    List<_PendingCatalogUpdate> updatedBooks,
  ) async {
    for (final book in newBooks) {
      if (_notifiedNewBookIds.add(book.id)) {
        await _notify(book.title, false, bookId: book.id);
      }
    }
    await _notifyUpdatedBooks(updatedBooks);
  }

  Future<void> _notifyUpdatedBooks(List<_PendingCatalogUpdate> updates) async {
    if (updates.isEmpty || !canNotifyUpdates()) return;
    final eligible = <_PendingCatalogUpdate>[];
    for (final update in updates) {
      if (update.book.version <= update.localVersion) continue;
      final key = '$_notifiedUpdateVersionKey${update.book.id}';
      final lastNotifiedVersion =
          int.tryParse(await dao.getAppValue(key) ?? '') ?? -1;
      if (update.book.version > lastNotifiedVersion) eligible.add(update);
    }

    final groupNotifier = notifyUpdateGroup;
    if (eligible.length > 2 && groupNotifier != null) {
      try {
        await groupNotifier([
          for (final update in eligible)
            (bookId: update.book.id, title: update.book.title),
        ]);
        for (final update in eligible) {
          await dao.setAppValue(
            '$_notifiedUpdateVersionKey${update.book.id}',
            update.book.version.toString(),
          );
        }
        return;
      } catch (error) {
        AppLog.error('catalog_group_notification_failed', error);
      }
    }

    for (final update in eligible) {
      if (await _notify(update.book.title, true, bookId: update.book.id)) {
        await dao.setAppValue(
          '$_notifiedUpdateVersionKey${update.book.id}',
          update.book.version.toString(),
        );
      }
    }
  }

  /// Catalog pages contain summaries; preserve downloaded files and local state.
  Future<void> savePage(List<RemoteBook> books) async {
    if (books.isEmpty) return;
    final diff = await classifyPage(books);
    // Older servers may include chapters. Keep the full metadata path for them.
    if (books.any((book) => book.chapters.isNotEmpty)) {
      for (final book in books) {
        await save(book);
      }
      await _notifyChanges(diff);
      return;
    }
    final summaries = <LocalBook>[];
    for (final book in books) {
      final old = diff.localBooks[book.id];
      final localCover = old?.coverUrl;
      summaries.add(
        LocalBook(
          id: book.id,
          title: book.title,
          description: book.description,
          coverUrl: localCover != null && !isRemoteCoverUrl(localCover)
              ? localCover
              : book.coverImage,
          pdfPath:
              book.pdfPath ??
              (book.type.toUpperCase() == 'PDF' ? old?.pdfPath : null),
          chapterCount: book.chaptersCount ?? old?.chapterCount,
          categoryName: book.hasCategoryId
              ? book.categoryName
              : book.categoryName ?? old?.categoryName,
          categoryId: book.hasCategoryId ? book.categoryId : old?.categoryId,
          authorName: book.author.name.isEmpty
              ? old?.authorName
              : book.author.name,
          scholarName: book.scholarName ?? old?.scholarName,
          type: LocalBookTypeX.fromDb(book.type),
          swipeDirection: SwipeDirectionX.fromDb(book.swipeDirection),
          version: old?.version ?? book.version,
          isComplete: book.isComplete,
        ),
      );
    }
    await dao.saveCatalogPage(summaries, diff.localBooks.keys.toSet());
    await _notifyChanges(diff);
  }

  Future<void> save(
    RemoteBook book, {
    bool downloadCover = false,
    bool updateVersions = false,
    bool notify = false,
  }) async {
    final existing = await dao.getBook(book.id);

    if (existing == null) {
      final localBook = LocalBook(
        id: book.id,
        title: book.title,
        description: book.description,
        chapterCount: book.chaptersCount,
        categoryName: book.categoryName,
        categoryId: book.categoryId,
        authorName: book.author.name.isEmpty ? null : book.author.name,
        scholarName: book.scholarName,
        // When a caller is going to download the cover (e.g. downloadBook),
        // do not store the remote URL here; it will be replaced with the
        // local file path once the download completes.
        coverUrl: downloadCover ? null : book.coverImage,
        pdfPath: book.pdfPath,
        type: LocalBookTypeX.fromDb(book.type),
        swipeDirection: SwipeDirectionX.fromDb(book.swipeDirection),
        version: book.version,
        isComplete: book.isComplete,
      );
      await dao.insertBook(localBook);

      if (notify && _notifiedNewBookIds.add(book.id)) {
        await _notify(book.title, false, bookId: book.id);
      }
    } else {
      // Keep an existing downloaded cover unless we are explicitly downloading it.
      // When downloading, leave the stored cover_url untouched; the caller will
      // replace it with a local file path once the download succeeds. This avoids
      // writing a remote URL back into the database after it has already been
      // localized, and keeps a previously-downloaded cover if the update fails.
      String? coverUrl;
      if (downloadCover) {
        coverUrl = existing.coverUrl;
      } else if (existing.coverUrl != null &&
          !isRemoteCoverUrl(existing.coverUrl)) {
        coverUrl = existing.coverUrl;
      } else {
        coverUrl = book.coverImage;
      }

      final localBook = LocalBook(
        id: book.id,
        title: book.title,
        description: book.description,
        chapterCount: book.chaptersCount ?? existing.chapterCount,
        categoryName: book.hasCategoryId
            ? book.categoryName
            : book.categoryName ?? existing.categoryName,
        categoryId: book.hasCategoryId ? book.categoryId : existing.categoryId,
        authorName: book.author.name.isEmpty
            ? existing.authorName
            : book.author.name,
        scholarName: book.scholarName ?? existing.scholarName,
        coverUrl: coverUrl,
        pdfPath:
            book.pdfPath ??
            (book.type.toUpperCase() == 'PDF' ? existing.pdfPath : null),
        type: LocalBookTypeX.fromDb(book.type),
        swipeDirection: SwipeDirectionX.fromDb(book.swipeDirection),
        version: updateVersions ? book.version : existing.version,
        isComplete: book.isComplete,
      );
      if (updateVersions) {
        await dao.updateBookMetadata(localBook);
      } else {
        await dao.updateBookInfo(localBook);
      }

      if (notify && book.version > existing.version) {
        await _notifyUpdatedBooks([
          _PendingCatalogUpdate(book, existing.version),
        ]);
      }
    }

    for (final summary in book.chapters) {
      final existingChapter = await dao.getChapter(summary.id);
      final localChapter = LocalChapter(
        id: summary.id,
        bookId: book.id,
        title: summary.title,
        description: summary.description,
        sortOrder: summary.orderIndex,
        version: summary.version,
      );
      if (existingChapter == null) {
        await dao.insertChapter(localChapter);
      } else {
        // Update title/order/description, but keep the existing content version
        // unless we are explicitly updating versions (e.g. during a full sync).
        if (updateVersions) {
          await dao.updateChapterMetadata(localChapter);
        } else {
          await dao.updateChapterInfo(localChapter);
        }
      }
    }
  }
}

class CatalogPageDiff {
  const CatalogPageDiff({
    required this.localBooks,
    required this.newBooks,
    required this.updatedBooks,
    required this.unchangedBooks,
  });

  final Map<String, LocalBook> localBooks;
  final List<RemoteBook> newBooks;
  final List<RemoteBook> updatedBooks;
  final List<RemoteBook> unchangedBooks;
}

typedef CatalogNotificationBook = ({String bookId, String title});

class _PendingCatalogUpdate {
  const _PendingCatalogUpdate(this.book, this.localVersion);

  final RemoteBook book;
  final int localVersion;
}
