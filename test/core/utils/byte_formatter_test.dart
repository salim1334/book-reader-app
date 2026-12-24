import 'package:book_store/core/utils/byte_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats byte counts with readable binary units', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1024), '1.0 KB');
    expect(formatBytes((14.5 * 1024 * 1024).round()), '14.5 MB');
    expect(formatBytes(1024 * 1024 * 1024), '1.0 GB');
  });
}
