import 'dart:convert';

import 'package:flaszki/src/intro.dart';
import 'package:flaszki/src/save/crc32.dart';
import 'package:flaszki/src/save/key_value_store.dart';
import 'package:flaszki/src/save/save_store.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MemoryStore disk;
  late List<String> logs;

  /// A fresh [SaveStore] over the same storage = app relaunch.
  SaveStore launch() => SaveStore(disk, log: logs.add);

  setUp(() {
    disk = MemoryStore();
    logs = [];
  });

  test(
    'missing save = new player: Level 1, no Level in progress, defaults',
    () {
      final s = launch().initial;
      expect(s.levelNumber, 1);
      expect(s.game, isNull);
      expect(s.settings, const Settings());
      expect(s.settings.sound, isTrue);
      expect(s.settings.colorblindPatterns, isFalse);
      expect(logs, isEmpty);
    },
  );

  test('kill mid-Level → relaunch restores exact board + Undo history', () {
    final level = generate(3).level;
    final store = launch();
    final game = Game(level);
    store.levelStarted(3, game);
    final moves = generate(3).report.solution!.take(3).toList();
    for (final p in moves) {
      game.pour(p.from, p.to);
      store.gameChanged(game);
    }

    final s = launch().initial; // fresh instance = relaunch
    expect(s.levelNumber, 3);
    final g = s.game!;
    expect(g.toJson(), game.toJson());
    expect(g.state.goalQueue, game.state.goalQueue);
    expect(g.pours, moves);
    g.undo();
    game.undo();
    expect(g.toJson(), game.toJson());
    expect(g.canUndo, isTrue);
    expect(logs, isEmpty);
  });

  test('Undo and Restart are saved too', () {
    final store = launch();
    final game = Game(generate(2).level);
    store.levelStarted(2, game);
    final p = generate(2).report.solution!.first;
    game.pour(p.from, p.to);
    store.gameChanged(game);
    game.undo();
    store.gameChanged(game);
    expect(launch().initial.game!.pours, isEmpty);
    game.pour(p.from, p.to);
    store.gameChanged(game);
    game.restart();
    store.gameChanged(game);
    expect(launch().initial.game!.canUndo, isFalse);
  });

  test('Solved → next Level Number, Level cleared (N+1 not saved)', () {
    final store = launch();
    final game = Game(generate(1).level);
    store.levelStarted(1, game);
    for (final p in generate(1).report.solution!) {
      game.pour(p.from, p.to);
      store.gameChanged(game);
    }
    store.solved(1);
    final s = launch().initial;
    expect(s.levelNumber, 2);
    expect(s.game, isNull);
    expect(disk.data.containsKey('level'), isFalse);
  });

  test('solved Level left by a kill before Solved write counts as Solved', () {
    final store = launch();
    final game = Game(generate(1).level);
    store.levelStarted(1, game);
    for (final p in generate(1).report.solution!) {
      game.pour(p.from, p.to);
      store.gameChanged(game);
    }
    final s = launch().initial;
    expect(s.levelNumber, 2);
    expect(s.game, isNull);
  });

  test(
    'Settings JSON: round-trip, missing fields default, bad type throws',
    () {
      const custom = Settings(colorblindPatterns: true, sound: false);
      expect(Settings.fromJson(custom.toJson()), custom);
      expect(
        Settings.fromJson(const {'sound': false}),
        const Settings(sound: false),
      );
      expect(
        () => Settings.fromJson(const {'haptics': 1}),
        throwsFormatException,
      );
    },
  );

  test('Hidden Layers intro "seen" flag: default false, persists', () {
    expect(const Settings().introsSeen.contains(Intro.hiddenLayers), isFalse);
    expect(
      Settings.fromJson(const {}).introsSeen.contains(Intro.hiddenLayers),
      isFalse,
    );
    const seen = Settings(introsSeen: {Intro.hiddenLayers});
    launch().saveSettings(seen);
    expect(
      launch().initial.settings.introsSeen.contains(Intro.hiddenLayers),
      isTrue,
    );
    expect(seen, isNot(const Settings()));
  });

  test('"seen" flags keep their v1.1 / v1.2 JSON keys and order', () {
    expect(
      jsonEncode(const Settings(introsSeen: {Intro.frozenColor}).toJson()),
      '{"colorblindPatterns":false,"sound":true,"music":false,'
      '"haptics":false,"hiddenIntroSeen":false,"frozenFlaskIntroSeen":false,'
      '"frozenColorIntroSeen":true,"shuffleIntroSeen":false}',
    );
  });

  test('Obstacle intro "seen" flags: default false when missing, persist, '
      'settings stay schemaVersion 2', () {
    const none = Settings();
    expect(none.introsSeen.contains(Intro.frozenFlask), isFalse);
    expect(none.introsSeen.contains(Intro.frozenColor), isFalse);
    expect(none.introsSeen.contains(Intro.shuffle), isFalse);
    // A v1.1 settings blob has none of them.
    expect(
      Settings.fromJson(const {'hiddenIntroSeen': true}),
      const Settings(introsSeen: {Intro.hiddenLayers}),
    );
    for (final seen in const [
      Settings(introsSeen: {Intro.frozenFlask}),
      Settings(introsSeen: {Intro.frozenColor}),
      Settings(introsSeen: {Intro.shuffle}),
    ]) {
      disk = MemoryStore();
      expect(seen, isNot(none));
      launch().saveSettings(seen);
      expect(launch().initial.settings, seen);
      expect(jsonDecode(disk.data['settings']!)['schemaVersion'], 2);
    }
  });

  test('settings round-trip', () {
    const custom = Settings(colorblindPatterns: true, sound: false);
    launch().saveSettings(custom);
    expect(launch().initial.settings, custom);
    expect(launch().settings, custom);
  });

  group('corrupting each key separately → only that key falls back', () {
    const custom = Settings(colorblindPatterns: true, sound: false);

    /// Level 4 in progress with 2 Pours, custom settings.
    Game seed() {
      final store = launch();
      store.saveSettings(custom);
      final game = Game(generate(4).level);
      store.levelStarted(4, game);
      for (final p in generate(4).report.solution!.take(2)) {
        game.pour(p.from, p.to);
        store.gameChanged(game);
      }
      return game;
    }

    const corruptions = {
      'not JSON': '{{{',
      'wrong shape': '[1,2]',
      'newer schemaVersion': '{"schemaVersion":99,"levelNumber":4}',
    };

    for (final MapEntry(key: what, value: bad) in corruptions.entries) {
      test('progress: $what → Level Number from level, settings kept', () {
        final game = seed();
        disk.data['progress'] = bad;
        final s = launch().initial;
        expect(s.levelNumber, 4);
        expect(s.game!.toJson(), game.toJson());
        expect(s.settings, custom);
        expect(logs.single, contains('progress'));
      });

      test('level: $what → Level N fresh, settings kept', () {
        seed();
        disk.data['level'] = bad;
        final s = launch().initial;
        expect(s.levelNumber, 4);
        expect(s.game, isNull);
        expect(s.settings, custom);
        expect(logs.single, contains('level'));
      });

      test('settings: $what → defaults, Level kept', () {
        final game = seed();
        disk.data['settings'] = bad;
        final s = launch().initial;
        expect(s.settings, const Settings());
        expect(s.levelNumber, 4);
        expect(s.game!.toJson(), game.toJson());
        expect(logs.single, contains('settings'));
      });
    }

    test('level with an illegal Pour → Level N fresh', () {
      seed();
      final j = jsonDecode(disk.data['level']!) as Map<String, Object?>;
      disk.data['level'] = jsonEncode({
        // v1 (no checksum), so only the illegal Pour makes it corrupt.
        'schemaVersion': 1,
        ...j['data']! as Map<String, Object?>,
        'pours': [
          [0, 0],
        ],
      });
      expect(launch().initial.game, isNull);
      expect(logs.single, contains('level'));
    });

    test('settings with wrong field types → defaults', () {
      seed();
      disk.data['settings'] = '{"schemaVersion":1,"sound":"yes"}';
      expect(launch().initial.settings, const Settings());
    });
  });

  test('level for another Level Number than progress is discarded', () {
    final store = launch();
    store.levelStarted(5, Game(generate(5).level));
    disk.data['progress'] = '{"schemaVersion":1,"levelNumber":6}';
    final s = launch().initial;
    expect(s.levelNumber, 6);
    expect(s.game, isNull);
  });

  test('a v1.0 save (all three keys) loads without loss', () {
    final game = Game(generate(4).level);
    for (final p in generate(4).report.solution!.take(2)) {
      game.pour(p.from, p.to);
    }
    // Exactly what v1.0 wrote: flat fields, schemaVersion 1, no checksum.
    disk.data
      ..['progress'] = '{"schemaVersion":1,"levelNumber":4}'
      ..['level'] = jsonEncode({
        'schemaVersion': 1,
        'levelNumber': 4,
        ...game.toJson(),
      })
      ..['settings'] =
          '{"schemaVersion":1,"colorblindPatterns":true,"sound":false,'
          '"music":false,"haptics":false}';

    final s = launch().initial;
    expect(s.levelNumber, 4);
    expect(s.game!.toJson(), game.toJson());
    expect(s.settings, const Settings(colorblindPatterns: true, sound: false));
    expect(logs, isEmpty);
  });

  group('tampered v2+ key (checksum mismatch) falls back per key', () {
    const custom = Settings(colorblindPatterns: true, sound: false);
    late Game game;

    setUp(() {
      final store = launch();
      store.saveSettings(custom);
      game = Game(generate(4).level);
      store.levelStarted(4, game);
      for (final p in generate(4).report.solution!.take(2)) {
        game.pour(p.from, p.to);
        store.gameChanged(game);
      }
    });

    /// Edits `data` of [key] in place, leaving the stored checksum stale.
    void tamper(String key, void Function(Map<String, Object?> data) edit) {
      final j = jsonDecode(disk.data[key]!) as Map<String, Object?>;
      expect(j['schemaVersion'], schemaVersions[key]);
      expect(j['checksum'], matches(RegExp(r'^[0-9a-f]{8}$')));
      edit(j['data']! as Map<String, Object?>);
      disk.data[key] = jsonEncode(j);
    }

    test('untampered save loads cleanly', () {
      final s = launch().initial;
      expect(s.levelNumber, 4);
      expect(s.game!.toJson(), game.toJson());
      expect(s.settings, custom);
      expect(logs, isEmpty);
    });

    test('progress bad, level good → Level Number from level', () {
      tamper('progress', (d) => d['levelNumber'] = 99);
      final s = launch().initial;
      expect(s.levelNumber, 4);
      expect(s.game!.toJson(), game.toJson());
      expect(s.settings, custom);
      expect(logs.single, contains('progress'));
    });

    test('progress and level both bad → Level 1', () {
      tamper('progress', (d) => d['levelNumber'] = 99);
      tamper('level', (d) => d['pours'] = const []);
      final s = launch().initial;
      expect(s.levelNumber, 1);
      expect(s.game, isNull);
      expect(s.settings, custom);
    });

    test('level bad → Level N fresh, rest kept', () {
      tamper('level', (d) => d['pours'] = const []);
      final s = launch().initial;
      expect(s.levelNumber, 4);
      expect(s.game, isNull);
      expect(s.settings, custom);
      expect(logs.single, contains('level'));
    });

    test('settings bad → defaults, rest kept', () {
      tamper('settings', (d) => d['sound'] = true);
      final s = launch().initial;
      expect(s.settings, const Settings());
      expect(s.levelNumber, 4);
      expect(s.game!.toJson(), game.toJson());
      expect(logs.single, contains('settings'));
    });

    test('checksum is bound to the key (swapping keys is corrupt)', () {
      // Same data under another key: checksum covers "<key>|…".
      final p = jsonDecode(disk.data['progress']!) as Map<String, Object?>;
      disk.data['settings'] = jsonEncode(p);
      expect(launch().initial.settings, const Settings());
      expect(logs.single, contains('settings'));
    });
  });

  test('older schemaVersion runs forward-only migrations in order', () {
    disk.data['progress'] = '{"schemaVersion":0,"level":7}';
    final store = SaveStore(
      disk,
      log: logs.add,
      migrations: {
        'progress': {
          ...saveMigrations['progress']!,
          0: (j) => {'levelNumber': j['level']},
        },
      },
    );
    expect(store.initial.levelNumber, 7);
  });

  test('older schemaVersion without a migration falls back', () {
    disk.data['progress'] = '{"schemaVersion":0,"levelNumber":7}';
    expect(launch().initial.levelNumber, 1);
    expect(logs.single, contains('progress'));
  });

  group('Obstacles in the level snapshot (ADR 0005 v1.2)', () {
    /// Hand-made board: Pour 0→2 is #1, then 1→0 is legal.
    Level board(List<Obstacle> obstacles) => Level(
      flasks: [
        Flask([0, 1]),
        Flask([1, 0]),
        Flask([]),
        Flask([]),
      ],
      goalQueue: [0, 1],
      obstacles: obstacles,
    );

    final frozen = board(const [FrozenFlask(k: 1, d: 2, flask: 3)]);
    final shuffled = board([
      Shuffle(k: 1, cycle: [0, 2, 3]),
    ]);

    /// Level 250 in progress on [level] with [pours].
    Game play(Level level, [List<(int, int)> pours = const []]) {
      final store = launch();
      final game = Game(level);
      store.levelStarted(250, game);
      for (final (from, to) in pours) {
        expect(game.pour(from, to), isNotNull);
        store.gameChanged(game);
      }
      return game;
    }

    Map<String, Object?> stored(String key) =>
        jsonDecode(disk.data[key]!) as Map<String, Object?>;

    test('level is written at schemaVersion 3; progress, settings stay 2', () {
      play(frozen, [(0, 2)]);
      launch().saveSettings(const Settings(sound: false));
      expect(stored('level')['schemaVersion'], 3);
      expect(stored('progress')['schemaVersion'], 2);
      expect(stored('settings')['schemaVersion'], 2);
      final data = stored('level')['data']! as Map<String, Object?>;
      expect((data['snapshot']! as Map)['obstacles'], [
        {'kind': 'frozenFlask', 'k': 1, 'd': 2, 'flask': 3},
      ]);
    });

    /// Stores [data] under [key] at schemaVersion [v] with a valid checksum
    /// (ADR 0005 v1.1: CRC-32 of "<key>|<v>|<json>").
    void put(String key, int v, Map<String, Object?> data) =>
        disk.data[key] = jsonEncode({
          'schemaVersion': v,
          'checksum': crc32Hex('$key|$v|${jsonEncode(data)}'),
          'data': data,
        });

    test('a v1.1 save mid-Level at L250 loads without loss, '
        'Obstacle-free', () {
      const custom = Settings(
        colorblindPatterns: true,
        introsSeen: {Intro.hiddenLayers},
      );
      final game = Game(board(const []))..pour(0, 2);
      // Exactly what v1.1 wrote: schemaVersion 2 everywhere.
      put('progress', 2, {'levelNumber': 250});
      put('level', 2, {'levelNumber': 250, ...game.toJson()});
      put('settings', 2, custom.toJson());

      final s = launch().initial;
      expect(s.levelNumber, 250);
      expect(s.settings, custom);
      final g = s.game!;
      expect(g.toJson(), game.toJson());
      expect(g.level.obstacles, isEmpty);
      expect(g.currentObstacle, isNull);
      expect(logs, isEmpty);
    });

    // After 2 Pours: the Frozen Flask is active with 1 Pour to its release;
    // the Shuffle struck at #1 (released).
    final cases = [
      ('Frozen Flask', frozen, ObstaclePhase.active, 1),
      ('Shuffle', shuffled, ObstaclePhase.released, null),
    ];
    for (final (name, level, phase, countdown) in cases) {
      test('$name: kill mid-Level → relaunch restores board, Shuffle '
          'positions, Obstacle state and Undo history exactly', () {
        final game = play(level, [(0, 2), (1, 0)]);
        final g = launch().initial.game!;
        expect(g.level.obstacles, level.obstacles);
        expect(g.toJson(), game.toJson());
        expect(g.state.flasks, game.state.flasks);
        expect(g.slots, game.slots);
        expect(g.obstacles.single.phase, phase);
        expect(g.obstacles.single.countdown, countdown);
        for (var i = 0; i < 2; i++) {
          g.undo();
          game.undo();
          expect(g.slots, game.slots);
          expect(g.state.flasks, game.state.flasks);
        }
        expect(g.canUndo, isFalse);
        expect(g.slots, [0, 1, 2, 3]);
        expect(g.obstacles.single.phase, ObstaclePhase.pending);
        expect(logs, isEmpty);
      });
    }

    test('Shuffle positions after relaunch are the shuffled ones', () {
      play(shuffled, [(0, 2)]);
      // Cycle [0, 2, 3]: each takes the slot of the next survivor.
      expect(launch().initial.game!.slots, [3, 1, 0, 2]);
    });

    test('an obstacleVersion bump keeps the saved schedule: the snapshot '
        'stands alone, never checked against the ramp', () {
      // A schedule no ramp would produce (k = 1, 3-Flask cycle on L250).
      final game = play(shuffled, [(0, 2)]);
      final g = launch().initial.game!;
      expect(g.level.obstacles, [
        Shuffle(k: 1, cycle: [0, 2, 3]),
      ]);
      expect(g.toJson(), game.toJson());
      expect(logs, isEmpty);
    });

    group('corrupt shape (§8) → Level N fresh, rest kept', () {
      const custom = Settings(sound: false);
      final bad = <String, (List<Object?>, List<List<int>>)>{
        'unknown kind': (
          [
            {'kind': 'lava', 'k': 1, 'd': 1, 'flask': 0},
          ],
          [],
        ),
        'k < 1': (
          [
            {'kind': 'frozenFlask', 'k': 0, 'd': 1, 'flask': 0},
          ],
          [],
        ),
        'd < 1': (
          [
            {'kind': 'frozenFlask', 'k': 1, 'd': 0, 'flask': 0},
          ],
          [],
        ),
        'Flask index out of range': (
          [
            {'kind': 'frozenFlask', 'k': 1, 'd': 1, 'flask': 4},
          ],
          [],
        ),
        'Color not in the Level': (
          [
            {'kind': 'frozenColor', 'k': 1, 'd': 1, 'color': 7},
          ],
          [],
        ),
        'cycle < 2 entries': (
          [
            {
              'kind': 'shuffle',
              'k': 1,
              'cycle': [0],
            },
          ],
          [],
        ),
        'cycle duplicates': (
          [
            {
              'kind': 'shuffle',
              'k': 1,
              'cycle': [0, 2, 0],
            },
          ],
          [],
        ),
        'cycle bad index': (
          [
            {
              'kind': 'shuffle',
              'k': 1,
              'cycle': [0, 9],
            },
          ],
          [],
        ),
        'more than one kind': (
          [
            {'kind': 'frozenFlask', 'k': 1, 'd': 1, 'flask': 3},
            {'kind': 'frozenColor', 'k': 5, 'd': 1, 'color': 0},
          ],
          [],
        ),
        'overlapping active spans': (
          [
            {'kind': 'frozenFlask', 'k': 1, 'd': 3, 'flask': 3},
            {'kind': 'frozenFlask', 'k': 4, 'd': 1, 'flask': 2},
          ],
          [],
        ),
        // Legal without Obstacles, but Flask 3 is frozen after Pour #1.
        'a logged Pour illegal under the Obstacles': (
          [
            {'kind': 'frozenFlask', 'k': 1, 'd': 2, 'flask': 3},
          ],
          [
            [0, 2],
            [1, 3],
          ],
        ),
      };
      bad.forEach((name, c) {
        final (obstacles, pours) = c;
        test(name, () {
          put('progress', 2, {'levelNumber': 250});
          put('settings', 2, custom.toJson());
          put('level', 3, {
            'levelNumber': 250,
            'snapshot': {...board(const []).toJson(), 'obstacles': obstacles},
            'pours': pours,
          });
          final s = launch().initial;
          expect(s.levelNumber, 250);
          expect(s.game, isNull);
          expect(s.settings, custom);
          expect(logs.single, contains('level'));
        });
      });

      test('(control: the same Pours with the Obstacle elsewhere load)', () {
        put('progress', 2, {'levelNumber': 250});
        put('level', 3, {
          'levelNumber': 250,
          'snapshot': {
            ...board(const []).toJson(),
            'obstacles': [
              {'kind': 'frozenFlask', 'k': 1, 'd': 2, 'flask': 0},
            ],
          },
          'pours': [
            [0, 2],
            [1, 3],
          ],
        });
        expect(launch().initial.game, isNotNull);
        expect(logs, isEmpty);
      });
    });
  });
}
