import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/favorites/controllers/favorites_controller.dart';
import 'package:book_store/features/favorites/widgets/favorite_item_tile.dart';
import 'package:book_store/features/favorites/widgets/favorites_empty.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class PagesTab extends GetView<FavoritesController> {
  const PagesTab({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final pages = controller.favoritePages;
    if (pages.isEmpty) return const FavoritesEmpty(kind: FavoriteKind.page);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: pages.length,
      itemBuilder: (context, index) {
        final page = pages[index];
        final number = page.pageIndex + 1;
        final chapter = page.chapterTitle;
        return FavoriteItemTile(
          title: page.bookTitle,
          subtitle: [
            if (chapter.isNotEmpty) chapter,
            '${UiCopy.text(context, 'Page')} $number',
          ].join(' · '),
          icon: Icons.bookmark_outline_rounded,
          onOpen: () => controller.openPage(page),
          onRemove: () => controller.removePageFavorite(page),
          onRestore: () => controller.restorePage(page),
        );
      },
    );
  });
}
