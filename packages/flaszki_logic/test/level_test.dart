import 'dart:convert';

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

Level level({List<LayerPosition> hidden = const []}) => Level(
  flasks: [
    Flask([1, 0, 0, 0]),
    Flask([0, 1, 1, 1]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  hidden: hidden,
);

Object? roundTrip(Object? json) => jsonDecode(jsonEncode(json));

void main() {
  group('Level.hidden', () {
    test('defaults to empty; JSON has no hidden key (v1.0 bytes)', () {
      expect(level().hidden, isEmpty);
      expect(
        jsonEncode(level().toJson()),
        '{"flasks":[[1,0,0,0],[0,1,1,1],[]],"goalQueue":[0,1]}',
      );
    });

    test('is kept sorted by (Flask, Layer)', () {
      expect(level(hidden: [(1, 0), (0, 2), (0, 0)]).hidden, [
        (0, 0),
        (0, 2),
        (1, 0),
      ]);
    });

    test('written to JSON as [flask, layer] pairs when non-empty', () {
      final l = level(hidden: [(0, 1), (1, 2)]);
      expect(roundTrip(l.toJson()), {
        'flasks': [
          [1, 0, 0, 0],
          [0, 1, 1, 1],
          [],
        ],
        'goalQueue': [0, 1],
        'hidden': [
          [0, 1],
          [1, 2],
        ],
      });
      expect(Level.fromJson(roundTrip(l.toJson())), l);
    });

    test('part of == and hashCode', () {
      final a = level(hidden: [(0, 1)]);
      expect(a, level(hidden: [(0, 1)]));
      expect(a.hashCode, level(hidden: [(0, 1)]).hashCode);
      expect(a, isNot(level()));
      expect(a, isNot(level(hidden: [(0, 2)])));
    });

    group('fromJson rejects with FormatException', () {
      final bad = <String, Object?>{
        'not a list': 3,
        'not a pair': [
          [0],
        ],
        'Flask out of range': [
          [3, 0],
        ],
        'empty Flask': [
          [2, 0],
        ],
        'top Layer': [
          [0, 3],
        ],
        'negative Layer': [
          [0, -1],
        ],
        'duplicate': [
          [0, 1],
          [0, 1],
        ],
      };
      for (final MapEntry(:key, :value) in bad.entries) {
        test(key, () {
          final json = {...level().toJson(), 'hidden': value};
          expect(() => Level.fromJson(roundTrip(json)), throwsFormatException);
        });
      }
    });
  });

  test('layersByFlask groups Layer positions by Flask', () {
    expect(layersByFlask(const [(2, 1), (0, 0), (2, 0)]), {
      0: {0},
      2: {0, 1},
    });
    expect(layersByFlask(const []), isEmpty);
  });
}
