import 'dart:convert';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/chapter_reader/domain/rich_document.dart';
import 'package:crypto/crypto.dart';

String blockFingerprint(String text) => sha256
    .convert(utf8.encode(text.replaceAll('\r\n', '\n').trim()))
    .toString();

NoteAnchor pdfNoteAnchor(LocalBook book, int page, int? revision) => NoteAnchor(
  bookId: book.id,
  bookTitle: book.title,
  scholar: book.scholarName,
  kind: NoteKind.pdf,
  page: page,
  revision: revision != null && revision > 0 ? revision : null,
);

NoteAnchor imageNoteAnchor(
  LocalBook book,
  LocalChapter chapter,
  int page,
  int? revision, [
  String? fingerprint,
]) => NoteAnchor(
  bookId: book.id,
  bookTitle: book.title,
  scholar: book.scholarName,
  kind: NoteKind.image,
  chapterId: chapter.id,
  chapterTitle: chapter.title,
  page: page,
  revision: revision != null && revision > 0 ? revision : null,
  fingerprint: fingerprint,
);

NoteAnchor textNoteAnchor(
  LocalBook book,
  LocalChapter chapter, [
  TextBlock? block,
]) => NoteAnchor(
  bookId: book.id,
  bookTitle: book.title,
  scholar: book.scholarName,
  kind: block == null ? NoteKind.chapter : NoteKind.text,
  chapterId: chapter.id,
  chapterTitle: chapter.title,
  revision: chapter.version > 0 ? chapter.version : null,
  blockId: block?.id,
  fingerprint: block == null ? null : blockFingerprint(block.content),
);

NoteAnchor richTextNoteAnchor(LocalBook book, LocalChapter chapter, TextBlock page,
    String subBlockId, String text) => NoteAnchor(
  bookId: book.id, bookTitle: book.title, scholar: book.scholarName,
  kind: NoteKind.text, chapterId: chapter.id, chapterTitle: chapter.title,
  revision: chapter.version > 0 ? chapter.version : null,
  blockId: page.id, subBlockId: subBlockId, fingerprint: blockFingerprint(text),
);

bool matchesTextAnchor(TextBlock page, NoteAnchor anchor) {
  if (page.id != anchor.blockId) return false;
  if (anchor.subBlockId == null) return blockFingerprint(page.content) == anchor.fingerprint;
  final doc = parseRichDocument(page.documentJson);
  if (doc == null) return false;
  return doc.descendants.any((node) => node.attrs['id'] == anchor.subBlockId &&
      blockFingerprint(node.plainText) == anchor.fingerprint);
}

typedef NoteLocationKey = (
  String,
  NoteKind,
  int?,
  String?,
  String?,
  int?,
  String?,
  String?,
);

NoteLocationKey noteLocationKey(NoteAnchor a) => (
  a.bookId,
  a.kind,
  a.revision,
  a.chapterId,
  a.blockId,
  a.page,
  a.kind == NoteKind.text ? a.fingerprint : null,
  a.subBlockId,
);

bool sameNoteLocation(NoteAnchor a, NoteAnchor b) =>
    noteLocationKey(a) == noteLocationKey(b);
