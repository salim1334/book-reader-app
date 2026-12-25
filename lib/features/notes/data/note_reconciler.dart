import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:book_store/features/chapter_reader/domain/rich_document.dart';
import 'package:book_store/features/notes/data/image_fingerprint.dart';

/// Only verified matches are attached. Original citations are never changed.
class NoteReconciler {
  NoteReconciler(this.repository);
  final NotesRepository repository;

  Future<void> pdf(String bookId, int? revision) async {
    for (final note in await repository.forBook(bookId)) {
      if (note.original.kind != NoteKind.pdf) continue;
      final current = note.anchor;
      final original = note.original;
      if (revision == null || revision <= 0) {
        if (current != null && current.revision != null) {
          await repository.attach(note, null);
        }
        continue;
      }
      if (current?.revision == revision) continue;
      if (original.revision == revision) {
        await repository.attach(note, original);
      } else if (current != null) {
        await repository.attach(note, null);
      }
    }
  }

  Future<void> text(LocalBook book, LocalChapter chapter) async {
    final blocks = chapter.textBlocks ?? const <TextBlock>[];
    final byId = {for (final block in blocks) block.id: block};
    final byHash = <String, List<TextBlock>>{};
    for (final block in blocks) {
      (byHash[blockFingerprint(block.content)] ??= []).add(block);
    }
    for (final note in await repository.forChapter(book.id, chapter.id)) {
      final original = note.original;
      if ((original.kind != NoteKind.text &&
              original.kind != NoteKind.chapter) ||
          original.chapterId != chapter.id) {
        continue;
      }
      final current = note.anchor;
      if (original.kind == NoteKind.chapter) {
        final revision = chapter.version > 0 ? chapter.version : null;
        if (original.revision == revision && current == null) {
          await repository.attach(note, original);
        } else if (current != null && current.revision != revision) {
          await repository.attach(note, null);
        }
        continue;
      }
      final reference = current ?? original;
      final hash = reference.fingerprint ?? original.fingerprint;
      final sameId = byId[reference.blockId];
      if (reference.subBlockId != null) {
        final doc = parseRichDocument(sameId?.documentJson);
        final matches = doc?.descendants.where((node) =>
          node.attrs['id'] is String && blockFingerprint(node.plainText) == hash).toList() ?? [];
        final exact = matches.where((node) => node.attrs['id'] == reference.subBlockId);
        final match = exact.isNotEmpty ? exact.first : matches.length == 1 ? matches.first : null;
        if (sameId == null || match == null) {
          if (current != null) await repository.attach(note, null);
        } else {
          final next = richTextNoteAnchor(book, chapter, sameId,
            match.attrs['id'] as String, match.plainText);
          if (current == null || !sameNoteLocation(current, next)) await repository.attach(note, next);
        }
        continue;
      }
      final matches = hash == null ? null : byHash[hash];
      final match = sameId != null && blockFingerprint(sameId.content) == hash
          ? sameId
          : matches?.length == 1
          ? matches!.first
          : null;
      if (match == null) {
        if (current != null) await repository.attach(note, null);
        continue;
      }
      final next = textNoteAnchor(book, chapter, match);
      if (current == null || !sameNoteLocation(current, next)) {
        await repository.attach(note, next);
      }
    }
  }

  /// Image pages may lack server IDs in bundled and older downloads. Match
  /// their actual bytes, and never carry a page number into a different image.
  Future<void> images(
    LocalBook book,
    LocalChapter chapter,
    List<String> paths,
    int? revision,
  ) async {
    final notes = (await repository.forChapter(
      book.id,
      chapter.id,
    )).where((n) => n.original.kind == NoteKind.image).toList();
    if (notes.isEmpty || paths.isEmpty) return;
    final hashes = <int, String>{};
    Future<String> hash(int index) async =>
        hashes[index] ??= await imageFingerprint(paths[index]);
    Map<String, List<int>>? byHash;
    for (final note in notes) {
      final reference = note.anchor ?? note.original;
      final fingerprint = reference.fingerprint;
      if (fingerprint == null) continue;
      final page = reference.page;
      int? match;
      if (reference.revision == revision &&
          page != null &&
          page >= 1 &&
          page <= paths.length &&
          await hash(page - 1) == fingerprint) {
        match = page - 1;
      } else {
        if (byHash == null) {
          byHash = {};
          final allHashes = await imageFingerprints(paths);
          for (var i = 0; i < paths.length; i++) {
            hashes[i] = allHashes[i];
            (byHash[allHashes[i]] ??= []).add(i);
          }
        }
        final matches = byHash[fingerprint];
        if (matches?.length == 1) match = matches!.first;
      }
      if (match == null) {
        if (note.anchor != null) await repository.attach(note, null);
      } else {
        final next = imageNoteAnchor(
          book,
          chapter,
          match + 1,
          revision,
          fingerprint,
        );
        if (note.anchor == null || !sameNoteLocation(note.anchor!, next)) {
          await repository.attach(note, next);
        }
      }
    }
  }
}
