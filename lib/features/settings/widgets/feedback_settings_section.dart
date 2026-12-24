import 'package:book_store/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/utils/extensions/theme_extension.dart';

class FeedbackSettingsSection extends GetView<SettingsController> {
  const FeedbackSettingsSection({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: Icon(Icons.feedback_outlined, color: colors.primary),
        title: Text(
          UiCopy.legacy(
            context,
            'feedbackButtonTitle',
            AppTexts.feedbackButtonTitle,
          ),
        ),
        subtitle: Text(
          UiCopy.legacy(
            context,
            'feedbackButtonSubtitle',
            AppTexts.feedbackButtonSubtitle,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: controller.sendFeedback,
      ),
    );
  }

  // -- Section Header --
}
