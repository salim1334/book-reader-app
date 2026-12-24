import 'package:book_store/core/logging/app_log.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:audio_service/audio_service.dart' as service;
import 'package:audio_session/audio_session.dart';
import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/models/audio_queue_rules.dart';
import 'package:book_store/core/services/playback_handler.dart';
import 'package:book_store/core/services/playback_store.dart';
import 'package:book_store/core/utils/reader_audio_tracks.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';

/// The only owner of the player. System controls delegate to the same commands
/// as the UI, so queue changes and checkpoints have one source of truth.
class AudioController extends GetxController with WidgetsBindingObserver {
  final currentTrack = Rxn<AudioTrack>();
  final isPlaying = false.obs;
  final position = Duration.zero.obs;
  final duration = Duration.zero.obs;
  final queue = const AudioQueue().obs;
  final playbackSpeed = 1.0.obs;
  final isLoading = false.obs;

  /// Changes after a position is persisted, including when a part is opened.
  final positionRevision = 0.obs;

  late final PlaybackHandler _handler;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Timer? _checkpoint;
  Future<void> _commands = Future.value();
  Future<void> _writes = Future.value();
  List<String>? _originalOrder;
  bool _interruptedPlaying = false;
  bool _switching = false;
  bool _ready = false;

  AudioPlayer get _player => _handler.player;
  BookRepository get _repository => Get.find<BookRepository>();
  late final PlaybackStore _store = PlaybackStore(_repository);

  Future<void> init() async {
    if (_ready) return;
    _handler = PlaybackHandler(this);
    await service.AudioService.init(
      builder: () => _handler,
      config: const service.AudioServiceConfig(
        androidNotificationChannelId: 'com.book_store.channel.audio',
        androidNotificationChannelName: 'Book audio',
        androidNotificationIcon: 'mipmap/launcher_icon',
        androidNotificationOngoing: true,
      ),
    );
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    _subscriptions.add(
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          _interruptedPlaying = _player.playing;
          if (_interruptedPlaying) unawaited(_pause());
        } else if (_interruptedPlaying) {
          _interruptedPlaying = false;
          unawaited(resume());
        }
      }),
    );
    _subscriptions.add(
      session.becomingNoisyEventStream.listen((_) {
        _interruptedPlaying = false;
        unawaited(pause());
      }),
    );
    _subscriptions.add(
      _player.positionStream.listen((value) {
        if (!_switching) position.value = value;
      }),
    );
    _subscriptions.add(
      _player.durationStream.listen((value) {
        if (value != null && !_switching) {
          duration.value = value;
          _publish();
        }
      }),
    );
    _subscriptions.add(
      _player.playerStateStream.listen((state) {
        isPlaying.value =
            state.playing && state.processingState != ProcessingState.completed;
        _publish();
        if (state.playing &&
            state.processingState == ProcessingState.completed &&
            !_switching) {
          unawaited(_run(_onCompleted));
        }
      }),
    );
    _ready = true;
    WidgetsBinding.instance.addObserver(this);
    _checkpoint = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_player.playing && !_switching) unawaited(_savePosition());
    });
    await _restoreSession();
  }

  Future<void> _run(Future<void> Function() action) {
    final result = _commands.then((_) => action());
    _commands = result.catchError((Object error, StackTrace stack) {
      AppLog.error('audio_command_failed', error);
    });
    return result;
  }

  Future<void> _write(Future<void> Function() action) {
    final result = _writes.then((_) => action());
    _writes = result.catchError((Object error, StackTrace stack) {
      AppLog.error('audio_checkpoint_failed', error);
    });
    return _writes;
  }

  Future<void> _savePosition() {
    final track = currentTrack.value;
    if (track == null || _switching) return _writes;
    final ms = _player.position.inMilliseconds;
    return _saveTrackPosition(track, ms);
  }

  Future<void> _saveTrackPosition(AudioTrack track, int ms) => _write(() async {
    await _store.savePosition(track, ms);
    positionRevision.value++;
  });

  Future<void> _saveSession() {
    final session = PlaybackSession(
      queue.value,
      playbackSpeed.value,
      _originalOrder == null ? null : List.of(_originalOrder!),
    );
    return _write(() => _store.save(session));
  }

  Future<void> _restoreSession() async {
    try {
      final session = await _store.load();
      if (session == null) return;
      var saved = session.queue;
      if (saved.tracks.isEmpty ||
          saved.currentIndex < 0 ||
          saved.currentIndex >= saved.tracks.length) {
        return;
      }
      final track = saved.tracks[saved.currentIndex];
      if (track.localPath != null && !await File(track.localPath!).exists()) {
        return;
      }
      // Older sessions contained only the current chapter. Expand those
      // queues so the system controls can navigate the rest of the book.
      final bookId = track.metadata['bookId'] as String?;
      final chapterId = track.metadata['chapterId'] as String?;
      if (bookId != null &&
          chapterId != null &&
          saved.tracks.every(
            (t) =>
                t.metadata['bookId'] == bookId &&
                t.metadata['chapterId'] == chapterId,
          )) {
        try {
          final book = await _repository.getBook(bookId);
          if (book != null) {
            final tracks = bookChapterAudioTracks(
              await _repository.getBookChapterAudioAssets(bookId),
              book,
            );
            final index = tracks.indexWhere((t) => t.id == track.id);
            if (index >= 0 && tracks.length > saved.tracks.length) {
              saved = saved.copyWith(tracks: tracks, currentIndex: index);
              if (saved.isShuffled) {
                _originalOrder = tracks.map((t) => t.id).toList();
                saved = AudioQueueRules.shuffleUpcoming(saved);
              }
            }
          }
        } catch (error) {
          AppLog.error('could_not_expand_saved_audio_queue', error);
        }
      }
      final speed = session.speed;
      playbackSpeed.value = speed.clamp(0.5, 2.0).toDouble();
      _originalOrder ??= session.originalOrder;
      queue.value = saved;
      await _load(saved.currentIndex, autoplay: false, recordOpen: false);
      await _player.setSpeed(playbackSpeed.value);
    } catch (error) {
      AppLog.error('could_not_restore_audio_session', error);
      queue.value = const AudioQueue();
      currentTrack.value = null;
      _publish();
    }
  }

  service.MediaItem _media(AudioTrack track) {
    final cover = track.coverUrl;
    Uri? art;
    if (cover != null && cover.isNotEmpty) {
      final uri = Uri.tryParse(cover);
      art = uri != null && uri.hasScheme ? uri : Uri.file(cover);
    }
    return service.MediaItem(
      id: track.id,
      title: track.title,
      album: track.subtitle,
      duration: track.duration == Duration.zero ? null : track.duration,
      artUri: art,
    );
  }

  void _publish() {
    if (!_ready) return;
    final q = queue.value;
    _handler.queue.add(q.tracks.map(_media).toList());
    final track = currentTrack.value;
    _handler.mediaItem.add(
      track == null
          ? null
          : _media(track).copyWith(
              duration: duration.value == Duration.zero ? null : duration.value,
            ),
    );
    _handler.publishState(_player, q.tracks.isEmpty ? null : q.currentIndex);
  }

  Future<void> _load(
    int index, {
    required bool autoplay,
    bool save = true,
    bool recordOpen = true,
  }) async {
    final q = queue.value;
    if (index < 0 || index >= q.tracks.length) return;
    await _savePosition();
    _switching = true;
    isLoading.value = true;
    try {
      await _player.pause();
      final track = q.tracks[index];
      final saved = await _store.position(track) ?? 0;
      final source = track.localPath != null
          ? AudioSource.uri(Uri.file(track.localPath!))
          : AudioSource.uri(Uri.parse(track.remoteUrl!));
      final length = await _player.setAudioSource(source);
      final end = length?.inMilliseconds;
      final ms = saved < 0 || (end != null && saved >= end) ? 0 : saved;
      await _player.seek(Duration(milliseconds: ms));
      final loadedTrack = length == null ? track : track.withDuration(length);
      final tracks = List<AudioTrack>.of(q.tracks)..[index] = loadedTrack;
      queue.value = q.copyWith(tracks: tracks, currentIndex: index);
      currentTrack.value = loadedTrack;
      position.value = Duration(milliseconds: ms);
      duration.value = length ?? track.duration;
      if (recordOpen) await _saveTrackPosition(loadedTrack, ms);
      if (save) await _saveSession();
    } catch (error) {
      currentTrack.value = null;
      queue.value = const AudioQueue();
      position.value = Duration.zero;
      duration.value = Duration.zero;
      await _saveSession();
      rethrow;
    } finally {
      _switching = false;
      isLoading.value = false;
      _publish();
    }
    if (autoplay) _startPlayback();
  }

  void _startPlayback() {
    // just_audio's play future completes when playback stops.
    unawaited(
      _player.play().catchError((Object error, StackTrace stack) {
        AppLog.error('audio_playback_failed', error);
      }),
    );
  }

  Future<void> playTrack(AudioTrack track) =>
      playQueue(AudioQueue(tracks: [track]), 0);

  Future<void> playQueue(AudioQueue newQueue, [int startIndex = 0]) =>
      _run(() async {
        if (newQueue.tracks.isEmpty ||
            startIndex < 0 ||
            startIndex >= newQueue.tracks.length) {
          return;
        }
        await _savePosition();
        // Clear the old identity before loading the new queue.
        currentTrack.value = null;
        _originalOrder = null;
        queue.value = newQueue.copyWith(
          tracks: List.unmodifiable(newQueue.tracks),
          currentIndex: startIndex,
        );
        if (newQueue.isShuffled) {
          await _shuffleUpcoming();
        }
        await _load(queue.value.currentIndex, autoplay: true);
      });

  Future<void> pause() {
    _interruptedPlaying = false;
    return _pause();
  }

  Future<void> _pause() => _run(() async {
    if (!_ready) return;
    await _player.pause();
    await _savePosition();
    await _saveSession();
  });

  Future<void> resume() => _run(() async {
    if (!_ready || currentTrack.value == null) return;
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    _startPlayback();
  });

  Future<void> togglePlayPause() => isPlaying.value ? pause() : resume();

  /// Dismiss playback while keeping the current recording's saved position.
  Future<void> clearQueue() => _run(() async {
    await _savePosition();
    _switching = true;
    try {
      await _player.stop();
      currentTrack.value = null;
      queue.value = const AudioQueue();
      position.value = Duration.zero;
      duration.value = Duration.zero;
      isPlaying.value = false;
      _originalOrder = null;
      await _saveSession();
    } finally {
      _switching = false;
      _publish();
    }
    await _handler.finishStop();
  });

  Future<void> seek(Duration value) => _run(() async {
    if (currentTrack.value == null) return;
    final max = duration.value.inMilliseconds;
    final ms = value.inMilliseconds.clamp(0, max > 0 ? max : 0).toInt();
    await _player.seek(Duration(milliseconds: ms));
    position.value = Duration(milliseconds: ms);
    await _savePosition();
  });

  Future<void> skipTo(int index) => _run(() async {
    if (index == queue.value.currentIndex && currentTrack.value != null) return;
    await _load(index, autoplay: _player.playing);
  });

  Future<void> next() => _run(() async {
    final q = queue.value;
    final shouldPlay =
        _player.playing || _player.processingState == ProcessingState.completed;
    if (q.currentIndex + 1 < q.tracks.length) {
      await _load(q.currentIndex + 1, autoplay: shouldPlay);
    } else if (q.mode == PlaybackMode.repeatAll && q.tracks.isNotEmpty) {
      await _load(0, autoplay: shouldPlay);
    }
  });

  Future<void> previous() => _run(() async {
    final q = queue.value;
    if (currentTrack.value == null) return;
    if (q.currentIndex == 0 &&
        q.mode == PlaybackMode.repeatAll &&
        q.tracks.length > 1) {
      await _load(
        q.tracks.length - 1,
        autoplay:
            _player.playing ||
            _player.processingState == ProcessingState.completed,
      );
    } else if (q.currentIndex == 0) {
      await _player.seek(Duration.zero);
      position.value = Duration.zero;
      await _savePosition();
    } else {
      await _load(
        q.currentIndex - 1,
        autoplay:
            _player.playing ||
            _player.processingState == ProcessingState.completed,
      );
    }
  });

  Future<void> _onCompleted() async {
    final q = queue.value;
    if (currentTrack.value == null || q.tracks.isEmpty) return;
    // A queued completion can arrive after a manual track change.
    if (_player.processingState != ProcessingState.completed) return;
    if (q.mode == PlaybackMode.repeatOne) {
      await _player.seek(Duration.zero);
      _startPlayback();
    } else {
      final nextIndex = q.currentIndex + 1 < q.tracks.length
          ? q.currentIndex + 1
          : q.mode == PlaybackMode.repeatAll
          ? 0
          : null;
      final autoNext =
          !Get.isRegistered<SettingsRepository>() ||
          Get.find<SettingsRepository>().autoPlayNext.value;
      if (nextIndex != null &&
          (autoNext ||
              !AudioQueueRules.crossesChapter(
                q.tracks[q.currentIndex],
                q.tracks[nextIndex],
              ))) {
        await _load(nextIndex, autoplay: true);
      } else {
        await _player.pause();
        await _savePosition();
        await _saveSession();
      }
    }
  }

  Future<void> removeFromQueue(int index) => _run(() async {
    final q = queue.value;
    if (index < 0 || index >= q.tracks.length) return;
    final tracks = List<AudioTrack>.of(q.tracks)..removeAt(index);
    _originalOrder?.remove(q.tracks[index].id);
    if (tracks.isEmpty) {
      await _savePosition();
      _switching = true;
      await _player.stop();
      currentTrack.value = null;
      queue.value = const AudioQueue();
      position.value = Duration.zero;
      duration.value = Duration.zero;
      _switching = false;
      await _saveSession();
      _publish();
      return;
    }
    final nextIndex = index < q.currentIndex
        ? q.currentIndex - 1
        : min(q.currentIndex, tracks.length - 1);
    if (index == q.currentIndex) {
      await _savePosition();
      currentTrack.value = null;
      queue.value = q.copyWith(tracks: tracks, currentIndex: nextIndex);
      await _load(nextIndex, autoplay: _player.playing);
    } else {
      queue.value = q.copyWith(tracks: tracks, currentIndex: nextIndex);
      await _saveSession();
      _publish();
    }
  });

  /// [newIndex] is the final index after removal of the old item.
  Future<void> reorderQueue(int oldIndex, int newIndex) => _run(() async {
    final q = queue.value;
    final reordered = AudioQueueRules.reorder(q, oldIndex, newIndex);
    if (identical(q, reordered)) return;
    queue.value = reordered;
    _originalOrder = null;
    await _saveSession();
    _publish();
  });

  Future<void> setPlaybackSpeed(double speed) => _run(() async {
    final value = speed.clamp(0.5, 2.0).toDouble();
    await _player.setSpeed(value);
    playbackSpeed.value = value;
    await _saveSession();
    _publish();
  });

  Future<void> _shuffleUpcoming() async {
    final q = queue.value;
    _originalOrder ??= q.tracks.map((t) => t.id).toList();
    queue.value = AudioQueueRules.shuffleUpcoming(q);
  }

  Future<void> setShuffle(bool enabled) => _run(() async {
    final q = queue.value;
    if (q.isShuffled == enabled) return;
    if (!enabled && _originalOrder != null && q.tracks.isNotEmpty) {
      queue.value = AudioQueueRules.restoreOrder(q, _originalOrder!);
    }
    _originalOrder = null;
    final repeat = q.mode == PlaybackMode.shuffle
        ? PlaybackMode.normal
        : q.mode;
    queue.value = queue.value.copyWith(
      mode: enabled && repeat == PlaybackMode.normal
          ? PlaybackMode.shuffle
          : repeat,
      shuffleEnabled: enabled,
    );
    if (enabled && queue.value.tracks.isNotEmpty) {
      await _shuffleUpcoming();
    }
    await _saveSession();
    _publish();
  });

  Future<void> setPlaybackMode(PlaybackMode mode) {
    if (mode == PlaybackMode.shuffle) return setShuffle(true);
    return _run(() async {
      final q = queue.value;
      queue.value = q.copyWith(
        mode: mode == PlaybackMode.normal && q.isShuffled
            ? PlaybackMode.shuffle
            : mode,
      );
      await _saveSession();
      _publish();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ready && state != AppLifecycleState.resumed) {
      unawaited(_savePosition());
      unawaited(_saveSession());
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _checkpoint?.cancel();
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    if (_ready) {
      unawaited(_savePosition().then((_) => _player.dispose()));
    }
    super.onClose();
  }
}
