import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/widgets/design/feature_empty_state.dart';
import 'package:flutter/material.dart';

enum FavoriteKind { book, part, page }

class FavoritesEmpty extends StatelessWidget {
  const FavoritesEmpty({super.key, required this.kind});
  final FavoriteKind kind;

  @override
  Widget build(BuildContext context) {
    final (icon, title, message) = switch (kind) {
      FavoriteKind.book => (
        Icons.menu_book_outlined,
        'No favorite books yet',
        'Save books from their details page to find them here.',
      ),
      FavoriteKind.part => (
        Icons.article_outlined,
        'No favorite parts yet',
        'Bookmark a part while browsing to find it here.',
      ),
      FavoriteKind.page => (
        Icons.bookmark_border_rounded,
        'No favorite pages yet',
        'Bookmark a page while reading to find it here.',
      ),
    };
    return FeatureEmptyState(
      icon: icon,
      title: UiCopy.text(context, title),
      message: UiCopy.text(context, message),
    );
  }
}
