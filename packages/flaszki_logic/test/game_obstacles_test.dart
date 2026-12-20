import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

/// Hand-made board with free Pours to run the clock:
/// 0→2 seals Flask 2 (Color 1), and the cascade seals the already Completed
/// Flask 1 (Color 0); then 5→4 seals Flask 4 (Color 2). 3 and 6 start empty.
Level board(List<Obstacle> obstacles) => Level(
  flasks: [
    Flask([1]), // 0
    Flask([0, 0, 0, 0]), // 1: Completed, waits for Color 0 at the head
    Flask([1, 1, 1]), // 2
    Flask([]), // 3
    Flask([2, 2, 2]), // 4
    Flask([2]), // 5
    Flask([]), // 6
  ],
  goalQueue: [1, 0, 2],
  obstacles: obstacles,
);

/// (phase, countdown) of the current Obstacle; null when none is left.
(ObstaclePhase, int?)? current(Game g) {
  final c = g.currentObstacle;
  return c == null ? null : (c.phase, c.countdown);
}

void main() {
  const pending = ObstaclePhase.pending;
  const active = ObstaclePhase.active;

  test('without Obstacles nothing is current and nothing blocks', () {
    final g = Game(board(const []));
    expect(g.currentObstacle, isNull);
    expect(g.obstacles, isEmpty);
    expect(g.pour(0, 3), isNotNull);
  });

  test('strikes after Pour #k and is released after Pour #k+D', () {
    final g = Game(board(const [FrozenFlask(k: 2, d: 2, flask: 5)]));
    expect(current(g), (pending, 2));
    g.pour(0, 3);
    expect(current(g), (pending, 1)); // the warning
    g.pour(3, 6); // #k: strike
    expect(current(g), (active, 2));
    g.pour(6, 3);
    expect(current(g), (active, 1));
    g.pour(3, 6); // #k+D: release
    expect(current(g), isNull);
    expect(g.obstacles.single.phase, ObstaclePhase.released);
    expect(g.obstacles.single.countdown, isNull);
  });

  test('Frozen Flask blocks Pours out of and into it while active', () {
    final g = Game(board(const [FrozenFlask(k: 1, d: 2, flask: 5)]))
      ..pour(0, 3); // strike
    expect(g.isSourceBlocked(5), isTrue);
    expect(g.isTargetBlocked(5), isTrue);
    expect(g.isSourceBlocked(4), isFalse);
    expect(g.pour(5, 6), isNull, reason: 'out of');
    expect(g.pour(4, 5), isNull, reason: 'into');
    expect(g.pours, hasLength(1), reason: 'nothing logged');
    g
      ..pour(3, 6)
      ..pour(6, 3); // release
    expect(g.isSourceBlocked(5), isFalse);
    expect(g.pour(5, 6), isNotNull);
  });

  test('Frozen Flask is usable before the strike', () {
    final g = Game(board(const [FrozenFlask(k: 2, d: 2, flask: 5)]));
    expect(g.isSourceBlocked(5), isFalse);
    expect(g.pour(5, 6), isNotNull);
  });

  test('Undo across strike and release; Restart to the initial Countdown', () {
    final g = Game(board(const [FrozenFlask(k: 2, d: 2, flask: 5)]))
      ..pour(0, 3)
      ..pour(3, 6)
      ..pour(6, 3)
      ..pour(3, 6); // released
    g.undo();
    expect(current(g), (active, 1));
    expect(g.pour(5, 6), isNull);
    g
      ..undo()
      ..undo(); // across the strike
    expect(current(g), (pending, 1));
    expect(g.isSourceBlocked(5), isFalse);
    g
      ..pour(3, 6)
      ..restart();
    expect(current(g), (pending, 2));
  });

  test('an emptied frozen Flask stays frozen', () {
    final g = Game(board(const [FrozenFlask(k: 1, d: 2, flask: 0)]))
      ..pour(0, 2); // empties 0 and strikes
    expect(g.state.flasks[0].isEmpty, isTrue);
    expect(current(g), (active, 2));
    expect(g.pour(5, 0), isNull);
  });

  test('a frozen Completed Flask still seals, which cancels it', () {
    final g = Game(board(const [FrozenFlask(k: 2, d: 3, flask: 1)]))
      ..pour(5, 3)
      ..pour(3, 6); // strike
    expect(current(g), (active, 3));
    final r = g.pour(0, 2)!; // seals 2, cascade seals frozen 1
    expect(r.sealed, [2, 1]);
    expect(current(g), isNull);
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    g.undo(); // Undo across the cancel restores it
    expect(current(g), (active, 3));
  });

  test('a seal before the strike cancels it', () {
    final g = Game(board(const [FrozenFlask(k: 2, d: 3, flask: 1)]))
      ..pour(0, 2);
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    g
      ..pour(5, 3)
      ..pour(3, 6); // past #k
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    expect(g.isSourceBlocked(1), isFalse);
    g.undo();
    g
      ..undo()
      ..undo();
    expect(current(g), (pending, 2));
  });

  test('second Countdown starts only after the first is released', () {
    final g = Game(
      board(const [
        FrozenFlask(k: 1, d: 1, flask: 5),
        FrozenFlask(k: 4, d: 1, flask: 0),
      ]),
    );
    expect(g.currentObstacle!.obstacle, g.level.obstacles[0]);
    expect(current(g), (pending, 1));
    g.pour(3, 6); // illegal (empty source): no Pour
    g.pour(0, 3); // strike #1
    expect(current(g), (active, 1));
    expect(g.obstacles[1].phase, pending);
    g.pour(3, 6); // release #1
    expect(g.currentObstacle!.obstacle, g.level.obstacles[1]);
    expect(current(g), (pending, 2));
    g.undo();
    expect(g.currentObstacle!.obstacle, g.level.obstacles[0]);
  });

  test('second Countdown starts once the first is Cancelled', () {
    final g = Game(
      board(const [
        FrozenFlask(k: 5, d: 1, flask: 1),
        FrozenFlask(k: 8, d: 1, flask: 5),
      ]),
    )..pour(0, 2); // seals 1: cancels #1
    expect(g.currentObstacle!.obstacle, g.level.obstacles[1]);
    expect(current(g), (pending, 7));
  });

  test('a Level Solved before Pour #k never sees the strike', () {
    final g = Game(board(const [FrozenFlask(k: 3, d: 1, flask: 6)]))
      ..pour(0, 2)
      ..pour(5, 4);
    expect(g.state.isSolved, isTrue);
    expect(g.obstacles.single.phase, pending);
    expect(g.isTargetBlocked(6), isFalse);
  });

  group('Game JSON', () {
    test('round-trips Obstacle state through the snapshot and log', () {
      final g = Game(board(const [FrozenFlask(k: 1, d: 2, flask: 5)]))
        ..pour(0, 3);
      final back = Game.fromJson(g.toJson());
      expect(back.level, g.level);
      expect(current(back), (active, 2));
    });

    test('a logged Pour illegal under the Obstacles fails to load', () {
      final g = Game(board(const [FrozenFlask(k: 1, d: 2, flask: 5)]));
      final json = {
        ...g.toJson(),
        'pours': [
          [0, 3],
          [5, 6],
        ],
      };
      expect(() => Game.fromJson(json), throwsFormatException);
    });
  });
}
