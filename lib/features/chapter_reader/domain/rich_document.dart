/// Reads the versioned, allowlisted document contract. Unknown versions use
/// the page's plain text fallback rather than guessing at their structure.
class RichNode {
  const RichNode(this.type, this.attrs, this.text, this.marks, this.children);
  final String type;
  final Map<String, dynamic> attrs;
  final String? text;
  final List<Map<String, dynamic>> marks;
  final List<RichNode> children;

  String get plainText {
    if (type == 'text') return text ?? '';
    if (type == 'hardBreak') return '\n';
    if (type == 'image') return attrs['alt']?.toString() ?? '';
    if (type == 'footnote') return '[${attrs['text'] ?? ''}]';
    return children
        .map((c) => c.plainText)
        .join(
          const {'paragraph', 'heading', 'codeBlock'}.contains(type)
              ? ''
              : '\n',
        );
  }

  Iterable<RichNode> get descendants sync* {
    for (final child in children) {
      yield child;
      yield* child.descendants;
    }
  }
}

RichNode? parseRichDocument(Map<String, dynamic>? envelope) {
  if (envelope == null || envelope['schemaVersion'] != 1) return null;
  var count = 0;
  RichNode? parse(dynamic raw, int depth) {
    if (raw is! Map || depth > 16 || ++count > 5000 || raw['type'] is! String) {
      return null;
    }
    final children = <RichNode>[];
    final content = raw['content'];
    if (content != null && content is! List) return null;
    if (content is List) {
      for (final item in content) {
        final child = parse(item, depth + 1);
        if (child == null) return null;
        children.add(child);
      }
    }
    final attrs = raw['attrs'];
    final marks = raw['marks'];
    return RichNode(
      raw['type'] as String,
      attrs is Map ? Map<String, dynamic>.from(attrs) : const {},
      raw['text'] is String ? raw['text'] as String : null,
      marks is List
          ? [
              for (final mark in marks)
                if (mark is Map) Map<String, dynamic>.from(mark),
            ]
          : const [],
      children,
    );
  }

  final doc = parse(envelope['doc'], 0);
  return doc?.type == 'doc' ? doc : null;
}

Iterable<String> managedImageSources(Map<String, dynamic>? document) sync* {
  final root = parseRichDocument(document);
  if (root == null) return;
  for (final node in root.descendants) {
    final src = node.attrs['src'];
    if (node.type == 'image' &&
        src is String &&
        RegExp(r'^/api/text-assets/[a-zA-Z0-9_-]+$').hasMatch(src)) {
      yield src;
    }
  }
}
