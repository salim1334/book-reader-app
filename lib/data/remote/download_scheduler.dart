import 'dart:async';
import 'dart:collection';
import 'package:dio/dio.dart';

/// Limits simultaneous transfers and removes cancelled waiters.
class DownloadScheduler {
  DownloadScheduler(this.limit);
  final int limit;
  int _active = 0;
  final _waiting = Queue<Completer<void>>();

  Future<void> acquire(CancelToken token) {
    if (token.isCancelled) return Future.error(token.cancelError!);
    if (_active < limit) {
      _active++;
      return Future.value();
    }
    final waiter = Completer<void>();
    _waiting.add(waiter);
    token.whenCancel.then((error) {
      if (_waiting.remove(waiter)) waiter.completeError(error);
    });
    return waiter.future;
  }

  void release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeFirst().complete();
    } else {
      _active--;
    }
  }
}
