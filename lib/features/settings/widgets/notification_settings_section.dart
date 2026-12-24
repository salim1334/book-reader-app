import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';

class NotificationSettingsSection extends GetView<SettingsController> {
  const NotificationSettingsSection({super.key});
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
              secondary: Icon(Icons.book_rounded, color: colors.primary),
              title: Text(
                UiCopy.legacy(
                  context,
                  'settingsNotifyNewBooksTitle',
                  AppTexts.settingsNotifyNewBooksTitle,
                ),
              ),
              subtitle: Text(
                UiCopy.legacy(
                  context,
                  'settingsNotifyNewBooksSubtitle',
                  AppTexts.settingsNotifyNewBooksSubtitle,
                ),
              ),
              value: controller.notifyNewBooks.value,
              onChanged: controller.toggleNotifyNewBooks,
            ),
          ),
          const Divider(height: 0, indent: 60),
          Obx(
            () => SwitchListTile(
              secondary: Icon(Icons.update_rounded, color: colors.primary),
              title: Text(
                UiCopy.legacy(
                  context,
                  'settingsNotifyUpdatesTitle',
                  AppTexts.settingsNotifyUpdatesTitle,
                ),
              ),
              subtitle: Text(
                UiCopy.legacy(
                  context,
                  'settingsNotifyUpdatesSubtitle',
                  AppTexts.settingsNotifyUpdatesSubtitle,
                ),
              ),
              value: controller.notifyUpdates.value,
              onChanged: controller.toggleNotifyUpdates,
            ),
          ),
        ],
      ),
    );
  }

  // -- Data Management --
}
