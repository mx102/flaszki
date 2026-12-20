import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

/// One empty Flask: the first Pour must fill it, then the board only moves
/// on if Flask 2 and Color 0 are free.
final tight = Level(
  flasks: [
    Flask([0, 0, 0, 1]),
    Flask([1, 1, 1, 0]),
    Flask(const []),
  ],
  goalQueue: [0, 1],
);

SolveReport solveWith(Level level, List<Obstacle> obstacles) =>
    solve(BoardState.initial(level), obstacles: obstacles);

/// Plays [solution] through `Game` with [obstacles] live.
bool replaySolves(Level level, List<Obstacle> obstacles, List<Pour> solution) {
  final game = Game(
    Level(
      flasks: level.flasks,
      goalQueue: level.goalQueue,
      obstacles: obstacles,
    ),
  );
  for (final p in solution) {
    if (game.pour(p.from, p.to) == null) return false;
  }
  return game.state.isSolved;
}

void main() {
  test('no Obstacles: same verdict as before', () {
    expect(solveWith(tight, const []).result, Solvability.solvable);
  });

  test('a Frozen Flask that strands the board makes it unsolvable', () {
    final r = solveWith(tight, const [FrozenFlask(k: 1, d: 2, flask: 2)]);
    expect(r.result, Solvability.unsolvable);
  });

  test('a Frozen Color blocks its Layers until the release', () {
    const long = [FrozenColor(k: 1, d: 2, color: 0)];
    expect(solveWith(tight, long).result, Solvability.unsolvable);
    const short = [FrozenColor(k: 1, d: 1, color: 0)];
    final r = solveWith(tight, short);
    expect(r.result, Solvability.solvable);
    expect(replaySolves(tight, short, r.solution!), isTrue);
  });

  test('a strike after the last needed Pour restricts nothing', () {
    const late = [FrozenFlask(k: 3, d: 6, flask: 2)];
    expect(solveWith(tight, late).result, Solvability.solvable);
  });

  test('Shuffle is ignored (positions only)', () {
    final r = solveWith(tight, [
      Shuffle(k: 1, cycle: const [0, 1, 2]),
    ]);
    expect(r.result, Solvability.solvable);
  });

  test('solutions on generated Levels respect the Obstacles', () {
    for (final n in [43, 46, 101]) {
      final level = generate(n).level;
      for (var f = 0; f < level.flasks.length; f += 3) {
        for (final o in <Obstacle>[
          FrozenFlask(k: 4, d: 4, flask: f),
          FrozenColor(k: 6, d: 5, color: level.goalQueue[f % 3]),
        ]) {
          final r = solveWith(level, [o]);
          if (r.result != Solvability.solvable) continue;
          expect(
            replaySolves(level, [o], r.solution!),
            isTrue,
            reason: 'Level $n $o',
          );
        }
      }
    }
  });
}
