import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_media_reader/flutter_media_reader.dart';
import 'package:flutter_media_reader/src/engine/pdf/pdf_render_scale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../support/fakes.dart';
import '../support/pdf.dart';

void main() {
  group('a page at rest is drawn', () {
    const letter = Size(612, 792);
    const onePass = 200 / 72;

    double scale({
      Size page = letter,
      required double fitZoom,
      required double pixelRatio,
    }) => mediaReaderPdfRenderScale(
      page: page,
      fitZoom: fitZoom,
      pixelRatio: pixelRatio,
      onePass: onePass,
      largest: 2000,
    );

    test("with the pixels the screen shows of it at the view's width", () {
      // A phone 390 points wide, 3 pixels a point; a Letter page and the
      // viewer's margins are 628 points wide.
      expect(scale(fitZoom: 390 / 628, pixelRatio: 3), closeTo(1.863, 0.001));
    });

    test("never with more than pdfrx's own 200 dpi", () {
      expect(scale(fitZoom: 1.3, pixelRatio: 3), onePass);
    });

    test('with 72 dpi at the least', () {
      expect(scale(fitZoom: 0.3, pixelRatio: 1), 1);
    });

    test('as pdfrx draws it when it is larger than pdfrx draws in one '
        'pass', () {
      const poster = Size(3000, 4000);
      expect(scale(page: poster, fitZoom: 0.2, pixelRatio: 3), 0.5);
      expect(scale(page: poster, fitZoom: 0.1, pixelRatio: 3), 0.5);
    });

    test('as pdfrx draws it before the view has a size', () {
      expect(scale(fitZoom: double.nan, pixelRatio: 3), onePass);
      expect(scale(fitZoom: 0, pixelRatio: 3), onePass);
    });
  });

  group('the pages', () {
    setUpAll(setUpPdfium);

    late WatchedEngine engine;
    setUp(() => engine = WatchedEngine(const MediaReaderPdfEngine()));

    bool shows(String text) => find.text(text).evaluate().isNotEmpty;

    /// Twelve pages, open at the first; the page the engine was handed.
    Future<MediaReaderPage> pumpLong(
      WidgetTester tester, {
      List<MediaReaderItem> after = const [],
    }) async {
      await pumpReader(
        tester,
        items: [
          MediaReaderItem(
            id: 'long',
            name: 'Long.pdf',
            source: MediaReaderSource.bytes(pdfOf(12)),
          ),
          ...after,
        ],
        engines: MediaReaderEngines([engine]),
      );
      await pumpPdf(tester, () => shows('1 of 12'));
      await settlePdf(tester);
      return engine.pages['long']!;
    }

    PdfViewerController controller(WidgetTester tester) =>
        tester.widget<PdfViewer>(find.byType(PdfViewer)).controller!;

    PdfViewerParams params(WidgetTester tester) =>
        tester.widget<PdfViewer>(find.byType(PdfViewer)).params;

    testWidgets('are drawn with the pixels the screen shows of them', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1170, 2532)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpLong(tester);
      final view = controller(tester);

      final drawn = params(tester).getPageRenderingScale!(
        tester.element(find.byType(PdfViewer)),
        view.document.pages.first,
        view,
        200 / 72,
      );

      final fit = view.viewSize.width / view.documentSize.width;
      expect(drawn, closeTo(fit * 3, 0.0001));
      expect(drawn, lessThan(200 / 72));
      await closePdf(tester);
    });

    testWidgets("glide on after a fling, as the platform's lists do", (
      tester,
    ) async {
      await pumpLong(tester);
      final view = controller(tester);

      await tester.fling(find.byType(PdfViewer), const Offset(0, -150), 1500);
      final atRelease = view.visibleRect.top;
      await settlePdf(tester);

      // pdfrx's own fling stops after about a twelfth of the speed
      // (some 130 pixels here); a list on iOS goes on for about half.
      final glided = (view.visibleRect.top - atRelease) * view.currentZoom;
      expect(glided, greaterThan(1500 / 3));
      await closePdf(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'do not slide sideways under a slanted fling while they fit the width',
      (tester) async {
        await pumpLong(tester);
        final view = controller(tester);
        final top = view.visibleRect.top;
        final left = view.visibleRect.left;

        await tester.fling(
          find.byType(PdfViewer),
          const Offset(-90, -200),
          2500,
        );
        var furthest = 0.0;
        for (var frame = 0; frame < 60; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          final sideways = (view.visibleRect.left - left).abs();
          furthest = math.max(furthest, sideways * view.currentZoom);
        }

        expect(view.visibleRect.top, greaterThan(top + 100));
        expect(furthest, lessThan(0.5));
        await settlePdf(tester);
        await closePdf(tester);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );

    testWidgets('magnified, move both ways under a slanted drag', (
      tester,
    ) async {
      final page = await pumpLong(tester);

      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(400, 300));
      await settlePdf(tester, 8);
      expect(page.holdsPaging.value, isTrue);

      final view = controller(tester);
      final before = view.visibleRect;
      await tester.timedDrag(
        find.byType(PdfViewer),
        const Offset(-120, -120),
        const Duration(milliseconds: 600),
      );
      await settlePdf(tester, 5);
      expect(view.visibleRect.left, greaterThan(before.left + 20));
      expect(view.visibleRect.top, greaterThan(before.top + 20));

      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(400, 300));
      await settlePdf(tester, 8);
      expect(page.holdsPaging.value, isFalse);
      await closePdf(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('stay where a page gone to put them', (tester) async {
      final page = await pumpLong(tester);

      unawaited(page.document.value!.goToPage(7));
      await pumpPdf(tester, () => shows('7 of 12'));
      await settlePdf(tester);
      final there = controller(tester).visibleRect;
      await settlePdf(tester);

      expect(controller(tester).visibleRect, there);
      expect(shows('7 of 12'), isTrue);
      await closePdf(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('go to the next file under a drag sideways, in a gallery', (
      tester,
    ) async {
      await pumpLong(tester, after: [item('b.glb')]);

      await tester.timedDrag(
        find.byType(PdfViewer),
        const Offset(-500, 0),
        const Duration(milliseconds: 300),
      );
      await settlePdf(tester, 8);

      expect(find.text('2 of 2'), findsOneWidget);
      await closePdf(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
