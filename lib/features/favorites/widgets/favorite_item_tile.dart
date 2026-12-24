import 'package:book_store/common/widgets/cover_image.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:flutter/material.dart';

/// A consistent, accessible row for saved books, parts and pages.
class FavoriteItemTile extends StatelessWidget {
  const FavoriteItemTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onOpen,
    required this.onRemove,
    required this.onRestore,
    this.coverUrl,
  });

  final String title, subtitle;
  final IconData icon;
  final String? coverUrl;
  final VoidCallback onOpen;
  final Future<void> Function() onRemove, onRestore;

  Future<void> _remove(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final removed = UiCopy.text(context, 'Removed from favorites');
    final failed = UiCopy.text(context, 'Could not update favorites.');
    final undo = UiCopy.text(context, 'Undo');
    try {
      await onRemove();
      if (!messenger.mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(removed),
          action: SnackBarAction(
            label: undo,
            onPressed: () async {
              try {
                await onRestore();
              } catch (_) {
                if (messenger.mounted) {
                  messenger.showSnackBar(SnackBar(content: Text(failed)));
                }
              }
            },
          ),
        ),
      );
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(failed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: .65)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (coverUrl?.trim().isNotEmpty == true)
                  CoverImage(
                    coverUrl: coverUrl!,
                    width: 52,
                    height: 72,
                    borderRadius: 8,
                  )
                else
                  Container(
                    width: 52,
                    height: 56,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: colors.onPrimaryContainer),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: UiCopy.text(context, 'Remove from favorites'),
                  onPressed: () => _remove(context),
                  icon: Icon(
                    Icons.bookmark_remove_outlined,
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
