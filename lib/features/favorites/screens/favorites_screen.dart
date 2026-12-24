import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/common/widgets/loading_indicator.dart';
import 'package:book_store/features/favorites/controllers/favorites_controller.dart';
import 'package:book_store/features/favorites/widgets/books_tab.dart';
import 'package:book_store/features/favorites/widgets/chapters_tab.dart';
import 'package:book_store/features/favorites/widgets/pages_tab.dart';
import 'package:book_store/core/widgets/design/feature_empty_state.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class FavoritesScreen extends GetView<FavoritesController> {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(UiCopy.text(context, 'Favorites')),
          bottom: TabBar(
            tabs: [
              _FavoriteTab(
                icon: Icons.menu_book_outlined,
                label: UiCopy.legacy(
                  context,
                  'favoritesBooksTab',
                  AppTexts.favoritesBooksTab,
                ),
                count: () => controller.favoriteBooks.length,
              ),
              _FavoriteTab(
                icon: Icons.article_outlined,
                label: UiCopy.legacy(
                  context,
                  'favoritesChaptersTab',
                  AppTexts.favoritesChaptersTab,
                ),
                count: () => controller.favoriteChapters.length,
              ),
              _FavoriteTab(
                icon: Icons.bookmark_border_rounded,
                label: UiCopy.legacy(
                  context,
                  'favoritesPagesTab',
                  AppTexts.favoritesPagesTab,
                ),
                count: () => controller.favoritePages.length,
              ),
            ],
          ),
        ),
        body: Obx(() {
          if (controller.isLoading.value) return const LoadingIndicator();
          if (controller.loadError.value) {
            return FeatureEmptyState(
              icon: Icons.error_outline_rounded,
              title: UiCopy.text(context, 'Could not load favorites'),
              message: UiCopy.text(context, 'Please try again.'),
              actionLabel: UiCopy.text(context, 'Retry'),
              onAction: controller.load,
            );
          }
          return const TabBarView(
            children: [BooksTab(), ChaptersTab(), PagesTab()],
          );
        }),
      ),
    );
  }
}

class _FavoriteTab extends StatelessWidget {
  const _FavoriteTab({
    required this.icon,
    required this.label,
    required this.count,
  });
  final IconData icon;
  final String label;
  final int Function() count;

  @override
  Widget build(BuildContext context) {
    return Tab(
      child: Obx(
        () => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 4),
            Flexible(
              child: Text('$label ${count()}', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
