import 'package:book_store/features/main_navigation/models/main_navigation.dart';
import 'package:flutter/material.dart';

class CustomBottomNavBar extends StatelessWidget {
  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NavItem> items;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return NavigationBar(
      height: 68,
      elevation: 0,
      backgroundColor: c.surface,
      indicatorColor: c.primaryContainer,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      destinations: [
        for (final item in items)
          NavigationDestination(
            icon: Icon(item.icon, color: c.onSurfaceVariant),
            selectedIcon: Icon(item.icon, color: c.onPrimaryContainer),
            label: item.label,
          ),
      ],
    );
  }
}
