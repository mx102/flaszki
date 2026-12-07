// PRD v1.1 §4.1: a Hidden Layer is drawn as smoke; its Color and pattern
// never show before reveal.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flaszki/src/ui/style/flask_painter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = Size(60, 190);

/// RGBA bytes of [p] painted at [_size].
Future<ByteData> _render(FlaskPainter p) async {
  final rec = ui.PictureRecorder();
  p.paint(Canvas(rec), _size);
  final img = await rec.endRecording().toImage(
    _size.width.toInt(),
    _size.height.toInt(),
  );
  final bytes = await img.toByteData();
  img.dispose();
  return bytes!;
}

/// Pixels of Layer slot [j] (inner part of the tube), as RGBA ints.
List<int> _slot(ByteData px, int j) {
  final g = FlaskGeometry(_size);
  final w = _size.width.toInt();
  final x0 = (g.centerX - g.tubeWidth * 0.4).ceil();
  final x1 = (g.centerX + g.tubeWidth * 0.4).floor();
  final y0 = (g.layerTop(j.toDouble()) + 2).ceil();
  final y1 = (g.layerTop(j.toDouble()) + g.layer - 2).floor();
  return [
    for (var y = y0; y < y1; y++)
      for (var x = x0; x < x1; x++) px.getUint32((y * w + x) * 4),
  ];
}

/// Flask: two Hidden Layers of Color [c] under a visible blue (3) Layer.
FlaskPainter _flask(int c, {bool patterned = false}) => FlaskPainter([
  FluidBand(c, 1, hidden: true),
  FluidBand(c, 1, hidden: true),
  const FluidBand(3, 1),
], patterned: patterned);

void main() {
  testWidgets('a Hidden Layer looks the same whatever its Color', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final red = await _render(_flask(0));
      final yellow = await _render(_flask(2, patterned: true));
      final white = await _render(_flask(11, patterned: true));
      for (final j in [0, 1]) {
        expect(_slot(yellow, j), _slot(red, j), reason: 'slot $j');
        expect(_slot(white, j), _slot(red, j), reason: 'slot $j');
      }
    });
  });

  testWidgets('a Hidden Layer is drawn (smoke), not left empty', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final hidden = await _render(_flask(0));
      final empty = await _render(const FlaskPainter([]));
      expect(_slot(hidden, 0), isNot(_slot(empty, 0)));
      // The visible Layer above keeps its own Color.
      final plain = await _render(
        const FlaskPainter([FluidBand(1, 1), FluidBand(2, 1), FluidBand(3, 1)]),
      );
      expect(_slot(hidden, 2), _slot(plain, 2));
    });
  });

  testWidgets('a visible Layer still gets its pattern', (tester) async {
    await tester.runAsync(() async {
      final off = await _render(_flask(0));
      final on = await _render(_flask(0, patterned: true));
      expect(_slot(on, 2), isNot(_slot(off, 2)));
    });
  });

  group('Swirl reveal (PRD v1.1 §4.2)', () {
    // Slot 0 revealed as Color 1 (patterned) under a blue (3) Layer.
    const plain = [FluidBand(1, 1), FluidBand(3, 1)];
    FlaskPainter swirl(double p, {bool patterned = false}) =>
        FlaskPainter(plain, reveals: {0: p}, patterned: patterned);

    /// RGBA at ([dx] × half tube width from the centre, middle of slot 0).
    int at(ByteData px, double dx) {
      final g = FlaskGeometry(_size);
      final x = (g.centerX + dx * g.tubeWidth / 2).round();
      final y = (g.layerTop(0) + g.layer / 2).round();
      return px.getUint32((y * _size.width.toInt() + x) * 4);
    }

    testWidgets('not started: still smoke', (tester) async {
      await tester.runAsync(() async {
        final smoke = await _render(
          const FlaskPainter([FluidBand(1, 1, hidden: true), FluidBand(3, 1)]),
        );
        final pending = await _render(swirl(0));
        expect(_slot(pending, 0), _slot(smoke, 0));
        expect(_slot(pending, 1), _slot(smoke, 1));
      });
    });

    testWidgets('midway: the Color shows at the "?", smoke at the rim', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final smoke = await _render(
          const FlaskPainter([FluidBand(1, 1, hidden: true), FluidBand(3, 1)]),
        );
        final color = await _render(const FlaskPainter(plain));
        final mid = await _render(swirl(0.05));
        expect(at(mid, 0), at(color, 0));
        expect(at(mid, 0.9), at(smoke, 0.9));
        expect(_slot(mid, 1), _slot(color, 1), reason: 'other slots untouched');
      });
    });

    testWidgets('the growing Color carries its pattern', (tester) async {
      await tester.runAsync(() async {
        /// Pixels in a box around the "?" (± a sixth of the tube).
        List<int> core(ByteData px) {
          final g = FlaskGeometry(_size);
          final w = _size.width.toInt(), d = g.tubeWidth / 6;
          final cy = g.layerTop(0) + g.layer / 2;
          return [
            for (var y = (cy - d).round(); y < cy + d; y++)
              for (var x = (g.centerX - d).round(); x < g.centerX + d; x++)
                px.getUint32((y * w + x) * 4),
          ];
        }

        final patterned = await _render(
          const FlaskPainter(plain, patterned: true),
        );
        final unpatterned = await _render(const FlaskPainter(plain));
        expect(core(patterned), isNot(core(unpatterned)));
        final mid = await _render(swirl(0.6, patterned: true));
        expect(core(mid), core(patterned));
      });
    });

    testWidgets('a slot inside a merged band swirls on its own', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final merged = await _render(
          const FlaskPainter([FluidBand(1, 3)], reveals: {1: 0}),
        );
        final apart = await _render(
          const FlaskPainter([
            FluidBand(1, 1),
            FluidBand(1, 1, hidden: true),
            FluidBand(1, 1),
          ]),
        );
        for (final j in [0, 1, 2]) {
          expect(_slot(merged, j), _slot(apart, j), reason: 'slot $j');
        }
      });
    });

    testWidgets('a Layer still smoke in Pour bands swirls the same', (
      tester,
    ) async {
      // A Pour frame keeps a moved Hidden Layer as a hidden band; once the
      // Pour lands its Swirl runs over that band.
      await tester.runAsync(() async {
        const pouring = [FluidBand(1, 1, hidden: true), FluidBand(3, 1)];
        for (final p in [0.05, 0.6, 1.0]) {
          final fromPour = await _render(
            FlaskPainter(pouring, reveals: {0: p}),
          );
          final fromGame = await _render(swirl(p));
          expect(_slot(fromPour, 0), _slot(fromGame, 0), reason: 'p $p');
        }
      });
    });

    testWidgets('done: a plain band', (tester) async {
      await tester.runAsync(() async {
        final color = await _render(const FlaskPainter(plain));
        final done = await _render(swirl(1));
        expect(_slot(done, 0), _slot(color, 0));
      });
    });
  });

  group('drifting smoke (PRD v1.1 §4.1)', () {
    FlaskPainter at(double t) => FlaskPainter(const [
      FluidBand(0, 1, hidden: true),
      FluidBand(3, 1),
    ], smokeClock: ValueNotifier(t));

    testWidgets('at time 0 it is the static smoke', (tester) async {
      await tester.runAsync(() async {
        final still = await _render(
          const FlaskPainter([FluidBand(0, 1, hidden: true), FluidBand(3, 1)]),
        );
        final zero = await _render(at(0));
        expect(_slot(zero, 0), _slot(still, 0));
      });
    });

    testWidgets('the smoke moves with time; visible Layers do not', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final a = await _render(at(0));
        final b = await _render(at(1.5));
        expect(_slot(b, 0), isNot(_slot(a, 0)));
        expect(_slot(b, 1), _slot(a, 1));
      });
    });

    test('repaints on its clock, without a rebuild', () {
      final clock = ValueNotifier(0.0);
      final p = FlaskPainter(const [], smokeClock: clock);
      var repaints = 0;
      p.addListener(() => repaints++);
      clock.value = 0.1;
      expect(repaints, 1);
    });
  });
}
