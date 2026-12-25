import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/models/remote_book.dart';

/// Writes catalog metadata without replacing downloaded content.
class CatalogMetadataStore {
  CatalogMetadataStore(this.dao, this.notify);
  final BookDao dao;
  final Future<void> Function(String title, bool update) notify;
  final _notifiedNewBookIds = <String>{};
  final _notifiedUpdateVersions = <String, int>{};

  Future<void> _notify(String title, bool update) async {
    try {
      await notify(title, update);
    } catch (error) {
      AppLog.error('catalog_notification_failed', error);
    }
  }

  /// Catalog pages contain summaries; preserve downloaded files and local state.
  Future<void> savePage(List<RemoteBook> books) async {
    if (books.isEmpty) return;
    // Older servers may include chapters. Keep the full metadata path for them.
    if (books.any((book) => book.chapters.isNotEmpty)) {
      for (final book in books) {
        await save(book, notify: true);
      }
      return;
    }
    final previous = {
      for (final book in await dao.getBooksByIds(
        books.map((b) => b.id).toSet(),
      ))
        book.id: book,
    };
    final summaries = <LocalBook>[];
    for (final book in books) {
      final old = previous[book.id];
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
          categoryName: book.hasCategoryId ? book.categoryName : book.categoryName ?? old?.categoryName,
          categoryId: book.hasCategoryId ? book.categoryId : old?.categoryId,
          authorName: book.author.name.isEmpty
              ? old?.authorName
              : book.author.name,
          scholarName: book.scholarName ?? old?.scholarName,
          type: LocalBookTypeX.fromDb(book.type),
          swipeDirection: SwipeDirectionX.fromDb(book.swipeDirection),
          version: old?.version ?? book.version,
        ),
      );
    }
    await dao.saveCatalogPage(summaries, previous.keys.toSet());
    for (final book in books) {
      final old = previous[book.id];
      if (old == null && _notifiedNewBookIds.add(book.id)) {
        await _notify(book.title, false);
      } else if (old != null &&
          book.version > old.version &&
          book.version > (_notifiedUpdateVersions[book.id] ?? 0)) {
        _notifiedUpdateVersions[book.id] = book.version;
        await _notify(book.title, true);
      }
    }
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
      );
      await dao.insertBook(localBook);

      if (notify && _notifiedNewBookIds.add(book.id)) {
        await _notify(book.title, false);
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
        categoryName: book.hasCategoryId ? book.categoryName : book.categoryName ?? existing.categoryName,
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
      );
      if (updateVersions) {
        await dao.updateBookMetadata(localBook);
      } else {
        await dao.updateBookInfo(localBook);
      }

      if (notify && book.version > existing.version) {
        final lastNotified = _notifiedUpdateVersions[book.id] ?? 0;
        if (book.version > lastNotified) {
          _notifiedUpdateVersions[book.id] = book.version;
          await _notify(book.title, true);
        }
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
