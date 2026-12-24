import 'dart:developer' as developer;

/// Logs stable event names and error types without payloads or file paths.
abstract final class AppLog {
  static void error(String event, Object error) {
    developer.log(
      'event=$event type=${error.runtimeType}',
      name: 'book_store',
      level: 900,
    );
  }
}
