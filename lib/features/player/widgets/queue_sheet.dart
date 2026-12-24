import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class QueueSheet extends StatelessWidget {
  const QueueSheet({super.key});

  String _time(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final audio = Get.find<AudioController>();
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        child: FractionallySizedBox(
          heightFactor: .8,
          child: Obx(() {
            final queue = audio.queue.value;
            final track = audio.currentTrack.value;
            return Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.onSurfaceVariant.withValues(alpha: .4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in const [
                        (PlaybackMode.shuffle, Icons.shuffle, 'Shuffle'),
                        (PlaybackMode.repeatAll, Icons.repeat, 'Repeat all'),
                        (
                          PlaybackMode.repeatOne,
                          Icons.repeat_one,
                          'Repeat one',
                        ),
                      ])
                        FilterChip(
                          avatar: Icon(entry.$2, size: 18),
                          label: Text(UiCopy.text(context, entry.$3)),
                          selected: entry.$1 == PlaybackMode.shuffle
                              ? queue.isShuffled
                              : queue.mode == entry.$1,
                          onSelected: (on) => entry.$1 == PlaybackMode.shuffle
                              ? audio.setShuffle(on)
                              : audio.setPlaybackMode(
                                  on ? entry.$1 : PlaybackMode.normal,
                                ),
                        ),
                    ],
                  ),
                ),
                if (track != null)
                  ListTile(
                    leading: const _Equalizer(),
                    title: Text(UiCopy.text(context, 'Now Playing')),
                    subtitle: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      UiCopy.text(context, 'Up Next'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                Expanded(
                  child: queue.tracks.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.music_note, size: 48),
                              Text(UiCopy.text(context, 'Queue is empty')),
                            ],
                          ),
                        )
                      : ReorderableListView.builder(
                          itemCount: queue.tracks.length,
                          buildDefaultDragHandles: false,
                          onReorder: (oldIndex, newIndex) {
                            if (newIndex > oldIndex) newIndex--;
                            audio.reorderQueue(oldIndex, newIndex);
                          },
                          itemBuilder: (context, index) {
                            final item = queue.tracks[index];
                            final selected = index == queue.currentIndex;
                            return Dismissible(
                              key: ValueKey(item.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                color: colors.error,
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: Icon(
                                  Icons.delete,
                                  color: colors.onError,
                                ),
                              ),
                              onDismissed: (_) => audio.removeFromQueue(index),
                              child: ListTile(
                                tileColor: selected
                                    ? colors.primary.withValues(alpha: .1)
                                    : null,
                                leading: Text('${index + 1}'),
                                title: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  item.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _time(
                                        selected
                                            ? audio.duration.value
                                            : item.duration,
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: UiCopy.text(context, 'Remove'),
                                      onSelected: (_) =>
                                          audio.removeFromQueue(index),
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                          value: 'remove',
                                          child: Text(
                                            UiCopy.text(context, 'Remove'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    ReorderableDragStartListener(
                                      index: index,
                                      child: const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Icon(Icons.drag_indicator),
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () => audio.skipTo(index),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _Equalizer extends StatefulWidget {
  const _Equalizer();
  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 36,
    height: 32,
    child: AnimatedBuilder(
      animation: _animation,
      builder: (_, __) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          3,
          (i) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: 4,
            height:
                7 + 20 * (i.isEven ? _animation.value : 1 - _animation.value),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    ),
  );
}
