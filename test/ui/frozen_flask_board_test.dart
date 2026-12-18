// PRD v1.2 §5.1–5.3, 5.6–5.8, §7: a Frozen Flask on screen (look variant A,
// Rime + badge).
import 'package:flaszki/src/audio/game_audio.dart';
import 'package:flaszki/src/l10n.dart';
import 'package:flaszki/src/ui/countdown_pill.dart';
import 'package:flaszki/src/ui/level_screen.dart';
import 'package:flaszki/src/ui/shake.dart';
import 'package:flaszki/src/ui/style/flask_painter.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/fake_audio_out.dart';

/// 0:[a a a b] 1:[b b b a] 2:[] 3:[]; Flask 3 freezes after Pour #2 for 2
/// Pours. Script: 0→2 (n = 1), 1→3 (strike), 2→1 (n = 1), 0→2 (release).
final _level = Level(
  flasks: [
    Flask([0, 0, 0, 1]),
    Flask([1, 1, 1, 0]),
    Flask([]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  obstacles: [const FrozenFlask(k: 2, d: 2, flask: 3)],
);

/// Flask 0 (Completed, waiting behind Color 1) freezes after Pour #1; Pour
/// #2 seals Flask 1 and then Flask 0, which Cancels the Obstacle while
/// active.
final _sealsWhileFrozen = Level(
  flasks: [
    Flask([0, 0, 0, 0]),
    Flask([1, 1, 1]),
    Flask([1]),
    Flask([2, 2, 2]),
    Flask([2]),
    Flask([]),
  ],
  goalQueue: [1, 0, 2],
  obstacles: [const FrozenFlask(k: 1, d: 3, flask: 0)],
);

Finder _key(String k) => find.byKey(ValueKey(k));

Future<FakeAudioOut> _pump(
  WidgetTester tester, {
  Level? level,
  bool warningPulse = false,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final out = FakeAudioOut();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LevelScreen(
        levelSource: (n) => SynchronousFuture(
          GeneratedLevel(
            levelNumber: n,
            level: level ?? _level,
            params: curve(n),
            attempts: 1,
            usedFallback: false,
            report: const SolveReport(Solvability.solvable, 0, 0, null),
          ),
        ),
        deadEndRunner: (s) => SynchronousFuture(isDeadEnd(s)),
        audio: GameAudio(out, enabled: () => true, seed: 1),
        warningPulse: warningPulse,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return out;
}

FlaskPainter _painter(WidgetTester tester, int i) => tester
    .widgetList<CustomPaint>(
      find.descendant(of: _key('glass-$i'), matching: find.byType(CustomPaint)),
    )
    .map((c) => c.painter)
    .whereType<FlaskPainter>()
    .single;

Finder _pill(int i) =>
    find.descendant(of: _key('glass-$i'), matching: find.byType(CountdownPill));

CountdownPill _pillOf(WidgetTester tester, int i) =>
    tester.widget<CountdownPill>(_pill(i));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _pour(WidgetTester tester, int from, int to) async {
  await _tap(tester, 'flask-$from');
  await _tap(tester, 'flask-$to');
}

List<Sfx> _obstacleSfx(FakeAudioOut out) => [
  for (final s in out.sfx)
    if (const {
      Sfx.obstacleWarning,
      Sfx.freeze,
      Sfx.thaw,
      Sfx.frozenTap,
    }.contains(s))
      s,
];

void main() {
  testWidgets('the Countdown pill sits above the target Flask mouth: ❄ n '
      'before the strike', (tester) async {
    await _pump(tester);
    expect(find.byType(CountdownPill), findsOneWidget);
    final pill = _pillOf(tester, 3);
    expect(pill.glyph, CountdownGlyph.snow);
    expect(pill.n, 2);
    expect(pill.active, isFalse);
    expect(pill.warning, isFalse);
    final glass = tester.getRect(_key('glass-3'));
    final rect = tester.getRect(_pill(3));
    expect(rect.bottom, lessThanOrEqualTo(glass.top));
    expect(rect.center.dx, closeTo(glass.center.dx, 0.5));
  });

  testWidgets('n = 1 warns with an ice double tick as the Pour lands', (
    tester,
  ) async {
    final out = await _pump(tester);
    await _tap(tester, 'flask-0');
    await tester.tap(_key('flask-2'));
    await tester.pump();
    expect(_obstacleSfx(out), isEmpty, reason: 'Pour still in flight');
    expect(_pillOf(tester, 3).n, 2);
    await tester.pumpAndSettle();
    expect(_pillOf(tester, 3).n, 1);
    expect(_pillOf(tester, 3).warning, isTrue);
    expect(_obstacleSfx(out), [Sfx.obstacleWarning]);
  });

  testWidgets('strike: white flash, rime grows, ice crack; the pill turns '
      'icy with a drop counting Pours to the release', (tester) async {
    final out = await _pump(tester);
    await _pour(tester, 0, 2);
    out.plays.clear();
    await _tap(tester, 'flask-1');
    await tester.tap(_key('flask-3'));
    await tester.pump();
    expect(_painter(tester, 3).frost, 0, reason: 'Pour still in flight');

    // One Layer: lands at 0.26 + 0.25 s.
    await tester.pump(const Duration(milliseconds: 600));
    final mid = _painter(tester, 3);
    expect(mid.flash, greaterThan(0));
    expect(mid.frost, inExclusiveRange(0, 1));
    expect(_obstacleSfx(out), [Sfx.freeze]);

    await tester.pumpAndSettle();
    final done = _painter(tester, 3);
    expect(done.frost, 1);
    expect(done.flash, 0);
    final pill = _pillOf(tester, 3);
    expect(pill.glyph, CountdownGlyph.drop);
    expect(pill.active, isTrue);
    expect(pill.n, 2);
    expect(_obstacleSfx(out), [Sfx.freeze]);
  });

  testWidgets('a tap on the frozen Flask: frost flash and ice clink, no '
      'shake, selection cleared', (tester) async {
    final out = await _pump(tester);
    await _pour(tester, 0, 2);
    await _pour(tester, 1, 3);
    out.plays.clear();
    Shake shake() => tester.widget<Shake>(
      find.ancestor(of: _key('glass-3'), matching: find.byType(Shake)),
    );

    await tester.tap(_key('flask-3')); // as source
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_painter(tester, 3).flash, greaterThan(0));
    expect(out.sfx, [Sfx.frozenTap]);
    await tester.pumpAndSettle();
    expect(_painter(tester, 3).flash, 0);

    await _tap(tester, 'flask-0'); // top a
    await tester.tap(_key('flask-3')); // as target
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_painter(tester, 3).flash, greaterThan(0));
    expect(out.sfx, [Sfx.frozenTap, Sfx.select, Sfx.frozenTap]);
    expect(shake().trigger, 0);
    await tester.pumpAndSettle();
    final lift = tester.widget<AnimatedSlide>(
      find.ancestor(of: _key('glass-0'), matching: find.byType(AnimatedSlide)),
    );
    expect(lift.offset, Offset.zero, reason: 'selection cleared');
  });

  testWidgets('release: the pill goes, the frost thaws with drips and '
      'three falling drips sound', (tester) async {
    final out = await _pump(tester);
    await _pour(tester, 0, 2);
    await _pour(tester, 1, 3);
    await _pour(tester, 2, 1); // n = 1
    expect(_pillOf(tester, 3).warning, isTrue);
    out.plays.clear();

    await _tap(tester, 'flask-0');
    await tester.tap(_key('flask-2'));
    await tester.pump();
    // Three Layers: lands at 0.26 + 0.47 s.
    await tester.pump(const Duration(milliseconds: 900));
    final mid = _painter(tester, 3);
    expect(mid.frost, inExclusiveRange(0, 1));
    expect(mid.thaw, isNotNull);
    expect(_pill(3), findsNothing);
    expect(_obstacleSfx(out), [Sfx.thaw]);

    await tester.pumpAndSettle();
    expect(_painter(tester, 3).frost, 0);
    expect(_painter(tester, 3).thaw, isNull);
    expect(find.byType(CountdownPill), findsNothing);
  });

  testWidgets('Undo and Restart across a strike or release: frost changes '
      'at once, no Obstacle sounds', (tester) async {
    final out = await _pump(tester);
    await _pour(tester, 0, 2);
    await _pour(tester, 1, 3); // strike
    out.plays.clear();

    await tester.tap(_key('undo'));
    await tester.pump();
    expect(_painter(tester, 3).frost, 0);
    expect(_pillOf(tester, 3).glyph, CountdownGlyph.snow);
    expect(_pillOf(tester, 3).n, 1);
    await tester.pumpAndSettle();
    expect(out.sfx, [Sfx.undo]);

    await _pour(tester, 1, 3);
    await _pour(tester, 2, 1);
    await _pour(tester, 0, 2); // release
    out.plays.clear();
    await tester.tap(_key('undo'));
    await tester.pump();
    expect(_painter(tester, 3).frost, 1);
    expect(_painter(tester, 3).thaw, isNull);
    expect(_pillOf(tester, 3).glyph, CountdownGlyph.drop);
    expect(_pillOf(tester, 3).n, 1);
    await tester.pumpAndSettle();
    expect(out.sfx, [Sfx.undo]);

    await _tap(tester, 'restart');
    await tester.tap(_key('restart-confirm'));
    await tester.pump();
    expect(_painter(tester, 3).frost, 0);
    expect(_pillOf(tester, 3).n, 2);
    await tester.pumpAndSettle();
    expect(out.sfx, [Sfx.undo]);
  });

  testWidgets('Cancel: the pill fades out in ~0.3 s and the frost thaws, '
      'both silently', (tester) async {
    final out = await _pump(tester, level: _sealsWhileFrozen);
    await _pour(tester, 4, 3); // strike on Flask 0
    expect(_painter(tester, 0).frost, 1);
    out.plays.clear();

    await _tap(tester, 'flask-2');
    await tester.tap(_key('flask-1')); // seals 1, then 0
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520)); // landed
    await tester.pump(const Duration(milliseconds: 150));
    final fading = tester.widget<Opacity>(
      find.ancestor(of: _pill(0), matching: find.byType(Opacity)).first,
    );
    expect(fading.opacity, inExclusiveRange(0, 1));
    expect(_painter(tester, 0).frost, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CountdownPill), findsNothing);
    await tester.pumpAndSettle();
    expect(_obstacleSfx(out), isEmpty);
  });

  group('Reduce Motion (PRD v1.2 §5.2, §5.8)', () {
    Future<void> warn(WidgetTester tester) async {
      await _pour(tester, 0, 2);
    }

    double scale(WidgetTester tester) => tester
        .widget<Transform>(
          find.descendant(of: _pill(3), matching: find.byType(Transform)).first,
        )
        .transform
        .getMaxScaleOnAxis();

    testWidgets('n = 1 pulses at ~1.6 Hz', (tester) async {
      await _pump(tester, warningPulse: true);
      await _tap(tester, 'flask-0');
      await tester.tap(_key('flask-2'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(_pillOf(tester, 3).warning, isTrue);
      final scales = <double>[];
      // One period is 1 / 1.6 = 625 ms.
      for (var i = 0; i < 5; i++) {
        scales.add(scale(tester));
        await tester.pump(const Duration(milliseconds: 156));
      }
      expect(scales.reduce((a, b) => a > b ? a : b), greaterThan(1.1));
      expect(scales.reduce((a, b) => a < b ? a : b), lessThan(1.04));
      expect(scales.first, closeTo(scales.last, 0.02));
    });

    testWidgets('under Reduce Motion the pulse is a steady glow and a '
        'thicker outline; one-shots stay', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, warningPulse: true);
      final calm = tester.state<CountdownPillState>(_pill(3));
      expect(calm.glow, isFalse);
      final calmOutline = calm.outlineWidth;
      await warn(tester);
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'no loop');
      expect(scale(tester), 1);
      final pill = tester.state<CountdownPillState>(_pill(3));
      expect(pill.outlineWidth, greaterThan(calmOutline));
      expect(pill.glow, isTrue);

      await _tap(tester, 'flask-1');
      await tester.tap(_key('flask-3'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(_painter(tester, 3).frost, inExclusiveRange(0, 1));
      expect(_painter(tester, 3).flash, greaterThan(0));
    });
  });
}
