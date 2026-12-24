import 'package:flutter/foundation.dart';

abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000/api/',
  );

  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'Production',
  );

  static bool get isDev => appEnv.toLowerCase() == 'development';

  static void validate() {
    final uri = Uri.tryParse(apiBaseUrl);
    if (kReleaseMode &&
        (!const bool.hasEnvironment('API_BASE_URL') ||
            uri == null ||
            uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.host == 'localhost' ||
            uri.host == '::1' ||
            uri.host.startsWith('127.') ||
            uri.hasQuery ||
            uri.hasFragment ||
            uri.userInfo.isNotEmpty)) {
      throw StateError('Release builds require a valid HTTPS API_BASE_URL.');
    }
    if (kDebugMode && !const bool.hasEnvironment('API_BASE_URL')) {
      debugPrint(
        'AppConfig: API_BASE_URL is still the placeholder. Pass --dart-define=API_BASE_URL=... when building.',
      );
    }
  }
}
