library;

import 'dart:convert';

import 'package:book_store/core/constants/app_enums.dart';

/// Lightweight local data models used by the offline/template schema.
///
/// Docs expect the app to support IMAGE and TEXT books with chapter-based
/// reading progress and offline assets stored on device filesystem.

enum LocalBookType { image, text, pdf }

extension LocalBookTypeX on LocalBookType {
  String get dbValue => switch (this) {
    LocalBookType.image => 'IMAGE',
    LocalBookType.text => 'TEXT',
    LocalBookType.pdf => 'PDF',
  };

  static LocalBookType fromDb(String raw) => switch (raw.toUpperCase()) {
    'IMAGE' => LocalBookType.image,
    'TEXT' => LocalBookType.text,
    'PDF' => LocalBookType.pdf,
    _ => LocalBookType.text,
  };
}

extension SwipeDirectionX on SwipeDirection {
  String get dbValue => switch (this) {
    SwipeDirection.rtl => 'RTL',
    SwipeDirection.ltr => 'LTR',
  };

  static SwipeDirection fromDb(String? raw) => switch (raw?.toUpperCase()) {
    'LTR' => SwipeDirection.ltr,
    _ => SwipeDirection.rtl,
  };

  /// Maps the stored swipe direction to PageView.reverse.
  /// - RTL => true, so pages are laid right-to-left and the user swipes right to advance.
  /// - LTR => false, so pages are laid left-to-right and the user swipes left to advance.
  bool get pageViewReverse => this == SwipeDirection.rtl;
}

class LocalBook {
  const LocalBook({
    required this.id,
    required this.title,
    this.description,
    this.coverUrl,
    this.pdfPath,
    this.localPdfPath,
    this.pdfDownloadVersion,
    this.chapterCount,
    this.categoryName,
    this.categoryId,
    this.authorName,
    this.scholarName,
    required this.type,
    this.swipeDirection = SwipeDirection.rtl,
    required this.version,
    this.isFavorite = false,
    this.isComplete = false,
  });

  final String id;
  final String title;
  final String? description;
  final String? coverUrl;
  final String? pdfPath;
  final String? localPdfPath;
  final int? pdfDownloadVersion;
  final int? chapterCount;
  final String? categoryName;
  final String? categoryId;
  final String? authorName;
  final String? scholarName;
  final LocalBookType type;
  final SwipeDirection swipeDirection;
  final int version;
  final bool isFavorite;
  final bool isComplete;

  Map<String, Object?> toDb() => {
    'id': id,
    'title': title,
    'description': description,
    'cover_url': coverUrl,
    'pdf_path': pdfPath,
    'pdf_local_path': localPdfPath,
    'pdf_download_version': pdfDownloadVersion,
    'chapter_count': chapterCount,
    'category_name': categoryName,
    'category_id': categoryId,
    'author_name': authorName,
    'scholar_name': scholarName,
    'book_type': type.dbValue,
    'swipe_direction': swipeDirection.dbValue,
    'version': version,
    'is_favorite': isFavorite ? 1 : 0,
    'is_complete': isComplete ? 1 : 0,
  };

  static LocalBook fromDb(Map<String, Object?> row) {
    return LocalBook(
      id: row['id']?.toString() ?? '',
      title: row['title']?.toString() ?? '',
      description: row['description']?.toString(),
      coverUrl: row['cover_url']?.toString(),
      pdfPath: row['pdf_path']?.toString(),
      localPdfPath: row['pdf_local_path']?.toString(),
      pdfDownloadVersion: (row['pdf_download_version'] as num?)?.toInt(),
      chapterCount: (row['chapter_count'] as num?)?.toInt(),
      categoryName: row['category_name']?.toString(),
      categoryId: row['category_id']?.toString(),
      authorName: row['author_name']?.toString(),
      scholarName: row['scholar_name']?.toString(),
      type: LocalBookTypeX.fromDb(row['book_type']?.toString() ?? 'TEXT'),
      swipeDirection: SwipeDirectionX.fromDb(
        row['swipe_direction']?.toString(),
      ),
      version: (row['version'] as num?)?.toInt() ?? 0,
      isFavorite: (row['is_favorite'] as num?)?.toInt() == 1,
      isComplete: (row['is_complete'] as num?)?.toInt() == 1,
    );
  }
}

class LocalPdfAudioPart {
  const LocalPdfAudioPart({
    required this.id,
    required this.title,
    required this.filePath,
    required this.version,
    required this.order,
  });

  final String id;
  final String title;
  final String filePath;
  final int version;
  final int order;
}

class TextSegment {
  const TextSegment({
    required this.content,
    this.startSeconds,
    this.endSeconds,
  });

  final String content;
  final double? startSeconds;
  final double? endSeconds;

  Map<String, Object?> toJson() => {
    'content': content,
    'startSeconds': startSeconds,
    'endSeconds': endSeconds,
  };

  static TextSegment fromJson(Map<String, dynamic> json) {
    double? parseDouble(dynamic value) {
      if (value == null) return null;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }

    return TextSegment(
      content: json['content']?.toString() ?? '',
      startSeconds: parseDouble(json['startSeconds']),
      endSeconds: parseDouble(json['endSeconds']),
    );
  }
}

class TextBlock {
  const TextBlock({
    required this.id,
    required this.content,
    required this.version,
    this.documentJson,
    this.assetPaths = const {},
  });
  final String id, content;
  final int version;
  final Map<String, dynamic>? documentJson;
  final Map<String, String> assetPaths;
  Map<String, Object?> toJson() => {
    'id': id,
    'content': content,
    'version': version,
    if (documentJson != null) 'documentJson': documentJson,
    if (assetPaths.isNotEmpty) 'assetPaths': assetPaths,
  };
  factory TextBlock.fromJson(Map<String, dynamic> json) => TextBlock(
    id: json['id'] as String,
    content: json['content'] as String,
    version: (json['version'] as num?)?.toInt() ?? 0,
    documentJson: json['documentJson'] is Map
        ? Map<String, dynamic>.from(json['documentJson'] as Map)
        : null,
    assetPaths: json['assetPaths'] is Map
        ? Map<String, String>.from(json['assetPaths'] as Map)
        : const {},
  );
}

class LocalChapter {
  const LocalChapter({
    required this.id,
    required this.bookId,
    required this.title,
    this.description,
    required this.sortOrder,
    this.contentText,
    this.contentSegments,
    this.textBlocks,
    required this.version,
    this.isDownloaded = false,
    this.isFavorite = false,
  });

  final String id;
  final String bookId;
  final String title;
  final String? description;
  final int sortOrder;
  final String? contentText;
  final List<TextSegment>? contentSegments;
  final List<TextBlock>? textBlocks;
  final int version;
  final bool isDownloaded;
  final bool isFavorite;

  Map<String, Object?> toDb() => {
    'id': id,
    'book_id': bookId,
    'title': title,
    'description': description,
    'sort_order': sortOrder,
    'content_text': contentText,
    'content_segments_json': contentSegments == null
        ? null
        : jsonEncode(contentSegments!.map((s) => s.toJson()).toList()),
    'text_blocks_json': textBlocks == null
        ? null
        : jsonEncode(textBlocks!.map((b) => b.toJson()).toList()),
    'version': version,
    'is_downloaded': isDownloaded ? 1 : 0,
    'is_favorite': isFavorite ? 1 : 0,
  };

  static LocalChapter fromDb(Map<String, Object?> row) {
    final segmentsJson = row['content_segments_json']?.toString();
    List<TextSegment>? segments;
    if (segmentsJson != null && segmentsJson.isNotEmpty) {
      final list = jsonDecode(segmentsJson) as List<dynamic>;
      segments = list
          .map((e) => TextSegment.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return LocalChapter(
      id: row['id']?.toString() ?? '',
      bookId: row['book_id']?.toString() ?? '',
      title: row['title']?.toString() ?? '',
      description: row['description']?.toString(),
      sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
      contentText: row['content_text']?.toString(),
      contentSegments: segments,
      textBlocks: (row['text_blocks_json'] as String?) == null
          ? null
          : (jsonDecode(row['text_blocks_json'] as String) as List)
                .map(
                  (b) =>
                      TextBlock.fromJson(Map<String, dynamic>.from(b as Map)),
                )
                .toList(),
      version: (row['version'] as num?)?.toInt() ?? 0,
      isDownloaded: (row['is_downloaded'] as num?)?.toInt() == 1,
      isFavorite: (row['is_favorite'] as num?)?.toInt() == 1,
    );
  }
}
