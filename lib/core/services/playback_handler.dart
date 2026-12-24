import 'package:audio_service/audio_service.dart' as service;
import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:just_audio/just_audio.dart';

class PlaybackHandler extends service.BaseAudioHandler
    with service.SeekHandler {
  PlaybackHandler(this.controller);
  final AudioController controller;
  final AudioPlayer player = AudioPlayer(handleInterruptions: false);

  void publishState(AudioPlayer player, int? index) {
    playbackState.add(
      playbackState.value.copyWith(
        controls: index == null
            ? []
            : [
                service.MediaControl.skipToPrevious,
                player.playing
                    ? service.MediaControl.pause
                    : service.MediaControl.play,
                service.MediaControl.skipToNext,
              ],
        systemActions: {
          service.MediaAction.seek,
          service.MediaAction.seekForward,
          service.MediaAction.seekBackward,
        },
        androidCompactActionIndices: index == null ? const [] : const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => service.AudioProcessingState.idle,
          ProcessingState.loading => service.AudioProcessingState.loading,
          ProcessingState.buffering => service.AudioProcessingState.buffering,
          ProcessingState.ready => service.AudioProcessingState.ready,
          ProcessingState.completed => service.AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: index,
      ),
    );
  }

  @override
  Future<void> play() => controller.resume();
  @override
  Future<void> pause() => controller.pause();
  @override
  Future<void> seek(Duration position) => controller.seek(position);
  @override
  Future<void> skipToNext() => controller.next();
  @override
  Future<void> skipToPrevious() => controller.previous();
  @override
  Future<void> skipToQueueItem(int index) => controller.skipTo(index);
  @override
  Future<void> stop() => controller.clearQueue();

  Future<void> finishStop() => super.stop();
}
