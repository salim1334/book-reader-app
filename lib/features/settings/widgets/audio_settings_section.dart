import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';

class AudioSettingsSection extends GetView<SettingsController> {
  const AudioSettingsSection({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.speed_rounded, color: colors.primary),
            title: Text(
              UiCopy.legacy(
                context,
                'settingsAudioPlayerSpeedTitle',
                AppTexts.settingsAudioPlayerSpeedTitle,
              ),
            ),
            subtitle: Obx(
              () => Text(
                AppTexts.playerSpeedValue(controller.defaultSpeed.value),
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showSpeedDialog(context),
          ),
          const Divider(height: 0, indent: 60),
          // Auto move to next chapter when the next clicks because one chapter has only one audio
          Obx(
            () => SwitchListTile(
              secondary: Icon(Icons.skip_next_rounded, color: colors.primary),
              title: Text(
                UiCopy.legacy(
                  context,
                  'settingsAutoPlayNextTitle',
                  AppTexts.settingsAutoPlayNextTitle,
                ),
              ),
              subtitle: Text(
                UiCopy.legacy(
                  context,
                  'settingsAutoPlayNextSubtitle',
                  AppTexts.settingsAutoPlayNextSubtitle,
                ),
              ),
              value: controller.autoPlayNext.value,
              onChanged: controller.toggleAutoPlayNext,
            ),
          ),
        ],
      ),
    );
  }

  // -- Library Settings --
  void _showSpeedDialog(BuildContext context) {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    Get.dialog(
      AlertDialog(
        title: Text(
          UiCopy.legacy(
            context,
            'settingsPlayerSpeedDialogTitle',
            AppTexts.settingsPlayerSpeedDialogTitle,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: speeds.map((speed) {
              return ListTile(
                title: Text(AppTexts.playerSpeedValue(speed)),
                trailing: Obx(
                  () => Radio<double>(
                    value: speed,
                    groupValue: controller.defaultSpeed.value,
                    onChanged: (value) {
                      if (value != null) controller.setDefaultSpeed(value);
                      Get.back();
                    },
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
