import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/features/catalog/domain/catalog_categories.dart';
import 'package:flutter/widgets.dart';

/// Sample categories are stable previews for books without catalog metadata.
abstract final class BookCardMetadata {
  static String categoryKey(LocalBook book) => CatalogCategories.keyFor(book);

  static String category(BuildContext context, LocalBook book) {
    final actual = book.categoryName?.trim();
    if (actual != null && actual.isNotEmpty) return actual;
    return _label(context, categoryKey(book));
  }

  static String _label(BuildContext context, String key) {
    if (key == 'uncategorized') return UiCopy.text(context, 'Uncategorized');
    final name = key.substring(key.indexOf(':') + 1);
    if (key.startsWith('sample:')) {
      return '${UiCopy.text(context, 'Sample')}: ${UiCopy.text(context, name)}';
    }
    return name;
  }

  static List<({String key, String label})> categories(
    BuildContext context,
    Iterable<LocalBook> books,
  ) {
    final labels = <String, String>{};
    var hasSamples = false;
    for (final book in books) {
      final key = categoryKey(book);
      if (key.startsWith('sample:')) {
        hasSamples = true;
      } else if (key == 'uncategorized') {
        labels[key] = _label(context, key);
      } else {
        labels[key] = book.categoryName!.trim();
      }
    }
    if (hasSamples) {
      for (final name in CatalogCategories.samples) {
        final key = 'sample:$name';
        labels[key] = _label(context, key);
      }
    }
    return [
      for (final entry in labels.entries) (key: entry.key, label: entry.value),
    ];
  }

  static String parts(BuildContext context, int? count) {
    if (count == null) return '— ${UiCopy.text(context, 'Parts')}';
    final label = UiCopy.text(context, count == 1 ? 'Part' : 'Parts');
    return '$count $label';
  }
}
