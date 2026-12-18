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
  double frost = 0,
  int frostSeed = 0,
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
  // A frozen Color's frost shows only as it is revealed (PRD v1.2 §5.4).
  paintColorFrost(
    canvas,
    box,
    frost: frost,
    layer: bottom - top,
    seed: frostSeed,
  );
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

/// Frozen Color frost on one band (PRD v1.2 §5.4, look variant A), [frost]
/// 0..1: a light wash (light enough that red never reads as pink), short
/// jagged crystal streaks and a bright top edge on each Layer ([layer]
/// tall, from [top] down). Streaks are drawn as a white stroke over a thin
/// dark shade, so they show on light Colors too. Each streak's place,
/// length and bends come from [seed], so no tile repeats and nothing reads
/// as a colorblind pattern; callers draw the pattern over this.
void paintColorFrost(
  Canvas canvas,
  LayerBox box, {
  required double frost,
  required double layer,
  int seed = 0,
}) {
  final (:width, :top, :bottom, :fillBottom) = box;
  final hh = bottom - top;
  if (frost <= 0 || hh <= 0 || width <= 0) return;
  canvas.save();
  canvas.clipRect(Rect.fromLTRB(-width / 2, top, width / 2, fillBottom + 1));
  canvas.drawRect(
    Rect.fromLTRB(-width, top, width, fillBottom + 1),
    Paint()..color = StyleA.colorFrost.withValues(alpha: 0.12 * frost),
  );
  final shade = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = StyleA.frostStreakShade.withValues(alpha: 0.7 * frost);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = StyleA.frostLine.withValues(alpha: 0.85 * frost);
  final n = math.max(2, (hh / layer * 4).round());
  for (var k = 0; k < n; k++) {
    final len = width * (0.14 + 0.16 * frostRnd(seed, k * 7 + 1));
    var p = Offset(
      width * (frostRnd(seed, k * 7 + 2) - 0.5) * 0.85,
      top + hh * (0.1 + 0.8 * frostRnd(seed, k * 7 + 3)),
    );
    final path = Path()..moveTo(p.dx, p.dy);
    var a = math.pi * 2 * frostRnd(seed, k * 7 + 4);
    // 3 segments, each bent sharply from the last: a jagged crystal.
    for (var s = 0; s < 3; s++) {
      final d = len / 3 * (0.6 + 0.8 * frostRnd(seed, k * 7 + 5 + s));
      p += Offset(math.cos(a) * d, math.sin(a) * d * 0.7);
      path.lineTo(p.dx, p.dy);
      a += (s.isEven ? 1 : -1) * (0.9 + 0.9 * frostRnd(seed + s, k));
    }
    canvas.drawPath(path, shade);
    canvas.drawPath(path, line);
  }
  final edge = Paint()..color = StyleA.frostLine.withValues(alpha: 0.7 * frost);
  for (var y = top; y < bottom - 1; y += layer) {
    canvas.drawRect(Rect.fromLTRB(-width, y, width, y + 1.2), edge);
  }
  canvas.restore();
}

/// Fixed pseudo-random 0..1 for frost (as the prototype's `rnd`).
double frostRnd(int a, int b) {
  final x = math.sin(a * 12.9898 + b * 78.233) * 43758.5453;
  return x - x.floorToDouble();
}
