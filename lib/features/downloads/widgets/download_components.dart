import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/features/main_navigation/controllers/main_navigation_controller.dart';
import 'package:book_store/features/main_navigation/models/main_navigation.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DownloadQueueEntry {
  const DownloadQueueEntry({
    required this.bookId,
    required this.status,
    required this.transferKey,
    this.chapterId,
    this.retryCount = 0,
  });
  final String bookId;
  final String status;
  final String transferKey;
  final String? chapterId;
  final int retryCount;
}

class DownloadAssetIcon extends StatelessWidget {
  const DownloadAssetIcon({super.key, required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (type.toLowerCase()) {
      'pdf' => (Icons.picture_as_pdf, Colors.red),
      'audio' => (Icons.audiotrack, Colors.blue),
      'image' || 'images' => (Icons.image, Colors.green),
      'text' || 'chapter' => (Icons.article, Colors.green),
      _ => (Icons.article_outlined, Theme.of(context).colorScheme.primary),
    };
    return CircleAvatar(
      backgroundColor: color.withValues(alpha: 0.12),
      child: Icon(icon, color: color),
    );
  }
}

class DownloadBar extends StatelessWidget {
  const DownloadBar({super.key, required this.value});
  final double? value;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value?.clamp(0.0, 1.0),
    minHeight: 6,
    borderRadius: BorderRadius.circular(3),
  );
}

class DownloadSectionTitle extends StatelessWidget {
  const DownloadSectionTitle(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
}

class DownloadsEmptyState extends StatelessWidget {
  const DownloadsEmptyState({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_download_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            UiCopy.text(context, 'No Downloads Yet'),
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            UiCopy.text(
              context,
              'Browse the library to download books and lessons for offline reading',
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () {
              if (Get.currentRoute == Routes.main &&
                  Get.isRegistered<MainNavigationController>()) {
                Get.find<MainNavigationController>().changeTab(MainTab.library);
              } else {
                Get.offAllNamed(Routes.main, arguments: MainTab.library);
              }
            },
            icon: const Icon(Icons.local_library_outlined),
            label: Text(UiCopy.text(context, 'Go to Library')),
          ),
        ],
      ),
    ),
  );
}

class SyncProgressHeader extends StatelessWidget {
  const SyncProgressHeader({super.key, required this.sync});
  final SyncManager sync;
  @override
  Widget build(BuildContext context) => Obx(() {
    final progress = sync.activeDownloadProgress;
    final syncing = sync.syncState.value == SyncState.syncing;
    if (progress == null && !syncing) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            syncing
                ? UiCopy.legacy(
                    context,
                    'downloadsSyncing',
                    AppTexts.downloadsSyncing,
                  )
                : 'Downloads in progress',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          DownloadBar(value: progress),
        ],
      ),
    );
  });
}
