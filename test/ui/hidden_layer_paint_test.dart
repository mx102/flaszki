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
}
