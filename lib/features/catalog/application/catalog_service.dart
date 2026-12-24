import 'package:book_store/common/utils/snackbar_helper.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/exceptions/storage_exceptions.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/book_details/presentation/arguments/book_details_args.dart';
import 'package:book_store/features/catalog/application/catalog_browser.dart';
import 'package:book_store/features/catalog/domain/catalog_categories.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

/// Shared catalog state. Each screen owns its own filters and scroll position.
class CatalogService extends GetxService {
  CatalogService(this.repository, this.sync, this.settings);
  final BookRepository repository;
  final SyncManager sync;
  final SettingsRepository settings;

  late final CatalogBrowser homeBrowser = createBrowser();
  RxList<LocalBook> get books => homeBrowser.books;
  final categoryLabels = <String, String>{}.obs;
  final revision = 0.obs;
  final downloadedBooks = <String, bool>{}.obs;
  final bookProgress = <String, double>{}.obs;
  final bookFavorites = <String, bool>{}.obs;
  final isLoading = false.obs;
  int _refreshGeneration = 0;
  Worker? _contentWorker;

  @override
  void onInit() {
    super.onInit();
    _contentWorker = ever(repository.contentVersion, (_) async {
      try {
        await refresh(offlineOnly: settings.offlineMode.value);
      } catch (_) {
        // The next catalog refresh can retry.
      }
    });
  }

  CatalogBrowser createBrowser() => CatalogBrowser(repository, _mergeStats);

  void _mergeStats(
    Map<String, ({bool downloaded, double progress, bool favorite})> stats,
  ) {
    downloadedBooks.addAll({
      for (final e in stats.entries) e.key: e.value.downloaded,
    });
    bookProgress.addAll({
      for (final e in stats.entries) e.key: e.value.progress,
    });
    bookFavorites.addAll({
      for (final e in stats.entries) e.key: e.value.favorite,
    });
  }

  Future<void> loadCategories() async {
    final names = await repository.getCatalogCategories();
    final labels = <String, String>{};
    var hasUncategorized = false;
    for (final name in names) {
      final trimmed = name?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        hasUncategorized = true;
      } else {
        labels['catalog:${trimmed.toLowerCase()}'] = trimmed;
      }
    }
    if (hasUncategorized) {
      if (CatalogCategories.showSamples) {
        for (final name in CatalogCategories.samples) {
          labels['sample:$name'] = name;
        }
      } else {
        labels['uncategorized'] = 'Uncategorized';
      }
    }
    categoryLabels.assignAll(labels);
  }

  Future<List<LocalBook>> refresh({required bool offlineOnly}) async {
    final generation = ++_refreshGeneration;
    isLoading.value = books.isEmpty;
    try {
      await loadCategories();
      if (generation != _refreshGeneration) return books.toList();
      await homeBrowser.setDownloadedOnly(offlineOnly);
      if (generation != _refreshGeneration) return books.toList();
      if (homeBrowser.error.value != null) throw homeBrowser.error.value!;
      revision.value++;
      return books.toList();
    } finally {
      if (generation == _refreshGeneration) isLoading.value = false;
    }
  }

  Future<void> setHomeCategory(String? category) =>
      homeBrowser.setCategory(category);

  void openBook(LocalBook book) =>
      Get.toNamed(Routes.bookDetails, arguments: BookDetailsArgs(book: book));

  Future<void> toggleFavorite(LocalBook book) async {
    final value = !(bookFavorites[book.id] ?? false);
    await repository.setBookFavorite(book.id, value);
    bookFavorites[book.id] = value;
  }

  Future<void> downloadBook(LocalBook book) async {
    try {
      if (sync.pausedBookIds.contains(book.id)) {
        await sync.resumeBook(book.id);
      } else {
        await sync.downloadBook(book.id);
      }
      await refresh(offlineOnly: settings.offlineMode.value);
      SnackbarHelper.show(AppTexts.homeBookDownloaded(book.title));
    } on StorageFullException catch (e) {
      SnackbarHelper.show(e.toString());
    } on DioException catch (e) {
      if (!CancelToken.isCancel(e))
        SnackbarHelper.show(AppTexts.homeDownloadFailed);
    } catch (_) {
      SnackbarHelper.show(AppTexts.homeDownloadFailed);
    }
  }

  @override
  void onClose() {
    _contentWorker?.dispose();
    _refreshGeneration++;
    homeBrowser.dispose();
    super.onClose();
  }
}
