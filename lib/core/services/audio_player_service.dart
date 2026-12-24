// Compatibility types for older callers. Playback is owned by AudioController.
import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/models/audio_queue.dart' as model;
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:get/get.dart';

class AudioItem {
  const AudioItem({
    required this.id,
    required this.title,
    required this.path,
    this.subtitle,
    this.artUri,
    this.book,
    this.chapter,
    this.initialPositionMs = 0,
    this.partId,
    this.recordingVersion = 0,
  });
  final String id, title, path;
  final String? subtitle, artUri, partId;
  final LocalBook? book;
  final LocalChapter? chapter;
  final int initialPositionMs, recordingVersion;
}

List<AudioItem> audioItemsForChapter(
  List<Map<String, Object?>> rows,
  LocalBook book,
  LocalChapter chapter,
) => rows.where((r) => (r['file_path'] as String? ?? '').isNotEmpty).map((r) {
  final id = r['audio_part_id'] as String? ?? 'legacy-asset:${r['id']}';
  final version = (r['recording_version'] as num?)?.toInt() ?? 0;
  return AudioItem(
    id: '$id:$version',
    title: chapter.title,
    path: r['file_path'] as String,
    subtitle: book.title,
    book: book,
    chapter: chapter,
    partId: id,
    recordingVersion: version,
  );
}).toList();

class AudioQueue {
  const AudioQueue({required this.items, this.startIndex = 0});
  final List<AudioItem> items;
  final int startIndex;
}

@Deprecated('Use AudioController')
class AudioPlayerService extends GetxService {
  final hasMedia = false.obs,
      isPlaying = false.obs,
      isLoading = false.obs,
      isReaderActive = false.obs;
  final position = Duration.zero.obs, duration = Duration.zero.obs;
  LocalBook? currentBook;
  LocalChapter? currentChapter;
  void Function()? onQueueCompleted;
  Future<void> Function()? onSkipToNext, onSkipToPrevious;
  bool get isInitialized => Get.isRegistered<AudioController>();
  bool isCurrentBookChapter(LocalBook book, LocalChapter chapter) =>
      currentBook?.id == book.id && currentChapter?.id == chapter.id;
  AudioController get _audio => Get.find<AudioController>();
  Future<AudioPlayerService> init() async => this;
  Future<void> playQueue(
    AudioQueue queue, {
    String? sourceTitle,
    String? sourceSubtitle,
    String? sourceArtUri,
    double? initialSpeed,
    bool autoPlay = true,
    bool estimateDurations = true,
  }) async {
    if (!autoPlay || queue.items.isEmpty || !isInitialized) return;
    await _audio.playQueue(
      model.AudioQueue(
        tracks: queue.items
            .map(
              (i) => model.AudioTrack(
                id: i.id,
                title: i.title,
                subtitle: i.subtitle ?? '',
                localPath: i.path,
                coverUrl: i.artUri,
                metadata: {
                  'partId': i.partId ?? i.id,
                  'recordingVersion': i.recordingVersion,
                },
              ),
            )
            .toList(),
      ),
      queue.startIndex,
    );
  }

  Future<void> play() async {
    if (isInitialized) await _audio.resume();
  }

  Future<void> pause() async {
    if (isInitialized) await _audio.pause();
  }

  Future<void> stop() async {
    if (isInitialized) await _audio.pause();
  }

  Future<void> seek(Duration pos) async {
    if (isInitialized) await _audio.seek(pos);
  }

  Future<void> skipToNext() async {
    if (isInitialized) await _audio.next();
  }

  Future<void> skipToPrevious() async {
    if (isInitialized) await _audio.previous();
  }

  Future<void> skipToPart(int index) async {
    if (isInitialized) await _audio.skipTo(index);
  }

  Future<void> togglePlayPause() async {
    if (isInitialized) await _audio.togglePlayPause();
  }

  Future<void> setSpeed(double value) async {
    if (isInitialized) await _audio.setPlaybackSpeed(value);
  }

  Future<void> setVolume(double value) async {}
  Future<void> persistCurrentProgress() async {}
}
