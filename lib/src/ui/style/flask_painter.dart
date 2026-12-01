import 'dart:math' as math;

import 'package:flaszki_logic/flaszki_logic.dart' show flaskCapacity;
import 'package:flutter/foundation.dart' show ValueListenable, mapEquals;
import 'package:flutter/widgets.dart';

import '../../play/board_layout.dart' show neckRatio;
import '../color_fill.dart';
import '../color_pattern.dart';
import 'style_a.dart';

/// One fluid band: [layers] (may be fractional, for pour animation #27)
/// of Color [color]. Bottom → top in a Flask. A [hidden] band is one Hidden
/// Layer, drawn as smoke with "?" (PRD v1.1 §4.1); its [color] is never
/// painted.
@immutable
class FluidBand {
  const FluidBand(this.color, this.layers, {this.hidden = false});

  final int color;
  final double layers;
  final bool hidden;

  @override
  bool operator ==(Object other) =>
      other is FluidBand &&
      other.color == color &&
      other.layers == layers &&
      other.hidden == hidden;

  @override
  int get hashCode => Object.hash(color, layers, hidden);

  @override
  String toString() => 'FluidBand($color × $layers${hidden ? ' ?' : ''})';
}

/// Layers bottom → top as bands; same-Color neighbours merge (PRD §5).
/// Slots in [hidden] are Hidden Layers: each is its own band, never merged
/// with a neighbour (PRD v1.1 §4.1).
List<FluidBand> fluidBands(List<int> layers, {Set<int> hidden = const {}}) {
  final out = <FluidBand>[];
  for (final (j, c) in layers.indexed) {
    if (hidden.contains(j)) {
      out.add(FluidBand(c, 1, hidden: true));
    } else if (out.isNotEmpty && !out.last.hidden && out.last.color == c) {
      out.last = FluidBand(c, out.last.layers + 1);
    } else {
      out.add(FluidBand(c, 1));
    }
  }
  return out;
}

/// Tube geometry inside a glass box of [size] (BoardMetrics.glassWidth ×
/// glassHeight). The tube is ~3:1, narrower than the box; the flared lip
/// spans 1.2 × [tubeWidth].
class FlaskGeometry {
  FlaskGeometry(this.size, {double tubeAspect = 3})
    : layer = size.height / (flaskCapacity + neckRatio),
      tubeWidth = math.min(size.height / tubeAspect, size.width / 1.2);

  final Size size;

  /// One Layer's height (= BoardMetrics.layerHeight).
  final double layer;
  final double tubeWidth;

  double get centerX => size.width / 2;
  double get lipWidth => tubeWidth * 1.2;

  /// Bottom of the fluid column (Layer 0's bottom edge).
  double get fluidBottom => size.height * 0.98;

  /// Top edge of Layer slot [j] (0 = bottom).
  double layerTop(double j) => fluidBottom - (j + 1) * layer;

  Path get path {
    final w = tubeWidth, h = size.height, r = w / 2;
    final l = centerX - w / 2, rt = centerX + w / 2;
    return Path()
      ..moveTo(l - w * 0.1, 0)
      ..lineTo(rt + w * 0.1, 0)
      ..lineTo(rt, h * 0.05)
      ..lineTo(rt, h - r)
      ..arcToPoint(Offset(l, h - r), radius: Radius.circular(r))
      ..lineTo(l, h * 0.05)
      ..close();
  }
}

/// Paints one apothecary-glass Flask: faint glass fill, fluid bands with
/// a horizontal gradient (darker edges) and a meniscus on the top band,
/// outline, two specular streaks. Pure function of its inputs, so #27 can
/// feed fractional [bands] during a Pour and #28 can add patterns.
class FlaskPainter extends CustomPainter implements PatternedPainter {
  const FlaskPainter(
    this.bands, {
    this.tilt = 0,
    this.tubeAspect = 3,
    this.outlineWidth,
    this.patterned = false,
    this.wobble = 0,
    this.wobblePhase = 0,
    this.reveals = const {},
    this.smokeClock,
  }) : super(repaint: smokeClock);

  /// Seconds driving the smoke's soft drift (PRD v1.1 §4.1); repaints on
  /// change without a rebuild. `null` = still smoke (as at time 0).
  final ValueListenable<double>? smokeClock;

  final List<FluidBand> bands;

  /// Swirl reveals (PRD v1.1 §4.2): Layer slot → progress. At 0 the slot is
  /// still smoke; then its real Color grows as a circle from the "?" with a
  /// fading white ring; at 1 it is a plain band.
  final Map<int, double> reveals;

  /// Top-surface wave amplitude (Layers) and phase; pour landing (#27).
  final double wobble, wobblePhase;

  /// Rotation (radians, clockwise) about the box centre; the fluid surface
  /// stays level (PRD §5). Used by the icon now and by pour juice (#27).
  final double tilt;

  /// Tube height : width (the icon uses a stubbier tube).
  final double tubeAspect;

  /// Outline stroke; default scales with the tube, 1–2.5 px.
  final double? outlineWidth;

  /// Colorblind patterns over each band (PRD §5.1, Settings #28).
  @override
  final bool patterned;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final g = FlaskGeometry(size, tubeAspect: tubeAspect);
    final path = g.path;
    final w = g.tubeWidth, cx = g.centerX, h = size.height;
    final c = Offset(cx, h / 2);

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawPath(path, Paint()..color = StyleA.glassFill);

    // Fluid in a level (un-rotated) frame centred on the box.
    canvas.save();
    canvas.clipPath(path);
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-tilt);
    final ct = math.cos(tilt), st = math.sin(tilt).abs();
    final low = w / 2 * st + (g.fluidBottom - h / 2) * ct;
    final thick = g.layer * math.max(ct, 0.4);
    var y = low + h; // first band overdraws into the round bottom
    var surface = low;
    final (shown, swirl) = _splitReveals([
      for (final b in bands)
        if (b.layers > 0) b,
    ]);
    final tile = (g.layer * 0.3).clamp(5.0, 10.0);
    for (final (i, b) in shown.indexed) {
      final top = surface - thick * b.layers;
      final last = i == shown.length - 1;
      if (b.hidden) {
        paintSmoke(
          canvas,
          w,
          top,
          surface,
          y,
          seed: i,
          drift: smokeClock?.value ?? 0,
        );
        final p = swirl[i];
        if (p != null && p > 0) {
          _paintSwirl(canvas, w, top, surface, y, b.color, p, tile);
        }
        if (i > 0) {
          // Thin seam: a Hidden Layer never merges with its neighbour.
          canvas.drawRect(
            Rect.fromLTRB(-h, y - 0.75, h, y + 0.75),
            Paint()..color = StyleA.smokeSeam,
          );
        }
        y = surface = top;
        continue;
      }
      final col = StyleA.color(b.color);
      final amp = last ? wobble * g.layer : 0.0;
      final body = Path()
        ..moveTo(-h, y + 1)
        ..lineTo(-h, top);
      if (amp > 0.1) {
        final k = 2 * math.pi * 0.8 / w;
        for (var x = -w; x <= w; x += 2) {
          body.lineTo(x, top + math.sin(x * k + wobblePhase) * amp);
        }
      }
      body
        ..lineTo(h, top)
        ..lineTo(h, y + 1)
        ..close();
      canvas.drawPath(body, _fill(col, w, top, y));
      if (patterned) {
        paintPattern(
          canvas,
          Rect.fromLTRB(-w / 2, top, w / 2, y + 1),
          b.color,
          col,
          tile: tile,
        );
      }
      if (last && amp <= 0.1) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, top),
            width: w * 0.96,
            height: g.layer * 0.18,
          ),
          Paint()..color = const Color(0x47FFFFFF),
        );
      }
      y = surface = top;
    }
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outlineWidth ?? (w * 0.045).clamp(1.0, 2.5)
        ..strokeJoin = StrokeJoin.round
        ..color = StyleA.glassOutline,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - w * 0.36, h * 0.1, w * 0.12, h * 0.72),
        Radius.circular(w * 0.06),
      ),
      Paint()..color = const Color(0x38FFFFFF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx + w * 0.22, h * 0.15, w * 0.06, h * 0.4),
        Radius.circular(w * 0.03),
      ),
      Paint()..color = const Color(0x1AFFFFFF),
    );
    canvas.restore();
  }

  /// A band's horizontal gradient (darker edges) for Color [col].
  static Paint _fill(Color col, double w, double top, double bottom) =>
      Paint()
        ..shader = LinearGradient(
          colors: [
            StyleA.shade(col, -0.35),
            StyleA.shade(col, 0.12),
            StyleA.shade(col, -0.45),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromLTRB(-w / 2, top, w / 2, bottom));

  /// [bands] with each slot in [reveals] still swirling split out as its own
  /// hidden band (smoke under the swirl), plus band index → progress.
  (List<FluidBand>, Map<int, double>) _splitReveals(List<FluidBand> bands) {
    if (reveals.isEmpty) return (bands, const {});
    final active = {
      for (final MapEntry(key: j, value: p) in reveals.entries)
        if (p < 1) j: p,
    };
    final out = <FluidBand>[];
    final swirl = <int, double>{};
    var base = 0.0;
    for (final b in bands) {
      // A whole Hidden Layer still smoke in Pour bands: its swirl runs over
      // it; once done it is a plain band.
      final p = reveals[base.round()];
      if (b.hidden && p != null && _whole(base) && _whole(b.layers - 1)) {
        if (p < 1) swirl[out.length] = p;
        out.add(p < 1 ? b : FluidBand(b.color, 1));
        base += 1;
        continue;
      }
      var from = base, rest = b.layers;
      for (final j in active.keys.toList()..sort()) {
        // Only whole slots inside a visible band split out.
        if (b.hidden || j < from || j + 1 > base + b.layers + 1e-9) continue;
        if (j > from) out.add(FluidBand(b.color, j - from));
        swirl[out.length] = active[j]!;
        out.add(FluidBand(b.color, 1, hidden: true));
        rest -= j + 1 - from;
        from = j + 1.0;
      }
      if (rest > 1e-9) out.add(FluidBand(b.color, rest, hidden: b.hidden));
      base += b.layers;
    }
    return (out, swirl);
  }

  static bool _whole(double x) => (x - x.round()).abs() < 1e-9;

  /// Swirl (PRD v1.1 §4.2, prototype reveal 3) over a slot's smoke: Color
  /// [color] (with its pattern if on) in a circle growing from the "?", and
  /// a fading white ring; [p] = progress 0..1. Clipped to the slot.
  void _paintSwirl(
    Canvas canvas,
    double w,
    double top,
    double slotBottom,
    double fillBottom,
    int color,
    double p,
    double tile,
  ) {
    final c = Offset(0, (top + slotBottom) / 2);
    final r = (1 - math.pow(1 - p, 3)) * w * 1.1;
    final col = StyleA.color(color);
    final slot = Rect.fromLTRB(-w, top, w, fillBottom + 1);
    canvas.save();
    canvas.clipRect(slot);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawRect(slot, _fill(col, w, top, fillBottom));
    if (patterned) {
      paintPattern(
        canvas,
        Rect.fromLTRB(-w / 2, top, w / 2, fillBottom + 1),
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
        ..color = Color.fromRGBO(255, 255, 255, 0.6 * (1 - p)),
    );
    canvas.restore();
  }

  /// One Hidden Layer as smoke (PRD v1.1 §4.1, prototype variant A): a
  /// murky blue-grey horizontal gradient with soft puffs drifting with
  /// [drift] (seconds; 0 = their rest pose) and an italic "?" centred on its
  /// slot ([top]..[slotBottom]); the fill runs
  /// down to [fillBottom] (the round bottom for slot 0). Level frame, tube
  /// centred at x = 0, [w] wide. Never uses the Layer's Color or pattern.
  /// The reveal (#54) draws over this.
  static void paintSmoke(
    Canvas canvas,
    double w,
    double top,
    double slotBottom,
    double fillBottom, {
    int seed = 0,
    double drift = 0,
  }) {
    final hh = slotBottom - top;
    if (hh <= 0 || w <= 0) return;
    final cy = (top + slotBottom) / 2;
    final fill = Rect.fromLTRB(-w, top, w, fillBottom + 1);
    canvas.drawRect(
      fill,
      Paint()
        ..shader = const LinearGradient(
          colors: StyleA.smoke,
          stops: [0, 0.45, 1],
        ).createShader(Rect.fromLTRB(-w / 2, top, w / 2, fillBottom)),
    );
    for (var k = 0; k < 4; k++) {
      final ph = drift * 0.6 + seed * 1.7 + k * 1.9;
      final c = Offset(
        math.sin(ph) * w * 0.3,
        cy + math.cos(ph * 0.7) * hh * 0.25,
      );
      canvas.drawRect(
        fill,
        Paint()
          ..shader = RadialGradient(
            colors: const [StyleA.smokePuff, Color(0x00C8D7EB)],
          ).createShader(Rect.fromCircle(center: c, radius: w * 0.45)),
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

  @override
  bool shouldRepaint(FlaskPainter old) =>
      old.tilt != tilt ||
      old.tubeAspect != tubeAspect ||
      old.outlineWidth != outlineWidth ||
      old.patterned != patterned ||
      old.wobble != wobble ||
      old.wobblePhase != wobblePhase ||
      !mapEquals(old.reveals, reveals) ||
      old.smokeClock != smokeClock ||
      !_sameBands(old.bands, bands);

  static bool _sameBands(List<FluidBand> a, List<FluidBand> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Tapered cork with pores, filling its box (wide top, narrower bottom).
class CorkPainter extends CustomPainter {
  const CorkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height, inset = w * 0.083;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(w, 0)
        ..lineTo(w - inset, h)
        ..lineTo(inset, h)
        ..close(),
      Paint()..color = StyleA.cork,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.18),
      Paint()..color = const Color(0x22FFFFFF),
    );
    final pore = Paint()..color = StyleA.corkPores;
    final r = math.max(0.6, w * 0.035);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(w * (0.22 + i * 0.14), h * (i.isEven ? 0.4 : 0.66)),
        r,
        pore,
      );
    }
  }

  @override
  bool shouldRepaint(CorkPainter old) => false;
}
