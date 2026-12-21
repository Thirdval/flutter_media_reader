/// The reader as a route (MEDIA_READER_PLAN.md §2.2).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../engine/media_reader_engines.dart';
import '../item/media_reader_item.dart';
import '../item/media_reader_policy.dart';
import 'media_reader_chrome.dart';
import 'media_reader_view.dart';

/// Opens the reader over the app at [items]`[initialIndex]`. The future
/// completes when the reader is dismissed: a drag down, Esc, the close
/// button, or the platform's back.
///
/// [liveItems] is for a host whose items change while the reader is
/// open: a preview the server has just made, a file taken out of the
/// list. The reader follows it, the file on screen staying on screen.
///
/// The route is see-through, so the page beneath shows as the reader is
/// dragged away.
Future<void> showMediaReader(
  BuildContext context, {
  required List<MediaReaderItem> items,
  ValueListenable<List<MediaReaderItem>>? liveItems,
  int initialIndex = 0,
  MediaReaderChrome chrome = const MediaReaderChrome(),
  MediaReaderPolicy policy = const MediaReaderPolicy(),
  MediaReaderEngines engines = MediaReaderEngines.standard,
  ValueChanged<MediaReaderItem>? onItemShown,
  ValueChanged<Uri>? onLink,
  bool useRootNavigator = true,
}) => Navigator.of(context, rootNavigator: useRootNavigator).push<void>(
  PageRouteBuilder<void>(
    opaque: false,
    fullscreenDialog: true,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) {
      MediaReaderView view(List<MediaReaderItem> items) => MediaReaderView(
        items: items,
        initialIndex: initialIndex,
        chrome: chrome,
        policy: policy,
        engines: engines,
        onItemShown: onItemShown,
        onLink: onLink,
        onDismissed: () => unawaited(Navigator.of(context).maybePop()),
      );
      // The status bar over the reader's own ground, not the host's page
      // beneath: light icons on the black reader in a light app too.
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: _barsOver(chrome.background),
        child: switch (liveItems) {
          null => view(items),
          final live => ValueListenableBuilder(
            valueListenable: live,
            builder: (context, items, _) => view(items),
          ),
        },
      );
    },
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);

/// Status-bar icons that read on [ground]: light on a dark one.
SystemUiOverlayStyle _barsOver(Color ground) => ground.computeLuminance() < 0.5
    ? SystemUiOverlayStyle.light
    : SystemUiOverlayStyle.dark;
