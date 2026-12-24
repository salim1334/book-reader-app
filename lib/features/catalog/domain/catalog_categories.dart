import 'package:book_store/data/local/models/book_local_models.dart';

/// Keeps temporary sample classifications separate from catalog metadata.
/// Disable previews for releases with --dart-define=CATALOG_SAMPLE_CATEGORIES=false.
abstract final class CatalogCategories {
  static const showSamples = bool.fromEnvironment(
    'CATALOG_SAMPLE_CATEGORIES',
    defaultValue: true,
  );
  static const samples = ['Aqeedah', 'Fiqh', 'Hadith', 'Tafsir', 'Seerah'];

  static String keyFor(LocalBook book) {
    final actual = book.categoryName?.trim();
    if (actual != null && actual.isNotEmpty)
      return 'catalog:${actual.toLowerCase()}';
    if (!showSamples) return 'uncategorized';
    final index =
        book.id.codeUnits.fold<int>(0, (sum, unit) => sum + unit) %
        samples.length;
    return 'sample:${samples[index]}';
  }
}
