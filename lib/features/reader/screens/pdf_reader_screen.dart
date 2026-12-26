import 'package:book_store/core/logging/app_log.dart';
import 'dart:async';
import 'dart:io';

import 'package:book_store/core/models/audio_queue.dart';
import 'package:book_store/data/local/models/book_local_models.dart';
import 'package:book_store/features/notes/data/note_reconciler.dart';
import 'package:book_store/features/notes/domain/note_anchors.dart';
import 'package:book_store/features/notes/presentation/note_button.dart';
import 'package:book_store/features/notes/presentation/notes_scope.dart';
import 'package:book_store/core/localization/ui_copy.dart';
import 'package:book_store/core/widgets/design/feature_empty_state.dart';
import 'package:book_store/core/utils/reader_audio_tracks.dart';
import 'package:book_store/core/services/notification_service.dart';
import 'package:book_store/core/widgets/reader_audio_parts.dart';
import 'package:book_store/core/widgets/app_shell.dart';
import 'package:book_store/data/remote/download_manager.dart';
import 'package:book_store/data/repositories/book_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:pdfx/pdfx.dart';

class PdfReaderArgs {
  const PdfReaderArgs({
    required this.bookId,
    required this.pdfPath,
    this.initialPage = 1,
  });

  final String bookId;
  final String pdfPath;
  final int initialPage;
}

class PdfReaderScreen extends StatefulWidget {
  const PdfReaderScreen({
    super.key,
    required this.bookId,
    required this.pdfPath,
    this.initialPage = 1,
  });

  final String bookId;
  final String pdfPath;
  final int initialPage;

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen>
    with WidgetsBindingObserver {
  final _repository = Get.find<BookRepository>();
  final _cancelToken = CancelToken();
  PdfControllerPinch? _controller;
  PdfDocument? _document;
  List<AudioTrack> _tracks = const [];
  String? _title;
  int? _revision;
  LocalBook? _book;
  Future<void> _writes = Future<void>.value();
  late int _page = widget.initialPage < 1 ? 1 : widget.initialPage;
  String? _error;
  bool _immersive = false;

  void _toggleImmersive() {
    setState(() => _immersive = !_immersive);
    unawaited(_immersive
        ? SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)
        : SystemChrome.setEnabledSystemUIMode(
            SystemUiMode.edgeToEdge, overlays: SystemUiOverlay.values));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (Get.isRegistered<NotificationService>()) {
      unawaited(
        Get.find<NotificationService>().cancelGroupedNotificationsForBook(
          widget.bookId,
        ),
      );
    }
    unawaited(_open());
    unawaited(_loadAudio());
  }

  Future<void> _loadAudio() async {
    try {
      final parts = await _repository.getPdfAudioParts(widget.bookId);
      final book = await _repository.getBook(widget.bookId);
      if (mounted) {
        setState(() {
          _tracks = pdfAudioTracks(parts, book);
          _title = book?.title;
        });
      }
    } catch (error) {
      AppLog.error('could_not_load_pdf_audio_parts', error);
    }
  }

  Future<void> _open() async {
    try {
      final book = await _repository.getBook(widget.bookId);
      _book = book;
      final path = widget.pdfPath;
      final uri = Uri.tryParse(path);
      late final String localPath;
      if (uri != null && uri.scheme == 'file') {
        localPath = File.fromUri(uri).path;
      } else if (path.startsWith('https://') ||
          path.startsWith('http://') ||
          path.startsWith('/uploads/') ||
          path.startsWith('uploads/')) {
        localPath = await Get.find<DownloadManager>().downloadAsset(
          assetType: 'pdf',
          bookId: widget.bookId,
          chapterId: 'reader',
          remotePath: path,
          cancelToken: _cancelToken,
        );
      } else {
        localPath = path;
      }
      final installedPath = book?.localPdfPath;
      _revision = installedPath != null && p.equals(installedPath, localPath)
          ? book?.pdfDownloadVersion
          : null;
      final document = await PdfDocument.openFile(localPath);
      if (!mounted) {
        await document.close();
        return;
      }
      _document = document;
      if (book != null && _revision != null) {
        unawaited(Get.find<NoteReconciler>().pdf(book.id, _revision).catchError((Object error) {
          AppLog.error('note_reconciliation_failed', error);
        }));
      }
      _page = _page.clamp(1, document.pagesCount).toInt();
      setState(() {
        _controller = PdfControllerPinch(
          document: Future.value(document),
          initialPage: _page,
        );
      });
      _savePage();
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = 'Could not open this PDF. Check the file or connection.',
        );
      }
      AppLog.error('pdf_open_failed', error);
    }
  }

  void _savePage() {
    if (_controller == null) return;
    final page = _page;
    final bookId = widget.bookId;
    final pageCount = _document?.pagesCount;
    final revision = _revision;
    // Serialize writes so rapid page changes cannot overwrite a newer page.
    _writes = _writes
        .then(
          (_) => _repository.savePdfPosition(
            bookId,
            page,
            pageCount: pageCount,
            revision: revision,
          ),
        )
        .catchError(
          (Object error) => AppLog.error('pdf_position_save_failed', error),
        );
  }

  void _onPageChanged(int page) {
    if (page < 1 || page == _page) return;
    setState(() => _page = page);
    _savePage();
  }

  Future<void> _goToPage() async {
    final count = _document?.pagesCount;
    if (count == null || _controller == null) return;
    var page = _page;
    String? error;
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(UiCopy.text(context, 'Go to page')),
          content: TextFormField(
            initialValue: '$_page',
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: '1 – $count',
              errorText: error,
            ),
            onChanged: (value) {
              page = int.tryParse(value) ?? 0;
              if (error != null) setDialogState(() => error = null);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(UiCopy.text(context, 'Dismiss')),
            ),
            FilledButton(
              onPressed: () {
                if (page < 1 || page > count) {
                  setDialogState(() => error = '1 – $count');
                  return;
                }
                Navigator.of(dialogContext).pop(page);
              },
              child: Text(UiCopy.text(context, 'Go')),
            ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) _controller?.jumpToPage(selected);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _savePage();
  }

  @override
  void dispose() {
    if (_immersive) {
      unawaited(SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge, overlays: SystemUiOverlay.values,
      ));
    }
    WidgetsBinding.instance.removeObserver(this);
    _savePage();
    _cancelToken.cancel();
    _controller?.dispose();
    final document = _document;
    unawaited(() async {
      try {
        await document?.close();
      } catch (_) {
        /* Already closed. */
      }
    }());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return AppShell(readerPlayer: true, hidePlayer: _immersive,
      child: NotesScope(bookId: widget.bookId, child: Scaffold(
      appBar: _immersive ? null : AppBar(
        title: Text(
          _title ?? UiCopy.text(context, 'Read PDF'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (controller != null && _book != null)
            NoteButton(anchor: pdfNoteAnchor(_book!, _page, _revision)),
          if (controller != null)
            TextButton(
              onPressed: _goToPage,
              child: Text('$_page / ${_document?.pagesCount ?? 0}'),
            ),
          if (controller != null)
            IconButton(
              tooltip: UiCopy.text(context, 'Full screen'),
              onPressed: _toggleImmersive,
              icon: const Icon(Icons.fullscreen_rounded),
            ),
        ],
      ),
      body: _error != null
          ? FeatureEmptyState(
              icon: Icons.picture_as_pdf_outlined,
              title: UiCopy.text(
                context,
                'Could not open this PDF. Check the file or connection.',
              ),
              message: '',
              actionLabel: UiCopy.text(context, 'Retry'),
              onAction: () {
                setState(() => _error = null);
                unawaited(_open());
              },
            )
          : controller == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (!_immersive)
                  ReaderAudioParts(tracks: _tracks, preferLatest: true),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleImmersive,
                    child: PdfViewPinch(
                      controller: controller,
                      onPageChanged: _onPageChanged,
                    ),
                  ),
                ),
              ],
            ),
    )));
  }
}
