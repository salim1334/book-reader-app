import 'package:book_store/data/remote/book_remote_source.dart';
import 'package:book_store/data/remote/models/remote_book.dart';

/// Owns catalog refreshes. Concurrent requests share one refresh.
class CatalogSyncService {
  CatalogSyncService(
    this._source,
    this._save, {
    this.onRefreshStarted,
    this.onRefreshCompleted,
  });
  final BookRemoteSource _source;
  final Future<void> Function(List<RemoteBook>) _save;
  final void Function()? onRefreshStarted;
  final Future<void> Function(bool succeeded)? onRefreshCompleted;
  Future<void>? _refresh;

  Future<void> refresh() {
    final running = _refresh;
    if (running != null) return running;
    final task = _refreshCatalog();
    _refresh = task;
    return task.whenComplete(() {
      if (identical(_refresh, task)) _refresh = null;
    });
  }

  Future<void> _refreshCatalog() async {
    onRefreshStarted?.call();
    var succeeded = false;
    try {
      await for (final books in _source.fetchBookPages()) {
        // Fetch details on demand; commit summaries one page at a time.
        await _save(books);
      }
      succeeded = true;
    } finally {
      await onRefreshCompleted?.call(succeeded);
    }
  }
}
