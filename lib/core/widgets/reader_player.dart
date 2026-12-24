import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/duration_formatter.dart';
import 'package:book_store/features/player/screens/full_screen_player.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Playback controls for reading screens. Audio commands never move the reader.
class ReaderPlayer extends StatefulWidget {
  const ReaderPlayer({super.key});

  static const double height = 176;

  @override
  State<ReaderPlayer> createState() => _ReaderPlayerState();
}

class _ReaderPlayerState extends State<ReaderPlayer> {
  final audio = Get.find<AudioController>();
  double? _dragMs;

  void _jump(int seconds) {
    audio.seek(audio.position.value + Duration(seconds: seconds));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Obx(() {
      final track = audio.currentTrack.value;
      if (track == null) return const SizedBox(height: ReaderPlayer.height);
      final queue = audio.queue.value;
      final length = audio.duration.value.inMilliseconds.toDouble();
      final value = (_dragMs ?? audio.position.value.inMilliseconds.toDouble())
          .clamp(0.0, length > 0 ? length : 0.0)
          .toDouble();
      return Material(
        color: colors.surfaceContainer,
        elevation: 10,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: ReaderPlayer.height,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => Get.to(
                          () => const FullScreenPlayer(),
                          routeName: '/full-screen-player',
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              track.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    PopupMenuButton<double>(
                      tooltip: UiCopy.text(context, 'Playback speed'),
                      initialValue: audio.playbackSpeed.value,
                      onSelected: audio.setPlaybackSpeed,
                      itemBuilder: (_) => [
                        for (final speed in const [0.75, 1.0, 1.25, 1.5, 2.0])
                          PopupMenuItem(value: speed, child: Text('${speed}x')),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        child: Text('${audio.playbackSpeed.value}x'),
                      ),
                    ),
                    IconButton(
                      tooltip: UiCopy.text(context, 'Close player'),
                      onPressed: audio.clearQueue,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      formatDuration(Duration(milliseconds: value.toInt())),
                      style: theme.textTheme.bodySmall,
                    ),
                    Expanded(
                      child: Slider(
                        value: value,
                        max: length > 0 ? length : 1,
                        onChanged: length > 0
                            ? (v) => setState(() => _dragMs = v)
                            : null,
                        onChangeEnd: (v) {
                          audio.seek(Duration(milliseconds: v.toInt()));
                          setState(() => _dragMs = null);
                        },
                      ),
                    ),
                    Text(
                      formatDuration(audio.duration.value),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        tooltip: UiCopy.text(context, 'Back 5 seconds'),
                        onPressed: () => _jump(-5),
                        icon: const Icon(Icons.replay_5),
                      ),
                      IconButton(
                        tooltip: UiCopy.text(context, 'Previous part'),
                        onPressed: queue.currentIndex > 0
                            ? audio.previous
                            : null,
                        icon: const Icon(Icons.skip_previous_rounded),
                      ),
                      IconButton.filled(
                        tooltip: UiCopy.text(
                          context,
                          audio.isPlaying.value ? 'Pause' : 'Play',
                        ),
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        iconSize: 32,
                        onPressed: audio.togglePlayPause,
                        icon: Icon(
                          audio.isPlaying.value
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: UiCopy.text(context, 'Next part'),
                        onPressed: queue.currentIndex + 1 < queue.tracks.length
                            ? audio.next
                            : null,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                      IconButton(
                        tooltip: UiCopy.text(context, 'Forward 10 seconds'),
                        onPressed: () => _jump(10),
                        icon: const Icon(Icons.forward_10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
