/// Level generator (ADR 0002): seeded random deal + queue-order solver
/// verification with deterministic retries. Pure and synchronous.
library;

import 'board_state.dart';
import 'curve.dart';
import 'game.dart' show Pour;
import 'level.dart';
import 'obstacle.dart';
import 'prng.dart';
import 'solver.dart';

/// Version of the generator algorithm (generator, curve, PRNG, caps). Part of
/// the seed; bump on any change that alters Level N. Independent of the app
/// version.
const int generatorVersion = 1;

/// Version of the hidden pass and `hiddenLayers` (ADR 0002 amendment). Part
/// of the hidden pass's seed; bump on any change that alters which Layers of
/// Level N are hidden. Changes only Levels ≥ 100; never bumps
/// [generatorVersion].
const int hiddenLayerVersion = 1;

/// First seed word of the hidden pass ("HIDE"), so its stream never matches
/// a deal stream `[generatorVersion, N, attempt]`.
const int hiddenTag = 0x48494445;

/// Version of the Obstacle pass and `obstacles` (ADR 0002 amendment, PRD
/// v1.2 §4.2). Part of the pass's seed; bump on any change that alters the
/// Obstacles of Level N. Changes only Levels ≥ 250; never bumps
/// [generatorVersion] or [hiddenLayerVersion].
const int obstacleVersion = 1;

/// First seed word of the Obstacle pass ("OBST").
const int obstacleTag = 0x4F425354;

/// Draws of the Obstacle pass before the Level ships with no Obstacle.
const int obstacleMaxDraws = 10;

/// Attempts per params set before the fallback (ADR 0002).
const int maxAttempts = 10;

/// Verifies a dealt board; must be deterministic. Default: [solve] in hash
/// mode with [defaultNodeCap].
typedef LevelVerifier = SolveReport Function(BoardState start);

/// A generated Level plus offline-tuning metrics (never used as filters).
class GeneratedLevel {
  const GeneratedLevel({
    required this.levelNumber,
    required this.level,
    required this.params,
    required this.attempts,
    required this.usedFallback,
    required this.report,
    this.obstacleDraws = 0,
    this.obstacleFallback = false,
    this.obstacleSolution,
  });

  final int levelNumber;
  final Level level;

  /// Params actually dealt: `curve(N)`, or with one extra empty Flask when
  /// [usedFallback].
  final LevelParams params;

  /// Seeds tried in total, including those rejected (1-based count).
  final int attempts;

  final bool usedFallback;

  /// Solver report of the accepted deal: `B − C`, nodes, solution.
  final SolveReport report;

  /// Draws the Obstacle pass used (0 when `obstacles(N)` is empty).
  final int obstacleDraws;

  /// Every draw was rejected, so the Level ships with no Obstacle.
  final bool obstacleFallback;

  /// Solution found when verifying Frozen Obstacles; null otherwise.
  final List<Pour>? obstacleSolution;

  /// A solution from the Level start that respects its Obstacles.
  List<Pour> get solution => obstacleSolution ?? report.solution!;
}

/// Result of [placeObstacles].
/// [solution] is the verifying solve's, for Frozen kinds.
typedef ObstaclePass = ({
  List<Obstacle> obstacles,
  int draws,
  List<Pour>? solution,
});

/// Obstacle pass (PRD v1.2 §4.2, ADR 0002 amendment) for Level [n] whose
/// accepted deal is [level] with `B − C` = [mergeLowerBound]. Per draw
/// `0..obstacleMaxDraws-1`, with stream `[obstacleTag, obstacleVersion, n,
/// draw]`, each planned Obstacle gets its strike Pour k (uniform in its
/// window, after the previous Obstacle's release) and then its target: a
/// starting Flask, a Color of the Level, or a cycle of m starting Flasks
/// (Shuffle). Frozen draws must pass [solve] with the schedule; Shuffle is
/// not verified. All draws rejected → no Obstacles (never throws). Never
/// reads Hidden Layers.
ObstaclePass placeObstacles(int n, Level level, int mergeLowerBound) {
  final plan = obstacles(n);
  if (plan.isEmpty) return (obstacles: const [], draws: 0, solution: null);
  final flasks = level.flasks.length;
  final colors = level.goalQueue.toSet().toList()..sort();
  final start = BoardState.initial(level);
  for (var draw = 0; draw < obstacleMaxDraws; draw++) {
    final rng = Prng.seed([obstacleTag, obstacleVersion, n, draw]);
    final drawn = <Obstacle>[];
    for (final p in plan) {
      var lo = _ceilPercent(p.lo, mergeLowerBound);
      final hi = _max1(p.hi * mergeLowerBound ~/ 100 - 1);
      if (drawn.isNotEmpty) {
        final prev = drawn.last;
        if (lo <= prev.k + prev.duration) lo = prev.k + prev.duration + 1;
      }
      if (lo > hi) break;
      final k = lo + rng.nextInt(hi - lo + 1);
      drawn.add(switch (p.kind) {
        ObstacleKind.frozenFlask => FrozenFlask(
          k: k,
          d: p.durationOrCycle,
          flask: rng.nextInt(flasks),
        ),
        ObstacleKind.frozenColor => FrozenColor(
          k: k,
          d: p.durationOrCycle,
          color: colors[rng.nextInt(colors.length)],
        ),
        ObstacleKind.shuffle => Shuffle(
          k: k,
          cycle: _cycle(rng, flasks, p.durationOrCycle),
        ),
      });
    }
    if (drawn.length < plan.length) continue;
    List<Pour>? solution;
    if (plan.first.kind != ObstacleKind.shuffle) {
      final r = solve(start, obstacles: drawn);
      if (r.result != Solvability.solvable) continue;
      solution = r.solution;
    }
    return (
      obstacles: List<Obstacle>.unmodifiable(drawn),
      draws: draw + 1,
      solution: solution,
    );
  }
  return (
    obstacles: const <Obstacle>[],
    draws: obstacleMaxDraws,
    solution: null,
  );
}

/// First [m] (at most [flasks]) of a shuffled list of starting Flasks.
List<int> _cycle(Prng rng, int flasks, int m) {
  final order = List.generate(flasks, (i) => i);
  rng.shuffle(order);
  return order.sublist(0, m < flasks ? m : flasks);
}

int _max1(int x) => x < 1 ? 1 : x;

/// `max(1, ⌈percent · x / 100⌉)` in integers.
int _ceilPercent(int percent, int x) => _max1((percent * x + 99) ~/ 100);

SolveReport _defaultVerify(BoardState s) => solve(s);

/// Generates Level [n] (1-based).
///
/// Attempts `0..maxAttempts-1` deal `curve(n)` with seed
/// `[generatorVersion, n, attempt]`; if all fail, attempts
/// `maxAttempts..2·maxAttempts-1` deal the same params with one extra empty
/// Flask. Throws [StateError] if the fallback also fails (never happens for
/// Levels 1–500; see `tool/metrics.dart`).
GeneratedLevel generate(int n, {LevelVerifier verify = _defaultVerify}) {
  final base = curve(n);
  final fallback = LevelParams(
    base.colorCount,
    base.flasksPerColor,
    emptyFlasks: base.emptyFlasks + 1,
  );
  for (var attempt = 0; attempt < 2 * maxAttempts; attempt++) {
    final isFallback = attempt >= maxAttempts;
    final params = isFallback ? fallback : base;
    final level = _deal(params, Prng.seed([generatorVersion, n, attempt]));
    if (level == null) continue;
    final report = verify(BoardState.initial(level));
    if (report.result != Solvability.solvable) continue;
    final pass = placeObstacles(n, level, report.mergeLowerBound);
    return GeneratedLevel(
      levelNumber: n,
      level: Level(
        flasks: level.flasks,
        goalQueue: level.goalQueue,
        hidden: _hide(level, n),
        obstacles: pass.obstacles,
      ),
      params: params,
      attempts: attempt + 1,
      usedFallback: isFallback,
      report: report,
      obstacleDraws: pass.draws,
      obstacleFallback: pass.draws > 0 && pass.obstacles.isEmpty,
      obstacleSolution: pass.solution,
    );
  }
  throw StateError('Level $n: no solvable deal (generator v$generatorVersion)');
}

/// Hidden pass (PRD v1.1 §3.2): picks `hiddenLayers(n)` non-top Layers of
/// full Flasks with its own stream `[hiddenTag, hiddenLayerVersion, n]`,
/// after the deal is accepted. Colour-blind: looks only at positions.
/// Per-Flask counts differ by at most 1 (which Flasks get the extra is
/// random); positions within a Flask are uniform among its non-top Layers.
/// Never re-verifies; a count that can't fit is a bug ([StateError]).
List<LayerPosition> _hide(Level level, int n) {
  final count = hiddenLayers(n);
  if (count == 0) return const [];
  final full = [
    for (var f = 0; f < level.flasks.length; f++)
      if (level.flasks[f].isFull) f,
  ];
  const slots = flaskCapacity - 1; // non-top Layers of a full Flask
  final each = count ~/ full.length;
  final extra = count % full.length;
  if (each + (extra > 0 ? 1 : 0) > slots) {
    throw StateError('Level $n: $count Hidden Layers do not fit');
  }
  final rng = Prng.seed([hiddenTag, hiddenLayerVersion, n]);
  // Shuffled Flask order: the first `extra` get one more.
  final order = [...full];
  rng.shuffle(order);
  final perFlask = List.filled(level.flasks.length, 0);
  for (var i = 0; i < order.length; i++) {
    perFlask[order[i]] = each + (i < extra ? 1 : 0);
  }
  // Then, Flask by Flask in index order, a uniform subset of its slots.
  final hidden = <LayerPosition>[];
  for (final f in full) {
    if (perFlask[f] == 0) continue;
    final layers = List.generate(slots, (i) => i);
    rng.shuffle(layers);
    for (final l in layers.take(perFlask[f])) {
      hidden.add((f, l));
    }
  }
  return hidden;
}

/// Deals [p]: Fisher–Yates over all Layers into full Flasks (then the empty
/// Flasks), then Fisher–Yates over the Goal Queue multiset, same stream.
/// Null when a Flask starts Completed.
Level? _deal(LevelParams p, Prng rng) {
  final layers = <int>[
    for (var c = 0; c < p.colorCount; c++)
      for (var k = 0; k < p.flasksPerColor * p.capacity; k++) c,
  ];
  rng.shuffle(layers);
  final queue = <int>[
    for (var c = 0; c < p.colorCount; c++)
      for (var k = 0; k < p.flasksPerColor; k++) c,
  ];
  rng.shuffle(queue);
  final flasks = <Flask>[
    for (var i = 0; i < layers.length; i += p.capacity)
      Flask(layers.sublist(i, i + p.capacity)),
    for (var i = 0; i < p.emptyFlasks; i++) Flask(const []),
  ];
  if (flasks.any((f) => f.isCompleted)) return null;
  return Level(flasks: flasks, goalQueue: queue);
}
