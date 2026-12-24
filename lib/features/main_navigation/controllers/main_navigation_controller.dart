import 'package:get/get.dart';
import 'package:book_store/features/main_navigation/models/main_navigation.dart';

class MainNavigationController extends GetxController {
  final selectedIndex = 0.obs;
  @override
  void onInit() {
    super.onInit();
    final initialTab = Get.arguments;
    if (initialTab is MainTab) {
      selectedIndex.value = initialTab.index;
    } else if (initialTab is int && initialTab >= 0 && initialTab < MainTab.values.length) {
      selectedIndex.value = initialTab;
    }
  }

  void changeTab(MainTab tab) {
    selectedIndex.value = tab.index;
  }
}
