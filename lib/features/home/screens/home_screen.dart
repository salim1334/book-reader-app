import 'dart:async';

import 'package:book_store/common/widgets/book_card.dart';
import 'package:book_store/common/widgets/category_filter_header.dart';
import 'package:book_store/core/widgets/design/feature_empty_state.dart';
import 'package:book_store/common/widgets/error_view.dart';
import 'package:book_store/common/widgets/loading_indicator.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/features/home/controllers/home_controller.dart';
import 'package:book_store/features/home/widgets/continue_reading_card.dart';
import 'package:book_store/features/home/widgets/home_empty_state.dart';
import 'package:book_store/features/catalog/application/category_catalog.dart';
import 'package:book_store/features/home/widgets/more_books_banner.dart';
import 'package:book_store/core/widgets/design/section_heading.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../routes/app_routes.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final controller = Get.find<HomeController>();
  final _scroll = ScrollController();
  String? _category;
  double _categoryOffset = 0;
  Worker? _categoryWorker;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadMore);
    _categoryWorker = ever(Get.find<CategoryCatalog>().categories, (_) {
      if (mounted && _category != null &&
          !Get.find<CategoryCatalog>().categories.containsKey(_category)) {
        setState(() => _category = null);
        unawaited(controller.catalog.setHomeCategory(null));
        notifyCategoryRemoved(context);
      }
    });
  }

  void _loadMore() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 400) {
      unawaited(controller.catalog.homeBrowser.loadMore());
    }
  }

  @override
  void dispose() {
    _categoryWorker?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Obx(() {
          if (controller.isLoading.value) {
            return const LoadingIndicator();
          }

          final error = controller.errorMessage.value;
          if (error != null) {
            return ErrorView(message: error, onRetry: controller.checkForBooks);
          }

          final recent = controller.readingHistory.take(6).toList();

          if (controller.catalog.homeBrowser.isLoading.value &&
              controller.books.isEmpty) {
            return const LoadingIndicator();
          }
          final browseError = controller.catalog.homeBrowser.error.value;
          if (browseError != null && controller.books.isEmpty) {
            return ErrorView(
              message: browseError.toString(),
              onRetry: controller.checkForBooks,
            );
          }
          final showBanner = controller.showMoreBooksHint.value;
          final books = controller.books.toList();
          final browser = controller.catalog.homeBrowser;
          final labels = controller.catalog.categoryLabelsFor(
            Localizations.localeOf(context).languageCode,
          );

          return RefreshIndicator(
            onRefresh: controller.checkForBooks,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            UiCopy.legacy(
                              context,
                              'homeTitle',
                              AppTexts.homeTitle,
                            ),
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            UiCopy.legacy(
                              context,
                              'homeSubtitle',
                              AppTexts.homeSubtitle,
                            ),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // "More books online" hint
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Get.toNamed(Routes.search),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  UiCopy.text(
                                    context,
                                    'Search books and chapters',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (showBanner)
                  const SliverToBoxAdapter(
                    child: MoreBooksBanner(showMoreBooks: true),
                  ),

                if (recent.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: SectionHeading(
                      title: UiCopy.text(context, 'Continue reading'),
                      action: TextButton(
                        onPressed: () => Get.toNamed(Routes.readingHistory),
                        child: Text(UiCopy.text(context, 'See all')),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height:
                          148 +
                          (MediaQuery.textScalerOf(context).scale(16) - 16)
                                  .clamp(0, 64) *
                              4,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        scrollDirection: Axis.horizontal,
                        itemCount: recent.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, index) => SizedBox(
                          width: 310,
                          child: ContinueReadingCard(
                            reading: recent[index],
                            onTap: () =>
                                controller.openContinueReading(recent[index]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                SliverToBoxAdapter(
                  child: SectionHeading(
                    title: UiCopy.text(context, 'Explore the collection'),
                    subtitle: UiCopy.text(context, 'Browse available books'),
                  ),
                ),
                SliverLayoutBuilder(
                  builder: (context, constraints) {
                    _categoryOffset = constraints.precedingScrollExtent;
                    return CategoryFilterHeader(
                      labels: labels,
                      selected: _category,
                      onChanged: (category) {
                        setState(() => _category = category);
                        unawaited(controller.catalog.setHomeCategory(category));
                        revealCategoryList(_scroll, _categoryOffset);
                      },
                    );
                  },
                ),
                // Books List
                if (books.isEmpty && _category == null)
                  SliverToBoxAdapter(
                    child: HomeEmptyState(
                      isChecking: controller.isCheckingForBooks.value,
                      onCheckForBooks: controller.checkForBooks,
                    ),
                  )
                else if (books.isEmpty)
                  SliverToBoxAdapter(
                    child: FeatureEmptyState(
                      icon: Icons.category_outlined,
                      title: UiCopy.text(context, 'No books found'),
                      message: UiCopy.text(
                        context,
                        'Try a different title or change your filters.',
                      ),
                      actionLabel: UiCopy.text(context, 'Clear filters'),
                      onAction: () {
                        setState(() => _category = null);
                        unawaited(controller.catalog.setHomeCategory(null));
                      },
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          if (index == books.length) {
                            return Center(
                              child: browser.error.value != null
                                  ? TextButton(
                                      onPressed: browser.loadMore,
                                      child: Text(
                                        UiCopy.text(context, 'Retry'),
                                      ),
                                    )
                                  : TextButton(
                                      onPressed: browser.loadMore,
                                      child: Text(
                                        UiCopy.text(context, 'Load more'),
                                      ),
                                    ),
                            );
                          }
                          final book = books[index];

                          return Obx(() {
                            final isDownloaded =
                                controller.downloadedBooks[book.id] ?? false;

                            final isFavorite =
                                controller.bookFavorites[book.id] ?? false;
                            final syncManager = Get.find<SyncManager>();
                            final isDownloading = syncManager.isBookDownloading(
                              book.id,
                            );
                            final isPaused = syncManager.pausedBookIds.contains(
                              book.id,
                            );

                            return BookCard(
                              key: ValueKey(book.id),
                              book: book,
                              isDownloaded: isDownloaded,
                              isDownloading: isDownloading,
                              isPaused: isPaused,
                              progressPercent:
                                  controller.bookProgress[book.id] ?? 0.0,
                              isFavorite: isFavorite,
                              onDownload: () => controller.downloadBook(book),
                              onTap: () => controller.openBook(book),
                              onFavorite: () =>
                                  controller.toggleBookFavorite(book),
                            );
                          });
                        },
                        childCount:
                            books.length + (browser.hasMore.value ? 1 : 0),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
