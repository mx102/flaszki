import 'dart:math' as math;

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/widgets.dart';

import 'style/style_a.dart';

/// Glyph on a [CountdownPill] (PRD v1.2 §5.1).
enum CountdownGlyph {
  /// ❄: Pours to a Frozen strike.
  snow,

  /// ⇄: Pours to a Shuffle.
  swap,

  /// Drop: Pours to the release (active).
  drop,
}

/// Warning pulse rate at n = 1 (PRD v1.2 §5.2).
const double warningPulseHz = 1.6;

/// The Countdown pill `[glyph n]` in badge style (PRD v1.2 §5.1, look
/// variant A): light fill and dark number before the strike; icy blue with
/// a drop while active. At n = 1 it warns: with [motion] it pulses (scale +
/// icy glow, [warningPulseHz]); under Reduce Motion, or without [motion], a
/// steady icy glow and a thicker outline instead.
///
/// [height] is the pill's height; its width is twice that.
class CountdownPill extends StatefulWidget {
  const CountdownPill({
    super.key,
    required this.glyph,
    required this.n,
    required this.height,
    this.motion = false,
  });

  /// The pill for [status] of an Obstacle ([ObstacleStatus.isLive]).
  factory CountdownPill.of(
    ObstacleStatus status, {
    Key? key,
    required double height,
    bool motion = false,
  }) => CountdownPill(
    key: key,
    glyph: status.phase == ObstaclePhase.active
        ? CountdownGlyph.drop
        : status.obstacle is Shuffle
        ? CountdownGlyph.swap
        : CountdownGlyph.snow,
    n: status.countdown ?? 0,
    height: height,
    motion: motion,
  );

  /// Smallest pill height the board uses (glyphs stay distinct, §5.1).
  static const double minHeight = 16;

  /// Pill height for a board whose Layers are [layer] tall.
  static double heightFor(double layer) =>
      (layer * 0.62).clamp(minHeight, 24).toDouble();

  final CountdownGlyph glyph;
  final int n;
  final double height;

  /// Ambient loops allowed (the warning pulse); Reduce Motion still wins.
  final bool motion;

  /// Active: counting Pours to the release.
  bool get active => glyph == CountdownGlyph.drop;

  /// n = 1: the next Pour strikes or releases.
  bool get warning => n == 1;

  @override
  State<CountdownPill> createState() => CountdownPillState();
}

class CountdownPillState extends State<CountdownPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: Duration(microseconds: (1e6 / warningPulseHz).round()),
  );
  bool _pulsing = false;

  /// Static warning emphasis (no pulse): a steady icy glow.
  bool get glow => widget.warning && !_pulsing;

  /// Outline stroke; thicker for the static warning emphasis.
  double get outlineWidth => glow ? 2.2 : 1;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _sync(BuildContext context) {
    final on =
        widget.warning &&
        widget.motion &&
        !MediaQuery.disableAnimationsOf(context);
    if (on && !_pulse.isAnimating) _pulse.repeat();
    if (!on && _pulse.isAnimating) _pulse.reset();
    _pulsing = on;
  }

  @override
  Widget build(BuildContext context) {
    _sync(context);
    final h = widget.height;
    return SizedBox(
      width: h * 2,
      height: h,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          // 0 at rest → 1 at the peak, as the prototype's cosine.
          final p = _pulsing
              ? 0.5 - 0.5 * math.cos(_pulse.value * 2 * math.pi)
              : 0.0;
          return Transform.scale(
            scale: 1 + 0.14 * p,
            child: CustomPaint(
              painter: _PillPainter(
                glyph: widget.glyph,
                glow: glow ? 1 : p,
                outline: outlineWidth,
              ),
              child: Padding(
                padding: EdgeInsets.only(left: h * 0.9, right: h * 0.2),
                child: Center(
                  child: Text(
                    '${widget.n}',
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: StyleA.serif,
                      fontSize: h * 0.68,
                      fontWeight: FontWeight.w700,
                      fontVariations: const [FontVariation('wght', 700)],
                      height: 1,
                      color: StyleA.badgeText,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PillPainter extends CustomPainter {
  const _PillPainter({
    required this.glyph,
    required this.glow,
    required this.outline,
  });

  final CountdownGlyph glyph;
  final double glow, outline;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(h));
    final active = glyph == CountdownGlyph.drop;
    if (glow > 0) {
      canvas.drawRRect(
        r,
        Paint()
          ..color = StyleA.icyGlow.withValues(alpha: 0.95 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, 9 * glow + 0.01),
      );
    }
    canvas.drawRRect(
      r,
      Paint()..color = active ? StyleA.pillActive : StyleA.pillPending,
    );
    canvas.drawRRect(
      r.deflate(outline / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outline
        ..color = active
            ? StyleA.pillActiveOutline
            : StyleA.badgeText.withValues(alpha: 0.35),
    );
    final c = Offset(h / 2 + 1, h / 2);
    CountdownGlyphPainter(glyph).paint(canvas, Size.square(h), at: c);
  }

  @override
  bool shouldRepaint(_PillPainter old) =>
      old.glyph != glyph || old.glow != glow || old.outline != outline;
}

/// Draws a [CountdownGlyph] (prototype `snowflake` / `swapGlyph` / `drop`).
class CountdownGlyphPainter {
  const CountdownGlyphPainter(this.glyph);

  final CountdownGlyph glyph;

  /// Paints the glyph centred at [at] for a pill [box] tall.
  void paint(Canvas canvas, Size box, {required Offset at}) {
    final h = box.height;
    switch (glyph) {
      case CountdownGlyph.snow:
        snowflake(canvas, at, h * 0.32, StyleA.badgeText);
      case CountdownGlyph.swap:
        _swap(canvas, at, h * 0.3, StyleA.badgeText);
      case CountdownGlyph.drop:
        _drop(canvas, at, h * 0.3, StyleA.pillDrop);
    }
  }

  /// A six-armed ❄ of radius [r] centred at [c] (also the frosted orb).
  static void snowflake(Canvas canvas, Offset c, double r, Color col) {
    final p = Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.2, r * 0.18);
    for (var k = 0; k < 6; k++) {
      final a = k * math.pi / 3;
      Offset at(double d, double side) => Offset(
        c.dx + math.sin(a) * d + math.cos(a) * side,
        c.dy - math.cos(a) * d + math.sin(a) * side,
      );
      canvas.drawLine(c, at(r, 0), p);
      canvas.drawLine(at(r * 0.55, 0), at(r * 0.8, -r * 0.28), p);
      canvas.drawLine(at(r * 0.55, 0), at(r * 0.8, r * 0.28), p);
    }
  }

  static void _swap(Canvas canvas, Offset c, double r, Color col) {
    final line = Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.3, r * 0.2);
    final fill = Paint()..color = col;
    for (final (d, y) in [(-1.0, -0.35), (1.0, 0.35)]) {
      final yy = c.dy + r * y;
      canvas.drawLine(
        Offset(c.dx - r * d, yy),
        Offset(c.dx + r * 0.8 * d, yy),
        line,
      );
      canvas.drawPath(
        Path()
          ..moveTo(c.dx + r * d, yy)
          ..lineTo(c.dx + r * 0.45 * d, yy - r * 0.32)
          ..lineTo(c.dx + r * 0.45 * d, yy + r * 0.32)
          ..close(),
        fill,
      );
    }
  }

  static void _drop(Canvas canvas, Offset c, double r, Color col) {
    final x = c.dx, y = c.dy;
    canvas.drawPath(
      Path()
        ..moveTo(x, y - r * 1.15)
        ..cubicTo(x + r * 0.9, y, x + r * 0.8, y + r, x, y + r)
        ..cubicTo(x - r * 0.8, y + r, x - r * 0.9, y, x, y - r * 1.15),
      Paint()..color = col,
    );
  }
}
