import 'package:book_store/common/utils/snackbar_helper.dart';
import 'package:flutter/material.dart';

class ChapterDownloadControls extends StatelessWidget {
  const ChapterDownloadControls({
    super.key,
    required this.paused,
    required this.onPause,
    required this.onResume,
    required this.onCancel,
  });

  final bool paused;
  final Future<void> Function() onPause;
  final Future<void> Function() onResume;
  final Future<void> Function() onCancel;

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      SnackbarHelper.show('Could not update download: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: Text(paused ? 'Paused' : 'Downloading')),
      IconButton(
        tooltip: paused ? 'Resume download' : 'Pause download',
        icon: Icon(paused ? Icons.play_arrow : Icons.pause),
        onPressed: () => _run(paused ? onResume : onPause),
      ),
      IconButton(
        tooltip: 'Cancel download',
        icon: const Icon(Icons.close),
        onPressed: () => _run(onCancel),
      ),
    ],
  );
}
