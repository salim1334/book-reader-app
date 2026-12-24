import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// One database query per book refresh, shared by all visible note buttons.
class NotesScope extends StatefulWidget {
  const NotesScope({super.key, required this.bookId, required this.child});
  final String bookId;
  final Widget child;
  static List<LocalNote> at(BuildContext context, NoteAnchor anchor) =>
      context
          .dependOnInheritedWidgetOfExactType<_NotesInherited>()
          ?.notes[noteLocationKey(anchor)] ??
      const [];
  @override
  State<NotesScope> createState() => _NotesScopeState();
}

class _NotesScopeState extends State<NotesScope> {
  final repository = Get.find<NotesRepository>();
  Worker? worker;
  Map<NoteLocationKey, List<LocalNote>> notes = const {};
  int generation = 0;
  @override
  void initState() {
    super.initState();
    worker = ever(repository.changes, (_) => load());
    load();
  }

  @override
  void didUpdateWidget(covariant NotesScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bookId != widget.bookId) {
      notes = const {};
      load();
    }
  }

  Future<void> load() async {
    final token = ++generation;
    try {
      final result = await repository.forBook(widget.bookId);
      if (mounted && token == generation) {
        final grouped = <NoteLocationKey, List<LocalNote>>{};
        for (final note in result) {
          final anchor = note.anchor;
          if (anchor != null) {
            (grouped[noteLocationKey(anchor)] ??= []).add(note);
          }
        }
        setState(() => notes = grouped);
      }
    } catch (_) {
      /* The editor reports storage errors when saving. */
    }
  }

  @override
  void dispose() {
    generation++;
    worker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _NotesInherited(notes: notes, child: widget.child);
}

class _NotesInherited extends InheritedWidget {
  const _NotesInherited({required this.notes, required super.child});
  final Map<NoteLocationKey, List<LocalNote>> notes;
  @override
  bool updateShouldNotify(_NotesInherited oldWidget) =>
      notes != oldWidget.notes;
}

List<LocalNote> notesAt(BuildContext context, NoteAnchor anchor) =>
    NotesScope.at(context, anchor);
