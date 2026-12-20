import 'dart:convert';

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

Level level({List<Obstacle> obstacles = const []}) => Level(
  flasks: [
    Flask([1, 0, 0, 0]),
    Flask([0, 1, 1, 1]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  obstacles: obstacles,
);

Object? roundTrip(Object? json) => jsonDecode(jsonEncode(json));

Map<String, Object?> withObstacles(Object? obstacles) => {
  ...level().toJson(),
  'obstacles': obstacles,
};

void main() {
  test('defaults to empty; JSON has no obstacles key (v1.1 bytes)', () {
    expect(level().obstacles, isEmpty);
    expect(
      jsonEncode(level().toJson()),
      '{"flasks":[[1,0,0,0],[0,1,1,1],[]],"goalQueue":[0,1]}',
    );
    expect(
      jsonEncode(Level.fromJson(roundTrip(level().toJson())).toJson()),
      '{"flasks":[[1,0,0,0],[0,1,1,1],[]],"goalQueue":[0,1]}',
    );
  });

  test('written as tagged objects (PRD v1.2 §8) and round-trips', () {
    final cases = <Obstacle, String>{
      const FrozenFlask(k: 12, d: 3, flask: 2):
          '{"kind":"frozenFlask","k":12,"d":3,"flask":2}',
      const FrozenColor(k: 30, d: 2, color: 1):
          '{"kind":"frozenColor","k":30,"d":2,"color":1}',
      Shuffle(k: 20, cycle: [1, 2, 0]):
          '{"kind":"shuffle","k":20,"cycle":[1,2,0]}',
    };
    cases.forEach((o, json) {
      final l = level(obstacles: [o]);
      expect(jsonEncode(l.toJson()['obstacles']), '[$json]');
      expect(Level.fromJson(roundTrip(l.toJson())), l);
    });
  });

  test('two Obstacles of one kind round-trip in order', () {
    final l = level(
      obstacles: const [
        FrozenFlask(k: 2, d: 3, flask: 0),
        FrozenFlask(k: 6, d: 3, flask: 1),
      ],
    );
    expect(Level.fromJson(roundTrip(l.toJson())), l);
  });

  test('part of == and hashCode', () {
    final a = level(obstacles: const [FrozenFlask(k: 2, d: 3, flask: 0)]);
    final b = level(obstacles: const [FrozenFlask(k: 2, d: 3, flask: 0)]);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(level()));
    expect(
      a,
      isNot(level(obstacles: const [FrozenFlask(k: 2, d: 3, flask: 1)])),
    );
    expect(
      level(
        obstacles: [
          Shuffle(k: 2, cycle: [0, 1]),
        ],
      ),
      level(
        obstacles: [
          Shuffle(k: 2, cycle: [0, 1]),
        ],
      ),
    );
    expect(
      level(
        obstacles: [
          Shuffle(k: 2, cycle: [0, 1]),
        ],
      ),
      isNot(
        level(
          obstacles: [
            Shuffle(k: 2, cycle: [1, 0]),
          ],
        ),
      ),
    );
  });

  group('fromJson rejects corrupt shapes with FormatException (§8)', () {
    final bad = <String, Object?>{
      'not a list': 3,
      'not a map': [3],
      'unknown kind': [
        {'kind': 'lava', 'k': 1, 'd': 1, 'flask': 0},
      ],
      'missing kind': [
        {'k': 1, 'd': 1, 'flask': 0},
      ],
      'k < 1': [
        {'kind': 'frozenFlask', 'k': 0, 'd': 1, 'flask': 0},
      ],
      'k not int': [
        {'kind': 'frozenFlask', 'k': '1', 'd': 1, 'flask': 0},
      ],
      'Shuffle k < 1': [
        {
          'kind': 'shuffle',
          'k': 0,
          'cycle': [0, 1],
        },
      ],
      'd < 1': [
        {'kind': 'frozenColor', 'k': 1, 'd': 0, 'color': 0},
      ],
      'missing d': [
        {'kind': 'frozenFlask', 'k': 1, 'flask': 0},
      ],
      'Flask out of range': [
        {'kind': 'frozenFlask', 'k': 1, 'd': 1, 'flask': 3},
      ],
      'negative Flask': [
        {'kind': 'frozenFlask', 'k': 1, 'd': 1, 'flask': -1},
      ],
      'Color not in the Level': [
        {'kind': 'frozenColor', 'k': 1, 'd': 1, 'color': 5},
      ],
      'Color id out of range': [
        {'kind': 'frozenColor', 'k': 1, 'd': 1, 'color': 12},
      ],
      'cycle < 2 entries': [
        {
          'kind': 'shuffle',
          'k': 1,
          'cycle': [0],
        },
      ],
      'cycle duplicates': [
        {
          'kind': 'shuffle',
          'k': 1,
          'cycle': [0, 1, 0],
        },
      ],
      'cycle bad index': [
        {
          'kind': 'shuffle',
          'k': 1,
          'cycle': [0, 3],
        },
      ],
      'cycle not a list': [
        {'kind': 'shuffle', 'k': 1, 'cycle': 0},
      ],
      'more than one kind': [
        {'kind': 'frozenFlask', 'k': 1, 'd': 1, 'flask': 0},
        {'kind': 'frozenColor', 'k': 5, 'd': 1, 'color': 0},
      ],
      'overlapping active spans': [
        {'kind': 'frozenFlask', 'k': 2, 'd': 3, 'flask': 0},
        {'kind': 'frozenFlask', 'k': 5, 'd': 1, 'flask': 1},
      ],
      'out of order': [
        {'kind': 'frozenFlask', 'k': 9, 'd': 1, 'flask': 0},
        {'kind': 'frozenFlask', 'k': 2, 'd': 1, 'flask': 1},
      ],
      'Shuffles at the same Pour': [
        {
          'kind': 'shuffle',
          'k': 3,
          'cycle': [0, 1],
        },
        {
          'kind': 'shuffle',
          'k': 3,
          'cycle': [1, 2],
        },
      ],
    };
    bad.forEach((name, obstacles) {
      test(name, () {
        expect(
          () => Level.fromJson(roundTrip(withObstacles(obstacles))),
          throwsFormatException,
        );
      });
    });
  });

  test('accepts back-to-back spans (k₂ = k₁ + D + 1)', () {
    final l = Level.fromJson(
      roundTrip(
        withObstacles([
          {'kind': 'frozenFlask', 'k': 2, 'd': 3, 'flask': 0},
          {'kind': 'frozenFlask', 'k': 6, 'd': 1, 'flask': 1},
        ]),
      ),
    );
    expect(l.obstacles, hasLength(2));
  });
}
