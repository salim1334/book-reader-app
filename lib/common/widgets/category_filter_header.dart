import 'package:book_store/core/localization/ui_copy.dart';
import 'package:flutter/material.dart';

/// Stays at the top while the collection below it scrolls.
class CategoryFilterHeader extends StatelessWidget {
  const CategoryFilterHeader({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final Map<String, String> labels;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final height = 24 + MediaQuery.textScalerOf(context).scale(24);
    final categories = [
      for (final entry in labels.entries) (key: entry.key, label: entry.value),
    ];
    return SliverPersistentHeader(
      pinned: true,
      delegate: _CategoryHeaderDelegate(
        height: height,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Center(
                child: ChoiceChip(
                  avatar: const Icon(Icons.grid_view_rounded, size: 18),
                  label: Text(UiCopy.text(context, 'All')),
                  selected: selected == null,
                  onSelected: (_) => onChanged(null),
                ),
              ),
              for (final category in categories) ...[
                const SizedBox(width: 8),
                Center(
                  child: ChoiceChip(
                    label: Text(category.label),
                    selected: selected == category.key,
                    onSelected: (_) => onChanged(category.key),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _CategoryHeaderDelegate({required this.height, required this.child});
  final double height;
  final Widget child;
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => child;
  @override
  bool shouldRebuild(covariant _CategoryHeaderDelegate oldDelegate) => true;
}

/// Return to the start of the list when filtering from deep in the collection.
void revealCategoryList(ScrollController controller, double headerOffset) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!controller.hasClients) return;
    final position = controller.position;
    if (position.pixels > headerOffset) {
      controller.jumpTo(
        headerOffset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    }
  });
}

void notifyCategoryRemoved(BuildContext context) {
  final message = switch (Localizations.localeOf(context).languageCode) {
    'am' => 'ይህ ምድብ ከአሁን በኋላ የለም። ሁሉም መጻሕፍት ታይተዋል።',
    'ar' => 'لم تعد هذه الفئة متاحة. يتم عرض كل الكتب.',
    _ => 'This category is no longer available. Showing all books.',
  };
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
}
