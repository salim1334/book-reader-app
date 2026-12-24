import 'dart:convert';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/data/repositories/book_repository.dart';

/// Persisted session format. The controller serializes writes in command order.
class PlaybackSession {
  const PlaybackSession(this.queue, this.speed, this.originalOrder);
  final AudioQueue queue;
  final double speed;
  final List<String>? originalOrder;

  String encode() => jsonEncode({
    'queue': queue.toJson(),
    'speed': speed,
    'originalOrder': originalOrder,
  });

  static PlaybackSession decode(String value) {
    final data = jsonDecode(value) as Map<String, dynamic>;
    final queue = AudioQueue.fromJson(
      Map<String, dynamic>.from(data['queue'] as Map),
    );
    return PlaybackSession(
      queue,
      (data['speed'] as num?)?.toDouble() ?? 1,
      (data['originalOrder'] as List?)?.whereType<String>().toList(),
    );
  }
}

class PlaybackStore {
  PlaybackStore(this.repository);
  final BookRepository repository;

  Future<PlaybackSession?> load() async {
    final value = await repository.getAudioSession();
    return value == null ? null : PlaybackSession.decode(value);
  }

  Future<void> save(PlaybackSession session) =>
      repository.saveAudioSession(session.encode());

  Future<void> savePosition(AudioTrack track, int milliseconds) => repository
      .saveAudioPosition(track.partId, track.recordingVersion, milliseconds);

  Future<int?> position(AudioTrack track) =>
      repository.getAudioPosition(track.partId, track.recordingVersion);
}
