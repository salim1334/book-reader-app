import 'package:book_store/data/remote/api_client.dart';
import 'package:book_store/data/remote/models/download_size_estimate.dart';
import 'package:book_store/data/remote/models/remote_book.dart';
import 'package:dio/dio.dart';

class BookRemoteSource {
  final ApiClient _client = ApiClient.instance;

  Future<List<RemoteBook>> fetchBooks() async {
    final books = <RemoteBook>[];
    await for (final page in fetchBookPages()) {
      books.addAll(page);
    }
    return books;
  }

  Stream<List<RemoteBook>> fetchBookPages() async* {
    String? cursor;
    final seen = <String>{};
    do {
      final response = await _client.dio.get(
        'catalog/books',
        queryParameters: {'limit': 100, if (cursor != null) 'after': cursor},
      );
      final page = response.data as Map<String, dynamic>;
      yield (page['items'] as List<dynamic>)
          .map((e) => RemoteBook.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((book) => book.isPublished)
          .toList();
      cursor = page['nextCursor'] as String?;
      if (cursor != null && !seen.add(cursor)) {
        throw const FormatException('Repeated catalog cursor');
      }
    } while (cursor != null);
  }

  Future<RemoteBook> fetchBook(
    String bookId, {
    CancelToken? cancelToken,
  }) async {
    final response = await _client.dio.get(
      'catalog/books/$bookId',
      cancelToken: cancelToken,
    );
    final book = RemoteBook.fromJson(response.data as Map<String, dynamic>);
    if (!book.isPublished) {
      throw Exception('Book $bookId is not published');
    }
    return book;
  }

  Future<DownloadSizeEstimate> fetchDownloadSize(String bookId) async {
    final response = await _client.dio.get(
      'catalog/books/$bookId/download-size',
    );
    return DownloadSizeEstimate.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
