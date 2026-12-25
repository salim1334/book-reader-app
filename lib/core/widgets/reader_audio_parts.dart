import 'package:book_store/core/logging/app_log.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/widgets/audio_resume_banner.dart';
import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/utils/duration_formatter.dart';
import 'package:book_store/core/utils/reader_audio_tracks.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Reader controls only issue audio commands; they never change reader position.
class ReaderAudioParts extends StatefulWidget {
  const ReaderAudioParts({
    super.key,
    required this.tracks,
    this.showActions = true,
    this.preferLatest = false,
    this.chapterBook,
  });
  final List<AudioTrack> tracks;
  final bool showActions;
  final bool preferLatest;
  final LocalBook? chapterBook;

  @override
  State<ReaderAudioParts> createState() => _ReaderAudioPartsState();
}

class _ReaderAudioPartsState extends State<ReaderAudioParts> {
  String? _resumeId;
  int _resumeMs = 0;
  bool _dismissed = false;
  int _lookupGeneration = 0;
  Worker? _positionWorker;

  @override
  void initState() {
    super.initState();
    if (widget.preferLatest && Get.isRegistered<AudioController>()) {
      _positionWorker = ever(
        Get.find<AudioController>().positionRevision,
        (_) => _findResume(),
      );
    }
    _findResume();
  }

  @override
  void didUpdateWidget(covariant ReaderAudioParts oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tracks.length != widget.tracks.length ||
        Iterable<int>.generate(
          widget.tracks.length,
        ).any((i) => oldWidget.tracks[i].id != widget.tracks[i].id)) {
      _dismissed = false;
      _resumeId = null;
      _findResume();
    }
  }

  Future<void> _findResume() async {
    final generation = ++_lookupGeneration;
    final tracks = List<AudioTrack>.of(widget.tracks);
    try {
      if (tracks.isEmpty) return;
      if (widget.preferLatest) {
        final latest = await Get.find<BookRepository>().getLatestAudioPosition([
          for (final track in tracks)
            (partId: track.partId, recordingVersion: track.recordingVersion),
        ]);
        if (!mounted || generation != _lookupGeneration) return;
        final index = latest == null
            ? -1
            : tracks.indexWhere(
                (track) =>
                    track.partId == latest.partId &&
                    track.recordingVersion == latest.recordingVersion,
              );
        final id = index >= 0 && latest!.positionMs > 0
            ? tracks[index].id
            : null;
        final ms = id == null ? 0 : latest!.positionMs;
        if (_resumeId != id || _resumeMs != ms) {
          setState(() {
            _resumeId = id;
            _resumeMs = ms;
          });
        }
        return;
      }
      final positions = await Get.find<BookRepository>().getAudioPositions(
        tracks.map((track) => track.partId).toList(),
      );
      if (!mounted ||
          generation != _lookupGeneration ||
          tracks.length != widget.tracks.length ||
          Iterable<int>.generate(
            tracks.length,
          ).any((i) => tracks[i].id != widget.tracks[i].id)) {
        return;
      }
      for (final track in tracks) {
        final ms = positions['${track.partId}:${track.recordingVersion}'];
        if (ms != null && ms > 0) {
          setState(() {
            _resumeId = track.id;
            _resumeMs = ms;
          });
          return;
        }
      }
    } catch (error) {
      AppLog.error('could_not_load_audio_position', error);
    }
  }

  @override
  void dispose() {
    _lookupGeneration++;
    _positionWorker?.dispose();
    super.dispose();
  }

  Future<void> _play(int index, {bool restart = false}) async {
    final audio = Get.find<AudioController>();
    final tracks = widget.tracks;
    if (index < 0 || index >= tracks.length) return;
    final same =
        audio.queue.value.tracks.length == tracks.length &&
        audio.queue.value.tracks.asMap().entries.every(
          (e) => e.value.id == tracks[e.key].id,
        );
    try {
      final book = widget.chapterBook;
      final selected = tracks[index];
      if (book != null) {
        final rows = await Get.find<BookRepository>().getBookChapterAudioAssets(
          book.id,
        );
        final bookTracks = bookChapterAudioTracks(rows, book);
        final selectedIndex = bookTracks.indexWhere(
          (track) => track.id == selected.id,
        );
        final existing = audio.queue.value.tracks;
        final existingIds = existing.map((t) => t.id).toSet();
        final existingIndex = existing.indexWhere((t) => t.id == selected.id);
        if (selectedIndex >= 0 &&
            existingIndex >= 0 &&
            audio.currentTrack.value != null &&
            existing.length == bookTracks.length &&
            bookTracks.every((t) => existingIds.contains(t.id))) {
          await audio.skipTo(existingIndex);
          await audio.resume();
        } else {
          // A chapter can be removed while the reader is open.
          await audio.playQueue(
            AudioQueue(tracks: selectedIndex < 0 ? tracks : bookTracks),
            selectedIndex < 0 ? index : selectedIndex,
          );
        }
        if (restart) await audio.seek(Duration.zero);
      } else if (same && audio.currentTrack.value != null) {
        await audio.skipTo(index);
        if (restart) await audio.seek(Duration.zero);
        await audio.resume();
      } else {
        await audio.playQueue(AudioQueue(tracks: tracks), index);
        if (restart) await audio.seek(Duration.zero);
      }
      if (mounted) setState(() => _dismissed = true);
    } catch (_) {
      if (mounted) {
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

  Future<void> _pick() async {
    final audio = Get.find<AudioController>();
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .65,
          child: ListView.builder(
            itemCount: widget.tracks.length,
            itemBuilder: (context, index) {
              final track = widget.tracks[index];
              return ListTile(
                selected: audio.currentTrack.value?.id == track.id,
                leading: const Icon(Icons.headphones),
                title: Text(track.title),
                onTap: () => Navigator.of(context).pop(index),
              );
            },
          ),
        ),
      ),
    );
    if (selected != null && mounted) await _play(selected);
  }

  String get _time => formatDuration(Duration(milliseconds: _resumeMs));

  @override
  Widget build(BuildContext context) {
    if (widget.tracks.isEmpty) return const SizedBox.shrink();
    final index = widget.tracks.indexWhere((t) => t.id == _resumeId);
    final colors = Theme.of(context).colorScheme;
    final compact = MediaQuery.orientationOf(context) == Orientation.landscape;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showActions)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 0 : 6),
              child: Row(
                children: [
                  Icon(
                    Icons.headphones_rounded,
                    color: colors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      UiCopy.text(context, 'Audio'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  FilledButton.tonalIcon(
                    style: compact ? FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ) : null,
                    onPressed: () => _play(0),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(UiCopy.text(context, 'Play audio')),
                  ),
                  if (widget.tracks.length > 1) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: UiCopy.text(context, 'Choose audio part'),
                      onPressed: _pick,
                      icon: const Icon(Icons.queue_music_rounded),
                    ),
                  ],
                ],
              ),
            ),
          if (!_dismissed && index >= 0)
            Obx(() {
              final audio = Get.find<AudioController>();
              if (audio.isPlaying.value) return const SizedBox.shrink();
              return AudioResumeBanner(
                time: _time,
                compact: compact,
                trackTitle: widget.tracks[index].title,
                onResume: () => _play(index),
                onRestart: () => _play(index, restart: true),
                onDismiss: () => setState(() => _dismissed = true),
              );
            }),
        ],
      ),
    );
  }
}
