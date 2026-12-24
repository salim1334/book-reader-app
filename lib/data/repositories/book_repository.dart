import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/database_helper.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/download_manager.dart';
import 'package:get/get.dart';

/// Repository providing access to the offline/template schema.
class BookRepository extends GetxService {
  late final BookDao _dao;

  Future<BookRepository> init({BookDao? dao}) async {
    _dao = dao ?? BookDao(await DatabaseHelper.instance.database);
    return this;
  }

  Future<List<LocalBook>> getBooks() => _dao.getBooks();

  Future<List<LocalBook>> getBooksPage({
    String? after,
    String? query,
    LocalBookType? type,
    String? category,
    bool downloadedOnly = false,
    int limit = 40,
  }) => _dao.getBooksPage(
    after: after,
    query: query,
    type: type,
    category: category,
    downloadedOnly: downloadedOnly,
    limit: limit,
  );

  Future<List<String?>> getCatalogCategories() => _dao.getCatalogCategories();

  Future<Map<String, ({bool downloaded, double progress, bool favorite})>>
  getCatalogStats({Set<String>? ids}) => _dao.getCatalogStats(ids: ids);

  Future<LocalBook?> getBook(String id) => _dao.getBook(id);

  Future<List<LocalBook>> getBooksByIds(Set<String> ids) =>
      _dao.getBooksByIds(ids);

  Future<Map<String, ({int total, int downloaded})>> getChapterCounts() =>
      _dao.getChapterCounts();

  Future<List<LocalChapter>> getChaptersByIds(Set<String> ids) =>
      _dao.getChaptersByIds(ids);

  Future<List<LocalChapter>> getChapters(String bookId) =>
      _dao.getChapters(bookId);

  Future<LocalChapter?> getChapter(String chapterId) =>
      _dao.getChapter(chapterId);

  Future<bool> hasReadingProgress() => _dao.hasReadingProgress();

  Future<Map<String, Object?>?> getLastReadingProgress() =>
      _dao.getLastReadingProgress();

  Future<String?> getLastDownloadedChapterId(String bookId) =>
      _dao.getLastDownloadedChapterId(bookId);

  final favoriteVersion = 0.obs;
  final contentVersion = 0.obs;

  Future<String?> getAudioSession() => _dao.getAppValue('audio_session');
  Future<void> saveAudioSession(String value) =>
      _dao.setAppValue('audio_session', value);

  Future<int> getPdfPosition(String bookId, {int? revision}) =>
      _dao.getPdfPosition(bookId, revision: revision);
  Future<({int page, int? totalPages})?> getPdfReadingInfo(
    String bookId, {
    int? revision,
  }) => _dao.getPdfReadingInfo(bookId, revision: revision);
  Future<void> savePdfPosition(
    String bookId,
    int page, {
    int? pageCount,
    int? revision,
  }) => _dao.savePdfPosition(
    bookId,
    page,
    pageCount: pageCount,
    revision: revision,
  );
  Future<List<Map<String, Object?>>> getReadingHistory({
    int limit = 6,
    int offset = 0,
  }) => _dao.getReadingHistory(limit: limit, offset: offset);
  Future<void> removeReadingHistory(String bookId) =>
      _dao.removeReadingHistory(bookId);
  Future<List<LocalPdfAudioPart>> getPdfAudioParts(String bookId) =>
      _dao.getPdfAudioParts(bookId);
  Future<void> savePdfDownload(
    String bookId,
    String path,
    int version,
    List<LocalPdfAudioPart> parts,
  ) => _dao.savePdfDownload(bookId, path, version, parts);

  Future<int?> getAudioPosition(String partId, int recordingVersion) =>
      _dao.getAudioPosition(partId, recordingVersion);
  Future<Map<String, int>> getAudioPositions(List<String> partIds) =>
      _dao.getAudioPositions(partIds);
  Future<({String partId, int recordingVersion, int positionMs})?>
  getLatestAudioPosition(List<({String partId, int recordingVersion})> parts) =>
      _dao.getLatestAudioPosition(parts);

  Future<void> saveAudioPosition(
    String partId,
    int recordingVersion,
    int positionMs,
  ) => _dao.saveAudioPosition(partId, recordingVersion, positionMs);

  Future<void> saveProgress({
    required String bookId,
    required String chapterId,
    required int lastPositionMs,
    required int lastPageIndex,
    double chapterProgressPercent = 0.0,
  }) => _dao.saveReadingProgress(
    bookId: bookId,
    chapterId: chapterId,
    lastPositionMs: lastPositionMs,
    lastPageIndex: lastPageIndex,
    chapterProgressPercent: chapterProgressPercent,
  );

  Future<Map<String, Object?>?> getReadingProgress({
    required String bookId,
    required String chapterId,
  }) => _dao.getReadingProgress(bookId: bookId, chapterId: chapterId);

  Future<double> getBookProgressPercent(String bookId) =>
      _dao.getBookProgressPercent(bookId);

  Future<Map<String, double>> getChaptersProgressPercent(String bookId) =>
      _dao.getChaptersProgressPercent(bookId);

  Future<void> clearReadingProgress() => _dao.clearReadingProgress();

  Future<bool> isBookmarked({
    required String bookId,
    required String chapterId,
  }) => _dao.isBookmarked(bookId: bookId, chapterId: chapterId);

  Future<void> toggleBookmark({
    required String bookId,
    required String chapterId,
  }) => _dao.toggleBookmark(bookId: bookId, chapterId: chapterId);

  Future<int> countBooks() => _dao.countBooks();

  Future<int> countChapters() => _dao.countChapters();

  Future<void> clearContent() async {
    await Get.find<DownloadManager>().clearDownloads();
    await _dao.clearBookContent();
    contentVersion.value++;
  }

  Future<void> deleteBook(String bookId) async {
    await Get.find<DownloadManager>().deleteBookAssets(bookId);
    await _dao.clearBookContent(bookId: bookId);
    contentVersion.value++;
  }

  Future<List<Map<String, Object?>>> getDownloadQueue({
    String? status,
    String? bookId,
  }) => _dao.getQueue(status: status, bookId: bookId);

  Future<void> deleteBookQueue(String bookId) => _dao.deleteBookQueue(bookId);

  Future<void> recordDownloadedAsset({
    required String chapterId,
    required String assetType,
    required String filePath,
    int? sortOrder,
  }) => _dao.insertDownloadedAsset(
    chapterId: chapterId,
    assetType: assetType,
    filePath: filePath,
    sortOrder: sortOrder,
  );

  Future<List<Map<String, Object?>>> getChapterAssets(
    String chapterId, {
    String? assetType,
  }) => _dao.getDownloadedAssets(chapterId, assetType: assetType);

  Future<List<Map<String, Object?>>> getBookChapterAudioAssets(String bookId) =>
      _dao.getBookChapterAudioAssets(bookId);

  Future<bool> isBookFavorite(String bookId) => _dao.isBookFavorite(bookId);

  Future<void> setBookFavorite(String bookId, bool favorite) async {
    await _dao.setBookFavorite(bookId, favorite);
    // notify any listeners who needed to refresh the favorite list
    favoriteVersion.value++;
    return;
  }

  Future<bool> isChapterFavorite(String chapterId) =>
      _dao.isChapterFavorite(chapterId);

  Future<void> setChapterFavorite(String chapterId, bool favorite) async {
    await _dao.setChapterFavorite(chapterId, favorite);

    // notify any listeners who needed to refresh the favorite list
    favoriteVersion.value++;
    return;
  }

  Future<List<LocalBook>> getFavoriteBooks() => _dao.getFavoriteBooks();

  Future<List<LocalChapter>> getFavoriteChapters({String? bookId}) =>
      _dao.getFavoriteChapters(bookId: bookId);

  Future<List<LocalBook>> searchBooks(String query) => _dao.searchBooks(query);

  Future<List<LocalChapter>> searchChapters(String query) =>
      _dao.searchChapters(query);

  Future<bool> isPageFavorite({
    required String bookId,
    required String chapterId,
    required int pageIndex,
  }) => _dao.isPageFavorite(
    bookId: bookId,
    chapterId: chapterId,
    pageIndex: pageIndex,
  );

  Future<void> setPageFavorite({
    required String bookId,
    required String chapterId,
    required int pageIndex,
    required bool favorite,
  }) async {
    await _dao.setPageFavorite(
      bookId: bookId,
      chapterId: chapterId,
      pageIndex: pageIndex,
      favorite: favorite,
    );

    // notify any listeners who needed to refresh the favorite list
    favoriteVersion.value++;
    return;
  }

  Future<List<Map<String, Object?>>> getFavoritePages({String? bookId}) =>
      _dao.getFavoritePages(bookId: bookId);

  Future<void> deleteQueueItem(String chapterId) async {
    await _dao.deleteQueueItem(chapterId);
    await Get.find<DownloadManager>().deleteChapterAssets(chapterId);
  }
}
