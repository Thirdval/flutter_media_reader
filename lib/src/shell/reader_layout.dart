/// The reader's parts in their places (MEDIA_READER_PLAN.md §2.1, R8):
/// the canvas with the chrome over it, the host's menu over both, and on
/// a wide window the rail of files beside them.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'canvas_menu.dart';
import 'chrome_layer.dart';
import 'media_reader_chrome.dart';
import 'rail.dart';

/// Lays the reader out.
class const MediaReaderLayout({
  required final MediaReaderChrome chrome,

  /// Whether the person has the chrome showing.
  required final ValueListenable<bool> chromeVisible,

  /// How far a dismissing drag has gone, 0..1.
  required final ValueListenable<double> dismissing,

  /// Where the host's menu is open, when it is.
  required final ValueNotifier<MediaReaderMenuAnchor?> menuAt,

  /// What the host's menu builder is told.
  required final MediaReaderState Function() state,

  /// The pages.
  required final Widget canvas,

  /// The chrome's slots, over the canvas.
  required final Widget slots,

  /// The rail of files; null where there is nothing to choose between.
  final Widget? rail,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ValueListenableBuilder(
        valueListenable: dismissing,
        builder: (context, dismissing, _) => ColoredBox(
          color: chrome.background.withValues(
            alpha: chrome.background.a * (1 - dismissing),
          ),
        ),
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          final reader = Stack(
            fit: StackFit.expand,
            children: [
              MediaReaderMenuTrigger(
                at: menuAt,
                enabled: chrome.menu != null,
                child: canvas,
              ),
              MediaReaderChromeLayer(
                visible: chromeVisible,
                dismissing: dismissing,
                child: slots,
              ),
              MediaReaderMenuLayer(at: menuAt, chrome: chrome, state: state),
            ],
          );
          final rail = this.rail;
          if (rail == null || constraints.maxWidth < chrome.railFromWidth) {
            return reader;
          }
          return _RailBeside(
            visible: chromeVisible,
            dismissing: dismissing,
            rail: rail,
            reader: reader,
          );
        },
      ),
    ],
  );
}

/// The rail beside the reader. It comes and goes with the chrome, and
/// fades with a dismissing drag as the chrome does.
///
/// The rail takes the window's start edge, so it keeps the safe area
/// there: the status bar above it, a display cutout or a system bar at
/// its start (a phone on its side), the system bar under it as its
/// list's own room. The room it keeps at the start is the reader's no
/// longer while it stands, so the reader beside it is told none there
/// (its slots and pages would keep it twice); as the rail goes, the
/// reader takes that room back with it.
class const _RailBeside({
  required final ValueListenable<bool> visible,
  required final ValueListenable<double> dismissing,
  required final Widget rail,
  required final Widget reader,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final start = ltr ? media.padding.left : media.padding.right;
    final width = MediaReaderRail.width + start;
    final kept = ValueListenableBuilder(
      valueListenable: dismissing,
      builder: (context, dismissing, child) =>
          Opacity(opacity: 1 - dismissing, child: child),
      child: SafeArea(
        left: ltr,
        right: !ltr,
        // The list scrolls under the system bar at the bottom, and keeps
        // its room at the end of the list (MediaReaderRail).
        bottom: false,
        child: rail,
      ),
    );
    return ValueListenableBuilder(
      valueListenable: visible,
      builder: (context, visible, _) {
        final shown = visible || MediaQuery.accessibleNavigationOf(context);
        return TweenAnimationBuilder<double>(
          tween: Tween(end: shown ? 1 : 0),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 150),
          builder: (context, shown, _) {
            final left = start * (1 - shown);
            return Row(
              children: [
                Offstage(
                  offstage: shown == 0,
                  child: SizedBox(
                    width: width * shown,
                    child: ClipRect(
                      child: OverflowBox(
                        minWidth: width,
                        maxWidth: width,
                        alignment: AlignmentDirectional.centerEnd,
                        child: kept,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: MediaQuery(
                    data: media.copyWith(
                      padding: ltr
                          ? media.padding.copyWith(left: left)
                          : media.padding.copyWith(right: left),
                    ),
                    child: reader,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
