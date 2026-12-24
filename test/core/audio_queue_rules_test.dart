import 'dart:math';

import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/models/audio_queue_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tracks = List.generate(
    5,
    (i) =>
        AudioTrack(id: '$i', title: '$i', remoteUrl: 'https://example.org/$i'),
  );
  final queue = AudioQueue(tracks: tracks, currentIndex: 1);

  test('reorder keeps the active track selected', () {
    final result = AudioQueueRules.reorder(queue, 1, 4);
    expect(result.tracks[result.currentIndex], same(tracks[1]));
    expect(result.currentIndex, 4);
    expect(AudioQueueRules.reorder(queue, -1, 0), same(queue));
  });

  test('shuffle only changes upcoming tracks and restores order', () {
    final shuffled = AudioQueueRules.shuffleUpcoming(queue, random: Random(42));
    expect(shuffled.tracks.take(2), tracks.take(2));
    expect(shuffled.tracks.toSet(), tracks.toSet());
    final restored = AudioQueueRules.restoreOrder(
      shuffled,
      tracks.map((t) => t.id).toList(),
    );
    expect(restored.tracks, tracks);
    expect(restored.currentIndex, 1);
  });
}
