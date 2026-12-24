import 'dart:async';

import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/widgets/design/feature_empty_state.dart';
import 'package:book_store/features/home/controllers/home_controller.dart';
import 'package:book_store/features/home/domain/entities/continue_reading.dart';
import 'package:book_store/features/home/widgets/continue_reading_card.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ReadingHistoryScreen extends StatefulWidget {
  const ReadingHistoryScreen({super.key});

  @override
  State<ReadingHistoryScreen> createState() => _ReadingHistoryScreenState();
}

class _ReadingHistoryScreenState extends State<ReadingHistoryScreen> {
  final controller = Get.find<HomeController>();

  @override
  void initState() {
    super.initState();
    unawaited(controller.showReadingHistory());
  }

  Future<void> _remove(ContinueReading entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(UiCopy.text(context, 'Remove from history?')),
        content: Text(
          UiCopy.text(context, 'Your saved reading position will be kept.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(UiCopy.text(context, 'Dismiss')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(UiCopy.text(context, 'Remove')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await controller.removeFromReadingHistory(entry);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(UiCopy.text(context, 'Could not remove this item.')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(UiCopy.text(context, 'Continue reading'))),
      body: Obx(() {
        final entries = controller.readingHistory;
        if (entries.isEmpty) {
          return FeatureEmptyState(
            icon: Icons.history_rounded,
            title: UiCopy.text(context, 'No recent books'),
            message: UiCopy.text(context, 'Books you read will appear here.'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: entries.length + (controller.historyHasMore.value ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == entries.length) {
              return TextButton(
                onPressed: controller.historyLoading.value
                    ? null
                    : controller.expandReadingHistory,
                child: Text(UiCopy.text(context, 'Load more')),
              );
            }
            final entry = entries[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: ContinueReadingCard(
                      reading: entry,
                      onTap: () => controller.openContinueReading(entry),
                    ),
                  ),
                  IconButton(
                    tooltip: UiCopy.text(context, 'Remove'),
                    onPressed: () => _remove(entry),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            );
          },
        );
      }),
    );
  }
}
