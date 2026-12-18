/// How sharp a PDF's page is drawn while it fits the view's width.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

/// [mediaReaderPdfRenderScale] as `pdfrx`'s `getPageRenderingScale`, on
/// a screen of [pixelRatio] pixels per point.
PdfViewerGetPageRenderingScale mediaReaderPdfRendering(
  double Function() pixelRatio,
) =>
    (context, page, controller, onePass) => mediaReaderPdfRenderScale(
      page: Size(page.width, page.height),
      fitZoom: controller.viewSize.width / controller.documentSize.width,
      pixelRatio: pixelRatio(),
      onePass: onePass,
      largest: controller.params.onePassRenderingSizeThreshold,
    );

/// The pixels a page is drawn with, per point of the page, while it sits
/// at the size that fits the view's width: as many as the screen shows
/// of it there, and no more.
///
/// `pdfrx` draws every page at 200 dpi, about twice what a phone shows of
/// a page at its width. A page drawn larger than it is shown costs the
/// one PDFium worker time, and the app memory, before it appears.
/// Magnified past this scale, `pdfrx` draws the part on screen sharp, as
/// it always has.
///
/// - [page]: the page's size, in points;
/// - [fitZoom]: the view's points per point of the page at that size;
/// - [pixelRatio]: the screen's pixels per point;
/// - [onePass]: `pdfrx`'s own scale, never exceeded (200 dpi);
/// - [largest]: the longest side, in points, `pdfrx` draws at [onePass];
///   a larger page is drawn at most [largest] pixels long, as `pdfrx`
///   draws it.
double mediaReaderPdfRenderScale({
  required Size page,
  required double fitZoom,
  required double pixelRatio,
  required double onePass,
  required double largest,
}) {
  final longest = page.longestSide;
  final most = longest > largest ? largest / longest : onePass;
  final scale = fitZoom * pixelRatio;
  if (!scale.isFinite || scale <= 0) return most;
  // At least 72 dpi: a small view's page stays readable while a pinch
  // waits for the sharper drawing.
  return math.min(math.max(scale, 1), most);
}
