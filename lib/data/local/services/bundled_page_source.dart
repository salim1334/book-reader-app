import 'dart:convert';

import 'package:flutter/services.dart';

/// Reads packaged pages even when an older install has incomplete SQLite rows.
class BundledPageSource {
  BundledPageSource({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  Future<List<dynamic>>? _books;

  Future<List<String>> pagesFor({
    required String bookId,
    required String chapterId,
    required int chapterVersion,
    bool allowOlderVersion = false,
  }) async =>
      (await pagesWithVersion(
        bookId: bookId,
        chapterId: chapterId,
        chapterVersion: chapterVersion,
        allowOlderVersion: allowOlderVersion,
      ))?.paths ??
      const [];

  Future<({List<String> paths, int version})?> pagesWithVersion({
    required String bookId,
    required String chapterId,
    required int chapterVersion,
    bool allowOlderVersion = false,
  }) async {
    final books = await (_books ??= _loadBooks());
    for (final book in books.whereType<Map<String, dynamic>>()) {
      if (book['id'] != bookId ||
          book['bookType']?.toString().toUpperCase() != 'IMAGE') {
        continue;
      }
      final chapters = book['chapters'] as List<dynamic>? ?? const [];
      for (final chapter in chapters.whereType<Map<String, dynamic>>()) {
        final version = (chapter['version'] as num?)?.toInt() ?? 1;
        // Older databases may have no recorded version (0).
        final compatible =
            chapterVersion == 0 ||
            version == chapterVersion ||
            (allowOlderVersion && version < chapterVersion);
        if (chapter['id'] != chapterId || !compatible) {
          continue;
        }
        final pages =
            (chapter['pages'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList()
              ..sort(
                (a, b) => ((a['orderIndex'] as num?) ?? 0).compareTo(
                  (b['orderIndex'] as num?) ?? 0,
                ),
              );
        final paths = [
          for (final page in pages)
            if ((page['imagePath'] ?? page['imageAsset']) case final String path
                when path.startsWith('assets/data/bundled_books/'))
              path,
        ];
        return (paths: paths, version: version);
      }
    }
    return null;
  }

  Future<List<dynamic>> _loadBooks() async {
    final json =
        jsonDecode(await _bundle.loadString('assets/data/bundled_books.json'))
            as Map<String, dynamic>;
    return json['books'] as List<dynamic>? ?? const [];
  }
}
