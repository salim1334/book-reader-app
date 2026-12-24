import 'dart:async';

import 'package:book_store/features/chapter_reader/controllers/chapter_reader_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class TextReaderController extends GetxController {
  late final ChapterReaderController _chapterReader =
      Get.find<ChapterReaderController>();

  ChapterReaderController get chapterReader => _chapterReader;

  late final ScrollController scrollController;
  List<GlobalKey> segmentKeys = [];

  final positionMs = 0.obs;

  Timer? _scrollProgressDebounce;

  void restoreScroll(double fraction) {
    if (fraction <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed || !scrollController.hasClients) return;
      final position = scrollController.position;
      if (!position.hasContentDimensions) return;
      scrollController.jumpTo(
        position.maxScrollExtent * fraction.clamp(0.0, 1.0),
      );
    });
  }

  @override
  void onInit() {
    super.onInit();
    scrollController = ScrollController();
    scrollController.addListener(_onScroll);
    unawaited(reload());
  }

  /// (Re)loads this chapter's text, segment keys and audio. Called from onInit
  /// and from ChapterReaderController.loadChapter when moving to the next/prev
  /// chapter in place.
  Future<void> reload() async {
    _scrollProgressDebounce?.cancel();

    positionMs.value = _chapterReader.initialPositionMs;

    final segments = _chapterReader.chapter.contentSegments;
    final blocks = _chapterReader.chapter.textBlocks;
    final newSegmentCount = blocks?.length ?? segments?.length ?? 0;
    // Keep a long-enough list so the old widget doesn't access a stale shorter
    // list while the chapter change is in flight.
    segmentKeys = List.generate(newSegmentCount, (_) => GlobalKey());

    if (scrollController.hasClients) {
      scrollController.jumpTo(0);
    }

    final blockId = _chapterReader.initialBlockId;
    final index = blocks?.indexWhere((block) => block.id == blockId) ?? -1;
    if (index >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isClosed || index >= segmentKeys.length) return;
        final context = segmentKeys[index].currentContext;
        if (context != null) Scrollable.ensureVisible(context, alignment: 0);
      });
    }

    update();
  }

  @override
  void onClose() {
    _scrollProgressDebounce?.cancel();
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.onClose();
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;
    final position = scrollController.position;
    final max = position.maxScrollExtent;
    if (max <= 0) return;
    final progress = (position.pixels / max).clamp(0.0, 1.0).toDouble();

    // Debounce to avoid writing to the database on every scroll pixel.
    _scrollProgressDebounce?.cancel();
    _scrollProgressDebounce = Timer(const Duration(milliseconds: 300), () {
      _chapterReader.updateProgress(progress);
    });
  }
}
