import 'package:book_store/features/settings/widgets/settings_section_header.dart';
import 'package:book_store/features/settings/widgets/feedback_settings_section.dart';
import 'package:book_store/features/settings/widgets/about_settings_section.dart';
import 'package:book_store/features/settings/widgets/data_settings_section.dart';
import 'package:book_store/features/settings/widgets/notification_settings_section.dart';
import 'package:book_store/features/settings/widgets/library_settings_section.dart';
import 'package:book_store/features/settings/widgets/audio_settings_section.dart';
import 'package:book_store/features/settings/widgets/reading_settings_section.dart';
import 'package:book_store/features/settings/widgets/appearance_settings_section.dart';
import 'package:flutter/foundation.dart';
import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';

class SettingsScreen extends GetView<SettingsController> {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          UiCopy.legacy(
            context,
            'settingsAppBarTitle',
            AppTexts.settingsAppBarTitle,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            // ---- Appearance ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'settingsSectionAppearance',
                AppTexts.settingsSectionAppearance,
              ),
            ),
            const AppearanceSettingsSection(),
            const SizedBox(height: 8),
            Obx(
              () => Card(
                child: ListTile(
                  leading: Icon(
                    Icons.language_rounded,
                    color: colorScheme.primary,
                  ),
                  title: Text(UiCopy.text(context, 'Language')),
                  trailing: DropdownButton<Locale>(
                    value: controller.locale.value,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                        value: Locale('am'),
                        child: Text('አማርኛ'),
                      ),
                      DropdownMenuItem(
                        value: Locale('ar'),
                        child: Text('العربية'),
                      ),
                      DropdownMenuItem(
                        value: Locale('en'),
                        child: Text('English'),
                      ),
                    ],
                    onChanged: (locale) {
                      if (locale != null) controller.setLocale(locale);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ---- Reading Preferences ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'settingsSectionReading',
                AppTexts.settingsSectionReading,
              ),
            ),
            const ReadingSettingsSection(),
            const SizedBox(height: 24),

            // ---- Audio Settings ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'settingsSectionAudio',
                AppTexts.settingsSectionAudio,
              ),
            ),
            const AudioSettingsSection(),
            const SizedBox(height: 24),

            // ---- Library Preferences ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'settingsSectionLibrary',
                AppTexts.settingsSectionLibrary,
              ),
            ),
            const LibrarySettingsSection(),
            const SizedBox(height: 24),

            // ---- Notifications ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'settingsSectionNotifications',
                AppTexts.settingsSectionNotifications,
              ),
            ),
            const NotificationSettingsSection(),
            const SizedBox(height: 24),

            // ---- Data Management ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'settingsSectionDataManagement',
                AppTexts.settingsSectionDataManagement,
              ),
            ),
            const DataSettingsSection(),
            const SizedBox(height: 24),

            // ---- Feedback ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'feedbackSectionTitle',
                AppTexts.feedbackSectionTitle,
              ),
            ),
            const FeedbackSettingsSection(),
            const SizedBox(height: 24),

            // ---- About ----
            SettingsSectionHeader(
              title: UiCopy.legacy(
                context,
                'settingsSectionAbout',
                AppTexts.settingsSectionAbout,
              ),
            ),
            const AboutSettingsSection(),
            if (kDebugMode)
              ListTile(
                leading: const Icon(Icons.palette_outlined),
                title: const Text('Design preview'),
                subtitle: const Text('Development only'),
                onTap: () => Get.toNamed(Routes.designPreview),
              ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // -- Theme Switch --
}
