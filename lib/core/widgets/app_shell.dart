import 'package:book_store/core/controllers/audio_controller.dart';
import 'package:book_store/core/widgets/mini_player.dart';
import 'package:book_store/core/widgets/reader_player.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Place inside each route so artwork participates in Navigator hero flights.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.child,
    this.bottomInset = true,
    this.readerPlayer = false,
    this.hidePlayer = false,
  });
  final Widget child;
  final bool bottomInset;
  final bool readerPlayer;
  final bool hidePlayer;

  @override
  Widget build(BuildContext context) {
    final audio = Get.find<AudioController>();
    return Obx(() {
      final track = audio.currentTrack.value;
      final visible =
          !hidePlayer && track != null && audio.queue.value.tracks.isNotEmpty;
      final inset = visible && bottomInset
          ? MediaQuery.paddingOf(context).bottom
          : 0.0;
      final height = visible
          ? (readerPlayer ? ReaderPlayer.heightFor(context) : 64.0) + inset
          : 0.0;
      return Stack(
        children: [
          Positioned.fill(
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 220),
              padding: EdgeInsets.only(bottom: height),
              child: child,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: !visible,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) => SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: visible
                    ? SafeArea(
                        key: const ValueKey('player'),
                        top: false,
                        bottom: bottomInset,
                        child: readerPlayer
                            ? const ReaderPlayer()
                            : MiniPlayer(track: track),
                      )
                    : const SizedBox.shrink(key: ValueKey('empty')),
              ),
            ),
          ),
        ],
      );
    });
  }
}
