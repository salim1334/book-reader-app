import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/localization/ui_copy.dart';

class AppearanceSettingsSection extends GetView<SettingsController> {
  const AppearanceSettingsSection({super.key});
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Obx(
          () => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                UiCopy.text(context, 'Theme'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: const Icon(Icons.brightness_auto_outlined),
                    label: Text(UiCopy.text(context, 'System')),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: const Icon(Icons.light_mode_outlined),
                    label: Text(UiCopy.text(context, 'Light')),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: const Icon(Icons.dark_mode_outlined),
                    label: Text(UiCopy.text(context, 'Dark')),
                  ),
                ],
                selected: {controller.themeMode.value},
                onSelectionChanged: (selection) =>
                    controller.setThemeMode(selection.first),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
