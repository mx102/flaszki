import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

/// Hand-made board: 0→2 seals Flask 2 (Color 1), and the cascade seals the
/// already Completed Flask 1 (Color 0); then 5→4 seals Flask 4 (Color 2).
/// 3 and 6 start empty; Flask 4 has a Hidden Layer at its bottom.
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
  hidden: [(4, 0)],
  obstacles: obstacles,
);

const identity = [0, 1, 2, 3, 4, 5, 6];

void main() {
  test('starts in the starting order', () {
    final g = Game(
      board([
        Shuffle(k: 1, cycle: [0, 3]),
      ]),
    );
    expect(g.slots, identity);
  });

  test('at the strike each survivor takes the slot of the next one', () {
    // Empty (3, 6), Completed (1) and Hidden-Layer (4) Flasks all move.
    final g = Game(
      board([
        Shuffle(k: 1, cycle: [3, 1, 4, 6]),
      ]),
    )..pour(0, 3); // strike
    expect(g.slots, [0, 3, 2, 6, 1, 5, 4]);
    expect(g.slotOf(3), 1);
    expect(g.slotOf(6), 3);
    for (final f in [3, 1, 4, 6]) {
      expect(g.slotOf(f), isNot(f), reason: 'no fixed points');
    }
    expect(g.obstacles.single.phase, ObstaclePhase.released);
    expect(g.currentObstacle, isNull);
  });

  test('a cycle Flask sealed before the strike is skipped', () {
    final g =
        Game(
            board([
              Shuffle(k: 2, cycle: [2, 1, 3, 6]),
            ]),
          )
          ..pour(0, 2) // seals 2 and 1
          ..pour(5, 3); // strike: only 3 and 6 survive
    expect(g.slots, [0, 1, 2, 6, 4, 5, 3]);
  });

  test('a Flask sealed by Pour #k itself is skipped', () {
    final g = Game(
      board([
        Shuffle(k: 1, cycle: [2, 3, 6]),
      ]),
    )..pour(0, 2); // strike after the seal of 2
    expect(g.slots, [0, 1, 2, 6, 4, 5, 3]);
  });

  test('fewer than 2 survivors: Cancelled, nothing moves', () {
    final g = Game(
      board([
        Shuffle(k: 2, cycle: [2, 3]),
      ]),
    )..pour(0, 2);
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    expect(g.currentObstacle, isNull);
    g.pour(5, 3); // past #k
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    expect(g.slots, identity);
    g
      ..undo()
      ..undo();
    expect(g.currentObstacle!.countdown, 2);
  });

  test('fewer than 2 survivors at the strike Pour: Cancelled', () {
    final g = Game(
      board([
        Shuffle(k: 1, cycle: [1, 3]),
      ]),
    )..pour(0, 2);
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    expect(g.slots, identity);
  });

  test('second Countdown starts at the strike; slots compose', () {
    final g = Game(
      board([
        Shuffle(k: 1, cycle: [3, 6]),
        Shuffle(k: 3, cycle: [0, 3, 6]),
      ]),
    )..pour(0, 3); // strike #1
    expect(g.currentObstacle!.obstacle, g.level.obstacles[1]);
    expect(g.currentObstacle!.countdown, 2);
    expect(g.slots, [0, 1, 2, 6, 4, 5, 3]);
    g
      ..pour(3, 6)
      ..pour(6, 0); // strike #2: 0, 3, 6 from slots 0, 6, 3
    expect(g.slots, [6, 1, 2, 3, 4, 5, 0]);
    expect(g.currentObstacle, isNull);
  });

  test('Undo of Pour #k un-shuffles, Countdown back to 1; Restart', () {
    final g =
        Game(
            board([
              Shuffle(k: 2, cycle: [0, 3, 6]),
            ]),
          )
          ..pour(5, 3)
          ..pour(3, 6); // strike
    expect(g.slots, isNot(identity));
    g.undo();
    expect(g.slots, identity);
    expect(g.currentObstacle!.phase, ObstaclePhase.pending);
    expect(g.currentObstacle!.countdown, 1);
    g
      ..pour(3, 6)
      ..pour(6, 3)
      ..restart();
    expect(g.slots, identity);
    expect(g.currentObstacle!.countdown, 2);
  });

  test('the same Pours stay legal by identity; the log is by identity', () {
    final plain = Game(board(const []));
    final shuffled = Game(board([Shuffle(k: 1, cycle: identity)]));
    for (final g in [plain, shuffled]) {
      expect(g.pour(0, 2), isNotNull);
      expect(g.pour(5, 4), isNotNull);
    }
    expect(shuffled.state.flasks, plain.state.flasks);
    expect(shuffled.state.isSolved, isTrue);
    expect(shuffled.pours, [const Pour(0, 2), const Pour(5, 4)]);
  });

  test('slots are restored from JSON', () {
    final g = Game(
      board([
        Shuffle(k: 1, cycle: [3, 1, 4, 6]),
      ]),
    )..pour(0, 3);
    expect(Game.fromJson(g.toJson()).slots, g.slots);
  });
}
