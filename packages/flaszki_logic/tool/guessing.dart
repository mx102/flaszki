/// Forced Guess metrics for `metrics.dart --guessing` (PRD v1.1 §3.4,
/// ADR 0004). Dev-only: keeps its own minimal reveal logic (GLOSSARY:
/// Hidden Layer) so it does not depend on `Game`'s reveal rules.
library;

import 'package:flaszki_logic/flaszki_logic.dart';

/// What the player sees: the real board plus which Layers are still "?".
/// Hidden positions use stable Flask indices; a Hidden Layer never moves
/// without being revealed, so its Layer index stays valid.
class PlayerView {
  PlayerView(Level level)
    : state = BoardState.initial(level),
      hidden = {...level.hidden},
      obstacles = level.obstacles,
      pourCount = 0;

  PlayerView._(this.state, this.hidden, this.obstacles, this.pourCount);

  final BoardState state;
  final Set<LayerPosition> hidden;

  /// The Level's Obstacle schedule (stable Flask indices).
  final List<Obstacle> obstacles;

  /// Pours made to reach [state].
  final int pourCount;

  /// The view after the legal Pour [p], with Hidden Layers revealed when
  /// they move, become the top Layer, or their Flask becomes Completed.
  PlayerView after(Pour p) {
    final next = state.pour(p.from, p.to).state;
    final srcTop = next.flasks[p.from].layers.length - 1;
    return PlayerView._(
      next,
      {
        for (final h in hidden)
          if (!(h.$1 == p.from && h.$2 >= srcTop) &&
              !next.flasks[h.$1].isCompleted)
            h,
      },
      obstacles,
      pourCount + 1,
    );
  }
}

/// Sampled Hidden Layer arrangements of one state, each as a Level of the
/// on-board Flasks (sealed ones dropped), the remaining Goal Queue and the
/// Obstacles that can still restrict (Flask targets renumbered).
class Arrangements {
  Arrangements(this.flaskIndex, this.levels, {this.pourCount = 0});

  /// Stable Flask index of each Flask in [levels] (on-board order).
  final List<int> flaskIndex;

  /// The true arrangement first, then distinct sampled ones.
  final List<Level> levels;

  /// Pours made to reach the state; Obstacle `k`s count from the Level
  /// start.
  final int pourCount;
}

/// [obstacles] on the on-board Flasks [onBoard]: Frozen Flasks on a sealed
/// target are gone and Shuffles change nothing, so both are dropped.
List<Obstacle> _onBoardObstacles(List<Obstacle> obstacles, List<int> onBoard) =>
    [
      for (final o in obstacles)
        switch (o) {
          FrozenFlask(:final k, :final d, :final flask)
              when onBoard.contains(flask) =>
            FrozenFlask(k: k, d: d, flask: onBoard.indexOf(flask)),
          FrozenColor() => o,
          _ => null,
        },
    ].nonNulls.toList();

/// Whether an active Obstacle forbids Pour [p] after [pourCount] Pours.
bool _blocked(BoardState s, List<Obstacle> obstacles, int pourCount, Pour p) =>
    obstacles.any(
      (o) =>
          pourCount >= o.k &&
          pourCount < o.k + o.duration &&
          !o.isGone(s) &&
          (o.blocksSource(s, p.from) || o.blocksTarget(s, p.to)),
    );

/// Up to [k] arrangements consistent with [view]: the true one plus random
/// shuffles of the Hidden Layers' Colors over the "?" positions, kept only
/// if no Flask holding a "?" is Completed (the player would see it revealed)
/// and the state is solvable. At most [tries] shuffles.
Arrangements sampleArrangements(
  PlayerView view, {
  required int k,
  required Prng rng,
  int tries = 64,
}) {
  final s = view.state;
  final onBoard = [
    for (var f = 0; f < s.flasks.length; f++)
      if (s.isOnBoard(f)) f,
  ];
  final truth = [for (final f in onBoard) s.flasks[f].layers];
  final slots = [for (final (f, j) in view.hidden) (onBoard.indexOf(f), j)];
  final obstacles = _onBoardObstacles(view.obstacles, onBoard);
  Level toLevel(List<List<int>> flasks) => Level(
    flasks: flasks.map(Flask.new),
    goalQueue: s.goalQueue,
    obstacles: obstacles,
  );
  final levels = [toLevel(truth)];
  final seen = {levels.first};
  final colors = [for (final (f, j) in slots) truth[f][j]];
  for (var t = 0; t < tries && levels.length < k; t++) {
    rng.shuffle(colors);
    final flasks = [
      for (final l in truth) [...l],
    ];
    for (var i = 0; i < slots.length; i++) {
      flasks[slots[i].$1][slots[i].$2] = colors[i];
    }
    final l = toLevel(flasks);
    if (seen.contains(l)) continue;
    if (slots.any((p) => l.flasks[p.$1].isCompleted)) continue;
    final r = solve(
      BoardState.initial(l),
      obstacles: obstacles,
      pourCount: view.pourCount,
    );
    if (r.result != Solvability.solvable) continue;
    seen.add(l);
    levels.add(l);
  }
  return Arrangements(onBoard, levels, pourCount: view.pourCount);
}

/// Verdict on one state.
class Verdict {
  const Verdict(this.forcedGuess, this.capHits);

  /// No Pour is safe in every sampled arrangement.
  final bool forcedGuess;

  /// Dead End checks that hit the node cap (counted as safe). Checks stop
  /// at the first safe Pour, so this counts only the checks actually run.
  final int capHits;
}

/// Judges the state [a] samples: a Pour is safe if no arrangement makes it
/// a Dead End (exact solver playing the Obstacle schedule, PRD v1.2 §6; a
/// cap hit counts as safe). Pours an active Obstacle forbids are no option.
/// [tryFirst] (stable indices, e.g. the solver's next Pour) is tried before
/// the others.
Verdict judge(Arrangements a, {Pour? tryFirst, int nodeCap = defaultNodeCap}) {
  final boards = [for (final l in a.levels) BoardState.initial(l)];
  final obstacles = a.levels.first.obstacles;
  final n = a.flaskIndex.length;
  final pours = [
    for (var s = 0; s < n; s++)
      for (var d = 0; d < n; d++)
        if (boards.first.canPour(s, d) &&
            !_blocked(boards.first, obstacles, a.pourCount, Pour(s, d)))
          Pour(s, d),
  ];
  if (tryFirst != null) {
    final first = Pour(
      a.flaskIndex.indexOf(tryFirst.from),
      a.flaskIndex.indexOf(tryFirst.to),
    );
    if (pours.remove(first)) pours.insert(0, first);
  }
  var capHits = 0;
  for (final p in pours) {
    var safe = true;
    for (final b in boards) {
      final r = solve(
        b.pour(p.from, p.to).state,
        nodeCap: nodeCap,
        visited: VisitedKey.exact,
        obstacles: obstacles,
        pourCount: a.pourCount + 1,
      ).result;
      if (r == Solvability.unknown) capHits++;
      if (r == Solvability.unsolvable) {
        safe = false;
        break;
      }
    }
    if (safe) return Verdict(false, capHits);
  }
  return Verdict(true, capHits);
}

/// First seed word of the sampling stream ("GUES").
const int guessTag = 0x47554553;

/// Forced Guess metrics of one Level.
class LevelGuessing {
  const LevelGuessing(this.pathStates, this.forcedGuesses, this.capHits);

  /// States along the solution, before each Pour.
  final int pathStates;
  final int forcedGuesses;
  final int capHits;

  /// Forced Guesses per path state.
  double get share => pathStates == 0 ? 0 : forcedGuesses / pathStates;
}

/// Replays [solution] of Level [n]; judges each state that still has a "?"
/// over [k] sampled arrangements, seeded `[guessTag, n]`.
LevelGuessing measureLevel(
  int n,
  Level level,
  List<Pour> solution, {
  int k = 16,
  int nodeCap = defaultNodeCap,
}) {
  final rng = Prng.seed([guessTag, n]);
  var view = PlayerView(level);
  var forced = 0, capHits = 0;
  for (final p in solution) {
    if (view.hidden.isNotEmpty) {
      final v = judge(
        sampleArrangements(view, k: k, rng: rng),
        tryFirst: p,
        nodeCap: nodeCap,
      );
      if (v.forcedGuess) forced++;
      capHits += v.capHits;
    }
    view = view.after(p);
  }
  return LevelGuessing(solution.length, forced, capHits);
}
