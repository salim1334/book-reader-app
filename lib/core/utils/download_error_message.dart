import 'package:book_store/core/constants/app_texts.dart';
import 'package:dio/dio.dart';

abstract final class DownloadErrorMessage {
  static String forError(Object error, {required String fallback}) {
    if (error is! DioException || error.response?.statusCode != 403) {
      return fallback;
    }

    final path = error.requestOptions.uri.path.toLowerCase();
    final isCatalogContent =
        path.contains('/catalog/books/') ||
        path.contains('/catalog/chapters/');
    if (!isCatalogContent) return fallback;

    final responseData = error.response?.data;
    final code = responseData is Map ? responseData['code']?.toString() : null;
    return switch (code) {
      'BOOK_UNPUBLISH_CHANGE' =>
        AppTexts.downloadBookPublicationChangePending,
      'BOOK_UNAVAILABLE' || 'CHAPTER_UNAVAILABLE' =>
        AppTexts.downloadBookUnavailable,
      // Older servers only return a generic 403 body. Catalog access is still
      // denied by publication/visibility state, so give the user useful copy.
      _ => AppTexts.downloadBookUnavailable,
    };
  }
}
