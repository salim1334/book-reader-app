import 'package:book_store/features/favorites/screens/favorites_screen.dart';
import 'package:book_store/core/widgets/app_shell.dart';
import 'package:book_store/features/notes/presentation/notes_screen.dart';
import 'package:book_store/features/library/screens/library_screen.dart';
import 'package:book_store/features/home/screens/home_screen.dart';
import 'package:book_store/features/main_navigation/controllers/main_navigation_controller.dart';
import 'package:book_store/features/main_navigation/widgets/bottom_navigation_bar.dart';
import 'package:book_store/features/settings/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:book_store/core/localization/ui_copy.dart';

import '../models/main_navigation.dart';

class MainNavigationScreen extends GetView<MainNavigationController> {
  const MainNavigationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const screens = [HomeScreen(), LibraryScreen(), NotesScreen(), FavoritesScreen(), SettingsScreen()];

    final navItems = [
      NavItem(icon: Icons.home_rounded, label: UiCopy.text(context, 'Home')),
      NavItem(icon: Icons.local_library_rounded, label: UiCopy.text(context, 'Library')),
      NavItem(icon: Icons.sticky_note_2_rounded, label: UiCopy.text(context, 'Notes')),
      NavItem(icon: Icons.bookmark_rounded, label: UiCopy.text(context, 'Favorites')),
      NavItem(icon: Icons.settings_rounded, label: UiCopy.text(context, 'Settings')),
    ];

    return Obx(
      () => Scaffold(
        body: AppShell(
          bottomInset: false,
          child: IndexedStack(
            index: controller.selectedIndex.value,
            children: screens,
          ),
        ),
        bottomNavigationBar: CustomBottomNavBar(
          currentIndex: controller.selectedIndex.value,
          onTap: (index) => controller.changeTab(MainTab.values[index]),
          items: navItems,
        ),
      ),
    );
  }
}
