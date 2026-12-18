import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

/// Hand-made board: 0→1 completes and seals Flask 1 (Color 1), and the
/// cascade seals the already Completed Flask 4 (Color 2). Color 0 is buried
/// in Flask 0. With [repeated], Color 2 comes twice in the Goal Queue and
/// Flasks 5 and 6 hold its second set.
Level board(List<Obstacle> obstacles, {bool repeated = false}) => Level(
  flasks: [
    Flask([0, 1]), // 0: Color 0 buried under 1
    Flask([1, 1, 1]), // 1
    Flask([0, 0, 0]), // 2
    Flask([]), // 3
    Flask([2, 2, 2, 2]), // 4: Completed, waits for Color 2 at the head
    Flask(repeated ? [2, 2] : []), // 5
    Flask(repeated ? [2, 2] : []), // 6
    Flask([]), // 7
  ],
  goalQueue: [1, 2, 0, if (repeated) 2],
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

  test('rejects a source whose top is the frozen Color, nothing logged', () {
    final g = Game(board(const [FrozenColor(k: 1, d: 3, color: 0)]))
      ..pour(2, 3); // strike
    expect(current(g), (active, 3));
    expect(g.isSourceBlocked(3), isTrue);
    expect(g.pour(3, 7), isNull);
    expect(g.pours, hasLength(1));
  });

  test('a buried Layer of the frozen Color restricts nothing', () {
    final g = Game(board(const [FrozenColor(k: 1, d: 3, color: 0)]))
      ..pour(2, 3); // strike
    expect(g.isSourceBlocked(0), isFalse);
    expect(g.isTargetBlocked(0), isFalse);
    expect(g.pour(0, 1), isNotNull, reason: 'moves the 1 above the 0');
    expect(g.isSourceBlocked(0), isTrue, reason: 'now on top');
  });

  test('a Completed Flask of the frozen Color still seals at the head', () {
    final g = Game(
      board(const [FrozenColor(k: 1, d: 3, color: 2)], repeated: true),
    )..pour(2, 3); // strike
    expect(current(g), (active, 3));
    expect(g.pour(0, 1)!.sealed, [1, 4]);
    expect(current(g), (active, 2), reason: 'Color 2 still in 5 and 6');
  });

  test('Cancelled once no Layer of the Color is left; Undo restores', () {
    final g = Game(board(const [FrozenColor(k: 1, d: 3, color: 2)]))
      ..pour(2, 3); // strike
    expect(g.pour(0, 1)!.sealed, [1, 4]);
    expect(current(g), isNull);
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    g.undo();
    expect(current(g), (active, 3));
    expect(g.isSourceBlocked(4), isTrue);
  });

  test('Cancelled before the strike; Undo restores the Countdown', () {
    final g = Game(board(const [FrozenColor(k: 2, d: 2, color: 1)]))
      ..pour(0, 1); // seals 1: no Color 1 left
    expect(g.obstacles.single.phase, ObstaclePhase.cancelled);
    g.undo();
    expect(current(g), (pending, 2));
  });

  test('works when the Color is entirely Hidden at the start', () {
    final g = Game(
      Level(
        flasks: [
          Flask([0, 0, 1]),
          Flask([0, 0, 1]),
          Flask([1, 1]),
          Flask([]),
        ],
        goalQueue: [1, 0],
        hidden: [(0, 0), (0, 1), (1, 0), (1, 1)],
        obstacles: const [FrozenColor(k: 1, d: 2, color: 0)],
      ),
    );
    expect(current(g), (pending, 1));
    g.pour(0, 2); // strike; reveals the 0s in Flask 0
    expect(current(g), (active, 2));
    expect(g.pour(0, 3), isNull);
    expect(g.pour(1, 2)!.sealed, [2]);
    expect(current(g), (active, 1));
    expect(g.pour(1, 3), isNull);
  });
}
