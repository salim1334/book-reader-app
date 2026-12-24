import 'package:book_store/features/favorites/controllers/favorites_controller.dart';
import 'package:book_store/features/favorites/widgets/favorite_item_tile.dart';
import 'package:book_store/features/favorites/widgets/favorites_empty.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ChaptersTab extends GetView<FavoritesController> {
  const ChaptersTab({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final chapters = controller.favoriteChapters;
    final books = {...controller.chapterBooks};
    if (chapters.isEmpty) return const FavoritesEmpty(kind: FavoriteKind.part);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: chapters.length,
      itemBuilder: (context, index) {
        final chapter = chapters[index];
        final book = books[chapter.bookId];
        return FavoriteItemTile(
          title: chapter.title,
          subtitle: book?.title ?? '',
          coverUrl: book?.coverUrl,
          icon: Icons.article_outlined,
          onOpen: () => controller.openChapter(chapter),
          onRemove: () => controller.removeChapterFavorite(chapter),
          onRestore: () => controller.restoreChapter(chapter),
        );
      },
    );
  });
}
