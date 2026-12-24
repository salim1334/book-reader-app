import 'package:flutter/foundation.dart';
import 'package:book_store/core/widgets/design/design_preview.dart';
import 'package:book_store/features/book_details/bindings/book_details_binding.dart';
import 'package:book_store/features/book_details/screens/book_details_screen.dart';
import 'package:book_store/features/chapter_reader/bindings/chapter_reader_binding.dart';
import 'package:book_store/features/chapter_reader/screens/chapter_reader_screen.dart';
import 'package:book_store/features/downloads/bindings/downloads_binding.dart';
import 'package:book_store/features/downloads/screens/downloads_screen.dart';
import 'package:book_store/features/favorites/bindings/favorites_binding.dart';
import 'package:book_store/features/favorites/screens/favorites_screen.dart';
import 'package:book_store/features/home/bindings/home_binding.dart';
import 'package:book_store/features/home/screens/home_screen.dart';
import 'package:book_store/features/home/screens/reading_history_screen.dart';
import 'package:book_store/features/main_navigation/bindings/main_navigation_binding.dart';
import 'package:book_store/features/main_navigation/screens/main_navigation_screen.dart';
import 'package:book_store/features/onboarding/bindings/onboarding_binding.dart';
import 'package:book_store/features/onboarding/screens/onboarding_screen.dart';
import 'package:book_store/features/search/bindings/search_binding.dart';
import 'package:book_store/features/search/screens/search_screen.dart';
import 'package:book_store/features/settings/bindings/settings_binding.dart';
import 'package:book_store/features/settings/screens/settings_screen.dart';
import 'package:book_store/features/splash/bindings/splash_binding.dart';
import 'package:book_store/features/splash/screens/splash_screen.dart';
import 'package:book_store/routes/app_routes.dart';
import 'package:book_store/features/reader/screens/pdf_reader_screen.dart';
import 'package:get/get.dart';
import 'package:book_store/core/widgets/app_shell.dart';

class AppPages {
  AppPages._();

  static final List<GetPage> pages = [
    GetPage(
      name: Routes.readingHistory,
      page: () => const AppShell(child: ReadingHistoryScreen()),
    ),
    if (kDebugMode)
      GetPage(name: Routes.designPreview, page: () => const DesignPreview()),
    GetPage(
      name: Routes.splash,
      page: () => const SplashScreen(),
      binding: SplashBinding(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: Routes.onboarding,
      page: () => const OnboardingScreen(),
      binding: OnboardingBinding(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: Routes.main,
      page: () => const MainNavigationScreen(),
      binding: MainNavigationBinding(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: Routes.home,
      page: () => const AppShell(child: HomeScreen()),
      binding: HomeBinding(),
    ),
    GetPage(
      name: Routes.bookDetails,
      page: () =>
          const AppShell(readerPlayer: true, child: BookDetailsScreen()),
      binding: BookDetailsBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: Routes.chapterReader,
      page: () =>
          const AppShell(readerPlayer: true, child: ChapterReaderScreen()),
      binding: ChapterReaderBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: Routes.pdfReader,
      page: () {
        final args = Get.arguments as PdfReaderArgs;
        return AppShell(
          readerPlayer: true,
          child: PdfReaderScreen(
            bookId: args.bookId,
            pdfPath: args.pdfPath,
            initialPage: args.initialPage,
          ),
        );
      },
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: Routes.downloads,
      page: () => const AppShell(child: DownloadsScreen()),
      binding: DownloadsBinding(),
    ),
    GetPage(
      name: Routes.favorites,
      page: () => const AppShell(child: FavoritesScreen()),
      binding: FavoritesBinding(),
    ),
    GetPage(
      name: Routes.settings,
      page: () => const AppShell(child: SettingsScreen()),
      binding: SettingsBinding(),
    ),
    GetPage(
      name: Routes.search,
      page: () => const AppShell(child: SearchScreen()),
      binding: SearchBinding(),
      transition: Transition.rightToLeft,
    ),
  ];
}
