import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Resolves stored image paths against the current app documents directory.
/// Android can change that directory after an install or restore.
class LocalImagePageResolver {
  Future<Directory>? _documents;

  Future<({List<String> paths, bool complete})> resolve(
    List<Map<String, Object?>> rows,
  ) async {
    // sqflite query results are read only. Sort a copy.
    final ordered = List<Map<String, Object?>>.of(rows)
      ..sort((a, b) {
        final order = ((a['sort_order'] as num?)?.toInt() ?? 0).compareTo(
          (b['sort_order'] as num?)?.toInt() ?? 0,
        );
        return order != 0
            ? order
            : ((a['id'] as num?)?.toInt() ?? 0).compareTo(
                (b['id'] as num?)?.toInt() ?? 0,
              );
      });
    final paths = <String>[];
    for (var start = 0; start < ordered.length; start += 32) {
      final batch = await Future.wait(
        ordered
            .skip(start)
            .take(32)
            .map((row) => _resolvePath(row['file_path'])),
      );
      paths.addAll(batch.whereType<String>());
    }
    return (
      paths: paths,
      complete: ordered.isNotEmpty && paths.length == ordered.length,
    );
  }

  Future<String?> _resolvePath(Object? value) async {
    if (value is! String || value.trim().isEmpty) return null;
    var path = value.trim().replaceAll('\\', '/');
    const bundledPrefix = 'assets/data/bundled_books/';
    final assetIndex = path.indexOf(bundledPrefix);
    if (assetIndex >= 0) return path.substring(assetIndex);
    if (path.startsWith('assets/')) return path;
    if (path.startsWith('file:')) {
      final uri = Uri.tryParse(path);
      if (uri == null) return null;
      try {
        path = uri.toFilePath();
      } on UnsupportedError {
        return null;
      } on FormatException {
        return null;
      }
    } else if (path.startsWith('http:') || path.startsWith('https:')) {
      return null;
    }
    if (await _isFile(path)) return path;

    final normalized = path.replaceAll('\\', '/');
    final marker = normalized.indexOf('downloads/');
    if (marker < 0) return null;
    final segments = normalized.substring(marker).split('/');
    if (segments.any((s) => s.isEmpty || s == '.' || s == '..')) return null;
    try {
      final root = await (_documents ??= getApplicationDocumentsDirectory());
      final relocated = p.joinAll([root.path, ...segments]);
      return await _isFile(relocated) ? relocated : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _isFile(String path) async {
    try {
      return await File(path).length() > 0;
    } on FileSystemException {
      return false;
    }
  }
}
