import 'package:book_store/common/widgets/book_card.dart';
import 'package:book_store/core/widgets/design/section_heading.dart';
import 'package:book_store/core/widgets/design/status_pill.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:flutter/material.dart';

/// Debug only: inspect shared components with the current theme and text scale.
class DesignPreview extends StatelessWidget {
  const DesignPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Design preview')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const SectionHeading(title: 'Color roles'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in [
                  ('Primary', colors.primary, colors.onPrimary),
                  ('Surface', colors.surface, colors.onSurface),
                  ('Raised', colors.surfaceContainer, colors.onSurface),
                  ('Accent', colors.secondary, colors.onSecondary),
                  ('Error', colors.error, colors.onError),
                ])
                  Chip(
                    backgroundColor: role.$2,
                    label: Text(role.$1, style: TextStyle(color: role.$3)),
                  ),
              ],
            ),
          ),
          const SectionHeading(title: 'Book cards'),
          for (final title in const [
            'A long book title to inspect wrapping on smaller screens',
            'شرح الكتاب باللغة العربية',
            'የእስላማዊ መጻሕፍት ማብራሪያ',
          ])
            BookCard(
              book: LocalBook(
                id: title,
                title: title,
                type: LocalBookType.pdf,
                version: 1,
              ),
              isDownloaded: true,
              isDownloading: false,
              onTap: () {},
              onDownload: () async {},
              onFavorite: () {},
            ),
          const SectionHeading(title: 'Status'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: StatusPill(
              label: 'Offline',
              icon: Icons.offline_pin_outlined,
              positive: true,
            ),
          ),
        ],
      ),
    );
  }
}
