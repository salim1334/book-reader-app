class DownloadSizeEstimate {
  const DownloadSizeEstimate({
    required this.bookBytes,
    required this.isComplete,
    required this.chapterBytes,
    required this.chapterCompleteness,
  });

  final int bookBytes;
  final bool isComplete;
  final Map<String, int> chapterBytes;
  final Map<String, bool> chapterCompleteness;

  factory DownloadSizeEstimate.fromJson(Map<String, dynamic> json) {
    final rawChapters = json['chapters'];
    return DownloadSizeEstimate(
      bookBytes: (json['bookBytes'] as num?)?.toInt() ?? 0,
      isComplete: json['complete'] == true,
      chapterBytes: {
        if (rawChapters is Map)
          for (final entry in rawChapters.entries)
            if (entry.value is Map && entry.value['bytes'] is num)
              entry.key.toString(): (entry.value['bytes'] as num).toInt(),
      },
      chapterCompleteness: {
        if (rawChapters is Map)
          for (final entry in rawChapters.entries)
            if (entry.value is Map)
              entry.key.toString(): entry.value['complete'] == true,
      },
    );
  }
}
