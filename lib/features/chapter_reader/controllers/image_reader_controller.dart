import 'dart:async';

import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/local/services/bundled_page_source.dart';
import 'package:book_store/data/local/services/local_image_page_resolver.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/chapter_reader/controllers/chapter_reader_controller.dart';
import 'package:book_store/features/chapter_reader/models/page_photo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:photo_view/photo_view.dart';

class ImageMedia {
  const ImageMedia({required this.images});
  final List<String> images;
}

class ImageReaderController extends GetxController {
  final BookRepository _repository = Get.find<BookRepository>();
  final BundledPageSource _bundledPages = BundledPageSource();
  final LocalImagePageResolver _pageResolver = LocalImagePageResolver();

  late final ChapterReaderController _chapterReader =
      Get.find<ChapterReaderController>();

  ChapterReaderController get chapterReader => _chapterReader;

  final Map<int, PagePhotoController> photoControllers = {};

  PageController? pageController;

  final isLoading = true.obs;
  final imageCount = 0.obs;
  final media = Rxn<ImageMedia>();
  final currentPageIndex = 0.obs;

  final RxDouble currentScale = 1.0.obs;

  int _lastReportedPage = -1;
  int _loadGeneration = 0;

  bool get _isImageBook => _chapterReader.book.type != LocalBookType.text;

  PagePhotoController getPhotoController(int index) {
    return photoControllers.putIfAbsent(index, () {
      final photoController = PhotoViewController();

      final scaleController = PhotoViewScaleStateController();

      photoController.outputStateStream.listen((state) {
        if (currentPageIndex.value == index) {
          currentScale.value = state.scale ?? 1.0;
        }
      });

      return PagePhotoController(
        photoController: photoController,
        scaleController: scaleController,
      );
    });
  }

  PagePhotoController get currentPhotoController =>
      getPhotoController(currentPageIndex.value);

  @override
  void onInit() {
    super.onInit();

    unawaited(reload());
  }

  Future<void> reload() async {
    final generation = ++_loadGeneration;

    pageController?.dispose();
    pageController = null;

    for (final page in photoControllers.values) {
      page.dispose();
    }

    photoControllers.clear();

    isLoading.value = true;
    imageCount.value = 0;
    media.value = null;
    currentPageIndex.value = 0;
    currentScale.value = 1.0;

    _lastReportedPage = -1;

    if (!_isImageBook) {
      isLoading.value = false;
      return;
    }

    try {
      await _initMedia(generation, _chapterReader.chapter.id);
    } catch (e) {
      AppLog.error('image_reader_failed', e);
    } finally {
      if (generation == _loadGeneration) isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _loadGeneration++;

    pageController?.dispose();

    for (final page in photoControllers.values) {
      page.dispose();
    }

    photoControllers.clear();

    super.onClose();
  }

  Future<void> _initMedia(int generation, String chapterId) async {
    final loadedMedia = await _loadMedia(chapterId, generation);
    if (isClosed || generation != _loadGeneration) return;

    final initialPage = _chapterReader.initialPageIndex;

    final maxPage = loadedMedia.images.length - 1;

    final safePage = loadedMedia.images.isEmpty
        ? 0
        : initialPage.clamp(0, maxPage);

    if (loadedMedia.images.isNotEmpty) {
      pageController = PageController(initialPage: safePage);
    }

    currentPageIndex.value = safePage;
    _lastReportedPage = safePage;

    media.value = loadedMedia;

    imageCount.value = loadedMedia.images.length;

    isLoading.value = false;

    WidgetsBinding.instance.addPostFrameCallback((_) => _reportProgress());
  }

  void onPageChanged(int index) {
    if (index == _lastReportedPage) return;

    final previousIndex = _lastReportedPage;

    _lastReportedPage = index;

    currentPageIndex.value = index;

    // Reset the page we are leaving and the page we just landed on so
    // zoom does not persist across pages.
    if (previousIndex >= 0) {
      photoControllers[previousIndex]?.reset();
    }
    currentPhotoController.reset();

    currentScale.value = currentPhotoController.scale;

    _chapterReader.updatePage(index);

    _reportProgress();
  }

  bool get isZoomed => currentScale.value > 1.0;

  void _reportProgress() {
    if (imageCount.value <= 0) return;

    final progress = ((currentPageIndex.value + 1) / imageCount.value).clamp(
      0.0,
      1.0,
    );

    _chapterReader.updateProgress(progress);
  }

  Future<ImageMedia> _loadMedia(String chapterId, int generation) async {
    final chapter = _chapterReader.chapter;
    final bookId = chapter.bookId.isNotEmpty
        ? chapter.bookId
        : _chapterReader.book.id;

    Future<List<String>> bundledPages({bool allowOlderVersion = false}) async {
      try {
        return await _bundledPages.pagesFor(
          bookId: bookId,
          chapterId: chapterId,
          chapterVersion: chapter.version,
          allowOlderVersion: allowOlderVersion,
        );
      } catch (error) {
        AppLog.error('bundled_pages_unavailable', error);
        return const [];
      }
    }

    ImageMedia result(List<String> paths, String source) {
      if (kDebugMode) {
        debugPrint(
          'ImageReader book=$bookId chapter=$chapterId '
          'version=${chapter.version} source=$source pages=${paths.length}'
          '${source == 'bundle' && paths.isNotEmpty ? ' first=${paths.first}' : ''}',
        );
      }
      return ImageMedia(images: paths);
    }

    // Resolve packaged keys before touching SQLite or the network.
    final packaged = await bundledPages();
    if (packaged.isNotEmpty) return result(packaged, 'bundle');
    if (generation != _loadGeneration) return const ImageMedia(images: []);

    var local = (paths: <String>[], complete: false);
    try {
      local = await _pageResolver.resolve(
        await _repository.getChapterAssets(chapterId, assetType: 'IMAGE'),
      );
    } catch (error) {
      AppLog.error('image_pages_database_failed', error);
    }
    if (local.complete) return result(local.paths, 'sqlite');

    // A catalog update may have advanced the chapter version before its
    // replacement pages were downloaded. Keep the packaged edition usable.
    final olderPackaged = await bundledPages(allowOlderVersion: true);
    if (olderPackaged.isNotEmpty) return result(olderPackaged, 'bundle');

    if (generation == _loadGeneration && Get.isRegistered<SyncManager>()) {
      try {
        final sync = Get.find<SyncManager>();
        if (await sync.isOnline() && generation == _loadGeneration) {
          await sync.downloadChapter(chapterId);
          if (generation != _loadGeneration) {
            return const ImageMedia(images: []);
          }
          local = await _pageResolver.resolve(
            await _repository.getChapterAssets(chapterId, assetType: 'IMAGE'),
          );
        }
      } catch (error) {
        AppLog.error('image_pages_recovery_failed', error);
      }
    }
    return result(local.paths, local.paths.isEmpty ? 'unavailable' : 'partial');
  }

  void nextPage() {
    if (pageController == null) return;

    if (currentPageIndex.value >= imageCount.value - 1) return;

    pageController!.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.ease,
    );
  }

  void previousPage() {
    if (pageController == null) return;

    if (currentPageIndex.value <= 0) return;

    pageController!.previousPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.ease,
    );
  }

  void zoomIn() {
    currentPhotoController.zoomIn();
  }

  void zoomOut() {
    currentPhotoController.zoomOut();
  }

  void resetZoom() {
    currentPhotoController.reset();

    currentScale.value = 1.0;
  }
}
