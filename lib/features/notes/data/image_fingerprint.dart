import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

String _hashBytes(Uint8List bytes) => sha256.convert(bytes).toString();

Future<String> _hashFile(String path) async =>
    (await sha256.bind(File(path).openRead()).first).toString();

Future<List<String>> _hashFiles(List<String> paths) async => [
  for (final path in paths) await _hashFile(path),
];

/// Hash the displayed image, not its path or page number.
Future<String> imageFingerprint(String path) async {
  if (path.startsWith('assets/')) {
    final data = await rootBundle.load(path);
    return compute(
      _hashBytes,
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }
  return compute(_hashFile, path);
}

/// Scan downloaded pages in one isolate when a revision needs matching.
Future<List<String>> imageFingerprints(List<String> paths) async {
  final files = [
    for (final path in paths)
      if (!path.startsWith('assets/')) path,
  ];
  final fileHashes = files.isEmpty
      ? <String>[]
      : await compute(_hashFiles, files);
  var fileIndex = 0;
  return [
    for (final path in paths)
      if (path.startsWith('assets/'))
        await imageFingerprint(path)
      else
        fileHashes[fileIndex++],
  ];
}
