// PRD v1.2 §5.1, §5.3, §9 accessibility: Obstacle states are told apart
// in greyscale, by shape; the pill glyphs stay distinct at the smallest
// pill size.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flaszki/src/ui/countdown_pill.dart';
import 'package:flaszki/src/ui/color_pattern.dart';
import 'package:flaszki/src/ui/style/flask_painter.dart';
import 'package:flaszki/src/ui/style/layer_paint.dart';
import 'package:flaszki/src/ui/style/style_a.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Greyscale (luma 0..1) of what [paint] draws on [size] at [scale]×, over
/// the night-blue backdrop.
/// RGBA bytes of what [paint] draws on [size], over the night-blue backdrop.
Future<ByteData> _rgba(Size size, void Function(Canvas c) paint) async {
  final w = size.width.round(), h = size.height.round();
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)
    ..drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = StyleA.skyBottom,
    );
  paint(c);
  final img = await rec.endRecording().toImage(w, h);
  final bytes = (await img.toByteData())!;
  img.dispose();
  return bytes;
}

/// Machado et al. (2009) severity-1 CVD simulation matrices (linear RGB
/// approximated on sRGB, enough to compare two renders).
const _cvd = {
  'protanopia': [
    [0.152286, 1.052583, -0.204868],
    [0.114503, 0.786281, 0.099216],
    [-0.003882, -0.048116, 1.051998],
  ],
  'deuteranopia': [
    [0.367322, 0.860646, -0.227968],
    [0.280085, 0.672501, 0.047413],
    [-0.011820, 0.042940, 0.968881],
  ],
  'tritanopia': [
    [1.255528, -0.076749, -0.178779],
    [-0.078411, 0.930809, 0.147602],
    [0.004733, 0.691367, 0.303900],
  ],
};

/// Luma 0..1 of each pixel of [b], seen through [m] (null = as is).
List<double> _lumaVia(ByteData b, List<List<double>>? m) {
  final out = <double>[];
  for (var o = 0; o < b.lengthInBytes; o += 4) {
    var r = b.getUint8(o) / 255, g = b.getUint8(o + 1) / 255;
    var bl = b.getUint8(o + 2) / 255;
    if (m != null) {
      final (r0, g0, b0) = (r, g, bl);
      r = m[0][0] * r0 + m[0][1] * g0 + m[0][2] * b0;
      g = m[1][0] * r0 + m[1][1] * g0 + m[1][2] * b0;
      bl = m[2][0] * r0 + m[2][1] * g0 + m[2][2] * b0;
    }
    out.add(0.2126 * r + 0.7152 * g + 0.0722 * bl);
  }
  return out;
}

/// Share of pixels whose luma differs by more than [t] between [a] and [b].
double _changed(List<double> a, List<double> b, {double t = 0.1}) {
  var n = 0;
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > t) n++;
  }
  return n / a.length;
}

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

  group('Frozen Color Layers (PRD v1.2 §5.4)', () {
    // One Layer-tall box of a full Flask's lower bands, in the level frame.
    const size = Size(40, 40);
    const layer = 40.0;
    void band(
      Canvas c,
      int color, {
      double frost = 0,
      int seed = 0,
      bool patterned = false,
    }) {
      c.save();
      c.translate(size.width / 2, 0);
      final box = (width: size.width, top: 0.0, bottom: 40.0, fillBottom: 40.0);
      final col = StyleA.color(color);
      c.drawRect(
        const Rect.fromLTRB(-20, 0, 20, 40),
        bandFill(col, size.width, 0, 40),
      );
      paintColorFrost(c, box, frost: frost, layer: layer, seed: seed);
      if (patterned) {
        paintPattern(c, const Rect.fromLTRB(-20, 0, 20, 40), color, col);
      }
      c.restore();
    }

    testWidgets('every Color, red included, reads frozen in greyscale and '
        'under simulated CVD', (tester) async {
      await tester.runAsync(() async {
        for (var color = 0; color < StyleA.palette.length; color++) {
          final plain = await _rgba(size, (c) => band(c, color));
          final frozen = await _rgba(size, (c) => band(c, color, frost: 1));
          for (final MapEntry(:key, :value) in {
            'greyscale': null,
            ..._cvd,
          }.entries) {
            expect(
              _changed(_lumaVia(plain, value), _lumaVia(frozen, value)),
              greaterThan(0.06),
              reason: 'Color $color, $key',
            );
          }
        }
      });
    });

    testWidgets('the tint stays light: frozen red stays red, not pink', (
      tester,
    ) async {
      await tester.runAsync(() async {
        Future<List<double>> mean(void Function(Canvas c) paint) async {
          final px = await _rgba(size, paint);
          final sum = [0.0, 0.0, 0.0];
          for (var o = 0; o < px.lengthInBytes; o += 4) {
            for (var k = 0; k < 3; k++) {
              sum[k] += px.getUint8(o + k) / 255;
            }
          }
          return [for (final v in sum) v / (px.lengthInBytes / 4)];
        }

        double dist(List<double> x, List<double> y) =>
            [for (var k = 0; k < 3; k++) (x[k] - y[k]) * (x[k] - y[k])]
                .reduce((a, b) => a + b);

        final frozen = await mean((c) => band(c, 0, frost: 1));
        final red = await mean((c) => band(c, 0));
        final pink = await mean((c) => band(c, 9));
        expect(dist(frozen, red), lessThan(dist(frozen, pink) / 4));
      });
    });

    testWidgets('frost streaks are no pattern: no repeating tile, and they '
        'differ from Flask to Flask', (tester) async {
      await tester.runAsync(() async {
        // Streak ink on red (no pattern of its own): what frost adds.
        Future<List<bool>> ink(int seed) async {
          final a = _lumaVia(await _rgba(size, (c) => band(c, 0)), null);
          final b = _lumaVia(
            await _rgba(size, (c) => band(c, 0, frost: 1, seed: seed)),
            null,
          );
          return [for (var i = 0; i < a.length; i++) b[i] - a[i] > 0.25];
        }

        final w = size.width.round(), h = size.height.round();
        double overlap(List<bool> a, List<bool> b, int dx, int dy) {
          var both = 0, any = 0;
          for (var y = 2; y + dy < h; y++) {
            for (var x = 0; x + dx < w; x++) {
              final p = a[y * w + x], q = b[(y + dy) * w + x + dx];
              if (p || q) any++;
              if (p && q) both++;
            }
          }
          return any == 0 ? 0 : both / any;
        }

        final m = await ink(3);
        expect(m.where((x) => x).length, greaterThan(20));
        // A tiled pattern repeats at its tile (8 px) and multiples.
        for (final (dx, dy) in [(8, 0), (0, 8), (8, 8), (16, 0), (0, 16)]) {
          expect(overlap(m, m, dx, dy), lessThan(0.25), reason: '($dx,$dy)');
        }
        expect(overlap(m, await ink(4), 0, 0), lessThan(0.35));
      });
    });

    testWidgets("the Color's pattern is drawn over the frost", (tester) async {
      await tester.runAsync(() async {
        const color = 1; // green: horizontal stripes
        final frozen = _lumaVia(
          await _rgba(size, (c) => band(c, color, frost: 1)),
          null,
        );
        final patterned = _lumaVia(
          await _rgba(size, (c) => band(c, color, frost: 1, patterned: true)),
          null,
        );
        expect(_changed(frozen, patterned), greaterThan(0.1));
      });
    });

    testWidgets('a Hidden Layer of the frozen Color stays plain smoke; its '
        'frost comes with the reveal swirl', (tester) async {
      await tester.runAsync(() async {
        const flask = Size(60, 190);
        const bands = [FluidBand(0, 1, hidden: true), FluidBand(1, 2)];
        Future<List<double>> draw({int? frozen, Map<int, double>? reveal}) =>
            _luma(
              flask,
              (c) => FlaskPainter(
                bands,
                frozenColor: frozen,
                colorFrost: 1,
                reveals: reveal ?? const {},
              ).paint(c, flask),
            );
        expect(await draw(frozen: 0), await draw());
        final swirl = {0: 0.9};
        expect(
          _changed(
            await draw(reveal: swirl),
            await draw(frozen: 0, reveal: swirl),
          ),
          greaterThan(0.005),
        );
      });
    });
  });
}
