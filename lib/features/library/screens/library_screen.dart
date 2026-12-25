import 'dart:async';

import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/common/widgets/error_view.dart';
import 'package:book_store/common/widgets/book_card.dart';
import 'package:book_store/common/widgets/category_filter_header.dart';
import 'package:book_store/core/widgets/design/feature_empty_state.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/features/catalog/application/catalog_service.dart';
import 'package:book_store/features/catalog/application/category_catalog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final catalog = Get.find<CatalogService>();
  final sync = Get.find<SyncManager>();
  final _scroll = ScrollController();
  final _search = TextEditingController();
  late final browser = catalog.createBrowser();
  Worker? _revisionWorker;
  Worker? _categoryWorker;
  Timer? _searchTimer;
  String query = '';
  LocalBookType? format;
  String? category;
  bool offlineOnly = false;
  double _categoryOffset = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadMore);
    _revisionWorker = ever(catalog.revision, (_) => browser.reload());
    unawaited(_applyFilters());
    _categoryWorker = ever(Get.find<CategoryCatalog>().categories, (_) {
      if (mounted && category != null &&
          !Get.find<CategoryCatalog>().categories.containsKey(category)) {
        _changeFilters(() => category = null);
        notifyCategoryRemoved(context);
      }
    });
  }

  void _loadMore() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 400) {
      unawaited(browser.loadMore());
    }
  }

  Future<void> _applyFilters() => browser.reset(
    query: query,
    type: format,
    category: category,
    downloadedOnly: offlineOnly,
  );

  void _changeFilters(VoidCallback change) {
    setState(change);
    unawaited(_applyFilters());
  }

  void _searchChanged(String value) {
    setState(() => query = value.trim());
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), _applyFilters);
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _revisionWorker?.dispose();
    _categoryWorker?.dispose();
    browser.dispose();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      query = '';
      format = null;
      category = null;
      offlineOnly = false;
    });
    unawaited(_applyFilters());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(UiCopy.text(context, 'Library'))),
      body: Obx(() {
        final books = browser.books.toList();
        final labels = catalog.categoryLabelsFor(
          Localizations.localeOf(context).languageCode,
        );
        return CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    hintText: UiCopy.text(context, 'Search the collection'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: UiCopy.text(context, 'Clear filters'),
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => _changeFilters(() {
                              _search.clear();
                              query = '';
                            }),
                          ),
                  ),
                  onChanged: _searchChanged,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    Center(
                      child: ChoiceChip(
                        label: Text(UiCopy.text(context, 'All formats')),
                        selected: format == null,
                        onSelected: (_) => _changeFilters(() => format = null),
                      ),
                    ),
                    for (final type in LocalBookType.values) ...[
                      const SizedBox(width: 8),
                      Center(
                        child: ChoiceChip(
                          label: Text(
                            UiCopy.text(context, switch (type) {
                              LocalBookType.pdf => 'PDF',
                              LocalBookType.text => 'Text',
                              LocalBookType.image => 'Image',
                            }),
                          ),
                          selected: format == type,
                          onSelected: (_) =>
                              _changeFilters(() => format = type),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Center(
                      child: FilterChip(
                        label: Text(UiCopy.text(context, 'Offline')),
                        selected: offlineOnly,
                        onSelected: (value) =>
                            _changeFilters(() => offlineOnly = value),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverLayoutBuilder(
              builder: (context, constraints) {
                _categoryOffset = constraints.precedingScrollExtent;
                return CategoryFilterHeader(
                  labels: labels,
                  selected: category,
                  onChanged: (value) {
                    _changeFilters(() => category = value);
                    revealCategoryList(_scroll, _categoryOffset);
                  },
                );
              },
            ),
            if (books.isEmpty && browser.isLoading.value)
              const SliverToBoxAdapter(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (books.isEmpty && browser.error.value != null)
              SliverToBoxAdapter(
                child: ErrorView(
                  message: browser.error.value.toString(),
                  onRetry: _applyFilters,
                ),
              )
            else if (books.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: FeatureEmptyState(
                  icon: Icons.manage_search_rounded,
                  title: UiCopy.text(context, 'No books found'),
                  message: UiCopy.text(
                    context,
                    'Try a different title or change your filters.',
                  ),
                  actionLabel: UiCopy.text(context, 'Clear filters'),
                  onAction: _clearFilters,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      if (index == books.length) {
                        return Center(
                          child: TextButton(
                            onPressed: browser.loadMore,
                            child: Text(UiCopy.text(context, 'Load more')),
                          ),
                        );
                      }
                      final book = books[index];
                      return Obx(
                        () => BookCard(
                          key: ValueKey(book.id),
                          book: book,
                          isDownloaded:
                              catalog.downloadedBooks[book.id] ?? false,
                          isDownloading: sync.isBookDownloading(book.id),
                          isPaused: sync.pausedBookIds.contains(book.id),
                          progressPercent: catalog.bookProgress[book.id] ?? 0,
                          isFavorite: catalog.bookFavorites[book.id] ?? false,
                          onTap: () => catalog.openBook(book),
                          onDownload: () => catalog.downloadBook(book),
                          onFavorite: () => catalog.toggleFavorite(book),
                        ),
                      );
                    },
                    childCount: books.length + (browser.hasMore.value ? 1 : 0),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}
