import 'dart:math' as math;

import 'package:flaszki_logic/flaszki_logic.dart' show flaskCapacity;
import 'package:flutter/foundation.dart' show ValueListenable, mapEquals;
import 'package:flutter/widgets.dart';

import '../../play/board_layout.dart' show neckRatio;
import '../color_fill.dart';
import '../color_pattern.dart';
import 'layer_paint.dart';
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
/// Layers in [hidden] are Hidden Layers: each is its own band, never merged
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
    this.frost = 0,
    this.flash = 0,
    this.thaw,
    this.frozenColor,
    this.colorFrost = 0,
    this.colorFlash = 0,
    this.frostSeed = 0,
  }) : super(repaint: smokeClock);

  /// Frozen Color (PRD v1.2 §5.4): every visible band of this Color gets
  /// [colorFrost] (0..1, look A: wash, jagged streaks, bright top edge) and
  /// the strike's white [colorFlash]; its pattern is drawn over the frost.
  /// A Hidden Layer stays plain smoke; its frost comes with its swirl.
  final int? frozenColor;
  final double colorFrost, colorFlash;

  /// Varies the frost streaks between Flasks (no repeating tile).
  final int frostSeed;

  /// Frozen Flask rime 0..1 (PRD v1.2 §5.3, look A): ice crystals grow up
  /// the walls from the bottom over a light frost, the outline thickens and
  /// turns white, icicles hang at the lip. At 1 it reads by shape alone
  /// (thick white outline + icicles).
  final double frost;

  /// White frost flash 0..1 over the glass (strike, a tap on it frozen).
  final double flash;

  /// Thaw drips falling 0..1 (release / Cancel); null = none.
  final double? thaw;

  /// Seconds driving the smoke's soft drift (PRD v1.1 §4.1); repaints on
  /// change without a rebuild. `null` = still smoke (as at time 0).
  final ValueListenable<double>? smokeClock;

  final List<FluidBand> bands;

  /// Swirl reveals (PRD v1.1 §4.2): Layer → progress. At 0 the Layer is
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
        final box = (width: w, top: top, bottom: surface, fillBottom: y);
        paintSmoke(canvas, box, seed: i, drift: smokeClock?.value ?? 0);
        final p = swirl[i];
        if (p != null && p > 0) {
          paintSwirl(
            canvas,
            box,
            color: b.color,
            progress: p,
            patterned: patterned,
            tile: tile,
            frost: b.color == frozenColor ? colorFrost : 0,
            frostSeed: frostSeed * 31 + i,
          );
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
      canvas.drawPath(body, bandFill(col, w, top, y));
      if (b.color == frozenColor) {
        final box = (width: w, top: top, bottom: surface, fillBottom: y);
        paintColorFrost(
          canvas,
          box,
          frost: colorFrost,
          layer: thick,
          seed: frostSeed * 31 + i,
        );
        if (colorFlash > 0) {
          canvas.drawRect(
            Rect.fromLTRB(-h, top, h, y + 1),
            Paint()
              ..color = StyleA.frostWhite.withValues(alpha: 0.8 * colorFlash),
          );
        }
      }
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
    if (frost > 0 || flash > 0) _paintRime(canvas, path, g);

    final outline = outlineWidth ?? (w * 0.045).clamp(1.0, 2.5);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outline * (1 + 0.8 * frost)
        ..strokeJoin = StrokeJoin.round
        ..color = frost > 0
            ? Color.lerp(StyleA.glassOutline, StyleA.frozenOutline, frost)!
            : StyleA.glassOutline,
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
    if (frost > 0) _paintIcicles(canvas, g);
    final d = thaw;
    if (d != null && d < 1) _paintDrips(canvas, g, d);
    canvas.restore();
  }

  /// Rime (look A): a light frost wash and crystals along both walls,
  /// grown from the bottom up to [frost]; then the [flash].
  void _paintRime(Canvas canvas, Path path, FlaskGeometry g) {
    final w = g.tubeWidth, h = g.size.height, cx = g.centerX;
    canvas.save();
    canvas.clipPath(path);
    if (frost > 0) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(-w, h - h * 1.05 * frost, g.size.width + w, h),
      );
      canvas.drawRect(Offset.zero & g.size, Paint()..color = StyleA.rime);
      final line = Paint()
        ..color = StyleA.frostLine
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 22; k++) {
        final y = h * (k + 0.5) / 22;
        final len = w * (0.12 + 0.25 * _rnd(k, 1));
        final sgn = k.isOdd ? 1.0 : -1.0;
        final x0 = cx + sgn * w / 2;
        canvas.drawLine(
          Offset(x0, y),
          Offset(x0 - sgn * len, y - len * 0.4),
          line,
        );
        canvas.drawLine(
          Offset(x0 - sgn * len * 0.5, y - len * 0.2),
          Offset(x0 - sgn * len * 0.6, y + len * 0.2),
          line,
        );
      }
      canvas.restore();
    }
    if (flash > 0) {
      canvas.drawRect(
        Offset.zero & g.size,
        Paint()..color = StyleA.frostWhite.withValues(alpha: 0.75 * flash),
      );
    }
    canvas.restore();
  }

  /// Five icicles hanging under the lip, length with [frost].
  void _paintIcicles(Canvas canvas, FlaskGeometry g) {
    final w = g.tubeWidth, h = g.size.height, cx = g.centerX;
    final ice = Paint()
      ..color = StyleA.frostWhite.withValues(alpha: 0.9 * frost);
    final half = math.max(1.5, w * 0.07);
    for (var k = 0; k < 5; k++) {
      final x = cx - w * 0.55 + w * 1.1 * (k + 0.5) / 5;
      final len = h * 0.09 * (0.5 + _rnd(k, 40)) * frost;
      canvas.drawPath(
        Path()
          ..moveTo(x - half, 1)
          ..lineTo(x + half, 1)
          ..lineTo(x, 1 + len)
          ..close(),
        ice,
      );
    }
  }

  /// Thaw: drops fall from the lower glass and fade, [t] 0..1.
  void _paintDrips(Canvas canvas, FlaskGeometry g, double t) {
    final w = g.tubeWidth, h = g.size.height, cx = g.centerX;
    final r = math.max(1.6, w * 0.08);
    final paint = Paint()
      ..color = StyleA.frostWhite.withValues(alpha: 0.85 * (1 - t));
    for (var k = 0; k < 5; k++) {
      final start = _rnd(k, 7) * 0.3;
      final q = (t - start) / (1 - start);
      if (q <= 0) continue;
      final x = cx + (_rnd(k, 3) - 0.5) * w * 0.9;
      final y = h * (0.5 + 0.4 * _rnd(k, 5)) + q * q * h * 0.35;
      canvas.drawPath(
        Path()
          ..moveTo(x, y - r * 1.2)
          ..cubicTo(x + r * 0.9, y, x + r * 0.8, y + r, x, y + r)
          ..cubicTo(x - r * 0.8, y + r, x - r * 0.9, y, x, y - r * 1.2),
        paint,
      );
    }
  }

  /// Fixed pseudo-random 0..1 (as the prototype's `rnd`).
  static double _rnd(int a, int b) {
    final x = math.sin(a * 12.9898 + b * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// [bands] with each Layer in [reveals] still swirling split out as its
  /// own hidden band (smoke under the swirl), plus band index → progress.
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
        // Only whole Layers inside a visible band split out.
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
      old.frost != frost ||
      old.flash != flash ||
      old.thaw != thaw ||
      old.frozenColor != frozenColor ||
      old.colorFrost != colorFrost ||
      old.colorFlash != colorFlash ||
      old.frostSeed != frostSeed ||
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
