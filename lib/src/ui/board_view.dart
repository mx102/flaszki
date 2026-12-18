import 'dart:math' as math;

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../play/board_layout.dart';
import '../play/goal_queue_view.dart';
import 'anim/juice.dart';
import 'anim/obstacle_fx.dart';
import 'anim/pour_fx_painter.dart';
import 'countdown_pill.dart';
import 'flask_view.dart';
import 'shake.dart';
import 'style/backdrop_painter.dart';
import 'style/flask_painter.dart' show FlaskGeometry, FluidBand;

/// Reflow / lift durations; short so input is never blocked (PRD §4.2).
const reflowDuration = Duration(milliseconds: 250);
const liftDuration = Duration(milliseconds: 120);

/// Undo across a seal: quick reverse reflow (PRD §4.3).
const reverseReflowDuration = Duration(milliseconds: 140);

/// The board: on-board Flasks in an auto grid of fixed-size cells; the whole
/// cell is the tap target; taps elsewhere call [onTapEmpty]. Seals reflow
/// the remaining Flasks into a tighter grid at the same size.
///
/// Pour / seal juice (#27) is drawn from [juice] at time [now]: the source
/// glass moves beside the target and tilts while its cell (the tap target)
/// stays put; sealed Flasks stay in the grid as ghosts (cork drop, fly to
/// the NEXT orb at [orbCenter]) until their seal ends, then the grid reflows.
class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.state,
    required this.metrics,
    required this.selected,
    required this.shakes,
    required this.onTapFlask,
    required this.onTapEmpty,
    this.juice,
    this.now = 0,
    this.reflow = reflowDuration,
    this.orbCenter,
    this.hidden = const [],
    this.smokeClock,
    this.obstacles,
    this.pillMotion = false,
    this.headroom = 0,
  });

  /// Space between the top of this board and what sits above it (the Goal
  /// Queue strip); the Shuffle pill centres in it (PRD v1.2 §5.1).
  final double headroom;

  /// Obstacle view layer (PRD v1.2 §5), read at [now]: Countdown pill,
  /// frost.
  final ObstacleFx? obstacles;

  /// Countdown pill may pulse at n = 1 (Reduce Motion still wins).
  final bool pillMotion;

  final BoardState state;

  /// Hidden Layers still hidden on [state] (`Game.hidden`), drawn as smoke.
  final List<LayerPosition> hidden;

  /// Drives the drift of the smoke (PRD v1.1 §4.1); `null` = still.
  final ValueListenable<double>? smokeClock;
  final BoardMetrics metrics;
  final int? selected;

  /// Flask index → shake counter; a change plays one shake.
  final Map<int, int> shakes;
  final ValueChanged<int> onTapFlask;
  final VoidCallback onTapEmpty;

  final Juice? juice;
  final double now;
  final Duration reflow;

  /// NEXT orb centre in this board's coordinates, if known.
  final Offset? Function()? orbCenter;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final j = juice;
      final ghosts = j?.ghosts(now) ?? const <int>{};
      // Drawn by board slot (Shuffle, PRD v1.2 §3.3).
      final order =
          obstacles?.slots ?? List.generate(state.flasks.length, (i) => i);
      final shown = [
        for (final i in order)
          if (state.isOnBoard(i) || ghosts.contains(i)) i,
      ];
      final cells = placeCells(
        metrics,
        shown.length,
        box.maxWidth,
        box.maxHeight,
      );
      // Badges number the Goal Queue as the strip shows it: seals still
      // flying hold the first entries, in seal order (#58).
      final flying = [
        for (final s in j?.seals ?? const <SealAnim>[])
          if (now < s.end) s,
      ];
      final waiting = {
        for (final MapEntry(key: i, value: q) in waitingPositions(
          state,
        ).entries)
          i: q + flying.length,
        for (final (q, s) in flying.indexed)
          if (!s.dropsCork && now < s.start) s.flask: q + 1,
      };
      final smoke = layersByFlask(hidden);
      final l = metrics.layerHeight;
      final gw = metrics.glassWidth, gh = metrics.glassHeight;
      final geo = FlaskGeometry(Size(gw, gh));
      // Shelf line just under each row's glass bottoms (PRD §5).
      final shelves = {
        for (final c in cells) c.top + c.height - l * gapYRatio / 2 + l * 0.15,
      }.toList();
      Offset centerOf(CellRect c) => Offset(
        c.left + c.width / 2,
        c.top + c.height - l * gapYRatio / 2 - gh / 2,
      );
      Offset glassCenter(int k) => centerOf(cells[k]);
      // Shuffle (PRD v1.2 §5.5): movers fly from where they stood, in arcs,
      // all at once; the same arcs under Reduce Motion.
      final flight = obstacles?.flightAt(now);
      final flewFrom = <int, Offset>{};
      if (flight != null) {
        final on = shown.toSet();
        final was = [
          for (final i in flight.from)
            if (on.contains(i)) i,
        ];
        final old = placeCells(
          metrics,
          was.length,
          box.maxWidth,
          box.maxHeight,
        );
        for (var k = 0; k < was.length; k++) {
          flewFrom[was[k]] = centerOf(old[k]);
        }
      }
      final slot = {for (var k = 0; k < shown.length; k++) shown[k]: k};
      final pillHeight = CountdownPill.heightFor(l);
      final fading = obstacles?.fadingAt(now);
      final colorFrost = obstacles?.colorFrostAt(now);
      // Frozen Flask: the pill sits on its target (PRD v1.2 §5.1).
      ({ObstacleStatus status, double opacity})? pillOn(int i) {
        final c = obstacles?.countdown;
        if (c?.obstacle case FrozenFlask(:final flask) when flask == i) {
          return (status: c!, opacity: 1);
        }
        if (fading?.status.obstacle case FrozenFlask(:final flask)
            when flask == i) {
          return (status: fading!.status, opacity: fading.opacity);
        }
        return null;
      }

      // Shuffle: one pill for the board, centred between the Goal Queue
      // strip and the top glasses; it marks no Flask (PRD v1.2 §5.1).
      Widget? boardPill;
      final c = obstacles?.countdown;
      final shuffle = c != null && c.obstacle is Shuffle
          ? (status: c, opacity: 1.0)
          : fading != null && fading.status.obstacle is Shuffle
          ? (status: fading.status, opacity: fading.opacity)
          : null;
      if (shuffle != null && cells.isNotEmpty) {
        final gapTop = -headroom;
        final gapBottom = glassCenter(0).dy - gh / 2;
        final cy = (gapTop + gapBottom) / 2;
        final pill = CountdownPill.of(
          shuffle.status,
          height: pillHeight,
          motion: pillMotion,
        );
        boardPill = Positioned(
          key: const ValueKey('countdown-board'),
          left: box.maxWidth / 2 - pillHeight,
          top: cy - pillHeight / 2,
          width: pillHeight * 2,
          height: pillHeight,
          child: IgnorePointer(
            child: shuffle.opacity < 1
                ? Opacity(opacity: shuffle.opacity, child: pill)
                : pill,
          ),
        );
      }

      final fx = <PourFx>[];
      final views = <int, Widget>{};
      final front = <int>{};
      for (var k = 0; k < shown.length; k++) {
        final i = shown[k];
        final home = glassCenter(k);
        var offset = Offset.zero;
        var tilt = 0.0, wobble = 0.0, phase = 0.0, scale = 1.0, alpha = 1.0;
        double? cork;
        List<FluidBand>? bands;
        final p = j?.pourOf(i);
        final ts = p == null ? null : slot[p.to];
        final ss = p == null ? null : slot[p.from];
        if (p != null && ts != null && ss != null) {
          final f = p.frameAt(now);
          final target = glassCenter(ts);
          final side = target.dx >= glassCenter(ss).dx ? 1.0 : -1.0;
          if (i == p.from) {
            bands = f.source;
            tilt = side * f.tilt;
            final mouth = Offset(
              target.dx - side * gw * 0.15,
              target.dy - gh / 2 - gh * 0.2,
            );
            final park = Offset(
              mouth.dx - gh / 2 * math.sin(side * f.fullTilt),
              mouth.dy + gh / 2 * math.cos(f.fullTilt),
            );
            offset = (park - home) * f.approach;
            front.add(i);
            final c = home + offset;
            final m = Offset(
              c.dx + gh / 2 * math.sin(tilt),
              c.dy - gh / 2 * math.cos(tilt),
            );
            final level = f.target.fold(0.0, (a, b) => a + b.layers);
            final topLeft = target - Offset(gw / 2, gh / 2);
            fx.add(
              PourFx(
                mouth: m,
                surface: topLeft + Offset(gw / 2, geo.layerTop(level - 1)),
                side: side,
                color: p.color,
                stream: f.stream,
                tube: Rect.fromLTRB(
                  topLeft.dx + geo.centerX - geo.tubeWidth / 2,
                  topLeft.dy,
                  topLeft.dx + geo.centerX + geo.tubeWidth / 2,
                  topLeft.dy + geo.fluidBottom,
                ),
                layer: l,
                pourStart: p.timing.move,
                pourLength: p.timing.pour,
                t: now - p.start,
                seed: p.start.hashCode ^ p.from,
              ),
            );
          } else {
            bands = f.target;
            wobble = f.wobble;
            phase = f.wobblePhase;
            final drop = p.waitingCorkAt(now);
            if (drop != null && drop < 1) cork = drop;
          }
        }
        final s = j?.sealOf(i);
        if (s != null && ghosts.contains(i) && now >= s.start) {
          final f = s.frameAt(now);
          cork = f.cork;
          if (f.fly > 0) {
            final orb = orbCenter?.call() ?? Offset(box.maxWidth / 2, -l * 2);
            offset =
                (orb - home) * f.fly +
                Offset(0, -math.sin(f.fly * math.pi) * l * 1.6);
            scale = f.scale;
            alpha = f.opacity;
            front.add(i);
          }
        }
        final start = flewFrom[i];
        if (flight != null && start != null && start != home) {
          final e = easeInOut(flight.t);
          final arc = math.sin(math.pi * e);
          offset += (start - home) * (1 - e) + Offset(0, -arc * gh * 0.5);
          scale *= 1 + 0.12 * arc;
          front.add(i);
        }
        final swirls = j?.revealsOf(i, now) ?? const <int, double>{};
        final pill = pillOn(i);
        Widget glass = FlaskView(
          index: i,
          flask: state.flasks[i],
          metrics: metrics,
          waitingPosition: waiting[i],
          bands: bands,
          tilt: tilt,
          wobble: wobble,
          wobblePhase: phase,
          corkDrop: cork,
          hidden: smoke[i] ?? const {},
          reveals: swirls,
          smokeClock: smoke.containsKey(i) || swirls.isNotEmpty
              ? smokeClock
              : null,
          frost: obstacles?.flaskAt(i, now) ?? FrostLook.none,
          countdown: pill == null
              ? null
              : CountdownPill.of(
                  pill.status,
                  height: pillHeight,
                  motion: pillMotion,
                ),
          countdownOpacity: pill?.opacity ?? 1,
          colorFrost: colorFrost,
        );
        if (offset != Offset.zero || scale != 1 || alpha != 1) {
          glass = Transform.translate(
            offset: offset,
            child: Transform.scale(
              scale: scale,
              child: Opacity(opacity: alpha, child: glass),
            ),
          );
        }
        views[i] = glass;
      }

      Widget cell(int k) {
        final i = shown[k];
        final ghost = ghosts.contains(i);
        return AnimatedPositioned(
          // A new board slot (Shuffle, Undo, Restart) jumps; the glass
          // flies there on its own. Seal reflows slide.
          key: ValueKey((i, order.indexOf(i))),
          duration: reflow,
          curve: Curves.easeOut,
          left: cells[k].left,
          top: cells[k].top,
          width: cells[k].width,
          height: cells[k].height,
          child: IgnorePointer(
            ignoring: ghost,
            child: GestureDetector(
              key: ValueKey('flask-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onTapFlask(i),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: l * gapYRatio / 2),
                  child: AnimatedSlide(
                    duration: liftDuration,
                    curve: Curves.easeOut,
                    offset: Offset(
                      0,
                      selected == i ? -metrics.lift / metrics.glassHeight : 0,
                    ),
                    child: Shake(
                      trigger: shakes[i] ?? 0,
                      amplitude: l * 0.3,
                      child: views[i]!,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapEmpty,
              child: CustomPaint(painter: ShelfPainter(shelves)),
            ),
          ),
          ?boardPill,
          // Moving glasses (pouring sources, flying seals) draw on top.
          for (var k = 0; k < shown.length; k++)
            if (!front.contains(shown[k])) cell(k),
          for (var k = 0; k < shown.length; k++)
            if (front.contains(shown[k])) cell(k),
          if (fx.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: PourFxPainter(fx)),
              ),
            ),
        ],
      );
    },
  );
}
