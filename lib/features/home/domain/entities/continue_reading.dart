import 'package:book_store/data/local/models/book_local_models.dart';

class ContinueReading {
  final LocalBook book;
  final String? chapterId;
  final String? chapterTitle;
  final int pageIndex;
  final int positionMs;
  final double? progress;
  final double? scrollFraction;

  const ContinueReading({
    required this.book,
    this.chapterId,
    this.chapterTitle,
    this.pageIndex = 0,
    this.positionMs = 0,
    this.progress,
    this.scrollFraction,
  });

  bool get isPdf => chapterId == null && book.type == LocalBookType.pdf;

  factory ContinueReading.fromRow(Map<String, Object?> row) => ContinueReading(
    book: LocalBook.fromDb(row),
    chapterId: row['history_chapter_id']?.toString(),
    chapterTitle: row['history_chapter_title']?.toString(),
    pageIndex:
        (row['history_chapter_id'] == null
            ? (row['history_pdf_page'] as num?)?.toInt()
            : (row['history_page_index'] as num?)?.toInt()) ??
        0,
    positionMs: (row['history_position_ms'] as num?)?.toInt() ?? 0,
    progress: (row['history_progress'] as num?)?.toDouble(),
    scrollFraction: (row['history_scroll_fraction'] as num?)?.toDouble(),
  );
}
