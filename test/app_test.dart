import 'package:book_store/features/splash/controllers/splash_controller.dart';
import 'package:book_store/app.dart';
import 'package:book_store/core/services/audio_player_service.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'helpers/mocks.dart';
import 'helpers/test_setup.dart';

class _TestSplash extends SplashController {
  @override
  // Avoid starting platform database initialization in this widget smoke test.
  // ignore: must_call_super
  Future<void> onReady() async {}
}

void main() {
  setupTestBinding();

  testWidgets('App widget builds', (tester) async {
    final settings = MockSettingsRepository();
    when(() => settings.locale).thenReturn(const Locale('en').obs);
    when(() => settings.themeMode).thenReturn(ThemeMode.system.obs);
    when(() => settings.hasSeenOnboarding()).thenAnswer((_) async => true);
    Get.put<SettingsRepository>(settings, permanent: true);
    Get.put<AudioPlayerService>(FakeAudioPlayerService(), permanent: true);

    Get.put<SplashController>(_TestSplash(), permanent: true);
    await tester.pumpWidget(const App());

    expect(find.byType(GetMaterialApp), findsOneWidget);
  });
}
