import 'dart:io';

import 'package:path/path.dart' as p;

/// Removes files after the download owner has stopped and drained transfers.
class AssetCleanupService {
  AssetCleanupService(this._documentsDirectory);
  final Future<Directory> Function() _documentsDirectory;

  static String segment(String value) {
    if (value.isEmpty ||
        value == '.' ||
        value == '..' ||
        value.contains('/') ||
        value.contains(r'\') ||
        value.contains(':')) {
      throw ArgumentError.value(value, 'path segment');
    }
    return value;
  }

  Future<Directory> _root() async =>
      Directory(p.join((await _documentsDirectory()).path, 'downloads'));

  Future<void> _removeDirectory(Directory directory) async {
    try {
      if (await FileSystemEntity.type(directory.path, followLinks: false) ==
          FileSystemEntityType.directory) {
        await directory.delete(recursive: true);
      }
    } on FileSystemException {
      // A concurrent cleanup can remove the directory after it was checked.
      if (await FileSystemEntity.type(directory.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        rethrow;
      }
    }
  }

  Future<List<Directory>> _listDirectories(Directory directory) async {
    try {
      if (!await directory.exists()) return const [];
      final entries = await directory.list(followLinks: false).toList();
      return entries.whereType<Directory>().toList();
    } on FileSystemException {
      // Treat only a vanished directory as an empty listing. Surface permission
      // and I/O errors so cleanup failures remain visible to the caller.
      if (await FileSystemEntity.type(directory.path, followLinks: false) ==
          FileSystemEntityType.notFound) {
        return const [];
      }
      rethrow;
    }
  }

  Future<void> deleteAsset(String path) async {
    for (final suffix in ['', '.meta', '.part', '.part.meta']) {
      final file = File('$path$suffix');
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> deletePartial(String path) async {
    for (final suffix in ['.part', '.part.meta']) {
      final file = File('$path$suffix');
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> deleteBook(String bookId) async {
    segment(bookId);
    final root = await _root();
    for (final type in await _listDirectories(root)) {
      await _removeDirectory(Directory(p.join(type.path, bookId)));
    }
  }

  Future<void> deleteBookPartials(String bookId, {String? chapterId}) async {
    segment(bookId);
    if (chapterId != null) segment(chapterId);
    final root = await _root();
    if (!await root.exists()) return;
    await for (final type in root.list(followLinks: false)) {
      if (type is! Directory) continue;
      final folder = Directory(p.joinAll([type.path, bookId, ?chapterId]));
      if (!await folder.exists()) continue;
      await for (final file in folder.list(
        recursive: true,
        followLinks: false,
      )) {
        if (file is File &&
            (file.path.endsWith('.part') || file.path.endsWith('.part.meta'))) {
          await file.delete();
        }
      }
    }
  }

  Future<void> deleteChapter(String chapterId) async {
    segment(chapterId);
    final root = await _root();
    for (final type in await _listDirectories(root)) {
      for (final book in await _listDirectories(type)) {
        await _removeDirectory(Directory(p.join(book.path, chapterId)));
      }
    }
  }

  Future<void> clear() async => _removeDirectory(await _root());
}
