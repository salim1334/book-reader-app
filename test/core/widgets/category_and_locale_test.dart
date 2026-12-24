import 'package:book_store/common/widgets/category_filter_header.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/l10n/copy_localizations.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('category selection stays visible while scrolling', (tester) async {
    const book = LocalBook(
      id: 'book-1', title: 'Book', type: LocalBookType.text, version: 1,
      categoryName: 'Fiqh',
    );
    String? selection;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: StatefulBuilder(builder: (context, setState) => CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 300)),
          CategoryFilterHeader(
            books: const [book],
            selected: selection,
            onChanged: (value) => setState(() => selection = value),
          ),
          SliverList.builder(
            itemCount: 50,
            itemBuilder: (_, index) => SizedBox(height: 80, child: Text('Book $index')),
          ),
        ],
      )),
    )));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fiqh'));
    await tester.pumpAndSettle();
    expect(selection, 'catalog:fiqh');
    expect(find.text('Fiqh'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('interface copy follows locale changes without restarting', (tester) async {
    var locale = const Locale('en');
    await tester.pumpWidget(StatefulBuilder(builder: (context, setState) =>
      MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('am'), Locale('ar')],
        localizationsDelegates: [
          CopyLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(builder: (context) => Scaffold(
          body: Column(children: [
            Text(UiCopy.text(context, 'Page')),
            TextButton(onPressed: () => setState(() => locale = const Locale('ar')),
              child: const Text('Change')),
          ]),
        )),
      ),
    ));
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.text('صفحة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
