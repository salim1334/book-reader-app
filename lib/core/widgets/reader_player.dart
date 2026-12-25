import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/utils/duration_formatter.dart';
import 'package:book_store/features/player/screens/full_screen_player.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Reader controls issue audio commands without changing the reader position.
class ReaderPlayer extends StatefulWidget {
  const ReaderPlayer({super.key});

  static bool isCompact(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  static double heightFor(BuildContext context) {
    final extra = (MediaQuery.textScalerOf(context).scale(14) - 14)
        .clamp(0.0, double.infinity)
        .toDouble();
    return isCompact(context) ? 84.0 + extra * 3 : 140.0 + extra * 2;
  }

  @override
  State<ReaderPlayer> createState() => _ReaderPlayerState();
}

class _ReaderPlayerState extends State<ReaderPlayer> {
  final audio = Get.find<AudioController>();
  double? _dragMs;

  void _jump(int seconds) {
    audio.seek(audio.position.value + Duration(seconds: seconds));
  }

  void _openPlayer() =>
      Get.to(() => const FullScreenPlayer(), routeName: '/full-screen-player');

  Widget _speedButton() => PopupMenuButton<double>(
    tooltip: UiCopy.text(context, 'Playback speed'),
    initialValue: audio.playbackSpeed.value,
    onSelected: audio.setPlaybackSpeed,
    itemBuilder: (_) => [
      for (final speed in const [0.75, 1.0, 1.25, 1.5, 2.0])
        PopupMenuItem(value: speed, child: Text('${speed}x')),
    ],
    child: SizedBox(
      width: 44,
      height: 44,
      child: Center(child: Text('${audio.playbackSpeed.value}x')),
    ),
  );

  Widget _button(IconData icon, String label, VoidCallback? action) =>
      IconButton(
        tooltip: UiCopy.text(context, label),
        onPressed: action,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        icon: Icon(icon),
      );

  List<Widget> _transport(AudioQueue queue, {required bool skips}) => [
    if (skips) _button(Icons.replay_5, 'Back 5 seconds', () => _jump(-5)),
    _button(
      Icons.skip_previous_rounded,
      'Previous part',
      queue.currentIndex > 0 ? audio.previous : null,
    ),
    IconButton.filled(
      tooltip: UiCopy.text(context, audio.isPlaying.value ? 'Pause' : 'Play'),
      style: IconButton.styleFrom(
        minimumSize: const Size.square(44),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: audio.togglePlayPause,
      icon: Icon(
        audio.isPlaying.value ? Icons.pause_rounded : Icons.play_arrow_rounded,
      ),
    ),
    _button(
      Icons.skip_next_rounded,
      'Next part',
      queue.currentIndex + 1 < queue.tracks.length ||
              (queue.mode == PlaybackMode.repeatAll && queue.tracks.isNotEmpty)
          ? audio.next
          : null,
    ),
    if (skips) _button(Icons.forward_10, 'Forward 10 seconds', () => _jump(10)),
  ];

  Widget _progress(double value, double length) {
    final style = Theme.of(context).textTheme.bodySmall;
    return SizedBox(
      height: 34,
      child: Row(
        children: [
          Text(
            formatDuration(Duration(milliseconds: value.toInt())),
            style: style,
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 3),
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
          ),
          Text(formatDuration(audio.duration.value), style: style),
        ],
      ),
    );
  }

  Widget _title(String title, String subtitle, {required bool showSubtitle}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: _openPlayer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (showSubtitle)
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = ReaderPlayer.isCompact(context);
    return Obx(() {
      final track = audio.currentTrack.value;
      if (track == null) {
        return SizedBox(height: ReaderPlayer.heightFor(context));
      }
      final queue = audio.queue.value;
      final length = audio.duration.value.inMilliseconds.toDouble();
      final value = (_dragMs ?? audio.position.value.inMilliseconds.toDouble())
          .clamp(0.0, length > 0 ? length : 0.0)
          .toDouble();
      final close = _button(
        Icons.close_rounded,
        'Close player',
        audio.clearQueue,
      );
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        elevation: 8,
        child: SizedBox(
          height: ReaderPlayer.heightFor(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: compact
                ? LayoutBuilder(
                    builder: (context, constraints) {
                      final showSkips = constraints.maxWidth >= 680;
                      return Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _title(
                                  track.title,
                                  track.subtitle,
                                  showSubtitle: true,
                                ),
                                Flexible(child: _progress(value, length)),
                              ],
                            ),
                          ),
                          if (!showSkips)
                            PopupMenuButton<int>(
                              tooltip: UiCopy.text(context, 'Seek'),
                              onSelected: _jump,
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: -5,
                                  child: Text(
                                    UiCopy.text(context, 'Back 5 seconds'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 10,
                                  child: Text(
                                    UiCopy.text(context, 'Forward 10 seconds'),
                                  ),
                                ),
                              ],
                              child: const SizedBox(
                                width: 36,
                                height: 44,
                                child: Icon(Icons.more_vert_rounded),
                              ),
                            ),
                          ..._transport(queue, skips: showSkips),
                          _speedButton(),
                          close,
                        ],
                      );
                    },
                  )
                : Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: _title(
                                track.title,
                                track.subtitle,
                                showSubtitle: true,
                              ),
                            ),
                            _speedButton(),
                            close,
                          ],
                        ),
                      ),
                      _progress(value, length),
                      SizedBox(
                        height: 48,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: _transport(queue, skips: true),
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
