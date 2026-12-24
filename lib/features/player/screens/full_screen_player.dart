import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/widgets/mini_player.dart';
import 'package:book_store/features/player/widgets/queue_sheet.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class FullScreenPlayer extends StatefulWidget {
  const FullScreenPlayer({super.key});
  @override
  State<FullScreenPlayer> createState() => _FullScreenPlayerState();
}

class _FullScreenPlayerState extends State<FullScreenPlayer> {
  double? _dragMs;
  bool _pressed = false;
  final audio = Get.find<AudioController>();

  String _time(Duration value) {
    final seconds = value.inSeconds.clamp(0, 359999);
    final minutes = seconds ~/ 60;
    return '${minutes.toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  void _cycleSpeed() {
    const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
    final index = speeds.indexWhere(
      (s) => (s - audio.playbackSpeed.value).abs() < .01,
    );
    audio.setPlaybackSpeed(speeds[(index + 1) % speeds.length]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Obx(() {
          final track = audio.currentTrack.value;
          final mode = audio.queue.value.mode;
          final length = audio.duration.value.inMilliseconds.toDouble();
          final max = length > 0 ? length : 1.0;
          final value =
              (_dragMs ?? audio.position.value.inMilliseconds.toDouble())
                  .clamp(0.0, max)
                  .toDouble();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Spacer(),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.onSurfaceVariant.withValues(alpha: .45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: UiCopy.text(context, 'Minimize'),
                      onPressed: Get.back,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: Column(
                    children: [
                      if (track != null) ...[
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: .15),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: LayoutBuilder(
                                builder: (_, c) => TrackArtwork(
                                  tag: 'track_art_${track.id}',
                                  coverUrl: track.coverUrl,
                                  size: c.maxWidth,
                                  radius: 16,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          track.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          track.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ] else
                        const Padding(
                          padding: EdgeInsets.all(48),
                          child: Icon(Icons.music_note, size: 80),
                        ),
                      const SizedBox(height: 20),
                      Slider(
                        value: value,
                        max: max,
                        onChanged: length > 0
                            ? (v) => setState(() => _dragMs = v)
                            : null,
                        onChangeEnd: (v) {
                          audio.seek(Duration(milliseconds: v.toInt()));
                          setState(() => _dragMs = null);
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_time(Duration(milliseconds: value.toInt()))),
                          Text(_time(audio.duration.value)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            tooltip: UiCopy.text(context, 'Shuffle'),
                            color: audio.queue.value.isShuffled
                                ? colors.primary
                                : null,
                            onPressed: () =>
                                audio.setShuffle(!audio.queue.value.isShuffled),
                            icon: const Icon(Icons.shuffle),
                          ),
                          IconButton(
                            tooltip: UiCopy.text(context, 'Previous'),
                            onPressed: track == null ? null : audio.previous,
                            icon: const Icon(
                              Icons.skip_previous_rounded,
                              size: 32,
                            ),
                          ),
                          GestureDetector(
                            onTapDown: (_) => setState(() => _pressed = true),
                            onTapCancel: () => setState(() => _pressed = false),
                            onTapUp: (_) => setState(() => _pressed = false),
                            onTap: track == null ? null : audio.togglePlayPause,
                            child: AnimatedScale(
                              scale: _pressed ? .92 : 1,
                              duration: const Duration(milliseconds: 120),
                              child: Material(
                                color: colors.primary,
                                shape: const CircleBorder(),
                                child: SizedBox.square(
                                  dimension: 64,
                                  child: Icon(
                                    audio.isPlaying.value
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: colors.onPrimary,
                                    size: 36,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: UiCopy.text(context, 'Next'),
                            onPressed: track == null ? null : audio.next,
                            icon: const Icon(Icons.skip_next_rounded, size: 32),
                          ),
                          IconButton(
                            tooltip: UiCopy.text(context, 'Repeat'),
                            color:
                                mode == PlaybackMode.repeatAll ||
                                    mode == PlaybackMode.repeatOne
                                ? colors.primary
                                : null,
                            onPressed: () => audio.setPlaybackMode(
                              mode == PlaybackMode.normal ||
                                      mode == PlaybackMode.shuffle
                                  ? PlaybackMode.repeatAll
                                  : mode == PlaybackMode.repeatAll
                                  ? PlaybackMode.repeatOne
                                  : PlaybackMode.normal,
                            ),
                            icon: Icon(
                              mode == PlaybackMode.repeatOne
                                  ? Icons.repeat_one
                                  : Icons.repeat,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          TextButton.icon(
                            onPressed: _cycleSpeed,
                            icon: const Icon(Icons.speed),
                            label: Text('${audio.playbackSpeed.value}x'),
                          ),
                          TextButton.icon(
                            onPressed: () => Get.bottomSheet(
                              const QueueSheet(),
                              isScrollControlled: true,
                            ),
                            icon: const Icon(Icons.queue_music),
                            label: Text(UiCopy.text(context, 'Queue')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
