import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/features/player/screens/full_screen_player.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class TrackArtwork extends StatelessWidget {
  const TrackArtwork({
    super.key,
    required this.tag,
    this.coverUrl,
    this.size = 44,
    this.radius = 8,
  });
  final String tag;
  final String? coverUrl;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final image = coverImageProvider(coverUrl);
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primaryContainer, colors.secondaryContainer],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          color: colors.onPrimaryContainer,
          size: size * .42,
        ),
      ),
    );
    return Hero(
      tag: tag,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.square(
          dimension: size,
          child: image == null
              ? placeholder
              : Image(
                  image: image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => placeholder,
                ),
        ),
      ),
    );
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.track});
  final AudioTrack track;

  @override
  Widget build(BuildContext context) {
    final audio = Get.find<AudioController>();
    final theme = Theme.of(context);
    return Obx(() {
      return Material(
        color: theme.colorScheme.surfaceContainerHigh,
        elevation: 8,
        child: InkWell(
          onTap: () => Get.to(
            () => const FullScreenPlayer(),
            routeName: '/full-screen-player',
          ),
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  TrackArtwork(
                    tag: 'track_art_${track.id}',
                    coverUrl: track.coverUrl,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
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
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: UiCopy.text(
                      context,
                      audio.isPlaying.value ? 'Pause' : 'Play',
                    ),
                    onPressed: audio.togglePlayPause,
                    icon: Icon(
                      audio.isPlaying.value
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                  ),
                  IconButton(
                    tooltip: UiCopy.text(context, 'Next'),
                    onPressed:
                        audio.queue.value.currentIndex + 1 <
                                audio.queue.value.tracks.length ||
                            (audio.queue.value.mode == PlaybackMode.repeatAll &&
                                audio.queue.value.tracks.isNotEmpty)
                        ? audio.next
                        : null,
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  IconButton(
                    tooltip: UiCopy.text(context, 'Close player'),
                    onPressed: audio.clearQueue,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}
