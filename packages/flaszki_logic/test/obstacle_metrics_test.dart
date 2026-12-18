import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

import '../tool/obstacle_metrics.dart';

/// f0 = 1110 (top 0), f1 = 0001, f2/f3 empty, queue [0, 1]. [path]:
/// P1 f0→f2, P2 f1→f0 (f0 Completed 1111, not head), P3 f2→f1 (f1 seals 0,
/// cascade seals f0): Solved after 3 Pours.
Level cascade(List<Obstacle> obstacles) => Level(
  flasks: [
    Flask(const [1, 1, 1, 0]),
    Flask(const [0, 0, 0, 1]),
    Flask(const []),
    Flask(const []),
  ],
  goalQueue: const [0, 1],
  obstacles: obstacles,
);

const path = [Pour(0, 2), Pour(1, 0), Pour(2, 1)];

void main() {
  group('Cancelled along the path', () {
    test('target sealed during the active span: while active', () {
      final m = measureObstacles(
        cascade([const FrozenFlask(k: 2, d: 2, flask: 0)]),
        path: path,
      );
      expect(m.cancelled, [CancelPoint.whileActive]);
    });

    test('target sealed by Pour #k itself: before the strike', () {
      final m = measureObstacles(
        cascade([const FrozenFlask(k: 3, d: 1, flask: 0)]),
        path: path,
      );
      expect(m.cancelled, [CancelPoint.beforeStrike]);
    });

    test('target never leaves: not Cancelled', () {
      final m = measureObstacles(
        cascade([const FrozenFlask(k: 1, d: 1, flask: 3)]),
        path: path,
      );
      expect(m.cancelled, [null]);
    });
  });

  group('Shuffle survivors at the strike', () {
    test('nothing sealed yet: the whole cycle', () {
      final m = measureObstacles(
        cascade([
          Shuffle(k: 2, cycle: const [0, 1, 3]),
        ]),
        path: path,
      );
      expect(m.survivors, [3]);
      expect(m.cancelled, [null]);
    });

    test('sealed Flasks skipped; 1 survivor is Cancelled', () {
      final m = measureObstacles(
        cascade([
          Shuffle(k: 3, cycle: const [0, 1, 3]),
        ]),
        path: path,
      );
      expect(m.survivors, [1]);
      expect(m.cancelled, [CancelPoint.beforeStrike]);
    });

    test('Frozen kinds have none', () {
      final m = measureObstacles(
        cascade([const FrozenFlask(k: 1, d: 1, flask: 3)]),
        path: path,
      );
      expect(m.survivors, [null]);
    });
  });

  group('exact Dead End checks', () {
    test('at the warning, the strike and the last active Pour', () {
      // k 1, D 3: Pour counts 0, 1, 3; 3 is Solved, so not checked.
      final m = measureObstacles(
        cascade([const FrozenFlask(k: 1, d: 3, flask: 3)]),
        path: path,
      );
      expect(m.deadEndChecks, 2);
      expect(m.deadEndsFlagged, 0);
      expect(m.deadEndCapHits, 0);
    });

    test('a shared Pour count is checked once', () {
      // k 1, D 1: warning 0, strike 1, last active 1.
      final m = measureObstacles(
        cascade([const FrozenFlask(k: 1, d: 1, flask: 3)]),
        path: path,
      );
      expect(m.deadEndChecks, 2);
    });
  });

  test('a path breaking an Obstacle throws', () {
    // f0 frozen during Pours 2–3; P2 pours into it.
    expect(
      () => measureObstacles(
        cascade([const FrozenFlask(k: 1, d: 2, flask: 0)]),
        path: path,
      ),
      throwsStateError,
    );
  });

  group('real Levels', () {
    test('Frozen: with vs without on the same deal, as the generator', () {
      final g = generate(251);
      expect(g.level.obstacles.single, isA<FrozenFlask>());
      final m = measureObstacles(g.level);
      expect(m.lengthWithout, g.report.solutionLength);
      expect(m.nodesWithout, g.report.nodes);
      expect(m.lengthWith, g.obstacleSolution!.length);
      expect(m.lengthDelta, m.lengthWith! - m.lengthWithout!);
      expect(m.deadEndsFlagged, 0);
    });

    test('Shuffle: no with/without, survivors measured', () {
      final g = generate(271);
      final s = g.level.obstacles.single as Shuffle;
      final m = measureObstacles(g.level);
      expect(m.lengthWith, isNull);
      expect(m.lengthDelta, isNull);
      expect(m.survivors.single, inInclusiveRange(0, s.cycle.length));
      expect(m.deadEndsFlagged, 0);
    });
  });
}
