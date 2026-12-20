/// `--obstacles` metrics for one Level (PRD v1.2 §4.3): tuning only, no
/// thresholds, never a filter.
library;

import 'package:flaszki_logic/flaszki_logic.dart';

/// When an Obstacle was Cancelled along the path.
enum CancelPoint {
  /// Its target went at or before Pour #k: it never struck.
  beforeStrike,

  /// Its target went during the active span.
  whileActive,
}

/// Obstacle metrics of one Level.
class ObstacleMetrics {
  const ObstacleMetrics({
    required this.obstacles,
    required this.lengthWithout,
    required this.lengthWith,
    required this.nodesWithout,
    required this.nodesWith,
    required this.cancelled,
    required this.survivors,
    required this.deadEndChecks,
    required this.deadEndMs,
    required this.deadEndCapHits,
    required this.deadEndsFlagged,
  });

  final List<Obstacle> obstacles;

  /// Solver (generator mode) solution length and nodes without and with the
  /// Obstacles, on the same deal. Null for Shuffle (it never changes the
  /// search) and for a Level without Obstacles.
  final int? lengthWithout, lengthWith, nodesWithout, nodesWith;

  /// Per Obstacle: where it was Cancelled along the path, or null.
  final List<CancelPoint?> cancelled;

  /// Per Obstacle: Shuffle survivors at the strike (Cancelled below 2);
  /// null for Frozen kinds or a strike the path never reached.
  final List<int?> survivors;

  /// Exact Dead End checks run at the warning, right after the strike and
  /// at the last active Pour of each Obstacle (unsolved states only).
  final int deadEndChecks;

  /// Worst wall time of those checks (0 when none ran).
  final double deadEndMs;

  /// Checks that hit the node cap (unknown: no hint).
  final int deadEndCapHits;

  /// Checks that judged a state on the path a Dead End: a bug, since the
  /// path solves the Level.
  final int deadEndsFlagged;

  /// Solution length Δ (with − without); null when not measured.
  int? get lengthDelta =>
      lengthWith == null ? null : lengthWith! - lengthWithout!;
}

/// Measures [level]'s Obstacles. [path] defaults to the solver's solution
/// with the Obstacles; it is replayed through [Game] (Obstacles live) for
/// the Cancel, Shuffle and Dead End figures.
ObstacleMetrics measureObstacles(Level level, {List<Pour>? path}) {
  final obstacles = level.obstacles;
  final start = BoardState.initial(level);
  final frozen = obstacles.any((o) => o is! Shuffle);
  SolveReport? without, withObstacles;
  if (frozen) {
    without = solve(start);
    withObstacles = solve(start, obstacles: obstacles);
  }
  path ??=
      (withObstacles ?? solve(start, obstacles: obstacles)).solution ??
      (throw StateError('Level not solvable with its Obstacles'));

  // Pour counts to check: warning (k − 1), strike (k), last active (k+D−1).
  final checkAt = <int>{
    for (final o in obstacles) ...[o.k - 1, o.k, o.k + o.duration - 1],
  };
  final cancelled = List<CancelPoint?>.filled(obstacles.length, null);
  final survivors = List<int?>.filled(obstacles.length, null);
  var checks = 0, capHits = 0, flagged = 0;
  var worstMs = 0.0;
  final sw = Stopwatch();
  final game = Game(level);
  for (var p = 0; ; p++) {
    final status = game.obstacles;
    for (var i = 0; i < obstacles.length; i++) {
      final o = obstacles[i];
      if (cancelled[i] == null && status[i].phase == ObstaclePhase.cancelled) {
        cancelled[i] = p <= o.k
            ? CancelPoint.beforeStrike
            : CancelPoint.whileActive;
      }
      if (o is Shuffle && p == o.k) {
        survivors[i] = o.survivors(game.state).length;
      }
    }
    if (game.state.isSolved) break;
    if (checkAt.contains(p)) {
      sw
        ..reset()
        ..start();
      final r = solve(
        game.state,
        visited: VisitedKey.exact,
        obstacles: obstacles,
        pourCount: p,
      ).result;
      sw.stop();
      checks++;
      final ms = sw.elapsedMicroseconds / 1000;
      if (ms > worstMs) worstMs = ms;
      if (r == Solvability.unknown) capHits++;
      if (r == Solvability.unsolvable) flagged++;
    }
    if (p == path.length) break;
    final pour = path[p];
    if (game.pour(pour.from, pour.to) == null) {
      throw StateError('Pour #${p + 1} $pour is illegal');
    }
  }
  return ObstacleMetrics(
    obstacles: obstacles,
    lengthWithout: without?.solutionLength,
    lengthWith: withObstacles?.solutionLength,
    nodesWithout: without?.nodes,
    nodesWith: withObstacles?.nodes,
    cancelled: cancelled,
    survivors: survivors,
    deadEndChecks: checks,
    deadEndMs: worstMs,
    deadEndCapHits: capHits,
    deadEndsFlagged: flagged,
  );
}
