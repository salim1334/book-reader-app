/// Stable category identity and its display labels in the supported languages.
class BookCategory {
  const BookCategory({
    required this.id,
    required this.nameAm,
    required this.nameAr,
    required this.nameEn,
    required this.isSystem,
    required this.sortOrder,
  });

  final String id;
  final String nameAm;
  final String nameAr;
  final String nameEn;
  final bool isSystem;
  final int sortOrder;

  String label(String languageCode) => switch (languageCode) {
    'am' => nameAm,
    'ar' => nameAr,
    _ => nameEn,
  };

  Map<String, Object?> toDb() => {
    'id': id,
    'name_am': nameAm,
    'name_ar': nameAr,
    'name_en': nameEn,
    'is_system': isSystem ? 1 : 0,
    'sort_order': sortOrder,
  };

  factory BookCategory.fromDb(Map<String, Object?> row) => BookCategory(
    id: row['id'] as String,
    nameAm: row['name_am'] as String,
    nameAr: row['name_ar'] as String,
    nameEn: row['name_en'] as String,
    isSystem: row['is_system'] == 1,
    sortOrder: row['sort_order'] as int,
  );

  factory BookCategory.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final am = json['nameAm'];
    final ar = json['nameAr'];
    final en = json['nameEn'];
    final system = json['isSystem'];
    final order = json['sortOrder'];
    if (id is! String ||
        id.isEmpty ||
        am is! String ||
        am.trim().isEmpty ||
        ar is! String ||
        ar.trim().isEmpty ||
        en is! String ||
        en.trim().isEmpty ||
        system is! bool ||
        order is! int) {
      throw const FormatException('Invalid category');
    }
    return BookCategory(
      id: id,
      nameAm: am,
      nameAr: ar,
      nameEn: en,
      isSystem: system,
      sortOrder: order,
    );
  }
}

/// Must match the immutable IDs and labels in the server migration.
abstract final class BuiltInCategories {
  static const items = <BookCategory>[
    BookCategory(
      id: 'builtin_aqeedah',
      nameAm: 'ዐቂዳ',
      nameAr: 'العقيدة',
      nameEn: 'Aqeedah',
      isSystem: true,
      sortOrder: 1,
    ),
    BookCategory(
      id: 'builtin_fiqh',
      nameAm: 'ፊቅህ',
      nameAr: 'الفقه',
      nameEn: 'Fiqh',
      isSystem: true,
      sortOrder: 2,
    ),
    BookCategory(
      id: 'builtin_hadith',
      nameAm: 'ሐዲስ',
      nameAr: 'الحديث',
      nameEn: 'Hadith',
      isSystem: true,
      sortOrder: 3,
    ),
    BookCategory(
      id: 'builtin_manhaj',
      nameAm: 'መንሃጅ',
      nameAr: 'المنهج',
      nameEn: 'Manhaj',
      isSystem: true,
      sortOrder: 4,
    ),
    BookCategory(
      id: 'builtin_nahw_sarf',
      nameAm: 'ነህውና ሶርፍ',
      nameAr: 'النحو والصرف',
      nameEn: 'Arabic Grammar',
      isSystem: true,
      sortOrder: 5,
    ),
    BookCategory(
      id: 'builtin_muhadarah',
      nameAm: 'ሙሃዶራ',
      nameAr: 'المحاضرات',
      nameEn: 'Lectures',
      isSystem: true,
      sortOrder: 6,
    ),
  ];
}
