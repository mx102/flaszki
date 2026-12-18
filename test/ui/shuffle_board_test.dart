// PRD v1.2 §5.1, 5.2, 5.5, 5.7, 5.8, §7: a Shuffle on screen (look variant
// A: movers lift and fly in arcs, all at once).
import 'package:flaszki/src/audio/game_audio.dart';
import 'package:flaszki/src/l10n.dart';
import 'package:flaszki/src/ui/countdown_pill.dart';
import 'package:flaszki/src/ui/goal_queue_strip.dart';
import 'package:flaszki/src/ui/level_screen.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/fake_audio_out.dart';

/// 0:[a a a b] 1:[b b b a] 2:[] 3:[]; Shuffle after Pour #2 on cycle
/// 0 → 1 → 3: slots become [3, 0, 2, 1]. Script: 1→3 (n = 1), 0→2
/// (strike).
final _level = Level(
  flasks: [
    Flask([0, 0, 0, 1]),
    Flask([1, 1, 1, 0]),
    Flask([]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  obstacles: [
    Shuffle(k: 2, cycle: const [0, 1, 3]),
  ],
);

Finder _key(String k) => find.byKey(ValueKey(k));

class _Screen {
  _Screen(this.out);

  final FakeAudioOut out;
  Game? game;
}

Future<_Screen> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final s = _Screen(FakeAudioOut());
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LevelScreen(
        levelSource: (n) => SynchronousFuture(
          GeneratedLevel(
            levelNumber: n,
            level: _level,
            params: curve(n),
            attempts: 1,
            usedFallback: false,
            report: const SolveReport(Solvability.solvable, 0, 0, null),
          ),
        ),
        deadEndRunner: (s) => SynchronousFuture(isDeadEnd(s)),
        audio: GameAudio(s.out, enabled: () => true, seed: 1),
        onLevelStarted: (_, g) => s.game = g,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _pour(WidgetTester tester, int from, int to) async {
  await _tap(tester, 'flask-$from');
  await _tap(tester, 'flask-$to');
}

/// Centre of each slot's glass, read at the starting order.
List<Offset> _slotCenters(WidgetTester tester) => [
  for (var i = 0; i < _level.flasks.length; i++)
    tester.getCenter(_key('glass-$i')),
];

void main() {
  testWidgets('the ⇄ pill sits centred between the Goal Queue strip and the '
      'board, on no Flask; n = 1 warns; gone at the strike', (tester) async {
    final s = await _pump(tester);
    final pill = find.byType(CountdownPill);
    expect(pill, findsOneWidget);
    for (var f = 0; f < 4; f++) {
      expect(
        find.descendant(of: _key('glass-$f'), matching: pill),
        findsNothing,
      );
    }
    CountdownPill w() => tester.widget<CountdownPill>(pill);
    expect(w().glyph, CountdownGlyph.swap);
    expect(w().n, 2);
    final r = tester.getRect(pill);
    final strip = tester.getRect(find.byType(GoalQueueStrip));
    final glassTop = tester.getRect(_key('glass-0')).top;
    expect(r.center.dx, closeTo(strip.center.dx, 0.5));
    expect(r.top, greaterThanOrEqualTo(strip.bottom));
    expect(r.bottom, lessThanOrEqualTo(glassTop));
    expect(
      r.center.dy,
      closeTo((strip.bottom + glassTop) / 2, 1),
      reason: 'centred in the gap',
    );

    await _pour(tester, 1, 3);
    expect(w().n, 1);
    expect(w().warning, isTrue);
    expect(s.out.sfx, contains(Sfx.obstacleWarning));
    await _pour(tester, 0, 2);
    expect(pill, findsNothing);
  });

  testWidgets('after a Shuffle, taps hit the Flask drawn in that slot and '
      'Pours log by identity', (tester) async {
    final s = await _pump(tester);
    final slot = _slotCenters(tester);
    await _pour(tester, 1, 3);
    await _pour(tester, 0, 2); // strike: slots [3, 0, 2, 1]
    for (final (k, f) in [3, 0, 2, 1].indexed) {
      expect(tester.getCenter(_key('glass-$f')), slot[k], reason: 'slot $k');
    }

    await tester.tapAt(slot[1]); // Flask 0: [a a a]
    await tester.pumpAndSettle();
    await tester.tapAt(slot[0]); // Flask 3: [a]
    await tester.pumpAndSettle();
    expect(s.game!.pours.last, const Pour(0, 3));
  });

  testWidgets('at the strike the movers lift and fly in arcs to their new '
      'slots together (~0.8 s), with a whoosh', (tester) async {
    final s = await _pump(tester);
    final slot = _slotCenters(tester);
    await _pour(tester, 1, 3);
    s.out.plays.clear();
    await _tap(tester, 'flask-0');
    await tester.tap(_key('flask-2'));
    await tester.pump();
    // One Layer: lands at 0.26 + 0.25 s (whoosh); the source is back home
    // at + 0.24 s, and the flight starts there.
    await tester.pump(const Duration(milliseconds: 520));
    expect(s.out.sfx, contains(Sfx.shuffle));
    await tester.pump(const Duration(milliseconds: 630)); // mid-flight
    for (final (k, f) in [(0, 3), (1, 0), (3, 1)]) {
      final at = tester.getCenter(_key('glass-$f'));
      final a = slot[f], b = slot[k]; // starting slot of Flask f = f
      expect(at, isNot(a), reason: 'Flask $f left');
      expect(at, isNot(b), reason: 'Flask $f not there yet');
      expect(at.dy, lessThan((a.dy + b.dy) / 2 - 10), reason: 'arcs up');
    }
    expect(tester.getCenter(_key('glass-2')), slot[2], reason: 'stays');
    await tester.pump(const Duration(milliseconds: 420));
    for (final (k, f) in [3, 0, 2, 1].indexed) {
      expect(tester.getCenter(_key('glass-$f')), slot[k], reason: 'slot $k');
    }
    await tester.pumpAndSettle();
    expect(s.out.sfx.where((x) => x == Sfx.shuffle), hasLength(1));
  });

  testWidgets('taps during the flight do nothing', (tester) async {
    final s = await _pump(tester);
    final slot = _slotCenters(tester);
    await _pour(tester, 1, 3);
    await _tap(tester, 'flask-0');
    await tester.tap(_key('flask-2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700)); // flying
    s.out.plays.clear();
    await tester.tap(_key('flask-0'), warnIfMissed: false);
    await tester.pump();
    expect(s.out.sfx, isNot(contains(Sfx.select)));
    await tester.pumpAndSettle();
    await tester.tapAt(slot[0]); // Flask 3: would pour 0 → 3 if 0 was held
    await tester.pumpAndSettle();
    expect(s.game!.pours, hasLength(2));
  });

  testWidgets('Undo across the strike flies the Flasks back, with no '
      'whoosh', (tester) async {
    final s = await _pump(tester);
    final slot = _slotCenters(tester);
    await _pour(tester, 1, 3);
    await _pour(tester, 0, 2);
    s.out.plays.clear();

    await tester.tap(_key('undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final at = tester.getCenter(_key('glass-3'));
    expect(at, isNot(slot[0]));
    expect(at, isNot(slot[3]));
    await tester.tap(_key('flask-1'), warnIfMissed: false);
    await tester.pump();
    expect(s.out.sfx, isNot(contains(Sfx.select)), reason: 'taps blocked');
    await tester.pumpAndSettle();
    for (var f = 0; f < 4; f++) {
      expect(tester.getCenter(_key('glass-$f')), slot[f], reason: 'Flask $f');
    }
    expect(s.out.sfx, [Sfx.undo]);
  });

  testWidgets('Restart snaps the board to the starting order', (tester) async {
    final s = await _pump(tester);
    final slot = _slotCenters(tester);
    await _pour(tester, 1, 3);
    await _pour(tester, 0, 2);
    s.out.plays.clear();

    await _tap(tester, 'restart');
    await tester.tap(_key('restart-confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    for (var f = 0; f < 4; f++) {
      expect(tester.getCenter(_key('glass-$f')), slot[f], reason: 'Flask $f');
    }
    await tester.pumpAndSettle();
    expect(s.out.sfx, isEmpty);
  });

  testWidgets('under Reduce Motion the arcs still play', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _pump(tester);
    final slot = _slotCenters(tester);
    await _pour(tester, 1, 3);
    await _tap(tester, 'flask-0');
    await tester.tap(_key('flask-2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520));
    await tester.pump(const Duration(milliseconds: 630));
    final at = tester.getCenter(_key('glass-3'));
    expect(at, isNot(slot[0]));
    expect(at, isNot(slot[3]));
    await tester.pumpAndSettle();
    expect(tester.getCenter(_key('glass-3')), slot[0]);
  });
}
