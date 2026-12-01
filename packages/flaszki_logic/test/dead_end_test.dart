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
}
