import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:flutter/widgets.dart';

String noteCitation(BuildContext context, NoteAnchor anchor) {
  if (anchor.kind == NoteKind.image) {
    return [
      anchor.bookTitle,
      if (anchor.chapterTitle != null) anchor.chapterTitle!,
      if (anchor.page != null) '${UiCopy.text(context, 'Page')} ${anchor.page}',
      if (anchor.revision != null) 'v${anchor.revision}',
    ].join(' · ');
  }
  final location = anchor.kind == NoteKind.pdf && anchor.page != null
      ? '${UiCopy.text(context, 'Page')} ${anchor.page}'
      : anchor.chapterTitle;
  return [
    anchor.bookTitle,
    if (location != null && location.isNotEmpty) location,
    if (anchor.revision != null) 'v${anchor.revision}',
  ].join(' · ');
}
