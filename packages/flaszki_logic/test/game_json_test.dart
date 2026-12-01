import 'dart:convert';

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

final sample = Level(
  flasks: [
    Flask([1, 0, 0, 0]),
    Flask([0]),
    Flask([1, 1, 1]),
    Flask([]),
  ],
  goalQueue: [0, 1],
);

/// Pour 0→1 reveals (0,1) by becoming top; (0,0) stays hidden.
final hiddenSample = Level(
  flasks: [
    Flask([0, 1, 2]),
    Flask([2]),
    Flask([]),
  ],
  goalQueue: [0, 1, 2],
  hidden: [(0, 0), (0, 1)],
);

void main() {
  test('JSON shape: snapshot (flasks + goalQueue) and pours', () {
    final g = Game(sample)..pour(0, 1);
    expect(jsonDecode(jsonEncode(g.toJson())), {
      'snapshot': {
        'flasks': [
          [1, 0, 0, 0],
          [0],
          [1, 1, 1],
          [],
        ],
        'goalQueue': [0, 1],
      },
      'pours': [
        [0, 1],
      ],
    });
  });

  test('fromJson replays pours: exact board, queue and Undo history', () {
    final g = Game(sample)..pour(0, 1);
    final restored = Game.fromJson(jsonDecode(jsonEncode(g.toJson())));
    expect(restored.level, sample);
    expect(restored.pours, [const Pour(0, 1)]);
    expect(restored.state.goalQueue, [1]);
    expect(restored.state.isOnBoard(1), isFalse);
    restored.undo();
    expect(restored.state.isOnBoard(1), isTrue);
    expect(restored.state.goalQueue, [0, 1]);
  });

  test('no revealed key without reveals (Levels 1–99 payload unchanged)', () {
    final g = Game(generate(50).level);
    final sol = generate(50).report.solution!;
    for (final p in sol.take(3)) {
      g.pour(p.from, p.to);
    }
    expect(g.toJson().keys, ['snapshot', 'pours']);
    expect(Game(hiddenSample).toJson().keys, ['snapshot', 'pours']);
  });

  test('revealed is written and restored, even after Undo', () {
    final g = Game(hiddenSample)
      ..pour(0, 1)
      ..undo();
    final json = jsonDecode(jsonEncode(g.toJson()));
    expect(json['revealed'], [
      [0, 1],
    ]);
    expect(json['pours'], isEmpty);
    final restored = Game.fromJson(json);
    expect(restored.revealed, [(0, 1)]);
    expect(restored.hidden, [(0, 0)]);
    expect(restored.lastRevealed, isEmpty);
  });

  test('load: revealed = stored ∪ what the replay reveals', () {
    final g = Game(hiddenSample)..pour(0, 1);
    final json = jsonDecode(jsonEncode(g.toJson())) as Map<String, Object?>;
    json.remove('revealed');
    expect(Game.fromJson(json).revealed, [(0, 1)]);
    json['revealed'] = [
      [0, 0],
    ];
    expect(Game.fromJson(json).revealed, [(0, 0), (0, 1)]);
  });

  group('fromJson rejects corrupt data with FormatException', () {
    final bad = <String, Object?>{
      'not a map': 42,
      'missing pours': {
        'snapshot': {'flasks': [], 'goalQueue': []},
      },
      'Color out of range': {
        'snapshot': {
          'flasks': [
            [12],
          ],
          'goalQueue': [12],
        },
        'pours': [],
      },
      'overfull Flask': {
        'snapshot': {
          'flasks': [
            [0, 0, 0, 0, 0],
          ],
          'goalQueue': [0],
        },
        'pours': [],
      },
      'illegal Pour in log': {
        'snapshot': {
          'flasks': [
            [0],
            [1],
          ],
          'goalQueue': [0, 1],
        },
        'pours': [
          [0, 1],
        ],
      },
      'malformed Pour': {
        'snapshot': {
          'flasks': [
            [0],
            [],
          ],
          'goalQueue': [0],
        },
        'pours': [
          [0],
        ],
      },
      'revealed not in Level.hidden': {
        ...Game(hiddenSample).toJson(),
        'revealed': [
          [1, 0],
        ],
      },
      'revealed with no Hidden Layers': {
        ...Game(sample).toJson(),
        'revealed': [
          [0, 0],
        ],
      },
      'malformed revealed': {
        ...Game(hiddenSample).toJson(),
        'revealed': [0, 0],
      },
      'revealed not a list': {...Game(hiddenSample).toJson(), 'revealed': 'x'},
    };
    bad.forEach((name, json) {
      test(name, () {
        expect(() => Game.fromJson(json), throwsFormatException);
      });
    });
  });
}
