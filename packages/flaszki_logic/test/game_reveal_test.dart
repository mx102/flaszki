import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

Level level(
  List<List<int>> flasks,
  List<int> queue, [
  List<LayerPosition> hidden = const [],
]) => Level(flasks: flasks.map(Flask.new), goalQueue: queue, hidden: hidden);

/// Pour 0→1 reveals (0,1) by becoming top; (0,0) stays hidden.
Level peek() => level(
  [
    [0, 1, 2],
    [2],
    [],
  ],
  [0, 1, 2],
  [(0, 0), (0, 1)],
);

void main() {
  test('Hidden Layers start hidden; nothing revealed yet', () {
    final g = Game(
      level(
        [
          [0, 1, 2],
          [2],
        ],
        [0, 1, 2],
        [(0, 0), (0, 1)],
      ),
    );
    expect(g.hidden, [(0, 0), (0, 1)]);
    expect(g.revealed, isEmpty);
    expect(g.lastRevealed, isEmpty);
  });

  test('a Hidden Layer that becomes the top Layer is revealed', () {
    final g = Game(
      level(
        [
          [0, 1, 2],
          [2],
        ],
        [0, 1, 2],
        [(0, 0), (0, 1)],
      ),
    );
    g.pour(0, 1);
    expect(g.revealed, [(0, 1)]);
    expect(g.hidden, [(0, 0)]);
    expect(g.lastRevealed, [(0, 1)]);
  });

  test('a "?" under a same-Color top run moves in the Pour and is revealed '
      '([A,B,B?,B])', () {
    final g = Game(
      level(
        [
          [0, 1, 1, 1],
          [],
        ],
        [1, 0],
        [(0, 2)],
      ),
    );
    g.pour(0, 1);
    expect(g.revealed, [(0, 2)]);
    expect(g.hidden, isEmpty);
    // The moved run keeps its order: snapshot Layer 2 of 1..3 → slot 1.
    expect(g.lastRevealed, [(1, 1)]);
  });

  test('a partial Pour moves (and reveals) only what fits', () {
    final g = Game(
      level(
        [
          [0, 1, 1, 1],
          [1, 1],
        ],
        [1, 0],
        [(0, 1), (0, 2)],
      ),
    );
    g.pour(0, 1); // 2 of the 3 B's fit: Layers 2, 3 move.
    expect(g.revealed, [(0, 1), (0, 2)]);
    // (0,1) is now the top of Flask 0; (0,2) landed in slot 2 of Flask 1.
    expect(g.lastRevealed, [(0, 1), (1, 2)]);
  });

  test('a Flask becoming Completed reveals all its Hidden Layers, '
      'bottom → top', () {
    final g = Game(
      level(
        [
          [1, 0],
          [0, 0, 0],
          [1, 1, 1],
        ],
        [0, 1],
        [(0, 0), (1, 0), (1, 1)],
      ),
    );
    final r = g.pour(0, 1)!;
    expect(r.sealed, [1], reason: 'seals as usual, by real Colors');
    expect(g.hidden, isEmpty);
    expect(g.lastRevealed, [(0, 0), (1, 0), (1, 1)]);
  });

  test('Undo keeps reveals (peeking is allowed) and reveals nothing new', () {
    final g = Game(peek())..pour(0, 1);
    g.undo();
    expect(g.state.flasks[0].layers, [0, 1, 2]);
    expect(g.revealed, [(0, 1)]);
    expect(g.hidden, [(0, 0)]);
    expect(g.lastRevealed, isEmpty);
  });

  test('re-doing a Pour after Undo reveals nothing again', () {
    final g = Game(peek())
      ..pour(0, 1)
      ..undo()
      ..pour(0, 1);
    expect(g.lastRevealed, isEmpty);
  });

  test('Restart hides every Hidden Layer again', () {
    final g = Game(peek())
      ..pour(0, 1)
      ..pour(0, 2);
    expect(g.hidden, isEmpty);
    g.restart();
    expect(g.hidden, [(0, 0), (0, 1)]);
    expect(g.revealed, isEmpty);
    expect(g.lastRevealed, isEmpty);
  });

  test('canRestart: off at the initial state, on after a Pour or a reveal '
      'Undo kept, off after Restart', () {
    final g = Game(peek());
    expect(g.canRestart, isFalse);
    g.pour(0, 1);
    expect(g.canRestart, isTrue);
    g.undo();
    expect(g.canUndo, isFalse);
    expect(g.canRestart, isTrue, reason: 'revealed Layer stays revealed');
    g.restart();
    expect(g.canRestart, isFalse);
  });

  test('canRestart without Hidden Layers follows the Pour log', () {
    final g = Game(
      level(
        [
          [0, 1],
          [1],
          [],
        ],
        [0, 1],
      ),
    );
    g.pour(0, 1);
    expect(g.canRestart, isTrue);
    g.undo();
    expect(g.canRestart, isFalse);
  });
}
