import 'dart:async';

import 'package:book_store/features/chapter_reader/controllers/chapter_reader_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';

class TextReaderController extends GetxController {
  late final ChapterReaderController _chapterReader =
      Get.find<ChapterReaderController>();

  ChapterReaderController get chapterReader => _chapterReader;

  late final ScrollController scrollController;
  List<GlobalKey> segmentKeys = [];
  final Map<String, GlobalKey> _richKeys = {};

  GlobalKey keyForBlock(String pageId, String blockId) =>
      _richKeys.putIfAbsent('$pageId:$blockId', () => GlobalKey());

  /// Locate a page in a lazy list before revealing an optional inner block.
  Future<void> revealBlock(String pageId, String? subBlockId) async {
    final index = chapterReader.chapter.textBlocks?.indexWhere((b) => b.id == pageId) ?? -1;
    if (index < 0) return;
    for (var attempt = 0; attempt < 24; attempt++) {
      await WidgetsBinding.instance.endOfFrame;
      if (isClosed || !scrollController.hasClients || index >= segmentKeys.length) return;
      final target = segmentKeys[index].currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(target, alignment: 0);
        await WidgetsBinding.instance.endOfFrame;
        final nested = subBlockId == null ? null : _richKeys['$pageId:$subBlockId']?.currentContext;
        if (nested != null && nested.mounted) await Scrollable.ensureVisible(nested, alignment: 0);
        return;
      }
      final position = scrollController.position;
      if (!position.hasContentDimensions) continue;
      var nearest = -1;
      RenderObject? object;
      for (var i = 0; i < segmentKeys.length; i++) {
        final candidate = segmentKeys[i].currentContext?.findRenderObject();
        if (candidate != null && (nearest < 0 || (i - index).abs() < (nearest - index).abs())) {
          nearest = i; object = candidate;
        }
      }
      double offset = position.maxScrollExtent * index / (segmentKeys.length > 1 ? segmentKeys.length - 1 : 1);
      if (object is RenderBox && object.hasSize) {
        final viewport = RenderAbstractViewport.of(object);
        offset = viewport.getOffsetToReveal(object, 0).offset +
            (index - nearest) * (object.size.height > 1 ? object.size.height : position.viewportDimension);
      }
      scrollController.jumpTo(offset.clamp(0.0, position.maxScrollExtent).toDouble());
    }
  }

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
    _richKeys.clear();

    if (scrollController.hasClients) {
      scrollController.jumpTo(0);
    }

    final blockId = _chapterReader.initialBlockId;
    final index = blocks?.indexWhere((block) => block.id == blockId) ?? -1;
    if (index >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isClosed) unawaited(revealBlock(blockId!, _chapterReader.initialSubBlockId));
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
    if (scrollController.positions.length != 1 ||
        !scrollController.position.hasContentDimensions) return;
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
