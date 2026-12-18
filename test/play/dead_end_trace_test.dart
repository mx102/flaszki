import 'dart:async';

import 'package:flaszki/src/play/dead_end_checker.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter_test/flutter_test.dart';

/// Oracle: the exact-mode solver with a generous cap finds a solution, and
/// that solution really reaches Solved when replayed.
bool provablySolvable(BoardState s) {
  final r = solve(s, visited: VisitedKey.exact, nodeCap: 1 << 22);
  if (r.result != Solvability.solvable) return false;
  var t = s;
  for (final p in r.solution!) {
    expect(t.canPour(p.from, p.to), isTrue);
    t = t.pour(p.from, p.to).state;
  }
  return t.isSolved;
}

List<(int, int)> legalPours(BoardState s) => [
  for (var f = 0; f < s.flasks.length; f++)
    for (var t = 0; t < s.flasks.length; t++)
      if (s.canPour(f, t)) (f, t),
];

/// Pours the Game accepts now (board rules and active Obstacles).
List<(int, int)> allowedPours(Game g) => [
  for (final (f, t) in legalPours(g.state))
    if (!g.isSourceBlocked(f) && !g.isTargetBlocked(t)) (f, t),
];

enum Truth { solvable, deadEnd, unknown }

/// Brute-force oracle, independent of the solver: depth-first search over
/// every Pour the rules allow, replaying the schedule from the Obstacles'
/// own rules. No prunes. Visited key: Pour count while any Obstacle can
/// still restrict, queue position, Frozen Flask targets by identity, other
/// on-board Flasks as a multiset (they are interchangeable under the rules).
Truth bruteForce(
  BoardState start,
  List<Obstacle> schedule,
  int pourCount, {
  int cap = 100000,
}) {
  final timed = [
    for (final o in schedule)
      if (o.duration > 0) o,
  ];
  // Pending or active; a gone target means released or Cancelled.
  bool live(Obstacle o, BoardState s, int p) =>
      p < o.k + o.duration && !o.isGone(s);
  bool active(Obstacle o, BoardState s, int p) => p >= o.k && live(o, s, p);
  final targets = {
    for (final o in timed)
      if (o case FrozenFlask(:final flask)) flask,
  };
  final seen = <String>{};
  // Iterative: wasted Pours make paths long.
  final stack = [(start, pourCount)];
  while (stack.isNotEmpty) {
    final (s, p) = stack.removeLast();
    if (s.isSolved) return Truth.solvable;
    final clock = timed.any((o) => live(o, s, p)) ? p : -1;
    final others = [
      for (var i = 0; i < s.flasks.length; i++)
        if (s.isOnBoard(i) && !targets.contains(i)) '${s.flasks[i].layers}',
    ]..sort();
    final key =
        '$clock|${s.goalQueue.length}|'
        '${[for (final i in targets) s.isOnBoard(i) ? s.flasks[i].layers : 'x']}'
        '|$others';
    if (!seen.add(key)) continue;
    if (seen.length > cap) return Truth.unknown;
    final on = [
      for (final o in timed)
        if (active(o, s, p)) o,
    ];
    // Pours into an empty Flask go on the stack first, so are tried last.
    final pours = legalPours(s)
      ..sort(
        (a, b) => s.flasks[b.$2].freeSpace.compareTo(s.flasks[a.$2].freeSpace),
      );
    for (final (f, t) in pours) {
      if (on.any((o) => o.blocksSource(s, f) || o.blocksTarget(s, t))) {
        continue;
      }
      stack.add((s.pour(f, t).state, p + 1));
    }
  }
  return Truth.deadEnd;
}

void main() {
  test('over random play traces the banner is never shown on a solvable '
      'state (stale results arrive late and out of order)', () async {
    final rng = Prng.seed([25]);
    final pending = <(DeadEndQuery, Completer<bool>)>[];
    final checker = DeadEndChecker(
      run: (s) {
        final c = Completer<bool>();
        pending.add((s, c));
        return c.future;
      },
      wait: (_) => Future.value(),
    );

    var shownSteps = 0;
    var steps = 0;
    for (var trace = 0; trace < 40; trace++) {
      final game = Game(generate(1 + rng.nextInt(30)).level);
      checker.stateChanged(DeadEndQuery.of(game));
      for (var step = 0; step < 60; step++) {
        // Player action.
        final roll = rng.nextInt(20);
        final pours = legalPours(game.state);
        if (roll == 0) {
          game.restart();
          checker.stateChanged(DeadEndQuery.of(game));
        } else if (roll < 3 && game.canUndo) {
          game.undo();
          checker.stateChanged(DeadEndQuery.of(game));
        } else if (roll == 3) {
          checker.input();
        } else if (pours.isNotEmpty && !game.state.isSolved) {
          final (f, t) = pours[rng.nextInt(pours.length)];
          game.pour(f, t);
          checker.stateChanged(DeadEndQuery.of(game), afterPour: true);
        }
        // Some checks finish, in random order, possibly long after.
        await Future<void>.delayed(Duration.zero);
        for (var k = rng.nextInt(pending.length + 1); k > 0; k--) {
          final (s, c) = pending.removeAt(rng.nextInt(pending.length));
          c.complete(s.isDeadEnd);
        }
        await Future<void>.delayed(Duration.zero);

        steps++;
        if (checker.showing) {
          shownSteps++;
          expect(
            provablySolvable(game.state),
            isFalse,
            reason: 'banner on a solvable state (trace $trace, step $step)',
          );
        }
      }
    }
    // Not vacuous: random play does reach and flag Dead Ends.
    expect(shownSteps, greaterThan(steps ~/ 20));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Levels 250–350 with Obstacles: over random play the banner matches '
      'a brute-force replay of the schedule', () async {
    final rng = Prng.seed([89]);
    final checker = DeadEndChecker(
      run: (q) => Future.value(q.isDeadEnd),
      wait: (_) => Future.value(),
    );
    var flagged = 0, cleared = 0, unknown = 0, stuckActive = 0;
    final kinds = <String>{};
    var twoObstacles = 0;
    for (var n = 250; n <= 350; n++) {
      final level = generate(n).level;
      if (level.obstacles.isEmpty) continue;
      final game = Game(level);
      checker.stateChanged(DeadEndQuery.of(game));
      for (var step = 0; step < 40 && !game.state.isSolved; step++) {
        final pours = allowedPours(game);
        if (rng.nextInt(10) == 0 && game.canUndo) {
          game.undo();
          checker.stateChanged(DeadEndQuery.of(game));
        } else if (pours.isNotEmpty) {
          final (f, t) = pours[rng.nextInt(pours.length)];
          game.pour(f, t);
          checker.stateChanged(DeadEndQuery.of(game), afterPour: true);
        } else {
          break; // stuck for good: judged below, then next Level
        }
        await Future<void>.delayed(Duration.zero);
        final truth = bruteForce(
          game.state,
          level.obstacles,
          game.pours.length,
        );
        final where = 'Level $n, Pours ${game.pours}';
        switch (truth) {
          case Truth.solvable:
            expect(
              checker.showing,
              isFalse,
              reason: 'flagged solvable: $where',
            );
            cleared++;
          case Truth.deadEnd:
            expect(checker.showing, isTrue, reason: 'missed Dead End: $where');
            flagged++;
            if (allowedPours(game).isEmpty &&
                legalPours(game.state).isNotEmpty) {
              stuckActive++;
            }
          case Truth.unknown:
            unknown++;
        }
        kinds.add(level.obstacles.first.kind.name);
        if (level.obstacles.length == 2) twoObstacles++;
      }
    }
    // Not vacuous: every kind, 2-Obstacle Levels, both verdicts, and states
    // stuck only because of an active Obstacle.
    expect(kinds, {'frozenFlask', 'frozenColor', 'shuffle'});
    expect(twoObstacles, greaterThan(0));
    expect(flagged, greaterThan(0));
    expect(cleared, greaterThan(flagged));
    expect(stuckActive, greaterThan(0));
    expect(unknown, lessThan((flagged + cleared) ~/ 10));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
