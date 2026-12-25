import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/chapter_reader/controllers/text_reader_controller.dart';
import 'package:book_store/features/chapter_reader/domain/rich_document.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ReaderOutlineButton extends StatelessWidget {
  const ReaderOutlineButton({super.key});

  void _open(BuildContext context) {
    final controller = Get.find<TextReaderController>();
    final pages = controller.chapterReader.chapter.textBlocks ?? [];
    final entries = <(String, String?, String, int)>[];
    for (final page in pages) {
      final doc = parseRichDocument(page.documentJson);
      if (doc != null) {
        for (final node in doc.descendants) {
          if (node.type == 'heading' &&
              node.attrs['id'] is String &&
              node.plainText.trim().isNotEmpty) {
            entries.add((
              page.id,
              node.attrs['id'] as String,
              node.plainText,
              (node.attrs['level'] as num?)?.toInt() ?? 1,
            ));
          }
        }
      } else {
        for (final line in page.content.split('\n')) {
          final match = RegExp(r'^(#{1,2}) (.+)$').firstMatch(line.trimLeft());
          if (match != null)
            entries.add((
              page.id,
              null,
              match.group(2)!,
              match.group(1)!.length,
            ));
        }
      }
    }
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => FractionallySizedBox(
        heightFactor: .65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                UiCopy.text(sheet, 'Chapter outline'),
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Text(
                        UiCopy.text(sheet, 'No headings in this chapter'),
                      ),
                    )
                  : ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return ListTile(
                          contentPadding: EdgeInsetsDirectional.only(
                            start: 16 + (entry.$4 - 1) * 12,
                            end: 16,
                          ),
                          title: Text(entry.$3),
                          onTap: () {
                            Navigator.pop(sheet);
                            controller.revealBlock(entry.$1, entry.$2);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: UiCopy.text(context, 'Chapter outline'),
    icon: const Icon(Icons.format_list_bulleted_rounded),
    onPressed: () => _open(context),
  );
}
