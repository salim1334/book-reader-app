import 'dart:math';

import 'audio_queue.dart';

/// Pure queue operations keep the playing track selected when order changes.
abstract final class AudioQueueRules {
  static bool crossesChapter(AudioTrack from, AudioTrack to) {
    final first = from.metadata['chapterId'];
    final second = to.metadata['chapterId'];
    return first != null && second != null && first != second;
  }

  static AudioQueue reorder(AudioQueue queue, int from, int to) {
    if (!_validIndex(queue, from) ||
        !_validIndex(queue, to) ||
        !_validIndex(queue, queue.currentIndex)) {
      return queue;
    }
    final tracks = List<AudioTrack>.of(queue.tracks);
    final current = tracks[queue.currentIndex];
    tracks.insert(to, tracks.removeAt(from));
    return queue.copyWith(
      tracks: tracks,
      currentIndex: tracks.indexOf(current),
    );
  }

  static AudioQueue shuffleUpcoming(AudioQueue queue, {Random? random}) {
    if (!_validIndex(queue, queue.currentIndex)) return queue;
    final tracks = List<AudioTrack>.of(queue.tracks);
    final start = queue.currentIndex + 1;
    final upcoming = tracks.sublist(start)..shuffle(random);
    tracks.replaceRange(start, tracks.length, upcoming);
    return queue.copyWith(tracks: tracks);
  }

  static AudioQueue restoreOrder(AudioQueue queue, List<String> original) {
    if (!_validIndex(queue, queue.currentIndex)) return queue;
    final current = queue.tracks[queue.currentIndex];
    final rank = {for (var i = 0; i < original.length; i++) original[i]: i};
    final tracks = List<AudioTrack>.of(queue.tracks);
    final originalIndex = {
      for (var i = 0; i < tracks.length; i++) tracks[i]: i,
    };
    tracks.sort((a, b) {
      final aRank = rank[a.id] ?? original.length + originalIndex[a]!;
      final bRank = rank[b.id] ?? original.length + originalIndex[b]!;
      return aRank.compareTo(bRank);
    });
    return queue.copyWith(
      tracks: tracks,
      currentIndex: tracks.indexOf(current),
    );
  }

  static bool _validIndex(AudioQueue queue, int index) =>
      index >= 0 && index < queue.tracks.length;
}
