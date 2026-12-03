import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../color_pattern.dart';
import 'style_a.dart';

/// Where one Layer is painted, in a Flask's level frame (tube centred at
/// x = 0, [width] wide): the Layer spans [top]..[bottom]; its fill runs down
/// to [fillBottom] (the round bottom for Layer 0).
typedef LayerBox = ({
  double width,
  double top,
  double bottom,
  double fillBottom,
});

/// A band's horizontal gradient (darker edges) for Color [col], tube [w]
/// wide, from [top] to [bottom].
Paint bandFill(Color col, double w, double top, double bottom) =>
    Paint()
      ..shader = LinearGradient(
        colors: [
          StyleA.shade(col, -0.35),
          StyleA.shade(col, 0.12),
          StyleA.shade(col, -0.45),
        ],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromLTRB(-w / 2, top, w / 2, bottom));

/// One Hidden Layer as smoke (PRD v1.1 §4.1, prototype variant A): a
/// murky blue-grey horizontal gradient with soft puffs drifting with
/// [drift] (seconds; 0 = their rest pose) and an italic "?" centred on the
/// Layer. Never uses the Layer's Color or pattern. [paintSwirl] draws over
/// this.
void paintSmoke(Canvas canvas, LayerBox box, {int seed = 0, double drift = 0}) {
  final (:width, :top, :bottom, :fillBottom) = box;
  final hh = bottom - top;
  if (hh <= 0 || width <= 0) return;
  final cy = (top + bottom) / 2;
  final fill = Rect.fromLTRB(-width, top, width, fillBottom + 1);
  canvas.drawRect(
    fill,
    Paint()
      ..shader = const LinearGradient(
        colors: StyleA.smoke,
        stops: [0, 0.45, 1],
      ).createShader(Rect.fromLTRB(-width / 2, top, width / 2, fillBottom)),
  );
  for (var k = 0; k < 4; k++) {
    final ph = drift * 0.6 + seed * 1.7 + k * 1.9;
    final c = Offset(
      math.sin(ph) * width * 0.3,
      cy + math.cos(ph * 0.7) * hh * 0.25,
    );
    canvas.drawRect(
      fill,
      Paint()
        ..shader = RadialGradient(
          colors: const [StyleA.smokePuff, Color(0x00C8D7EB)],
        ).createShader(Rect.fromCircle(center: c, radius: width * 0.45)),
    );
  }
  final q = TextPainter(
    text: TextSpan(
      text: '?',
      style: StyleA.serifItalic.copyWith(fontSize: hh * 0.8, height: 1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  q.paint(canvas, Offset(-q.width / 2, cy - q.height / 2 + hh * 0.8 * 0.04));
  q.dispose();
}

/// Swirl (PRD v1.1 §4.2, prototype reveal 3) over a Hidden Layer's smoke:
/// Color [color] (with its pattern, [tile] wide, if [patterned]) in a circle
/// growing from the "?", and a fading white ring; [progress] 0..1. Clipped
/// to the Layer.
void paintSwirl(
  Canvas canvas,
  LayerBox box, {
  required int color,
  required double progress,
  bool patterned = false,
  double tile = patternTile,
}) {
  final (:width, :top, :bottom, :fillBottom) = box;
  final c = Offset(0, (top + bottom) / 2);
  final r = (1 - math.pow(1 - progress, 3)) * width * 1.1;
  final col = StyleA.color(color);
  final layer = Rect.fromLTRB(-width, top, width, fillBottom + 1);
  canvas.save();
  canvas.clipRect(layer);
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
  canvas.drawRect(layer, bandFill(col, width, top, fillBottom));
  if (patterned) {
    paintPattern(
      canvas,
      Rect.fromLTRB(-width / 2, top, width / 2, fillBottom + 1),
      color,
      col,
      tile: tile,
    );
  }
  canvas.restore();
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Color.fromRGBO(255, 255, 255, 0.6 * (1 - progress)),
  );
  canvas.restore();
}
