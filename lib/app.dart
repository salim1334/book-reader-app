import 'package:book_store/core/constants/app_texts.dart';
import 'package:book_store/core/theme/app_theme.dart';
import 'package:book_store/l10n/copy_localizations.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/routes/app_pages.dart';
import 'package:book_store/features/home/controllers/home_controller.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<SettingsRepository>();
    return Obx(() {
      return GetMaterialApp(
        title: AppTexts.appWindowTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: settings.themeMode.value,
        locale: settings.locale.value,
        supportedLocales: const [Locale('am'), Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          CopyLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        initialRoute: Routes.splash,
        getPages: AppPages.pages,
        navigatorObservers: [HomeRouteObserver()],
      );
    });
  }
}

class HomeRouteObserver extends NavigatorObserver {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _maybeRefresh(previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _maybeRefresh(previousRoute);
  }

  void _maybeRefresh(Route<dynamic>? route) {
    final name = route?.settings.name;
    if ((name == Routes.main || name == Routes.home) &&
        Get.isRegistered<HomeController>()) {
      Get.find<HomeController>().refreshContinueReading();
    }
  }
}
