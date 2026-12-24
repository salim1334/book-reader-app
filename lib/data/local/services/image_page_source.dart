import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/services/bundled_page_source.dart';
import 'package:book_store/data/local/services/local_image_page_resolver.dart';
import 'package:book_store/data/repositories/book_repository.dart';

class ImagePages {
  const ImagePages(this.paths, this.revision, {required this.complete});
  final List<String> paths;
  final int? revision;
  final bool complete;
}

/// Resolves the pages actually available on this device, including bundles.
class ImagePageSource {
  ImagePageSource(this.repository);
  final BookRepository repository;
  final _bundled = BundledPageSource();
  final _resolver = LocalImagePageResolver();

  Future<ImagePages> load(LocalChapter chapter) async {
    Future<ImagePages?> bundled({bool older = false}) async {
      try {
        final result = await _bundled.pagesWithVersion(
          bookId: chapter.bookId,
          chapterId: chapter.id,
          chapterVersion: chapter.version,
          allowOlderVersion: older,
        );
        if (result != null && result.paths.isNotEmpty) {
          return ImagePages(result.paths, result.version, complete: true);
        }
      } catch (error) {
        AppLog.error('bundled_pages_unavailable', error);
      }
      return null;
    }

    final exact = await bundled();
    if (exact != null) return exact;
    var local = (paths: <String>[], complete: false);
    try {
      local = await _resolver.resolve(
        await repository.getChapterAssets(chapter.id, assetType: 'IMAGE'),
      );
    } catch (error) {
      AppLog.error('image_pages_database_failed', error);
    }
    final revision = chapter.version > 0 ? chapter.version : null;
    if (local.complete) {
      return ImagePages(local.paths, revision, complete: true);
    }
    return await bundled(older: true) ??
        ImagePages(local.paths, revision, complete: false);
  }
}
