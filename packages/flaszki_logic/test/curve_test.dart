import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:test/test.dart';

/// `colors×perColor` for Level [n], e.g. `'3x1'`.
String cfg(int n) {
  final p = curve(n);
  return '${p.colorCount}x${p.flasksPerColor}';
}

void main() {
  test('ramp: 3 Colors L1–3, +1 every 4 Levels, 12 Colors L36–40', () {
    expect([for (var n = 1; n <= 4; n++) cfg(n)], ['3x1', '3x1', '3x1', '4x1']);
    expect(cfg(7), '4x1');
    expect(cfg(8), '5x1');
    expect(cfg(11), '5x1');
    expect(cfg(32), '11x1');
    expect(cfg(34), '11x1');
    expect(cfg(36), '12x1');
    expect(cfg(39), '12x1');
  });

  test('Breather every 5th Level up to L40 uses ramp(max(1, N − 8))', () {
    expect(cfg(5), '3x1'); // ramp(1)
    expect(cfg(10), '3x1'); // ramp(2)
    expect(cfg(15), '4x1'); // ramp(7)
    expect(cfg(20), '6x1'); // ramp(12)
    expect(cfg(35), '9x1'); // ramp(27)
    expect(cfg(40), '11x1'); // ramp(32)
  });

  test('endless cycle from L41, Breathers (8×1) take priority', () {
    expect(
      [for (var n = 41; n <= 47; n++) cfg(n)],
      [
        '12x1', // 41
        '10x1', // 42
        '7x2', // 43
        '11x1', // 44
        '8x1', // 45: Breather
        '6x2', // 46
        '12x1', // 47: cycle restarts
      ],
    );
    expect(cfg(50), '8x1');
    expect(cfg(1000), '8x1');
    expect(cfg(1001), '12x1'); // (1001 − 41) mod 6 = 0
  });

  test('always 2 empty Flasks, capacity 4, board ≤ 16 Flasks', () {
    for (var n = 1; n <= 600; n++) {
      final p = curve(n);
      expect(p.emptyFlasks, 2);
      expect(p.capacity, 4);
      expect(p.colorCount, inInclusiveRange(3, 12));
      expect(p.colorCount * p.flasksPerColor + p.emptyFlasks, lessThan(17));
    }
  });

  test('rejects Level numbers below 1', () {
    expect(() => curve(0), throwsArgumentError);
  });

  group('hiddenLayers (PRD v1.1 §3.1)', () {
    test('none below Level 100', () {
      expect(hiddenLayers(1), 0);
      expect(hiddenLayers(99), 0);
    });

    test('+1 every 10 Levels from L100', () {
      expect(hiddenLayers(101), 1);
      expect(hiddenLayers(109), 1);
      expect(hiddenLayers(111), 2);
      expect(hiddenLayers(199), 10);
    });

    test('capped at 12 from L210', () {
      expect(hiddenLayers(209), 11);
      expect(hiddenLayers(211), 12);
      expect(hiddenLayers(999), 12);
    });

    test('Breathers get half, rounded up', () {
      expect(hiddenLayers(100), 1); // ⌈1/2⌉
      expect(hiddenLayers(110), 1); // ⌈2/2⌉
      expect(hiddenLayers(150), 3); // ⌈6/2⌉
      expect(hiddenLayers(200), 6); // ⌈11/2⌉
      expect(hiddenLayers(210), 6); // ⌈12/2⌉
      expect(hiddenLayers(1000), 6);
    });
  });

  group('obstacles (PRD v1.2 §4.1)', () {
    const ff = ObstacleKind.frozenFlask;
    const fc = ObstacleKind.frozenColor;
    const sh = ObstacleKind.shuffle;
    const single = (20, 60);
    const first = (10, 35);
    const second = (55, 85);

    List<(ObstacleKind, int, (int, int))> plan(int n) => [
      for (final o in obstacles(n)) (o.kind, o.durationOrCycle, (o.lo, o.hi)),
    ];

    test('none below Level 250 and on Breathers', () {
      for (var n = 1; n < 250; n++) {
        expect(obstacles(n), isEmpty, reason: 'Level $n');
      }
      for (var n = 250; n <= 1000; n += 5) {
        expect(obstacles(n), isEmpty, reason: 'Level $n');
      }
    });

    test('L249 has none; Breathers have none', () {
      for (final n in [249, 250, 255, 260, 270, 280, 310, 315, 320, 370]) {
        expect(plan(n), isEmpty, reason: 'Level $n');
      }
    });

    test('kind rotates in 10-Level blocks; D = 2 in the first tier', () {
      expect(plan(251), [(ff, 2, single)]);
      expect(plan(259), [(ff, 2, single)]);
      expect(plan(261), [(fc, 2, single)]);
      expect(plan(279), [(sh, 3, single)]); // m = 3 + 2t = 3
    });

    test('tier steps every 30 Levels: L280 is Frozen Flask, D = 3', () {
      expect(plan(281), [(ff, 3, single)]);
      expect(plan(301), [(sh, 5, single)]); // t = 1: m = 5
    });

    test('two Obstacles from t ≥ 2 when N % 10 is in 6..9', () {
      expect(plan(286), [(ff, 3, single)]); // t = 1: still one
      expect(plan(311), [(ff, 4, single)]);
      expect(plan(316), [(ff, 4, first), (ff, 4, second)]);
      expect(plan(319), [(ff, 4, first), (ff, 4, second)]);
      expect(plan(369), [(sh, 9, first), (sh, 9, second)]);
    });

    test('D reaches its cap of 6 at L371', () {
      expect(plan(371), [(ff, 6, single)]);
      expect(plan(1001), [(ff, 6, single)]);
    });

    test('Shuffle size capped at the Flask count', () {
      // L426: t = 5, 3 + 2t = 13; config 10×1 → 12 Flasks.
      expect(curve(426).flaskCount, 12);
      expect(plan(426), [(sh, 12, first), (sh, 12, second)]);
    });
  });
}
