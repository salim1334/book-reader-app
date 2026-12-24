import 'package:book_store/features/book_details/controllers/book_details_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/constants/app_texts.dart';

class BookUpdateBanner extends GetView<BookDetailsController> {
  const BookUpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Obx(() {
      if (!controller.hasUpdate.value) return const SizedBox.shrink();

      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: colors.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.update, color: colors.onSecondaryContainer, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      UiCopy.legacy(
                        context,
                        'bookDetailsUpdateAvailable',
                        AppTexts.bookDetailsUpdateAvailable,
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      UiCopy.legacy(
                        context,
                        'bookDetailsUpdateBody',
                        AppTexts.bookDetailsUpdateBody,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSecondaryContainer.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              controller.isLoading.value
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onSecondaryContainer,
                      ),
                    )
                  : TextButton(
                      onPressed: controller.updateBook,
                      style: TextButton.styleFrom(
                        backgroundColor: colors.secondary,
                        foregroundColor: colors.onSecondary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: Text(
                        UiCopy.legacy(
                          context,
                          'bookDetailsUpdateButton',
                          AppTexts.bookDetailsUpdateButton,
                        ),
                      ),
                    ),
            ],
          ),
        ),
      );
    });
  }
}
