import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';
import 'package:book_store/features/settings/screens/about_screen.dart';

class AboutSettingsSection extends GetView<SettingsController> {
  const AboutSettingsSection({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: Icon(Icons.info_outline_rounded, color: colors.primary),
        title: Text(
          UiCopy.legacy(
            context,
            'settingsAboutAppTitle',
            AppTexts.settingsAboutAppTitle,
          ),
        ),
        subtitle: Text(
          UiCopy.legacy(
            context,
            'settingsAppVersion',
            AppTexts.settingsAppVersion,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Get.to(() => const AboutScreen()),
      ),
    );
  }

  // -- Feedback --
}
