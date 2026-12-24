import 'package:book_store/features/favorites/controllers/favorites_controller.dart';
import 'package:book_store/features/favorites/widgets/favorite_item_tile.dart';
import 'package:book_store/features/favorites/widgets/favorites_empty.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class BooksTab extends GetView<FavoritesController> {
  const BooksTab({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final books = controller.favoriteBooks;
    if (books.isEmpty) return const FavoritesEmpty(kind: FavoriteKind.book);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: books.length,
      itemBuilder: (context, index) {
        final book = books[index];
        return FavoriteItemTile(
          title: book.title,
          subtitle: book.scholarName?.trim().isNotEmpty == true
              ? book.scholarName!.trim()
              : book.authorName ?? '',
          coverUrl: book.coverUrl,
          icon: Icons.menu_book_rounded,
          onOpen: () => controller.openBook(book),
          onRemove: () => controller.removeBooksFavorite(book),
          onRestore: () => controller.restoreBook(book),
        );
      },
    );
  });
}
