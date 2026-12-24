import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';
import 'package:book_store/routes/app_routes.dart';

class LibrarySettingsSection extends GetView<SettingsController> {
  const LibrarySettingsSection({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Obx(
            () => SwitchListTile(
              secondary: Icon(
                Icons.offline_bolt_rounded,
                color: colors.primary,
              ),
              title: Text(
                UiCopy.legacy(
                  context,
                  'settingsOfflineModeTitle',
                  AppTexts.settingsOfflineModeTitle,
                ),
              ),
              subtitle: Text(
                UiCopy.legacy(
                  context,
                  'settingsOfflineModeSubtitle',
                  AppTexts.settingsOfflineModeSubtitle,
                ),
              ),
              value: controller.offlineMode.value,
              onChanged: controller.toggleOfflineMode,
            ),
          ),
          const Divider(height: 0, indent: 60),
          Obx(
            () => SwitchListTile(
              secondary: Icon(Icons.download_rounded, color: colors.primary),
              title: Text(
                UiCopy.legacy(
                  context,
                  'settingsAutoDownloadTitle',
                  AppTexts.settingsAutoDownloadTitle,
                ),
              ),
              subtitle: Text(
                UiCopy.legacy(
                  context,
                  'settingsAutoDownloadSubtitle',
                  AppTexts.settingsAutoDownloadSubtitle,
                ),
              ),
              value: controller.autoDownload.value,
              onChanged: controller.toggleAutoDownload,
            ),
          ),
          const Divider(height: 0, indent: 60),
          ListTile(
            leading: Icon(Icons.storage_rounded, color: colors.primary),
            title: Text(
              UiCopy.legacy(
                context,
                'settingsStorageTitle',
                AppTexts.settingsStorageTitle,
              ),
            ),
            subtitle: Text(
              UiCopy.legacy(
                context,
                'settingsStorageSubtitle',
                AppTexts.settingsStorageSubtitle,
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Get.toNamed(Routes.downloads),
          ),
        ],
      ),
    );
  }

  // -- Notifications --
}
