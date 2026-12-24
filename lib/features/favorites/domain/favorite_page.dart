/// A saved page reference. Page indexes are zero based in local storage.
class FavoritePage {
  const FavoritePage({
    required this.bookId,
    required this.chapterId,
    required this.pageIndex,
    required this.bookTitle,
    required this.chapterTitle,
  });

  final String bookId, chapterId, bookTitle, chapterTitle;
  final int pageIndex;

  static FavoritePage? fromRow(Map<String, Object?> row) {
    final bookId = row['book_id'] as String?;
    final chapterId = row['chapter_id'] as String?;
    final index = (row['page_index'] as num?)?.toInt();
    if (bookId == null || chapterId == null || index == null || index < 0) {
      return null;
    }
    return FavoritePage(
      bookId: bookId,
      chapterId: chapterId,
      pageIndex: index,
      bookTitle: row['book_title'] as String? ?? '',
      chapterTitle: row['chapter_title'] as String? ?? '',
    );
  }
}
