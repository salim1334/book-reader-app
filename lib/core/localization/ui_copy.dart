import 'package:book_store/l10n/copy_localizations.dart';
import 'package:flutter/widgets.dart';

import 'copy_lookup.dart';
import 'legacy_lookup.dart';

/// Compatibility bridge for existing screens. New copy belongs in the ARB files.
abstract final class UiCopy {
  static String legacy(BuildContext context, String key, String original) {
    final copy = CopyLocalizations.of(context);
    if (copy == null || Localizations.localeOf(context).languageCode == 'am') {
      return original;
    }
    return legacyCopy(copy, key) ?? original;
  }

  static String text(BuildContext context, String english) {
    final copy = CopyLocalizations.of(context);
    return copy == null ? english : localizedCopy(copy, english) ?? english;
  }
}
