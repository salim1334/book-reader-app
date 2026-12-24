import 'package:book_store/data/remote/api_client.dart';
import 'package:book_store/data/remote/models/remote_chapter.dart';
import 'package:dio/dio.dart';

class ChapterRemoteSource {
  final ApiClient _client = ApiClient.instance;

  Future<RemoteChapter> fetchChapter(String chapterId) async {
    final response = await _client.dio.get('catalog/chapters/$chapterId');
    return RemoteChapter.fromJson(response.data as Map<String, dynamic>);
  }

  Future<RemoteChapter> fetchPages(
    String chapterId, {
    CancelToken? cancelToken,
  }) async {
    final response = await _client.dio.get(
      'catalog/chapters/$chapterId/pages',
      cancelToken: cancelToken,
    );
    return RemoteChapter.fromJson(response.data as Map<String, dynamic>);
  }
}
