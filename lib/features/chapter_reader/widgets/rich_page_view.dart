import 'dart:io';

import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/features/chapter_reader/domain/rich_document.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:url_launcher/url_launcher.dart';

/// Renders the supported document subset using native, selectable text.
class RichPageView extends StatelessWidget {
  const RichPageView({
    super.key,
    required this.root,
    required this.page,
    required this.baseStyle,
    required this.keyForBlock,
  });

  final RichNode root;
  final TextBlock page;
  final TextStyle baseStyle;
  final GlobalKey Function(String id) keyForBlock;

  TextDirection _direction(RichNode node, BuildContext context) {
    if (node.attrs['dir'] == 'rtl') return TextDirection.rtl;
    if (node.attrs['dir'] == 'ltr') return TextDirection.ltr;
    final text = node.plainText;
    if (text.trim().isEmpty) return Directionality.of(context);
    if (Bidi.startsWithRtl(text)) return TextDirection.rtl;
    if (Bidi.startsWithLtr(text)) return TextDirection.ltr;
    return Directionality.of(context);
  }

  Widget _node(BuildContext context, RichNode node) {
    final colors = Theme.of(context).colorScheme;
    final id = node.attrs['id'] as String?;
    final direction = _direction(node, context);
    final children = node.children;
    Widget body;
    switch (node.type) {
      case 'paragraph':
      case 'heading':
        final level = (node.attrs['level'] as num?)?.toInt() ?? 1;
        final style = node.type == 'heading'
            ? baseStyle.copyWith(
                fontWeight: FontWeight.w700,
                fontSize:
                    (baseStyle.fontSize ?? 16) *
                    (level == 1
                        ? 1.65
                        : level == 2
                        ? 1.35
                        : 1.15),
                height: 1.35,
              )
            : baseStyle;
        body = _InlineText(
          nodes: children,
          style: style,
          direction: direction,
          language: node.attrs['lang'] as String?,
        );
      case 'codeBlock':
        body = Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(
              node.plainText,
              textDirection: direction,
              style: baseStyle.copyWith(fontFamily: 'monospace', height: 1.5),
            ),
          ),
        );
      case 'blockquote':
      case 'callout':
        final callout = node.type == 'callout';
        body = Container(
          width: double.infinity,
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 12, 10),
          decoration: BoxDecoration(
            color: callout
                ? colors.secondaryContainer.withValues(alpha: .5)
                : colors.surfaceContainerLow,
            border: BorderDirectional(
              start: BorderSide(color: colors.primary, width: 3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (callout)
                Text(
                  UiCopy.text(context, switch (node.attrs['kind']) {
                    'tip' => 'Tip',
                    'warning' => 'Warning',
                    _ => 'Note',
                  }),
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: colors.primary),
                ),
              for (final child in children) _node(context, child),
            ],
          ),
        );
      case 'bulletList':
      case 'orderedList':
        final start = (node.attrs['start'] as num?)?.toInt() ?? 1;
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++)
              Row(
                textDirection: direction,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10, top: 5),
                    child: Text(
                      node.type == 'orderedList' ? '${start + i}.' : '•',
                      style: baseStyle,
                      textDirection: direction,
                    ),
                  ),
                  Expanded(child: _node(context, children[i])),
                ],
              ),
          ],
        );
      case 'listItem':
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final child in children) _node(context, child),
          ],
        );
      case 'horizontalRule':
        body = Divider(color: colors.outlineVariant);
      case 'image':
        final source = node.attrs['src']?.toString();
        final local = page.assetPaths[source];
        final alt = node.attrs['alt']?.toString() ?? '';
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (local != null)
              Image.file(
                File(local),
                fit: BoxFit.contain,
                semanticLabel: alt,
                errorBuilder: (_, _, _) => _missingImage(context, alt),
              )
            else
              _missingImage(context, alt),
            if (node.attrs['title'] is String)
              Text(
                node.attrs['title'] as String,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        );
      case 'table':
        body = _table(context, node);
      default:
        body = Text(node.plainText, style: baseStyle, textDirection: direction);
    }
    return Padding(
      key: id == null ? null : keyForBlock(id),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: body,
    );
  }

  Widget _missingImage(BuildContext context, String alt) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(
      alt.isEmpty ? UiCopy.text(context, 'Image unavailable') : alt,
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );

  Widget _table(BuildContext context, RichNode table) {
    final rows = table.children;
    if (rows.isEmpty) return const SizedBox.shrink();
    final columns = rows.fold<int>(
      0,
      (n, r) => r.children.length > n ? r.children.length : n,
    );
    final border = Theme.of(context).colorScheme.outlineVariant;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < columns; i++)
                  Container(
                    width: 150,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(color: border, width: .5),
                      color:
                          i < row.children.length &&
                              row.children[i].type == 'tableHeader'
                          ? Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest
                          : null,
                    ),
                    child: i >= row.children.length
                        ? const SizedBox.shrink()
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final child in row.children[i].children)
                                _node(context, child),
                            ],
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final node in root.children) _node(context, node),
    ],
  );
}

class _InlineText extends StatefulWidget {
  const _InlineText({
    required this.nodes,
    required this.style,
    required this.direction,
    this.language,
  });
  final List<RichNode> nodes;
  final TextStyle style;
  final TextDirection direction;
  final String? language;
  @override
  State<_InlineText> createState() => _InlineTextState();
}

class _InlineTextState extends State<_InlineText> {
  final _recognizers = <TapGestureRecognizer>[];

  void _clear() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  TapGestureRecognizer _tap(VoidCallback action) {
    final recognizer = TapGestureRecognizer()..onTap = action;
    _recognizers.add(recognizer);
    return recognizer;
  }

  Future<void> _link(String href) async {
    final uri = Uri.tryParse(href);
    if (uri == null ||
        !const {'http', 'https', 'mailto'}.contains(uri.scheme)) {
      return;
    }
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('Unable to open link');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(UiCopy.text(context, 'Could not open link.'))),
        );
      }
    }
  }

  TextSpan _span(RichNode node) {
    var style = const TextStyle();
    String? link;
    for (final mark in node.marks) {
      switch (mark['type']) {
        case 'bold':
          style = style.copyWith(fontWeight: FontWeight.bold);
        case 'italic':
          style = style.copyWith(fontStyle: FontStyle.italic);
        case 'underline':
          style = style.copyWith(decoration: TextDecoration.underline);
        case 'strike':
          style = style.copyWith(decoration: TextDecoration.lineThrough);
        case 'code':
          style = style.copyWith(
            fontFamily: 'monospace',
            backgroundColor: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest,
          );
        case 'link':
          final attrs = mark['attrs'];
          if (attrs is Map) link = attrs['href']?.toString();
          style = style.copyWith(
            color: Theme.of(context).colorScheme.primary,
            decoration: TextDecoration.underline,
          );
      }
    }
    if (node.type == 'footnote') {
      final text = node.attrs['text']?.toString() ?? '';
      return TextSpan(
        text: ' ※',
        style: style.copyWith(color: Theme.of(context).colorScheme.primary),
        recognizer: _tap(
          () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(UiCopy.text(context, 'Footnote')),
              content: SelectableText(text),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(UiCopy.text(context, 'Close')),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return TextSpan(
      text: node.type == 'hardBreak' ? '\n' : node.text ?? node.plainText,
      style: style,
      recognizer: link == null ? null : _tap(() => _link(link!)),
    );
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final language = widget.language?.split('-').first;
    final span = TextSpan(
      style: widget.style,
      locale: language == null || language.isEmpty ? null : Locale(language),
      children: widget.nodes.map(_span).toList(),
    );
    final interactive = widget.nodes.any(
      (node) =>
          node.type == 'footnote' ||
          node.marks.any((mark) => mark['type'] == 'link'),
    );
    if (interactive) {
      return SelectionArea(
        child: Text.rich(span, textDirection: widget.direction),
      );
    }
    return SelectableText.rich(span, textDirection: widget.direction);
  }
}
