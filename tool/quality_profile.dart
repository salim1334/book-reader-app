// Isolated Android profiling entry point. See docs/quality-checks.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:book_store/core/theme/app_theme.dart';
import 'package:book_store/data/local/daos/book_dao.dart';
import 'package:book_store/data/local/database_schema.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/data/remote/book_remote_source.dart';
import 'package:book_store/data/remote/chapter_remote_source.dart';
import 'package:book_store/data/remote/download_manager.dart';
import 'package:book_store/data/remote/sync_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:book_store/data/repositories/settings_repository.dart';
import 'package:book_store/features/catalog/application/catalog_service.dart';
import 'package:book_store/features/library/screens/library_screen.dart';
import 'package:book_store/features/reader/screens/pdf_reader_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:pdfx/pdfx.dart';
import 'package:sqflite/sqflite.dart';

class _FixtureSettings extends SettingsRepository {
  @override
  // The fixture never opens or changes the user's settings database.
  // ignore: must_call_super
  Future<void> onInit() async {}
}

class _MeasuredRepository extends BookRepository {
  int pages = 0, stats = 0, categories = 0;
  @override
  Future<List<LocalBook>> getBooksPage({
    String? after,
    String? query,
    LocalBookType? type,
    String? category,
    bool downloadedOnly = false,
    int limit = 40,
  }) {
    pages++;
    return super.getBooksPage(
      after: after,
      query: query,
      type: type,
      category: category,
      downloadedOnly: downloadedOnly,
      limit: limit,
    );
  }

  @override
  Future<Map<String, ({bool downloaded, double progress, bool favorite})>>
  getCatalogStats({Set<String>? ids}) {
    stats++;
    return super.getCatalogStats(ids: ids);
  }

  @override
  Future<List<String?>> getCatalogCategories() {
    categories++;
    return super.getCatalogCategories();
  }
}

// GetX must be able to find a sync object without starting background work.
class _IdleSync extends SyncManager {
  _IdleSync()
    : super(BookRemoteSource(), ChapterRemoteSource(), DownloadManager());
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  // ignore: must_call_super
  void onClose() {}
}

final _frames = <FrameTiming>[];
void _recordFrames(List<FrameTiming> timings) => _frames.addAll(timings);
void _report(String name, Map<String, Object?> data) {
  debugPrint('QUALITY ${jsonEncode({'measurement': name, ...data})}');
}

Future<void> main() async {
  if (!const bool.fromEnvironment('QUALITY_PROFILE')) {
    throw StateError('Pass --dart-define=QUALITY_PROFILE=true');
  }
  final startup = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsBinding.instance.addTimingsCallback(_recordFrames);
  final dir = await Directory.systemTemp.createTemp('book-quality-');
  final db = await openDatabase(inMemoryDatabasePath, singleInstance: false);
  await DatabaseSchema().create(db, 17);
  final repository = _MeasuredRepository();
  await repository.init(dao: BookDao(db));
  Get.put<BookRepository>(repository, permanent: true);
  final sync = Get.put<SyncManager>(_IdleSync(), permanent: true);
  final settings = Get.put<SettingsRepository>(
    _FixtureSettings(),
    permanent: true,
  );
  Get.put(CatalogService(repository, sync, settings), permanent: true);
  Get.put(DownloadManager(), permanent: true);
  runApp(
    GetMaterialApp(
      theme: AppTheme.lightTheme,
      home: _Probe(
        db: db,
        repository: repository,
        directory: dir,
        startup: startup,
      ),
    ),
  );
}

class _Probe extends StatefulWidget {
  const _Probe({
    required this.db,
    required this.repository,
    required this.directory,
    required this.startup,
  });
  final Database db;
  final _MeasuredRepository repository;
  final Directory directory;
  final Stopwatch startup;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int count = 0;
  final _covers = <String>[];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  Future<void> _seed(int start, int end) async {
    for (var i = start; i < end; i += 1000) {
      final batch = widget.db.batch();
      for (var n = i; n < min(i + 1000, end); n++) {
        final id = n.toString().padLeft(5, '0');
        batch.insert('local_books', {
          'id': id,
          'title': 'Book $id',
          'book_type': 'TEXT',
          'version': 1,
          'category_name': n.isEven ? 'Fiqh' : 'Hadith',
          'cover_url': _covers[n % _covers.length],
        });
      }
      await batch.commit(noResult: true);
    }
  }

  Future<void> _prepareCovers() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final images = manifest
        .listAssets()
        .where(
          (path) =>
              path.startsWith('assets/data/bundled_books/') &&
              path.endsWith('.jpg'),
        )
        .take(32);
    for (final asset in images) {
      final data = await rootBundle.load(asset);
      final file = File('${widget.directory.path}/cover-${_covers.length}.jpg');
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      _covers.add(file.path);
    }
    if (_covers.isEmpty) throw StateError('No fixture images found');
  }

  Element? _find(bool Function(Element) matches) {
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      if (matches(e)) {
        found = e;
        return;
      }
      e.visitChildElements(visit);
    }

    final root = WidgetsBinding.instance.rootElement;
    if (root != null) visit(root);
    return found;
  }

  Future<void> _waitFor(bool Function(Element) matches) async {
    for (var i = 0; i < 200; i++) {
      if (_find(matches) != null) return;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    throw TimeoutException('Fixture UI did not appear');
  }

  Future<void> _measure(String name, Future<void> Function() action) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    _frames.clear();
    final timer = Stopwatch()..start();
    await action();
    timer.stop();
    await Future<void>.delayed(const Duration(seconds: 2));
    final builds = _frames.map((f) => f.buildDuration.inMicroseconds).toList()
      ..sort();
    final rasters = _frames.map((f) => f.rasterDuration.inMicroseconds).toList()
      ..sort();
    int p95(List<int> values) =>
        values.isEmpty ? 0 : values[((values.length - 1) * .95).round()];
    _report(name, {
      'elapsed_ms': timer.elapsedMilliseconds,
      'frames': builds.length,
      'build_p95_us': p95(builds),
      'raster_p95_us': p95(rasters),
      'build_p50_us': builds.isEmpty ? 0 : builds[builds.length ~/ 2],
      'raster_p50_us': rasters.isEmpty ? 0 : rasters[rasters.length ~/ 2],
      'build_over_16_7ms': builds.where((v) => v > 16667).length,
      'raster_over_16_7ms': rasters.where((v) => v > 16667).length,
      'rss_bytes': ProcessInfo.currentRss,
      'peak_rss_bytes': ProcessInfo.maxRss,
      'image_cache_bytes': PaintingBinding.instance.imageCache.currentSizeBytes,
      'page_calls': widget.repository.pages,
      'stats_calls': widget.repository.stats,
      'category_calls': widget.repository.categories,
    });
  }

  Future<void> _run() async {
    try {
      await _prepareCovers();
      await _seed(0, 1000);
      setState(() => count = 1000);
      await _waitFor(
        (e) => e.widget is Text && (e.widget as Text).data == 'Book 00000',
      );
      widget.startup.stop();
      _report('fixture_start_to_first_book', {
        'ms': widget.startup.elapsedMilliseconds,
      });
      await _scroll('catalog_1000');
      await _seed(1000, 10000);
      setState(() => count = 10000);
      await WidgetsBinding.instance.endOfFrame;
      await _waitFor(
        (e) => e.widget is Text && (e.widget as Text).data == 'Book 00000',
      );
      await _scroll('catalog_10000');
      final pdf = await _writePdf(widget.directory);
      await widget.db.insert('local_books', {
        'id': 'fixture-pdf',
        'title': 'PDF fixture',
        'book_type': 'PDF',
        'version': 1,
      });
      await _measure('pdf_open', () async {
        Get.to(
          () => PdfReaderScreen(
            bookId: 'fixture-pdf',
            pdfPath: pdf.path,
            initialPage: 12,
          ),
        );
        await _waitFor((e) => e.widget is PdfViewPinch);
      });
      Get.back<void>();
      await _measure('download_50_mib_loopback', _download);
      _report('finished', {});
    } catch (error) {
      _report('failed', {'type': error.runtimeType.toString()});
    } finally {
      if (mounted) {
        setState(() => count = -1);
        await WidgetsBinding.instance.endOfFrame;
      }
      await widget.db.close();
      await widget.directory.delete(recursive: true);
      WidgetsBinding.instance.removeTimingsCallback(_recordFrames);
    }
  }

  @override
  Widget build(BuildContext context) => count > 0
      ? LibraryScreen(key: ValueKey(count))
      : Scaffold(
          body: Center(
            child: Text(
              count < 0
                  ? 'Profile complete. See QUALITY log entries.'
                  : 'Preparing fixture…',
            ),
          ),
        );

  Future<void> _scroll(String name) => _measure(name, () async {
    final element =
        _find(
              (e) =>
                  e is StatefulElement &&
                  e.state is ScrollableState &&
                  (e.state as ScrollableState).position.axis == Axis.vertical,
            )
            as StatefulElement?;
    if (element == null) throw StateError('No vertical list');
    final position = (element.state as ScrollableState).position;
    for (var i = 0; i < 12; i++) {
      await position.animateTo(
        min(position.maxScrollExtent, position.pixels + 800),
        duration: const Duration(milliseconds: 350),
        curve: Curves.linear,
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  });

  Future<void> _download() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    const size = 50 * 1024 * 1024;
    final chunk = List<int>.filled(65536, 7);
    server.listen((request) async {
      request.response.contentLength = size;
      request.response.headers.set('etag', '"fixture-v1"');
      if (request.method != 'HEAD') {
        for (var i = 0; i < size ~/ chunk.length; i++) {
          request.response.add(chunk);
          await request.response.flush();
        }
      }
      await request.response.close();
    });
    final dio = Dio();
    try {
      final manager = DownloadManager(
        dio: dio,
        documentsDirectory: () async => widget.directory,
      );
      final path = await manager.downloadAsset(
        assetType: 'audio',
        bookId: 'fixture',
        chapterId: 'part',
        remotePath: 'http://127.0.0.1:${server.port}/fixture.bin',
      );
      if (await File(path).length() != size)
        throw StateError('Unexpected size');
    } finally {
      dio.close(force: true);
      await server.close(force: true);
    }
  }
}

Future<File> _writePdf(Directory dir) async {
  const pages = 100;
  const content = 'BT /F1 24 Tf 50 700 Td (Fixture) Tj ET';
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count $pages /Kids [${List.generate(pages, (i) => '${i + 5} 0 R').join(' ')}] >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Length ${content.length} >>\nstream\n$content\nendstream',
    for (var i = 0; i < pages; i++)
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 3 0 R >> >> /Contents 4 0 R >>',
  ];
  final buffer = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(buffer.length);
    buffer.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xref = buffer.length;
  buffer.write('xref\n0 ${offsets.length}\n0000000000 65535 f \n');
  for (final offset in offsets.skip(1)) {
    buffer.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  buffer.write(
    'trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
  );
  return File(
    '${dir.path}/fixture.pdf',
  ).writeAsString(buffer.toString(), encoding: ascii);
}
