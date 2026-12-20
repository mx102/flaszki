import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

const _long = Timeout(Duration(minutes: 5));

/// Strike window of [plan] for a deal with `B − C` = [bc] (PRD v1.2 §4.2).
(int, int) window(ObstaclePlan plan, int bc) {
  final lo = (plan.lo * bc + 99) ~/ 100;
  final hi = plan.hi * bc ~/ 100 - 1;
  return (lo < 1 ? 1 : lo, hi < 1 ? 1 : hi);
}

void main() {
  test('no Obstacles below Level 250', () {
    for (var n = 1; n < 250; n++) {
      final g = generate(n);
      expect(g.level.obstacles, isEmpty, reason: 'Level $n');
      expect(g.obstacleDraws, 0);
      expect(g.obstacleFallback, isFalse);
    }
  }, timeout: _long);

  test('Level 251 pass is deterministic and verified', () {
    final a = generate(251), b = generate(251);
    expect(a.level.obstacles, isNotEmpty);
    expect(a.level.obstacles, b.level.obstacles);
    expect(a.obstacleDraws, inInclusiveRange(1, obstacleMaxDraws));
    final r = solve(BoardState.initial(a.level), obstacles: a.level.obstacles);
    expect(r.result, Solvability.solvable);
  });

  test('the solution respects the Obstacles when replayed through Game', () {
    for (final n in [251, 261, 271, 316, 326, 336]) {
      final g = generate(n);
      final game = Game(g.level);
      for (final p in g.solution) {
        expect(game.pour(p.from, p.to), isNotNull, reason: 'Level $n $p');
      }
      expect(game.state.isSolved, isTrue, reason: 'Level $n');
    }
  });

  test('every Level 250–500 follows its plan', () {
    for (var n = 250; n <= 500; n++) {
      final g = generate(n);
      final plan = obstacles(n);
      final got = g.level.obstacles;
      if (plan.isEmpty) {
        expect(got, isEmpty, reason: 'Breather $n');
        expect(g.obstacleDraws, 0);
        continue;
      }
      if (g.obstacleFallback) {
        expect(got, isEmpty, reason: 'fallback $n');
        expect(g.obstacleDraws, obstacleMaxDraws);
        continue;
      }
      expect(got, hasLength(plan.length), reason: 'Level $n');
      final bc = g.report.mergeLowerBound;
      for (var i = 0; i < got.length; i++) {
        final o = got[i];
        final p = plan[i];
        final (lo, hi) = window(p, bc);
        expect(o.k, inInclusiveRange(lo, hi), reason: 'Level $n k');
        switch (o) {
          case FrozenFlask(:final d, :final flask):
            expect(p.kind, ObstacleKind.frozenFlask, reason: 'Level $n');
            expect(d, p.durationOrCycle);
            expect(flask, inInclusiveRange(0, g.level.flasks.length - 1));
          case FrozenColor(:final d, :final color):
            expect(p.kind, ObstacleKind.frozenColor, reason: 'Level $n');
            expect(d, p.durationOrCycle);
            expect(g.level.goalQueue, contains(color));
          case Shuffle(:final cycle):
            expect(p.kind, ObstacleKind.shuffle, reason: 'Level $n');
            expect(cycle, hasLength(p.durationOrCycle));
            expect(cycle.toSet(), hasLength(cycle.length));
            for (final f in cycle) {
              expect(f, inInclusiveRange(0, g.level.flasks.length - 1));
            }
        }
      }
      if (got.length == 2) {
        expect(got[1].k, greaterThan(got[0].k + got[0].duration));
        expect(got[1].kind, got[0].kind);
      }
      // Round-trips through the save shape (schedule checks included).
      expect(Level.fromJson(g.level.toJson()), g.level);
    }
  }, timeout: _long);
}
