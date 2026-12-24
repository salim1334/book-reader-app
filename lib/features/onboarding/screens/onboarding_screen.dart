import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/onboarding/controllers/onboarding_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class OnboardingScreen extends GetView<OnboardingController> {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 48,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: controller.completeOnboarding,
                      child: Text(UiCopy.text(context, 'Skip')),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    height: 132,
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Icon(
                      Icons.auto_stories_rounded,
                      size: 64,
                      color: c.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    UiCopy.text(context, 'Your reading library'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    UiCopy.text(
                      context,
                      'Read and listen to Islamic books, wherever you are.',
                    ),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (final item in const [
                    (
                      Icons.menu_book_outlined,
                      'Free reading without an account',
                    ),
                    (
                      Icons.offline_pin_outlined,
                      'Download books for offline reading',
                    ),
                    (
                      Icons.headphones_rounded,
                      'Listen to available audio parts',
                    ),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(item.$1, color: c.primary),
                          const SizedBox(width: 14),
                          Expanded(child: Text(UiCopy.text(context, item.$2))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: controller.completeOnboarding,
                    child: Text(UiCopy.text(context, 'Explore the library')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
