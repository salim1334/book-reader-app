import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/core/utils/asset_url.dart';
import 'package:book_store/data/local/models/book_local_models.dart';

List<AudioTrack> chapterAudioTracks(
  List<Map<String, Object?>> rows,
  LocalBook book,
  LocalChapter chapter,
) {
  final assets = rows
      .where((r) => (r['file_path'] as String? ?? '').isNotEmpty)
      .toList();
  return assets.asMap().entries.map((entry) {
    final r = entry.value;
    final part = r['audio_part_id'] as String? ?? 'legacy-asset:${r['id']}';
    final version = (r['recording_version'] as num?)?.toInt() ?? 0;
    return AudioTrack(
      id: '$part:$version',
      title: assets.length == 1
          ? chapter.title
          : '${chapter.title} · Part ${entry.key + 1}',
      subtitle: book.title,
      localPath: r['file_path'] as String,
      coverUrl: coverArtUri(book),
      metadata: {
        'partId': part,
        'recordingVersion': version,
        'bookId': book.id,
        'chapterId': chapter.id,
      },
    );
  }).toList();
}

List<AudioTrack> pdfAudioTracks(
  List<LocalPdfAudioPart> parts,
  LocalBook? book,
) => parts
    .map(
      (part) => AudioTrack(
        id: '${part.id}:${part.version}',
        title: part.title.isEmpty ? 'Part ${part.order + 1}' : part.title,
        subtitle: book?.title ?? '',
        localPath: part.filePath,
        coverUrl: book == null ? null : coverArtUri(book),
        metadata: {
          'partId': part.id,
          'recordingVersion': part.version,
          if (book != null) 'bookId': book.id,
        },
      ),
    )
    .toList();
