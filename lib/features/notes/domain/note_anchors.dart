import 'dart:convert';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/features/notes/domain/note.dart';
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

typedef NoteLocationKey = (
  String,
  NoteKind,
  int?,
  String?,
  String?,
  int?,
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
);

bool sameNoteLocation(NoteAnchor a, NoteAnchor b) =>
    noteLocationKey(a) == noteLocationKey(b);
