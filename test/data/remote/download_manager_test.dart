import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:book_store/core/exceptions/storage_exceptions.dart';
import 'package:book_store/data/remote/download_manager.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late HttpServer server;
  late Dio dio;
  late DownloadManager manager;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('download-manager-');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    dio = Dio();
    manager = DownloadManager(dio: dio, documentsDirectory: () async => root);
  });

  tearDown(() async {
    dio.close(force: true);
    await server.close(force: true);
    await root.delete(recursive: true);
  });

  String url(String name) => 'http://127.0.0.1:${server.port}/$name';

  test(
    'resumes a 50 MB transfer from the interrupted 25 MB offset',
    () async {
      const total = 50 * 1024 * 1024;
      const half = total ~/ 2;
      final chunk = List<int>.filled(64 * 1024, 42);
      final ranges = <String?>[];
      final interrupted = Completer<void>();
      final cancel = CancelToken();
      server.listen((request) async {
        final response = request.response;
        response.headers.set('etag', '"v1"');
        if (request.method == 'HEAD') {
          response.contentLength = total;
          await response.close();
          return;
        }
        final range = request.headers.value('range');
        ranges.add(range);
        if (ranges.length == 1) {
          response.contentLength = total;
          for (var i = 0; i < half ~/ chunk.length; i++) {
            response.add(chunk);
          }
          await response.flush();
          await interrupted.future;
          try {
            await response.close();
          } catch (_) {
            /* Client canceled. */
          }
          return;
        }
        expect(range, 'bytes=$half-');
        expect(request.headers.value('if-range'), '"v1"');
        response.statusCode = HttpStatus.partialContent;
        response.headers.set(
          'content-range',
          'bytes $half-${total - 1}/$total',
        );
        response.contentLength = total - half;
        for (var i = 0; i < (total - half) ~/ chunk.length; i++) {
          response.add(chunk);
        }
        await response.close();
      });

      Future<String> download({
        void Function(int, int)? progress,
        CancelToken? token,
      }) => manager.downloadAsset(
        assetType: 'pdf',
        bookId: 'b',
        chapterId: 'v1',
        remotePath: url('book.pdf'),
        onProgress: progress,
        cancelToken: token,
      );
      await expectLater(
        download(
          token: cancel,
          progress: (received, _) {
            if (received >= half && !cancel.isCancelled) cancel.cancel('interrupted');
          },
        ),
        throwsA(anything),
      );
      interrupted.complete();
      final partial = File('${root.path}/downloads/pdf/b/v1/book.pdf.part');
      expect(await partial.length(), half);
      final progress = <(int, int)>[];
      final path = await download(
        progress: (received, total) => progress.add((received, total)),
      );
      expect(await File(path).length(), total);
      expect(ranges, [null, 'bytes=$half-']);
      expect(progress.first.$1, greaterThan(half));
      expect(progress.last, (total, total));
      expect(await partial.exists(), isFalse);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  for (final badRange in ['ignored', 'incorrect']) {
    test(
      'restarts safely when the server returns an $badRange range',
      () async {
        final content = utf8.encode('complete book data');
        final requests = <String?>[];
        final folder = Directory('${root.path}/downloads/pdf/b/v1');
        await folder.create(recursive: true);
        // Older app versions could leave an incomplete file at the final path.
        await File(
          '${folder.path}/book.pdf',
        ).writeAsBytes(content.take(5).toList());
        server.listen((request) async {
          final response = request.response;
          if (request.method == 'HEAD') {
            response.contentLength = content.length;
            await response.close();
            return;
          }
          final range = request.headers.value('range');
          requests.add(range);
          if (range != null && badRange == 'incorrect') {
            response.statusCode = HttpStatus.partialContent;
            response.headers.set(
              'content-range',
              'bytes 0-${content.length - 1}/${content.length}',
            );
          }
          response.add(content);
          await response.close();
        });
        final path = await manager.downloadAsset(
          assetType: 'pdf',
          bookId: 'b',
          chapterId: 'v1',
          remotePath: url('book.pdf'),
        );
        expect(requests, ['bytes=5-', null]);
        expect(await File(path).readAsBytes(), content);
      },
    );
  }

  test('discards a partial file when the remote validator changes', () async {
    final folder = Directory('${root.path}/downloads/pdf/b/v1');
    await folder.create(recursive: true);
    await File('${folder.path}/book.pdf.part').writeAsString('old');
    await File('${folder.path}/book.pdf.part.meta').writeAsString(
      jsonEncode({'url': url('book.pdf'), 'length': 8, 'validator': '"old"'}),
    );
    final ranges = <String?>[];
    server.listen((request) async {
      final response = request.response;
      response.headers.set('etag', '"new"');
      response.contentLength = 8;
      if (request.method != 'HEAD') {
        ranges.add(request.headers.value('range'));
        response.add(utf8.encode('new data'));
      }
      await response.close();
    });
    final path = await manager.downloadAsset(
      assetType: 'pdf',
      bookId: 'b',
      chapterId: 'v1',
      remotePath: url('book.pdf'),
    );
    expect(ranges, [null]);
    expect(await File(path).readAsString(), 'new data');
  });

  test('cleans partial files when the operating system reports a full disk', () async {
    const remotePathName = 'full-disk.bin';
    final folder = Directory('${root.path}/downloads/audio/b/c');
    await folder.create(recursive: true);
    final partial = File('${folder.path}/$remotePathName.part');
    await partial.writeAsString('partial');
    await File('${partial.path}.meta').writeAsString(
      jsonEncode({'url': url(remotePathName), 'length': 100}),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.method == 'HEAD') {
            handler.resolve(
              Response<void>(
                requestOptions: options,
                statusCode: HttpStatus.ok,
                headers: Headers.fromMap({'content-length': ['100']}),
              ),
            );
          } else {
            handler.reject(
              DioException(
                requestOptions: options,
                error: FileSystemException(
                  'write failed',
                  partial.path,
                  OSError('No space left on device', 112),
                ),
              ),
            );
          }
        },
      ),
    );

    await expectLater(
      manager.downloadAsset(
        assetType: 'audio',
        bookId: 'b',
        chapterId: 'c',
        remotePath: url(remotePathName),
      ),
      throwsA(isA<StorageFullException>()),
    );
    expect(await partial.exists(), isFalse);
    expect(await File('${partial.path}.meta').exists(), isFalse);
  });

  test('limits concurrent transfers across asset types to two', () async {
    final twoStarted = Completer<void>();
    final release = Completer<void>();
    var active = 0;
    var peak = 0;
    server.listen((request) async {
      final response = request.response;
      response.contentLength = 1;
      if (request.method == 'HEAD') {
        await response.close();
        return;
      }
      active++;
      if (active > peak) peak = active;
      if (active == 2 && !twoStarted.isCompleted) twoStarted.complete();
      await release.future;
      response.add([1]);
      await response.close();
      active--;
    });
    final downloads = [
      for (final type in ['pdf', 'audio', 'images', 'future-type'])
        manager.downloadAsset(
          assetType: type,
          bookId: 'b',
          chapterId: 'c',
          remotePath: url('$type.bin'),
        ),
    ];
    await twoStarted.future.timeout(const Duration(seconds: 10));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(peak, 2);
    release.complete();
    await Future.wait(downloads);
    expect(peak, 2);
  });

  test('deletes all asset types for one book only', () async {
    for (final type in ['pdf', 'audio', 'images', 'future-type']) {
      for (final book in ['b', 'other']) {
        final folder = Directory('${root.path}/downloads/$type/$book/chapter');
        await folder.create(recursive: true);
        await File('${folder.path}/file.part').writeAsString('data');
      }
    }
    await manager.deleteBookAssets('b');
    for (final type in ['pdf', 'audio', 'images', 'future-type']) {
      expect(
        await Directory('${root.path}/downloads/$type/b').exists(),
        isFalse,
      );
      expect(
        await Directory('${root.path}/downloads/$type/other').exists(),
        isTrue,
      );
    }
    await expectLater(
      manager.deleteBookAssets('../other'),
      throwsArgumentError,
    );
  });

  test(
    'chapter cleanup is safe when its directories are already gone',
    () async {
      await manager.deleteChapterAssets('missing');

      final chapter = Directory('${root.path}/downloads/audio/b/c');
      await chapter.create(recursive: true);
      await File('${chapter.path}/audio.mp3').writeAsString('audio');

      await manager.deleteChapterAssets('c');
      await manager.deleteChapterAssets('c');
      expect(await chapter.exists(), isFalse);
    },
  );

  test(
    'deleting a book cancels its active transfer and removes partials',
    () async {
      final started = Completer<void>();
      final release = Completer<void>();
      server.listen((request) async {
        final response = request.response;
        response.contentLength = 2 * 1024 * 1024;
        if (request.method == 'HEAD') {
          await response.close();
          return;
        }
        response.add(List<int>.filled(1024 * 1024, 1));
        await response.flush();
        await release.future;
        try {
          await response.close();
        } catch (_) {
          /* Client canceled. */
        }
      });
      final transfer = manager.downloadAsset(
        assetType: 'audio',
        bookId: 'b',
        chapterId: 'c',
        remotePath: url('part.mp3'),
        onProgress: (received, _) {
          if (received > 0 && !started.isCompleted) started.complete();
        },
      );
      final canceled = expectLater(transfer, throwsA(isA<DioException>()));
      try {
        await started.future.timeout(const Duration(seconds: 10));
        await manager.deleteBookAssets('b');
        await canceled;
      } finally {
        release.complete();
      }
      expect(
        await Directory('${root.path}/downloads/audio/b').exists(),
        isFalse,
      );
    },
  );
}
