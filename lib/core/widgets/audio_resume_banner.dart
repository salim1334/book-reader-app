import 'package:book_store/core/localization/ui_copy.dart';
import 'package:flutter/material.dart';

class AudioResumeBanner extends StatelessWidget {
  const AudioResumeBanner({
    super.key,
    required this.time,
    required this.onResume,
    required this.onRestart,
    required this.onDismiss,
    this.trackTitle,
    this.compact = false,
  });
  final String time;
  final String? trackTitle;
  final bool compact;
  final VoidCallback onResume, onRestart, onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Icon(
                  Icons.history_rounded,
                  color: c.onPrimaryContainer,
                  size: 20,
                ),
                Text(
                  '${UiCopy.text(context, 'Resume from')} $time',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: c.onPrimaryContainer,
                  ),
                ),
                TextButton(
                  onPressed: onRestart,
                  child: Text(UiCopy.text(context, 'Start over')),
                ),
                FilledButton(
                  onPressed: onResume,
                  child: Text(UiCopy.text(context, 'Resume')),
                ),
                IconButton(
                  tooltip: UiCopy.text(context, 'Dismiss'),
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.primaryContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.history_rounded, color: c.onPrimaryContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      UiCopy.text(context, 'Resume audio'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: c.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: UiCopy.text(context, 'Dismiss'),
                    onPressed: onDismiss,
                    icon: Icon(
                      Icons.close_rounded,
                      color: c.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 34),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (trackTitle != null)
                      Text(
                        trackTitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: c.onPrimaryContainer,
                        ),
                      ),
                    Text(
                      '${UiCopy.text(context, 'Resume from')} $time',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    onPressed: onRestart,
                    child: Text(UiCopy.text(context, 'Start over')),
                  ),
                  FilledButton.icon(
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(UiCopy.text(context, 'Resume')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
