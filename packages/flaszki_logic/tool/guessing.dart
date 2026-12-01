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
      hidden = {...level.hidden};

  PlayerView._(this.state, this.hidden);

  final BoardState state;
  final Set<LayerPosition> hidden;

  /// The view after the legal Pour [p], with Hidden Layers revealed when
  /// they move, become the top Layer, or their Flask becomes Completed.
  PlayerView after(Pour p) {
    final next = state.pour(p.from, p.to).state;
    final srcTop = next.flasks[p.from].layers.length - 1;
    return PlayerView._(next, {
      for (final h in hidden)
        if (!(h.$1 == p.from && h.$2 >= srcTop) &&
            !next.flasks[h.$1].isCompleted)
          h,
    });
  }
}

/// Sampled Hidden Layer arrangements of one state, each as a Level of the
/// on-board Flasks (sealed ones dropped) and the remaining Goal Queue.
class Arrangements {
  Arrangements(this.flaskIndex, this.levels);

  /// Stable Flask index of each Flask in [levels] (on-board order).
  final List<int> flaskIndex;

  /// The true arrangement first, then distinct sampled ones.
  final List<Level> levels;
}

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
  Level toLevel(List<List<int>> flasks) =>
      Level(flasks: flasks.map(Flask.new), goalQueue: s.goalQueue);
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
    if (solve(BoardState.initial(l)).result != Solvability.solvable) continue;
    seen.add(l);
    levels.add(l);
  }
  return Arrangements(onBoard, levels);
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
/// a Dead End (exact solver; a cap hit counts as safe). [tryFirst] (stable
/// indices, e.g. the solver's next Pour) is tried before the others.
Verdict judge(Arrangements a, {Pour? tryFirst, int nodeCap = defaultNodeCap}) {
  final boards = [for (final l in a.levels) BoardState.initial(l)];
  final n = a.flaskIndex.length;
  final pours = [
    for (var s = 0; s < n; s++)
      for (var d = 0; d < n; d++)
        if (boards.first.canPour(s, d)) Pour(s, d),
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
