import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/catalog/domain/catalog_categories.dart';
import 'package:get/get.dart';

/// Independent, bounded browsing state for one collection view.
class CatalogBrowser {
  CatalogBrowser(this.repository, this.onStats);

  final BookRepository repository;
  final void Function(
    Map<String, ({bool downloaded, double progress, bool favorite})>,
  )
  onStats;
  final books = <LocalBook>[].obs;
  final isLoading = false.obs;
  final hasMore = false.obs;
  final error = Rxn<Object>();
  String? _after;
  String? _query;
  String? _category;
  LocalBookType? _type;
  bool _downloadedOnly = false;
  int _generation = 0;

  Future<void> reset({
    String? query,
    String? category,
    LocalBookType? type,
    bool downloadedOnly = false,
  }) async {
    _generation++;
    _query = query;
    _category = category;
    _type = type;
    _downloadedOnly = downloadedOnly;
    _after = null;
    books.clear();
    hasMore.value = true;
    isLoading.value = false;
    await loadMore();
  }

  Future<void> reload() => reset(
    query: _query,
    category: _category,
    type: _type,
    downloadedOnly: _downloadedOnly,
  );

  Future<void> setCategory(String? category) => reset(
    query: _query,
    category: category,
    type: _type,
    downloadedOnly: _downloadedOnly,
  );

  Future<void> setDownloadedOnly(bool value) => reset(
    query: _query,
    category: _category,
    type: _type,
    downloadedOnly: value,
  );

  Future<void> loadMore() async {
    if (isLoading.value || !hasMore.value) return;
    final generation = _generation;
    isLoading.value = true;
    error.value = null;
    try {
      final found = <LocalBook>[];
      var cursor = _after;
      var more = true;
      const size = 40;
      while (found.length < size && more) {
        final count = size - found.length;
        final rows = await repository.getBooksPage(
          after: cursor,
          query: _query,
          type: _type,
          category: _category,
          downloadedOnly: _downloadedOnly,
          limit: count,
        );
        if (generation != _generation) return;
        more = rows.length == count;
        if (rows.isEmpty) break;
        cursor = rows.last.id;
        found.addAll(
          rows.where(
            (book) =>
                _category == null ||
                CatalogCategories.keyFor(book) == _category,
          ),
        );
      }
      final stats = await repository.getCatalogStats(
        ids: found.map((b) => b.id).toSet(),
      );
      if (generation != _generation) return;
      onStats(stats);
      _after = cursor;
      books.addAll(found);
      hasMore.value = more;
    } catch (e) {
      if (generation == _generation) error.value = e;
    } finally {
      if (generation == _generation) isLoading.value = false;
    }
  }

  void dispose() => _generation++;
}
