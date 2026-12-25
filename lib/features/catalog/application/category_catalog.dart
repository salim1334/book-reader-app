import 'package:book_store/data/local/database_helper.dart';
import 'package:book_store/data/remote/api_client.dart';
import 'package:book_store/features/catalog/domain/book_category.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

/// Owns the complete category snapshot, independent of books and downloads.
class CategoryCatalog extends GetxService {
  final categories = <String, BookCategory>{}.obs;
  Future<void>? _refresh;
  String? _etag;

  Future<CategoryCatalog> init() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'book_categories',
      orderBy: 'is_system DESC, sort_order ASC, id ASC',
    );
    final cached = rows.map(BookCategory.fromDb).toList();
    _setSnapshot(cached);
    final state = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: ['category_etag'],
    );
    _etag = state.isEmpty ? null : state.first['value'] as String?;
    return this;
  }

  void _setSnapshot(List<BookCategory> items) {
    // Built-ins are always available, even with an incomplete old cache.
    final byId = {for (final item in items) item.id: item};
    for (final item in BuiltInCategories.items) {
      byId[item.id] = item;
    }
    final ordered = byId.values.toList()
      ..sort((a, b) {
        final system = (b.isSystem ? 1 : 0).compareTo(a.isSystem ? 1 : 0);
        if (system != 0) return system;
        final order = a.sortOrder.compareTo(b.sortOrder);
        return order != 0 ? order : a.id.compareTo(b.id);
      });
    categories.assignAll({for (final item in ordered) item.id: item});
  }

  Future<void> refresh() {
    final running = _refresh;
    if (running != null) return running;
    final task = _fetch();
    _refresh = task;
    return task.whenComplete(() {
      if (identical(_refresh, task)) _refresh = null;
    });
  }

  Future<void> _fetch() async {
    final response = await ApiClient.instance.dio.get<dynamic>(
      'catalog/categories',
      options: Options(
        receiveTimeout: const Duration(seconds: 20),
        headers: {if (_etag != null) 'If-None-Match': _etag},
        validateStatus: (status) => status == 200 || status == 304,
      ),
    );
    if (response.statusCode == 304) return;
    final body = response.data;
    if (body is! Map || body['items'] is! List) {
      throw const FormatException('Invalid category snapshot');
    }
    final items = (body['items'] as List)
        .map(
          (item) =>
              BookCategory.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
    final ids = items.map((item) => item.id).toSet();
    if (ids.length != items.length ||
        BuiltInCategories.items.any(
          (builtIn) =>
              !items.any((item) => item.id == builtIn.id && item.isSystem),
        )) {
      throw const FormatException('Incomplete category snapshot');
    }
    final etag = response.headers.value('etag');
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      await txn.delete('book_categories');
      final batch = txn.batch();
      for (final item in items) {
        batch.insert('book_categories', item.toDb());
      }
      await batch.commit(noResult: true);
      await txn.delete(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['category_etag'],
      );
      if (etag != null) {
        await txn.insert('app_settings', {
          'key': 'category_etag',
          'value': etag,
        });
      }
    });
    _etag = etag;
    _setSnapshot(items);
  }

  String? labelFor(String? id, String languageCode) {
    final snapshot = categories.value;
    return id == null ? null : snapshot[id]?.label(languageCode);
  }
}
