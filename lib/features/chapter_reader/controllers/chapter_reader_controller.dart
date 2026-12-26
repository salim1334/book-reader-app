import 'dart:async';
import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/features/notes/data/note_reconciler.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/utils/reader_audio_tracks.dart';
import 'package:book_store/core/services/reading_progress_service.dart';
import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/features/chapter_reader/controllers/image_reader_controller.dart';
import 'package:book_store/features/chapter_reader/controllers/text_reader_controller.dart';
import 'package:book_store/features/chapter_reader/presentation/arguments/chapter_reader_args.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:photo_view/photo_view.dart';

class ChapterReaderController extends GetxController {
  final BookRepository _repository = Get.find<BookRepository>();
  final audioTracks = <AudioTrack>[].obs;
  final ReadingProgressService _progressService =
      Get.find<ReadingProgressService>();
  final Map<int, PhotoViewController> photoControllers = {};

  late LocalBook book;
  late LocalChapter chapter;
  late int initialPageIndex;
  late int initialPositionMs;
  String? initialBlockId;
  String? initialSubBlockId;

  final chapterTitle = ''.obs;
  final bookType = LocalBookType.text.obs;
  final chapterKey = UniqueKey().obs;

  final lastPageIndex = 0.obs;
  final lastPositionMs = 0.obs;
  final chapterProgressPercent = 0.0.obs;
  final isPageFavorite = false.obs;

  /// When true the reader hides the app bar, audio player and system UI for
  /// an immersive full-screen experience. A tap on the content toggles it.
  final isImmersiveMode = false.obs;


  @override
  Future<void> onInit() async {
    super.onInit();
    final args = Get.arguments as ChapterReaderArgs?;
    if (args == null) {
      throw Exception('ChapterReaderArgs is required');
    }
    book = args.book;
    if (Get.isRegistered<NotificationService>()) {
      unawaited(
        Get.find<NotificationService>().cancelGroupedNotificationsForBook(
          book.id,
        ),
      );
    }
    chapter = args.chapter;
    initialPageIndex = args.initialPageIndex;
    initialPositionMs = args.initialPositionMs;
    initialBlockId = args.initialBlockId;
    initialSubBlockId = args.initialSubBlockId;
    chapterTitle.value = chapter.title;
    bookType.value = book.type;
    chapterKey.value = UniqueKey();

    lastPageIndex.value = initialPageIndex;
    lastPositionMs.value = initialPositionMs;
    final saved = await _repository.getReadingProgress(
      bookId: book.id, chapterId: chapter.id,
    );
    final fraction = (args.initialProgress ??
        (saved?['last_scroll_fraction'] as num?)?.toDouble() ??
        (saved?['chapter_progress_percent'] as num?)?.toDouble() ?? 0.0)
        .clamp(0.0, 1.0).toDouble();
    chapterProgressPercent.value = fraction;
    if (!args.useInitialPage && initialPageIndex == 0 && saved != null) {
      initialPageIndex = (saved['last_page_index'] as num?)?.toInt() ?? 0;
      lastPageIndex.value = initialPageIndex;
    }
    if (book.type == LocalBookType.text && initialBlockId == null && Get.isRegistered<TextReaderController>()) {
      Get.find<TextReaderController>().restoreScroll(fraction);
    }
    _reconcileNotes();
    _refreshLegacyText();

    await loadAudioTracks();

    await _loadPageFavoriteState();
    await _saveProgress(
      pageIndex: initialPageIndex,
      positionMs: initialPositionMs,
      chapterProgressPercent: fraction,
    );
  }

  void _reconcileNotes() {
    if (book.type != LocalBookType.text) return;
    unawaited(Get.find<NoteReconciler>().text(book, chapter).catchError((Object error) {
      AppLog.error('note_reconciliation_failed', error);
    }));
  }

  void _refreshLegacyText() {
    if (book.type != LocalBookType.text ||
        chapter.textBlocks?.isNotEmpty == true || !Get.isRegistered<SyncManager>()) return;
    unawaited(Get.find<SyncManager>().refreshLegacyTextBlocks(chapter).catchError((Object error) {
      AppLog.error('legacy_text_blocks_refresh_failed', error);
    }));
  }

  Future<void> loadAudioTracks() async {
    final current = chapter;
    audioTracks.clear();
    try {
      final rows = await _repository.getChapterAssets(current.id, assetType: 'AUDIO');
      if (chapter.id == current.id) audioTracks.assignAll(chapterAudioTracks(rows, book, current));
    } catch (error) {
      AppLog.error('could_not_load_chapter_audio', error);
    }
  }

  Future<void> updatePage(int pageIndex) async {
    lastPageIndex.value = pageIndex;
    await _loadPageFavoriteState();
    await _saveProgress(pageIndex: pageIndex);
  }

  /// Toggles immersive reading mode (full-screen, no app bar/audio player).
  void toggleImmersiveMode() {
    isImmersiveMode.toggle();
    _applySystemUI();
  }

  void setImmersiveMode(bool immersive) {
    if (isImmersiveMode.value == immersive) return;
    isImmersiveMode.value = immersive;
    _applySystemUI();
  }

  void _applySystemUI() {
    if (isImmersiveMode.value) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
        overlays: SystemUiOverlay.values,
      );
    }
  }

  /// Allow both portrait and landscape while reading.
  Future<void> enableReaderOrientations() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  /// Reset to portrait when leaving the reader.
  Future<void> resetOrientations() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: SystemUiOverlay.values,
    );
  }

  Future<void> _loadPageFavoriteState() async {
    try {
      isPageFavorite.value = await _repository.isPageFavorite(
        bookId: book.id,
        chapterId: chapter.id,
        pageIndex: lastPageIndex.value,
      );
    } catch (e) {
      debugPrint('Failed to load page favorite state:  ');
    }
  }

  Future<void> togglePageFavorite() async {
    final newValue = !isPageFavorite.value;
    await _repository.setPageFavorite(
      bookId: book.id,
      chapterId: chapter.id,
      pageIndex: lastPageIndex.value,
      favorite: newValue,
    );
    isPageFavorite.value = newValue;
  }

  Future<void> updatePosition(int positionMs) async {
    lastPositionMs.value = positionMs;
    await _saveProgress(positionMs: positionMs);
  }

  Future<void> updateProgress(double progress) async {
    chapterProgressPercent.value = progress;
    await _saveProgress(chapterProgressPercent: progress);
  }

  @override
  Future<void> onClose() async {
    await _saveProgress(
      pageIndex: lastPageIndex.value,
      positionMs: lastPositionMs.value,
      chapterProgressPercent: chapterProgressPercent.value,
    );
    await resetOrientations();
    super.onClose();
  }

  /// Reload the reader for a new chapter without replacing the route, avoiding
  /// GetX controller lifetime issues when navigating to the same page.
  Future<void> loadChapter(LocalChapter newChapter) async {
    chapter = newChapter;
    initialBlockId = null;
    initialSubBlockId = null;
    _reconcileNotes();
    _refreshLegacyText();
    await loadAudioTracks();
    initialPageIndex = 0;
    initialPositionMs = 0;

    lastPageIndex.value = 0;
    lastPositionMs.value = 0;
    chapterProgressPercent.value = 0.0;
    isPageFavorite.value = false;

    await _loadPageFavoriteState();
    await _saveProgress(
      pageIndex: 0,
      positionMs: 0,
      chapterProgressPercent: 0.0,
    );

    if (book.type == LocalBookType.text) {
      await Get.find<TextReaderController>().reload();
    } else {
      await Get.find<ImageReaderController>().reload();
    }

    chapterTitle.value = newChapter.title;
    bookType.value = book.type;
    chapterKey.value = UniqueKey();
  }

  Future<void> _saveProgress({
    int? pageIndex,
    int? positionMs,
    double? chapterProgressPercent,
  }) async {
    try {
      await _progressService.saveProgress(
        bookId: book.id,
        chapterId: chapter.id,
        lastPositionMs: positionMs ?? lastPositionMs.value,
        lastPageIndex: pageIndex ?? lastPageIndex.value,
        chapterProgressPercent:
            chapterProgressPercent ?? this.chapterProgressPercent.value,
      );
    } catch (e) {
      debugPrint('Failed to save progress:  ');
    }
  }
}
