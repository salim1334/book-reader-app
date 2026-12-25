import 'dart:convert';

enum NoteKind { pdf, text, chapter, image }

enum NoteAttachment { attached, historical }

/// A citation is a snapshot; it never depends on the catalog remaining present.
class NoteAnchor {
  const NoteAnchor({
    required this.bookId,
    required this.bookTitle,
    required this.kind,
    this.scholar,
    this.revision,
    this.chapterId,
    this.chapterTitle,
    this.blockId,
    this.subBlockId,
    this.page,
    this.fingerprint,
  });

  final String bookId, bookTitle;
  final NoteKind kind;
  final String? scholar, chapterId, chapterTitle, blockId, subBlockId, fingerprint;
  final int? revision, page;

  String get citation {
    final location = switch (kind) {
      NoteKind.pdf => page == null ? '' : 'Page $page',
      NoteKind.image => [
        ?chapterTitle,
        if (page != null) 'Page $page',
      ].join(' · '),
      _ => chapterTitle ?? '',
    };
    return [
      bookTitle,
      if (location.isNotEmpty) location,
      if (revision != null && revision! > 0) 'v$revision',
    ].join(' · ');
  }

  Map<String, Object?> toJson() => {
    'bookId': bookId,
    'bookTitle': bookTitle,
    'kind': kind.name,
    'scholar': scholar,
    'revision': revision,
    'chapterId': chapterId,
    'chapterTitle': chapterTitle,
    'blockId': blockId,
    'subBlockId': subBlockId,
    'page': page,
    'fingerprint': fingerprint,
  };

  factory NoteAnchor.fromJson(Map<String, dynamic> json) => NoteAnchor(
    bookId: json['bookId'] as String,
    bookTitle: json['bookTitle'] as String,
    kind: NoteKind.values.byName(json['kind'] as String),
    scholar: json['scholar'] as String?,
    revision: json['revision'] as int?,
    chapterId: json['chapterId'] as String?,
    chapterTitle: json['chapterTitle'] as String?,
    blockId: json['blockId'] as String?,
    subBlockId: json['subBlockId'] as String?,
    page: json['page'] as int?,
    fingerprint: json['fingerprint'] as String?,
  );

  NoteAnchor atBlock(String id, int revision) => NoteAnchor(
    bookId: bookId,
    bookTitle: bookTitle,
    scholar: scholar,
    kind: kind,
    chapterId: chapterId,
    chapterTitle: chapterTitle,
    blockId: id,
    subBlockId: subBlockId,
    revision: revision,
    fingerprint: fingerprint,
  );
}

class LocalNote {
  const LocalNote({
    required this.id,
    required this.body,
    required this.original,
    required this.anchor,
    required this.createdAt,
    required this.updatedAt,
  });
  final String id, body;
  final NoteAnchor original;
  final NoteAnchor? anchor;
  final DateTime createdAt, updatedAt;
  NoteAttachment get attachment =>
      anchor == null ? NoteAttachment.historical : NoteAttachment.attached;

  Map<String, Object?> toRow() => {
    'id': id,
    'body': body,
    'book_id': original.bookId,
    'book_title': original.bookTitle,
    'kind': original.kind.name,
    'original_json': jsonEncode(original.toJson()),
    'original_chapter_id': original.chapterId,
    'anchor_json': anchor == null ? null : jsonEncode(anchor!.toJson()),
    'chapter_id': anchor?.chapterId,
    'block_id': anchor?.blockId,
    'page': anchor?.page,
    'revision': anchor?.revision,
    'search_text': [
      body,
      original.citation,
      original.scholar ?? '',
    ].join(' ').toLowerCase(),
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  factory LocalNote.fromRow(Map<String, Object?> row) => LocalNote(
    id: row['id'] as String,
    body: row['body'] as String,
    original: NoteAnchor.fromJson(
      jsonDecode(row['original_json'] as String) as Map<String, dynamic>,
    ),
    anchor: row['anchor_json'] == null
        ? null
        : NoteAnchor.fromJson(
            jsonDecode(row['anchor_json'] as String) as Map<String, dynamic>,
          ),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      row['created_at'] as int,
      isUtc: true,
    ),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(
      row['updated_at'] as int,
      isUtc: true,
    ),
  );
}
