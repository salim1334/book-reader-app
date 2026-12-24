import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';

class DataSettingsSection extends GetView<SettingsController> {
  const DataSettingsSection({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.restore_page_rounded, color: colors.error),
            title: Text(
              UiCopy.legacy(
                context,
                'settingsResetReadingProgressTitle',
                AppTexts.settingsResetReadingProgressTitle,
              ),
            ),
            subtitle: Text(
              UiCopy.legacy(
                context,
                'settingsResetReadingProgressSubtitle',
                AppTexts.settingsResetReadingProgressSubtitle,
              ),
            ),
            onTap: controller.resetReadingProgress,
            trailing: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  // -- About --
}
