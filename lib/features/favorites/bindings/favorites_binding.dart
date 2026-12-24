import 'package:book_store/features/favorites/controllers/favorites_controller.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:get/get.dart';

class FavoritesBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => FavoritesController(Get.find<BookRepository>()));
  }
}
