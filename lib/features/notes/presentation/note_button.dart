import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/notes/presentation/note_editor.dart';
import 'package:book_store/features/notes/presentation/notes_scope.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class NoteButton extends StatelessWidget {
  const NoteButton({
    super.key,
    required this.anchor,
    this.compact = false,
    this.tooltip,
    this.prepareAnchor,
  });
  final NoteAnchor anchor;
  final bool compact;
  final String? tooltip;
  final Future<NoteAnchor> Function()? prepareAnchor;

  Future<void> add(BuildContext context) async {
    try {
      final prepared = prepareAnchor == null ? anchor : await prepareAnchor!();
      if (context.mounted) await openNoteEditor(context, prepared);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(UiCopy.text(context, 'Note could not be saved.')),
          ),
        );
      }
    }
  }

  Future<void> open(BuildContext context, List<LocalNote> notes) async {
    if (notes.isEmpty) {
      await add(context);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.add_rounded),
            title: Text(UiCopy.text(sheet, 'Add note')),
            onTap: () {
              Navigator.pop(sheet);
              add(context);
            },
          ),
          for (final note in notes)
            ListTile(
              title: Text(
                note.body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: UiCopy.text(sheet, 'Delete note'),
                onPressed: () async {
                  if (await confirmNoteDeletion(sheet) && sheet.mounted) {
                    try {
                      await Get.find<NotesRepository>().delete(note.id);
                    } catch (_) {
                      if (sheet.mounted) {
                        ScaffoldMessenger.of(sheet).showSnackBar(
                          SnackBar(
                            content: Text(
                              UiCopy.text(sheet, 'Notes could not be loaded.'),
                            ),
                          ),
                        );
                      }
                      return;
                    }
                    if (sheet.mounted) Navigator.pop(sheet);
                  }
                },
              ),
              onTap: () {
                Navigator.pop(sheet);
                openNoteEditor(context, anchor, note);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = notesAt(context, anchor);
    return IconButton(
      visualDensity: compact ? VisualDensity.compact : null,
      iconSize: compact ? 20 : null,
      tooltip: UiCopy.text(context, tooltip ?? 'Add note'),
      onPressed: () => open(context, notes),
      icon: Badge(
        isLabelVisible: notes.isNotEmpty,
        label: Text('${notes.length}'),
        child: Icon(
          notes.isEmpty ? Icons.edit_note_rounded : Icons.sticky_note_2_rounded,
        ),
      ),
    );
  }
}
