import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/features/catalog/application/category_catalog.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

abstract final class BookCardMetadata {
  static String category(BuildContext context, LocalBook book) {
    final label = Get.find<CategoryCatalog>().labelFor(
      book.categoryId, Localizations.localeOf(context).languageCode,
    );
    if (label != null) return label;
    final legacy = book.categoryName?.trim();
    return legacy != null && legacy.isNotEmpty
        ? legacy : UiCopy.text(context, 'Uncategorized');
  }

  static String parts(BuildContext context, int? count) {
    if (count == null) return '— ${UiCopy.text(context, 'Parts')}';
    final label = UiCopy.text(context, count == 1 ? 'Part' : 'Parts');
    return '$count $label';
  }
}
