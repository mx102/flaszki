import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/widgets.dart';

import 'color_fill.dart';
import 'countdown_pill.dart';
import 'style/orb_painter.dart';
import 'style/style_a.dart';

/// Frozen Color chip (PRD v1.2 §5.1, §5.4, look variant A): at the right
/// end of the Goal Queue strip, an orb of the Color (its pattern when
/// patterns are on) that frosts over with [frost], and the Countdown pill
/// under it. [opacity] < 1 while the pill fades out after a Cancel.
class FrozenColorChip extends StatelessWidget {
  const FrozenColorChip({
    super.key,
    required this.status,
    this.frost = 0,
    this.opacity = 1,
    this.motion = false,
  });

  /// Orb diameter (as the small Goal Queue orbs).
  static const double orbSize = 26;

  /// Pill height (prototype: 0.85 of the board pill).
  static const double pillHeight = 18;

  final ObstacleStatus status;
  final double frost, opacity;

  /// The pill may pulse at n = 1 (Reduce Motion still wins).
  final bool motion;

  int get color => (status.obstacle as FrozenColor).color;

  @override
  Widget build(BuildContext context) {
    final chip = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          key: const ValueKey('frozen-color-orb'),
          dimension: orbSize,
          child: CustomPaint(
            painter: OrbPainter(
              color,
              patterned: ColorblindPatterns.of(context),
            ),
            foregroundPainter: frost > 0 ? OrbFrostPainter(frost) : null,
          ),
        ),
        const SizedBox(height: 2),
        status.isLive
            ? CountdownPill.of(status, height: pillHeight, motion: motion)
            : const SizedBox(height: pillHeight),
      ],
    );
    return opacity < 1 ? Opacity(opacity: opacity, child: chip) : chip;
  }
}

/// Frost over a Goal Queue orb (prototype `frostOrb`): a pale wash and a
/// white ❄, with [frost] 0..1.
class OrbFrostPainter extends CustomPainter {
  const OrbFrostPainter(this.frost);

  final double frost;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    if (r <= 0 || frost <= 0) return;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      r,
      Paint()..color = StyleA.orbFrost.withValues(alpha: 0.45 * frost),
    );
    CountdownGlyphPainter.snowflake(
      canvas,
      c,
      r * 0.6,
      StyleA.frostWhite.withValues(alpha: frost),
    );
  }

  @override
  bool shouldRepaint(OrbFrostPainter old) => old.frost != frost;
}
