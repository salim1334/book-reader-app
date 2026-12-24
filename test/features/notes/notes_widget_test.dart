import 'package:book_store/features/notes/data/note_database.dart';
import 'package:book_store/features/notes/data/notes_repository.dart';
import 'package:book_store/features/notes/domain/note.dart';
import 'package:book_store/features/notes/presentation/note_button.dart';
import 'package:book_store/features/notes/presentation/notes_scope.dart';
import 'package:book_store/features/notes/presentation/notes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _MemoryNotes extends NotesRepository {
  _MemoryNotes() : super(NoteDatabase());
  final rows = <String, LocalNote>{};
  int sequence = 0;

  @override
  Future<LocalNote> save({
    required String body,
    required NoteAnchor anchor,
    LocalNote? existing,
  }) async {
    final now = DateTime.now();
    final note = LocalNote(
      id: existing?.id ?? '${++sequence}',
      body: body.trim(),
      original: existing?.original ?? anchor,
      anchor: existing == null ? anchor : existing.anchor,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    rows[note.id] = note;
    changes.value++;
    return note;
  }

  @override
  Future<void> delete(String id) async {
    rows.remove(id);
    changes.value++;
  }

  @override
  Future<void> restore(LocalNote note) async {
    rows[note.id] = note;
    changes.value++;
  }

  @override
  Future<List<LocalNote>> list({
    String query = '',
    String? bookId,
    NoteKind? kind,
    int limit = 40,
    int offset = 0,
    bool oldest = false,
  }) async => rows.values
      .where(
        (n) =>
            (bookId == null || n.original.bookId == bookId) &&
            (kind == null || n.original.kind == kind) &&
            n.body.toLowerCase().contains(query.trim().toLowerCase()),
      )
      .skip(offset)
      .take(limit)
      .toList();

  @override
  Future<List<LocalNote>> forBook(String bookId) =>
      list(bookId: bookId, limit: 10000);

  @override
  Future<List<({String id, String title})>> books() async => [
    if (rows.isNotEmpty) (id: 'book', title: 'Book'),
  ];
}

void main() {
  testWidgets('create a reader note, then edit and delete from My notes', (
    tester,
  ) async {
    final repo = Get.put<NotesRepository>(_MemoryNotes());
    addTearDown(() => Get.reset());
    const anchor = NoteAnchor(
      bookId: 'book',
      bookTitle: 'Book',
      kind: NoteKind.pdf,
      page: 12,
      revision: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: NotesScope(
              bookId: 'book',
              child: const NoteButton(anchor: anchor),
            ),
            floatingActionButton: FloatingActionButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const NotesScreen()),
              ),
              child: const Icon(Icons.list),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'نص ማስታወሻ reflection');
    await tester.pump();
    await tester.tap(find.text('Save note'));
    await tester.pumpAndSettle();
    expect((await repo.list()).single.original.page, 12);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.list));
    await tester.pumpAndSettle();
    await tester.tap(find.text('نص ማስታወሻ reflection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Edited');
    await tester.pump();
    await tester.tap(find.text('Save note'));
    await tester.pumpAndSettle();
    expect(find.text('Edited'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(await repo.list(), isEmpty);
    expect(find.text('No notes yet'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect((await repo.list()).single.body, 'Edited');
  });
}
