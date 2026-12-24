import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/utils/duration_formatter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class PdfAudioTile extends StatelessWidget {
  const PdfAudioTile({super.key, required this.tracks, required this.index});
  final List<AudioTrack> tracks;
  final int index;

  Future<void> _play(BuildContext context, AudioController audio) async {
    try {
      final track = tracks[index];
      if (audio.currentTrack.value?.id == track.id) {
        await audio.togglePlayPause();
      } else {
        await audio.playQueue(AudioQueue(tracks: tracks), index);
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              UiCopy.text(context, 'Could not play this audio part.'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final audio = Get.find<AudioController>();
    final track = tracks[index];
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Obx(() {
      final selected = audio.currentTrack.value?.id == track.id;
      final playing = selected && audio.isPlaying.value;
      final length = selected ? audio.duration.value : track.duration;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Material(
          color: selected ? c.primaryContainer : c.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onTap: () => _play(context, audio),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: selected ? c.primary : c.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.headphones_rounded,
                color: selected ? c.onPrimary : c.onSurfaceVariant,
              ),
            ),
            title: Text(
              track.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              [
                UiCopy.text(context, 'Audio'),
                '${index + 1}',
                if (length > Duration.zero) formatDuration(length),
                UiCopy.text(
                  context,
                  track.localPath != null ? 'Offline' : 'Streaming',
                ),
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: UiCopy.text(context, playing ? 'Pause' : 'Play'),
              onPressed: () => _play(context, audio),
              icon: Icon(
                playing
                    ? Icons.pause_circle_filled_rounded
                    : Icons.play_circle_fill_rounded,
                size: 32,
                color: c.primary,
              ),
            ),
          ),
        ),
      );
    });
  }
}
