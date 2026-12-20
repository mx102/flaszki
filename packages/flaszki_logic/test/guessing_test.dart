import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

import '../tool/guessing.dart';

Level level(
  List<List<int>> flasks,
  List<int> queue, [
  List<LayerPosition> hidden = const [],
]) => Level(
  flasks: flasks.map(Flask.new).toList(),
  goalQueue: queue,
  hidden: hidden,
);

void main() {
  group('PlayerView reveals', () {
    test('a Hidden Layer that becomes the top Layer is revealed', () {
      final v = PlayerView(
        level(
          [
            [1, 0, 2, 2],
            [2, 2],
            [],
          ],
          [2, 0, 1],
          [(0, 0), (0, 1)],
        ),
      ).after(const Pour(0, 1));
      expect(v.hidden, {(0, 0)});
    });

    test('a Hidden Layer that moves in a Pour is revealed', () {
      // [C?, A, B?, B]: the run includes the "?"; the Layer below stays.
      final v = PlayerView(
        level(
          [
            [2, 0, 1, 1],
            [],
          ],
          [1, 0, 2],
          [(0, 0), (0, 2)],
        ),
      ).after(const Pour(0, 1));
      expect(v.hidden, {(0, 0)});
    });

    test('a Flask that becomes Completed reveals all its Hidden Layers', () {
      // Flask 0 [B?, B, B] gets the 4th B; queue head A, so it stays.
      final v = PlayerView(
        level(
          [
            [1, 1, 1],
            [0, 1],
            [0, 0, 0],
          ],
          [0, 1],
          [(0, 0), (0, 1)],
        ),
      ).after(const Pour(1, 0));
      expect(v.hidden, isEmpty);
    });

    test('Hidden Layers not reached by a Pour stay hidden', () {
      final v = PlayerView(
        level(
          [
            [1, 0, 2, 2],
            [3, 1, 1, 3],
            [2, 2],
          ],
          [2, 0, 1, 3],
          [(0, 0), (1, 1)],
        ),
      ).after(const Pour(0, 2));
      expect(v.hidden, {(0, 0), (1, 1)});
    });
  });

  group('sampleArrangements', () {
    /// Layers as the player sees them: Color id, or -1 for "?".
    List<List<int>> seen(Level l, Set<LayerPosition> hidden) => [
      for (var f = 0; f < l.flasks.length; f++)
        [
          for (var j = 0; j < l.flasks[f].layers.length; j++)
            hidden.contains((f, j)) ? -1 : l.flasks[f].layers[j],
        ],
    ];

    test('true arrangement first, then distinct consistent solvable ones', () {
      final g = generate(209); // 11 Hidden Layers
      var view = PlayerView(g.level);
      // A few Pours in, so a Flask may be sealed.
      for (final p in g.report.solution!.take(6)) {
        view = view.after(p);
      }
      expect(view.hidden, isNotEmpty);
      final a = sampleArrangements(view, k: 16, rng: Prng.seed([1]));
      final onBoard = [
        for (var f = 0; f < view.state.flasks.length; f++)
          if (view.state.isOnBoard(f)) f,
      ];
      expect(a.flaskIndex, onBoard);
      final hidden = {
        for (final (f, j) in view.hidden) (onBoard.indexOf(f), j),
      };
      final truth = Level(
        flasks: [for (final f in onBoard) view.state.flasks[f]],
        goalQueue: view.state.goalQueue,
      );
      expect(a.levels.first, truth);
      expect(a.levels.length, inInclusiveRange(2, 16));
      expect(a.levels.toSet().length, a.levels.length);
      List<int> colors(Level l) =>
          [for (final (f, j) in hidden) l.flasks[f].layers[j]]..sort();
      for (final l in a.levels) {
        expect(seen(l, hidden), seen(truth, hidden));
        expect(l.goalQueue, truth.goalQueue);
        expect(colors(l), colors(truth));
        expect(solve(BoardState.initial(l)).result, Solvability.solvable);
      }
    });

    test('a Flask holding a "?" is never Completed in a sample', () {
      // Player sees [?, A, A, A]: not Completed, so the "?" is not A.
      const flasks = [
        [1, 0, 0, 0],
        [0, 1, 1, 1],
        <int>[],
        <int>[],
      ];
      final l = level(flasks, [1, 0], [(0, 0), (1, 0)]);
      final a = sampleArrangements(PlayerView(l), k: 16, rng: Prng.seed([1]));
      expect(a.levels, [
        level(flasks, [1, 0]),
      ]);
    });
  });

  group('judge', () {
    // Visible: [?, A, B, B] [B, C, A, A] [B, C, ?, C] []. The "?"s are
    // A, C or C, A; every Pour is a Dead End in one of them (found by
    // brute force over both arrangements with isDeadEnd).
    const forcedFlasks = [
      [0, 0, 1, 1],
      [1, 2, 0, 0],
      [1, 2, 2, 2],
      <int>[],
    ];
    final forced = level(forcedFlasks, [0, 1, 2], [(0, 0), (2, 2)]);

    test('no safe Pour over the samples is a Forced Guess', () {
      final a = sampleArrangements(
        PlayerView(forced),
        k: 16,
        rng: Prng.seed([1]),
      );
      expect(a.levels, hasLength(2));
      expect(judge(a).forcedGuess, isTrue);
    });

    test('with only the true arrangement a safe Pour exists', () {
      final a = Arrangements(
        [0, 1, 2, 3],
        [
          level(forcedFlasks, [0, 1, 2]),
        ],
      );
      expect(
        judge(a),
        isA<Verdict>().having((v) => v.forcedGuess, 'forced', false),
      );
    });

    test('a node-cap hit counts as safe and is counted', () {
      final a = sampleArrangements(
        PlayerView(forced),
        k: 16,
        rng: Prng.seed([1]),
      );
      final v = judge(a, nodeCap: 1);
      expect(v.forcedGuess, isFalse);
      expect(v.capHits, greaterThan(0));
    });

    test('measureLevel counts Forced Guesses along the solution', () {
      final solution = solve(BoardState.initial(forced)).solution!;
      final m = measureLevel(100, forced, solution);
      expect(m.pathStates, solution.length);
      expect(m.forcedGuesses, greaterThanOrEqualTo(1)); // state 0
      expect(m.forcedGuesses, lessThan(solution.length));
    });

    test('measureLevel finds none without Hidden Layers', () {
      final l = level(forcedFlasks, [0, 1, 2]);
      final m = measureLevel(100, l, solve(BoardState.initial(l)).solution!);
      expect(m.forcedGuesses, 0);
      expect(m.capHits, 0);
    });
  });
  group('with Obstacles', () {
    // Pour 1→0 strikes a Frozen Flask on 2; then no Pour is allowed until
    // the release, and none is left after it either.
    final frozen = Level(
      flasks: [
        Flask([0, 0, 0]),
        Flask([1, 1, 1, 0]),
        Flask([1]),
      ],
      goalQueue: [1, 0],
      hidden: [(1, 0)],
      obstacles: const [FrozenFlask(k: 1, d: 2, flask: 2)],
    );

    test('a Pour an active Obstacle forbids is no option', () {
      final view = PlayerView(frozen).after(const Pour(1, 0));
      expect(view.pourCount, 1);
      final a = sampleArrangements(view, k: 4, rng: Prng.seed([1]));
      expect(a.pourCount, 1);
      expect(judge(a).forcedGuess, isTrue);
    });
  });
}
