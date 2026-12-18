import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

BoardState board(List<List<int>> flasks, List<int> queue) =>
    BoardState.initial(Level(flasks: flasks.map(Flask.new), goalQueue: queue));

void main() {
  test('no legal Pour with a non-empty queue is a Dead End', () {
    final s = board(
      [
        [0, 0, 0, 1],
        [1, 1, 1, 0],
      ],
      [0, 1],
    );
    expect(isDeadEnd(s), isTrue);
  });

  test('judged by real Colors with Hidden Layers present; reveals nothing', () {
    final g = Game(
      Level(
        flasks: [
          Flask([0, 0, 0, 1]),
          Flask([1, 1, 1, 0]),
        ],
        goalQueue: [0, 1],
        hidden: [(0, 0), (0, 2), (1, 1)],
      ),
    );
    expect(isDeadEnd(g.state), isTrue);
    expect(g.hidden, [(0, 0), (0, 2), (1, 1)]);
    expect(g.lastRevealed, isEmpty);
  });

  test('a freshly generated Level is not a Dead End', () {
    for (final n in [1, 10, 40]) {
      expect(isDeadEnd(BoardState.initial(generate(n).level)), isFalse);
    }
  });

  test('node cap hit (unknown) is not a Dead End', () {
    final s = BoardState.initial(generate(60).level);
    expect(isDeadEnd(s, nodeCap: 1), isFalse);
  });

  test('a Solved state is not a Dead End', () {
    final s = board(
      [
        [0, 0, 0],
        [0],
      ],
      [0],
    ).pour(1, 0).state;
    expect(s.isSolved, isTrue);
    expect(isDeadEnd(s), isFalse);
  });

  group('with Obstacles', () {
    /// Is the Game's current state a Dead End under its Level's schedule?
    bool deadEnd(Game g) => isDeadEnd(
      g.state,
      obstacles: g.level.obstacles,
      pourCount: g.pours.length,
    );

    // Pour 1→0 Completes Flask 0 (Color 0, not the head) and strikes a
    // Frozen Flask on 2; 2→1 would seal Color 1, then Color 0 cascades.
    Level frozen({bool spare = false}) => Level(
      flasks: [
        Flask([0, 0, 0]),
        Flask([1, 1, 1, 0]),
        Flask([1]),
        if (spare) Flask([]),
      ],
      goalQueue: [1, 0],
      obstacles: const [FrozenFlask(k: 1, d: 2, flask: 2)],
    );

    test('stuck while a Frozen Flask is active is a Dead End', () {
      final g = Game(frozen())..pour(1, 0);
      expect(g.currentObstacle?.phase, ObstaclePhase.active);
      expect(deadEnd(g), isTrue);
      // The same board with no Obstacle is solvable.
      expect(isDeadEnd(g.state), isFalse);
    });

    test('a schedule that must strike into a stuck state is a Dead End '
        'before the strike', () {
      expect(deadEnd(Game(frozen())), isTrue);
      expect(isDeadEnd(Game(frozen()).state), isFalse);
    });

    test('waiting out a freeze with wasted Pours into an empty Flask is no '
        'Dead End', () {
      final g = Game(frozen(spare: true))..pour(1, 0);
      expect(g.currentObstacle?.phase, ObstaclePhase.active);
      expect(deadEnd(g), isFalse);
    });

    test('waiting out a freeze by pouring out of a Completed Flask is no '
        'Dead End', () {
      // Color 0 fills two Flasks; while 2 is frozen the only Pours are 0→1
      // and back. After the release 3→2 seals Color 1, then Color 0 twice.
      final s = board(
        [
          [0, 0, 0, 0],
          [0, 0, 0],
          [1, 1, 1],
          [0, 1],
        ],
        [1, 0, 0],
      );
      const schedule = [FrozenFlask(k: 1, d: 2, flask: 2)];
      expect(isDeadEnd(s, obstacles: schedule, pourCount: 1), isFalse);
    });
  });
}
