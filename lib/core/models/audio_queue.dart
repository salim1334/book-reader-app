enum PlaybackMode { normal, repeatOne, repeatAll, shuffle }

class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.localPath,
    this.remoteUrl,
    this.duration = Duration.zero,
    this.coverUrl,
    this.metadata = const {},
  }) : assert(localPath != null || remoteUrl != null);

  final String id;
  final String title;
  final String subtitle;
  final String? localPath;
  final String? remoteUrl;
  final Duration duration;
  final String? coverUrl;
  final Map<String, dynamic> metadata;

  String get partId => metadata['partId']?.toString() ?? id;
  int get recordingVersion =>
      (metadata['recordingVersion'] as num?)?.toInt() ?? 0;

  AudioTrack withDuration(Duration value) => AudioTrack(
    id: id,
    title: title,
    subtitle: subtitle,
    localPath: localPath,
    remoteUrl: remoteUrl,
    duration: value,
    coverUrl: coverUrl,
    metadata: metadata,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'localPath': localPath,
    'remoteUrl': remoteUrl,
    'durationMs': duration.inMilliseconds,
    'coverUrl': coverUrl,
    'metadata': metadata,
  };

  factory AudioTrack.fromJson(Map<String, dynamic> json) => AudioTrack(
    id: json['id'] as String,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String? ?? '',
    localPath: json['localPath'] as String?,
    remoteUrl: json['remoteUrl'] as String?,
    duration: Duration(
      milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0,
    ),
    coverUrl: json['coverUrl'] as String?,
    metadata: Map<String, dynamic>.from(json['metadata'] as Map? ?? const {}),
  );
}

class AudioQueue {
  const AudioQueue({
    this.tracks = const [],
    this.currentIndex = 0,
    this.mode = PlaybackMode.normal,
    this.shuffleEnabled = false,
  });

  final List<AudioTrack> tracks;
  final int currentIndex;
  final PlaybackMode mode;
  final bool shuffleEnabled;
  bool get isShuffled => shuffleEnabled || mode == PlaybackMode.shuffle;

  AudioQueue copyWith({
    List<AudioTrack>? tracks,
    int? currentIndex,
    PlaybackMode? mode,
    bool? shuffleEnabled,
  }) => AudioQueue(
    tracks: tracks ?? this.tracks,
    currentIndex: currentIndex ?? this.currentIndex,
    mode: mode ?? this.mode,
    shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
  );

  Map<String, dynamic> toJson() => {
    'tracks': tracks.map((t) => t.toJson()).toList(),
    'currentIndex': currentIndex,
    'mode': mode.name,
    'shuffleEnabled': isShuffled,
  };

  factory AudioQueue.fromJson(Map<String, dynamic> json) => AudioQueue(
    tracks: (json['tracks'] as List)
        .map((t) => AudioTrack.fromJson(Map<String, dynamic>.from(t as Map)))
        .toList(),
    currentIndex: (json['currentIndex'] as num?)?.toInt() ?? 0,
    mode: PlaybackMode.values.firstWhere(
      (m) => m.name == json['mode'],
      orElse: () => PlaybackMode.normal,
    ),
    shuffleEnabled: json['shuffleEnabled'] as bool? ?? false,
  );
}
