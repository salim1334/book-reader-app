import 'dart:async';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:book_store/features/notes/presentation/note_editor.dart';
import 'package:book_store/features/notes/presentation/note_location_actions.dart';
import 'package:book_store/features/notes/presentation/note_citation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});
  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final repo = Get.find<NotesRepository>();
  final scroll = ScrollController();
  final search = TextEditingController();
  Worker? worker;
  Timer? debounce;
  List<LocalNote> notes = [];
  List<({String id, String title})> books = [];
  String? bookId;
  NoteKind? kind;
  bool oldest = false, loading = true, more = true, failed = false;
  int generation = 0;
  static const pageSize = 40;

  @override
  void initState() {
    super.initState();
    worker = ever(repo.changes, (_) => reload());
    scroll.addListener(onScroll);
    reload();
  }

  void onScroll() {
    if (scroll.hasClients &&
        scroll.position.extentAfter < 300 &&
        !loading &&
        more) {
      loadMore();
    }
  }

  Future<void> reload() async {
    final token = ++generation;
    if (mounted) {
      setState(() {
        loading = true;
        failed = false;
      });
    }
    try {
      final results = await Future.wait<Object>([
        repo.list(
          query: search.text,
          bookId: bookId,
          kind: kind,
          oldest: oldest,
          limit: pageSize,
        ),
        repo.books(),
      ]);
      if (!mounted || token != generation) return;
      setState(() {
        notes = results[0] as List<LocalNote>;
        books = results[1] as List<({String id, String title})>;
        if (bookId != null && !books.any((b) => b.id == bookId)) bookId = null;
        more = notes.length == pageSize;
        loading = false;
      });
    } catch (_) {
      if (mounted && token == generation) {
        setState(() {
          failed = true;
          loading = false;
        });
      }
    }
  }

  Future<void> loadMore() async {
    final token = generation;
    setState(() => loading = true);
    try {
      final result = await repo.list(
        query: search.text,
        bookId: bookId,
        kind: kind,
        oldest: oldest,
        limit: pageSize,
        offset: notes.length,
      );
      if (!mounted || token != generation) return;
      setState(() {
        notes.addAll(result);
        more = result.length == pageSize;
        loading = false;
      });
    } catch (_) {
      if (mounted && token == generation) {
        setState(() {
          failed = true;
          loading = false;
          more = false;
        });
      }
    }
  }

  @override
  void dispose() {
    generation++;
    debounce?.cancel();
    worker?.dispose();
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> action(LocalNote note, String action) async {
    try {
      switch (action) {
        case 'open':
          await NoteLocationActions().open(context, note);
        case 'book':
          await NoteLocationActions().openBook(context, note);
        case 'reattach':
          await NoteLocationActions().reattach(context, note);
        case 'edit':
          await openNoteEditor(context, note.anchor ?? note.original, note);
        case 'delete':
          if (await confirmNoteDeletion(context) && mounted) {
            await repo.delete(note.id);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(UiCopy.text(context, 'Note deleted')),
                  action: SnackBarAction(
                    label: UiCopy.text(context, 'Undo'),
                    onPressed: () => undoDelete(note),
                  ),
                ),
              );
            }
          }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(UiCopy.text(context, 'Notes could not be loaded.')),
          ),
        );
      }
    }
  }

  Future<void> undoDelete(LocalNote note) async {
    try {
      await repo.restore(note);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(UiCopy.text(context, 'Notes could not be loaded.')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String s) => UiCopy.text(context, s);
    String kindLabel(NoteKind? value) => t(switch (value) {
      null => 'All note types',
      NoteKind.pdf => 'PDF notes',
      NoteKind.text => 'Text notes',
      NoteKind.chapter => 'Chapter notes',
      NoteKind.image => 'Image notes',
    });
    return Scaffold(
      appBar: AppBar(
        title: Text(t('My notes')),
        actions: [
          IconButton(
            tooltip: t('Note privacy'),
            icon: const Icon(Icons.privacy_tip_outlined),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialog) => AlertDialog(
                title: Text(t('Note privacy')),
                content: Text(
                  t(
                    'Notes are stored only on this device. Uninstalling or clearing app data can delete them.',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: Text(t('Dismiss')),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: TextField(
                controller: search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: t('Search notes'),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  generation++;
                  debounce?.cancel();
                  debounce = Timer(const Duration(milliseconds: 300), reload);
                },
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  PopupMenuButton<String>(
                    initialValue: bookId ?? '',
                    onSelected: (id) {
                      bookId = id.isEmpty ? null : id;
                      reload();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: '', child: Text(t('All books'))),
                      for (final book in books)
                        PopupMenuItem(value: book.id, child: Text(book.title)),
                    ],
                    child: Chip(
                      label: Text(
                        books.where((b) => b.id == bookId).firstOrNull?.title ??
                            t('All books'),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      kind = value.isEmpty
                          ? null
                          : NoteKind.values.byName(value);
                      reload();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: '', child: Text(kindLabel(null))),
                      for (final k in NoteKind.values)
                        PopupMenuItem(value: k.name, child: Text(kindLabel(k))),
                    ],
                    child: Chip(label: Text(kindLabel(kind))),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      oldest = !oldest;
                      reload();
                    },
                    icon: const Icon(Icons.sort_rounded),
                    label: Text(t(oldest ? 'Oldest first' : 'Newest first')),
                  ),
                ],
              ),
            ),
            if (failed)
              TextButton.icon(
                onPressed: reload,
                icon: const Icon(Icons.refresh),
                label: Text(t('Notes could not be loaded.')),
              ),
            Expanded(
              child: notes.isEmpty && !loading && !failed
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.sticky_note_2_outlined, size: 56),
                            Text(
                              t(
                                search.text.trim().isNotEmpty ||
                                        bookId != null ||
                                        kind != null
                                    ? 'No matching notes'
                                    : 'No notes yet',
                              ),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              t('Write a note to start your collection.'),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              t('Notes stay on this device.'),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scroll,
                      itemCount: notes.length + (loading ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == notes.length) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final note = notes[index];
                        final anchor = note.anchor;
                        return Card(
                          margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          child: ListTile(
                            title: Text(
                              note.body,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  noteCitation(
                                    context,
                                    anchor ?? note.original,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (anchor == null)
                                  Text(t('Location unavailable')),
                                if (anchor != null &&
                                    !sameNoteLocation(anchor, note.original))
                                  Text(
                                    '${t('Original citation')}: ${noteCitation(context, note.original)}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                Text(
                                  MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(note.updatedAt.toLocal()),
                                ),
                              ],
                            ),
                            onTap: () => action(note, 'edit'),
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) => action(note, v),
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'open',
                                  child: Text(t('Open location')),
                                ),
                                PopupMenuItem(
                                  value: 'book',
                                  child: Text(t('Book details')),
                                ),
                                PopupMenuItem(
                                  value: 'reattach',
                                  child: Text(t('Reattach note')),
                                ),
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(t('Edit note')),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(t('Delete note')),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
