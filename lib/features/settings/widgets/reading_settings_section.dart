import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';

class ReadingSettingsSection extends GetView<SettingsController> {
  const ReadingSettingsSection({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          // a text size for text based books
          ListTile(
            leading: Icon(Icons.text_fields_rounded, color: colors.primary),
            title: Text(
              UiCopy.legacy(
                context,
                'settingsFontSizeForPagesTitle',
                AppTexts.settingsFontSizeForPagesTitle,
              ),
            ),
            subtitle: Obx(() => Text(controller.fontSize.value)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showFontSizeDialog(context),
          ),
          const Divider(height: 0, indent: 60),
          // Auto Scroll/next page for chapter reader
          Obx(
            () => SwitchListTile(
              secondary: Icon(
                Icons.auto_awesome_rounded,
                color: colors.primary,
              ),
              title: Text(
                UiCopy.legacy(
                  context,
                  'settingsAutoScrollTitle',
                  AppTexts.settingsAutoScrollTitle,
                ),
              ),
              subtitle: Text(
                UiCopy.legacy(
                  context,
                  'settingsAutoScrollSubtitle',
                  AppTexts.settingsAutoScrollSubtitle,
                ),
              ),
              value: controller.autoScroll.value,
              onChanged: controller.toggleAutoScroll,
            ),
          ),
          const Divider(height: 0, indent: 60),
          Obx(
            () => SwitchListTile(
              secondary: Icon(
                controller.imagePageVerticalScroll.value
                    ? Icons.swipe_down_alt_rounded
                    : Icons.swipe_left_alt_rounded,
                color: colors.primary,
              ),
              title: Text(
                UiCopy.legacy(
                  context,
                  'settingsPageScrollDirectionTitle',
                  AppTexts.settingsPageScrollDirectionTitle,
                ),
              ),
              subtitle: Text(
                controller.imagePageVerticalScroll.value
                    ? UiCopy.legacy(
                        context,
                        'settingsPageScrollVertical',
                        AppTexts.settingsPageScrollVertical,
                      )
                    : UiCopy.legacy(
                        context,
                        'settingsPageScrollHorizontal',
                        AppTexts.settingsPageScrollHorizontal,
                      ),
              ),
              value: controller.imagePageVerticalScroll.value,
              onChanged: controller.toggleImagePageVerticalScroll,
            ),
          ),
        ],
      ),
    );
  }

  // -- Audio Settings --
  void _showFontSizeDialog(BuildContext context) {
    Get.dialog(
      AlertDialog(
        title: Text(
          UiCopy.legacy(
            context,
            'settingsFontSizeDialogTitle',
            AppTexts.settingsFontSizeDialogTitle,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(
              () => Slider(
                value: controller.fontSizeSlider.value,
                min: 0.8,
                max: 1.8,
                divisions: 10,
                label: AppTexts.settingsFontSizePercent(
                  (controller.fontSizeSlider.value * 100).round(),
                ),
                onChanged: controller.updateFontSize,
              ),
            ),
            Obx(
              () => Text(
                AppTexts.settingsFontSizeSample(
                  (controller.fontSizeSlider.value * 100).round(),
                ),
                style: TextStyle(
                  fontSize: 14 * controller.fontSizeSlider.value,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text(UiCopy.legacy(context, 'dialogOk', AppTexts.dialogOk)),
          ),
        ],
      ),
    );
  }
}
