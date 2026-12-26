class RemoteBook {
  const RemoteBook({
    required this.id,
    required this.title,
    this.description,
    this.coverImage,
    this.pdfPath,
    this.audioParts = const [],
    required this.type,
    this.swipeDirection = 'RTL',
    required this.version,
    required this.author,
    this.chapters = const [],
    this.chaptersCount,
    this.categoryName,
    this.categoryId,
    this.hasCategoryId = false,
    this.scholarName,
    this.status,
    this.published,
    this.unpublishChange,
    this.isComplete = false,
  });

  final String id;
  final String title;
  final String? description;
  final String? coverImage;
  final String? pdfPath;
  final List<RemoteBookAudioPart> audioParts;
  final String type; // 'IMAGE', 'TEXT', or 'PDF'
  final String swipeDirection; // 'RTL' or 'LTR'
  final int version;
  final RemoteAuthor author;
  final List<RemoteChapterSummary> chapters;
  final int? chaptersCount;
  final String? categoryName;
  final String? categoryId;
  final bool hasCategoryId;
  final String? scholarName;
  final String? status;
  final bool? published;
  final bool? unpublishChange;
  final bool isComplete;

  bool get isPublished {
    if (published == false) return false;
    if (unpublishChange == true) return false;
    if (status != null) {
      final s = status!.toLowerCase();
      if (s == 'published') return true;
      if (s == 'unpublished' ||
          s == 'unpublish_change' ||
          s == 'unpublish-change' ||
          s == 'draft' ||
          s == 'pending' ||
          s == 'false') {
        return false;
      }
    }
    return true;
  }

  factory RemoteBook.fromJson(Map<String, dynamic> json) {
    final counts = json['_count'] as Map<String, dynamic>?;
    final author = json['author'];
    final scholar = json['explainer'] ?? json['narrator'] ?? json['scholar'];
    final scholarName =
        json['scholarName'] ??
        json['narratorName'] ??
        json['explainerName'] ??
        (scholar is Map ? scholar['name'] : scholar);
    final category = json['category'];
    final categoryName =
        json['categoryName'] ??
        (category is Map
            ? category['nameEn'] ?? category['name']
            : category is String
            ? category
            : null);
    final version = switch (json['version']) {
      final num value => value.toInt(),
      final String value => int.tryParse(value) ?? 0,
      _ => 0,
    };
    final parsedChapters =
        (json['chapters'] as List<dynamic>?)
            ?.map(
              (e) => RemoteChapterSummary.fromJson(e as Map<String, dynamic>),
            )
            .toList() ??
        const [];
    return RemoteBook(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      coverImage: json['coverImage']?.toString(),
      pdfPath: json['pdfPath'] as String?,
      audioParts: (json['audioParts'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (part) => RemoteBookAudioPart.fromJson(part, bookVersion: version),
          )
          .toList(),
      type: json['type']?.toString() ?? 'TEXT',
      swipeDirection: json['swipeDirection']?.toString() ?? 'RTL',
      version: version,
      author: RemoteAuthor.fromJson(
        author is Map ? Map<String, dynamic>.from(author) : const {},
      ),
      chapters: parsedChapters,
      chaptersCount:
          (counts?['chapters'] as num?)?.toInt() ??
          (json['chaptersCount'] as num?)?.toInt() ??
          (json['chapters'] is List ? parsedChapters.length : null),
      categoryName: categoryName?.toString(),
      categoryId: json['categoryId']?.toString(),
      hasCategoryId: json.containsKey('categoryId'),
      scholarName: scholarName?.toString(),
      status: json['status']?.toString(),
      published: json['published'] as bool? ?? json['isPublished'] as bool?,
      unpublishChange:
          json['unpublish_change'] as bool? ?? json['unpublishChange'] as bool?,
      isComplete: json['isComplete'] as bool? ?? false,
    );
  }
}

class RemoteBookAudioPart {
  const RemoteBookAudioPart({
    required this.id,
    required this.title,
    required this.audioPath,
    required this.version,
  });

  final String id;
  final String title;
  final String audioPath;
  final int version;

  factory RemoteBookAudioPart.fromJson(
    Map<String, dynamic> json, {
    required int bookVersion,
  }) => RemoteBookAudioPart(
    id: json['id']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    audioPath: json['audioPath']?.toString() ?? '',
    version: (json['version'] as num?)?.toInt() ?? bookVersion,
  );
}

class RemoteAuthor {
  const RemoteAuthor({required this.id, required this.name});

  final String id;
  final String name;

  factory RemoteAuthor.fromJson(Map<String, dynamic> json) {
    return RemoteAuthor(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
    );
  }
}

class RemoteChapterSummary {
  const RemoteChapterSummary({
    required this.id,
    required this.title,
    this.description,
    required this.orderIndex,
    required this.version,
    this.pagesCount,
    this.textsCount,
    this.audiosCount,
  });

  final String id;
  final String title;
  final String? description;
  final int orderIndex;
  final int version;
  final int? pagesCount;
  final int? textsCount;
  final int? audiosCount;

  factory RemoteChapterSummary.fromJson(Map<String, dynamic> json) {
    final counts = json['_count'] as Map<String, dynamic>?;
    return RemoteChapterSummary(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
      version: (json['version'] as num?)?.toInt() ?? 0,
      pagesCount: (counts?['pages'] as num?)?.toInt(),
      textsCount: (counts?['texts'] as num?)?.toInt(),
      audiosCount: (counts?['audios'] as num?)?.toInt(),
    );
  }
}
