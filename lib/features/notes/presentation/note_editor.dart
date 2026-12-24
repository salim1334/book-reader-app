import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/notes/presentation/note_citation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

Future<bool> confirmNoteDeletion(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(UiCopy.text(dialog, 'Delete this note?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(UiCopy.text(dialog, 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(UiCopy.text(dialog, 'Delete')),
          ),
        ],
      ),
    ) ??
    false;

Future<void> openNoteEditor(
  BuildContext context,
  NoteAnchor anchor, [
  LocalNote? note,
]) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _NoteEditor(anchor: anchor, note: note),
);

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({required this.anchor, this.note});
  final NoteAnchor anchor;
  final LocalNote? note;
  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final TextEditingController text = TextEditingController(
    text: widget.note?.body ?? '',
  );
  TextDirection? direction;
  bool saving = false;
  bool failed = false;
  bool allowPop = false;
  Future<void> save() async {
    if (saving || text.text.trim().isEmpty) return;
    setState(() {
      saving = true;
      failed = false;
    });
    try {
      await Get.find<NotesRepository>().save(
        body: text.text,
        anchor: widget.anchor,
        existing: widget.note,
      );
      if (mounted) {
        setState(() => allowPop = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          failed = true;
        });
      }
    }
  }

  Future<bool> discard() async {
    if (saving) return false;
    if (text.text == (widget.note?.body ?? '')) return true;
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(UiCopy.text(dialog, 'Discard changes?')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(UiCopy.text(dialog, 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(UiCopy.text(dialog, 'Discard')),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: allowPop,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || allowPop) return;
      if (await discard() && context.mounted) {
        setState(() => allowPop = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) Navigator.of(context).pop();
        });
      }
    },
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              UiCopy.text(
                context,
                widget.note == null ? 'Add note' : 'Edit note',
              ),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              noteCitation(context, widget.note?.original ?? widget.anchor),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: text,
              autofocus: true,
              minLines: 5,
              maxLines: 12,
              textDirection: direction,
              textAlign: TextAlign.start,
              decoration: InputDecoration(
                labelText: UiCopy.text(context, 'Note text'),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: PopupMenuButton<TextDirection>(
                tooltip: UiCopy.text(context, 'Text direction'),
                onSelected: (value) => setState(() => direction = value),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: TextDirection.ltr,
                    child: Text(UiCopy.text(context, 'Left to right')),
                  ),
                  PopupMenuItem(
                    value: TextDirection.rtl,
                    child: Text(UiCopy.text(context, 'Right to left')),
                  ),
                ],
                icon: const Icon(Icons.text_fields_rounded),
              ),
            ),
            if (failed)
              Text(
                UiCopy.text(context, 'Note could not be saved.'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              onPressed: saving || text.text.trim().isEmpty ? null : save,
              child: Text(UiCopy.text(context, 'Save note')),
            ),
          ],
        ),
      ),
    ),
  );
}
