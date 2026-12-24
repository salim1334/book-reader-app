import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/book_details/presentation/arguments/book_details_args.dart';
import 'package:book_store/features/favorites/domain/favorite_page.dart';
import 'package:book_store/features/chapter_reader/presentation/arguments/chapter_reader_args.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class FavoritesController extends GetxController {
  FavoritesController(this._repository);
  final BookRepository _repository;

  final isLoading = false.obs;
  final favoriteBooks = <LocalBook>[].obs;
  final favoriteChapters = <LocalChapter>[].obs;
  final favoritePages = <FavoritePage>[].obs;
  final chapterBooks = <String, LocalBook>{}.obs;
  final loadError = false.obs;
  int _loadGeneration = 0;
  Worker? _favoriteWorker;

  @override
  Future<void> onInit() async {
    super.onInit();
    _favoriteWorker = ever(_repository.favoriteVersion, (_) => load());

    await load();
  }

  Future<void> load() async {
    final generation = ++_loadGeneration;
    try {
      if (favoriteBooks.isEmpty &&
          favoriteChapters.isEmpty &&
          favoritePages.isEmpty) {
        isLoading.value = true;
      }
      loadError.value = false;
      final results = await Future.wait([
        _repository.getFavoriteBooks(),
        _repository.getFavoriteChapters(),
        _repository.getFavoritePages(),
      ]);
      final books = results[0] as List<LocalBook>;
      final chapters = results[1] as List<LocalChapter>;
      final pages = results[2] as List<Map<String, Object?>>;
      final ids = chapters.map((c) => c.bookId).toSet();
      final parents = await _repository.getBooksByIds(ids);
      if (generation != _loadGeneration) return;
      favoriteBooks.assignAll(books);
      favoriteChapters.assignAll(chapters);
      favoritePages.assignAll(pages.map(FavoritePage.fromRow).whereType<FavoritePage>());
      chapterBooks.assignAll({
        for (final book in parents)
          book.id: book,
      });
    } catch (e) {
      if (generation == _loadGeneration) loadError.value = true;
      AppLog.error('favoritescontroller_load_error', e);
    } finally {
      if (generation == _loadGeneration) isLoading.value = false;
    }
  }

  void openBook(LocalBook book) {
    Get.toNamed(Routes.bookDetails, arguments: BookDetailsArgs(book: book));
  }

  Future<void> openChapter(LocalChapter chapter) async {
    final book = await _repository.getBook(chapter.bookId);
    if (book == null) {
      debugPrint('Book not found for chapter ${chapter.id}');
      return;
    }
    if (!chapter.isDownloaded) {
      openBook(book);
      return;
    }
    Get.toNamed(
      Routes.chapterReader,
      arguments: ChapterReaderArgs(book: book, chapter: chapter),
    );
  }

  Future<void> openPage(FavoritePage page) async {
    final book = await _repository.getBook(page.bookId);
    final chapter = await _repository.getChapter(page.chapterId);
    if (book == null || chapter == null) return;

    Get.toNamed(
      Routes.chapterReader,
      arguments: ChapterReaderArgs(
        book: book,
        chapter: chapter,
        initialPageIndex: page.pageIndex,
      ),
    );
  }

  Future<void> removePageFavorite(FavoritePage page) async {
    await _repository.setPageFavorite(
      bookId: page.bookId,
      chapterId: page.chapterId,
      pageIndex: page.pageIndex,
      favorite: false,
    );
    await load();
  }

  // remove chapters favorite
  Future<void> removeChapterFavorite(LocalChapter chapter) async {
    await _repository.setChapterFavorite(chapter.id, false);
    await load();
  }

  // remove books favorite
  Future<void> removeBooksFavorite(LocalBook book) async {
    await _repository.setBookFavorite(book.id, false);
    await load();
  }

  Future<void> restoreBook(LocalBook book) async {
    await _repository.setBookFavorite(book.id, true);
    await load();
  }

  Future<void> restoreChapter(LocalChapter chapter) async {
    await _repository.setChapterFavorite(chapter.id, true);
    await load();
  }

  Future<void> restorePage(FavoritePage page) async {
    await _repository.setPageFavorite(
      bookId: page.bookId,
      chapterId: page.chapterId,
      pageIndex: page.pageIndex,
      favorite: true,
    );
    await load();
  }

  @override
  void onClose() {
    _loadGeneration++;
    _favoriteWorker?.dispose();
    super.onClose();
  }
}
