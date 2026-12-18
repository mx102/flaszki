// PRD v1.2 §5.1, §5.3, §9 accessibility: Obstacle states are told apart
// in greyscale, by shape; the pill glyphs stay distinct at the smallest
// pill size.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flaszki/src/ui/countdown_pill.dart';
import 'package:flaszki/src/ui/style/flask_painter.dart';
import 'package:flaszki/src/ui/style/style_a.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Greyscale (luma 0..1) of what [paint] draws on [size] at [scale]×, over
/// the night-blue backdrop.
Future<List<double>> _luma(
  Size size,
  void Function(Canvas c) paint, {
  double scale = 1,
}) async {
  final w = (size.width * scale).round(), h = (size.height * scale).round();
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)
    ..drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = StyleA.skyBottom,
    )
    ..scale(scale);
  paint(c);
  final img = await rec.endRecording().toImage(w, h);
  final bytes = (await img.toByteData())!;
  img.dispose();
  return [for (var i = 0; i < w * h; i++) _lumaOf(bytes, i * 4)];
}

double _lumaOf(ByteData b, int o) =>
    (0.2126 * b.getUint8(o) +
        0.7152 * b.getUint8(o + 1) +
        0.0722 * b.getUint8(o + 2)) /
    255;

/// Share of pixels whose ink (luma above [t]) differs between [a] and [b],
/// over pixels inked in either.
double _maskDifference(List<double> a, List<double> b, {double t = 0.35}) {
  var differ = 0, either = 0;
  for (var i = 0; i < a.length; i++) {
    final x = a[i] < t, y = b[i] < t; // glyphs are dark on a light pill
    if (x || y) either++;
    if (x != y) differ++;
  }
  return either == 0 ? 0 : differ / either;
}

void main() {
  testWidgets('the ❄, ⇄ and drop glyphs stay distinct at the smallest pill '
      'size, in greyscale', (tester) async {
    await tester.runAsync(() async {
      const h = CountdownPill.minHeight;
      final masks = <CountdownGlyph, List<double>>{};
      for (final g in CountdownGlyph.values) {
        masks[g] = await _luma(const Size(h, h), (c) {
          c.drawRect(
            const Rect.fromLTWH(0, 0, h, h),
            Paint()..color = StyleA.pillPending,
          );
          CountdownGlyphPainter(g)
              .paint(c, const Size(h, h), at: const Offset(h / 2, h / 2));
        }, scale: 2);
      }
      for (final a in CountdownGlyph.values) {
        for (final b in CountdownGlyph.values) {
          if (a.index >= b.index) continue;
          expect(
            _maskDifference(masks[a]!, masks[b]!),
            greaterThan(0.35),
            reason: '$a vs $b',
          );
        }
      }
    });
  });

  test('pending and active pill fills differ in greyscale', () {
    final pending = StyleA.pillPending.computeLuminance();
    final active = StyleA.pillActive.computeLuminance();
    expect((pending - active).abs(), greaterThan(0.05));
  });

  testWidgets('a Frozen Flask reads by shape in greyscale: thick white '
      'outline and icicles', (tester) async {
    await tester.runAsync(() async {
      const size = Size(60, 190);
      const bands = [FluidBand(0, 2), FluidBand(3, 1)];
      final plain = await _luma(
        size,
        (c) => const FlaskPainter(bands).paint(c, size),
      );
      final frozen = await _luma(
        size,
        (c) => const FlaskPainter(bands, frost: 1).paint(c, size),
      );
      int bright(List<double> px) => px.where((l) => l > 0.85).length;
      expect(bright(frozen), greaterThan(bright(plain) * 1.5));

      // Icicles: bright ink hanging under the lip, inside the mouth.
      final g = FlaskGeometry(size);
      int under(List<double> px) {
        var n = 0;
        for (var y = 3; y < (size.height * 0.08).floor(); y++) {
          for (
            var x = (g.centerX - g.tubeWidth * 0.4).ceil();
            x < (g.centerX + g.tubeWidth * 0.4).floor();
            x++
          ) {
            if (px[y * size.width.toInt() + x] > 0.7) n++;
          }
        }
        return n;
      }

      expect(under(plain), 0);
      expect(under(frozen), greaterThan(10));
    });
  });
}
