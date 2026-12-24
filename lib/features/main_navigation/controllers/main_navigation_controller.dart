import 'package:get/get.dart';

class MainNavigationController extends GetxController {
  final selectedIndex = 0.obs;
  @override
  void onInit() {
    super.onInit();
    final initialTab = Get.arguments;
    if (initialTab is int && initialTab >= 0 && initialTab < 5) {
      selectedIndex.value = initialTab;
    }
  }

  void changeTab(int index) async {
    // ignore if the selected index is the same as the current index
    if (selectedIndex.value == index) return;
    
    // if (index == 1) {
    //   favoritesController.load();
    // }
    selectedIndex.value = index;
  }
}
