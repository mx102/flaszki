// PRD v1.1 §4.1 / §4.2: the board draws the Game's Hidden Layers as smoke;
// Restart brings the smoke back instantly and silently.
import 'package:flaszki/src/audio/game_audio.dart';
import 'package:flaszki/src/l10n.dart';
import 'package:flaszki/src/ui/intro_banner.dart';
import 'package:flaszki/src/ui/level_screen.dart';
import 'package:flaszki/src/ui/style/flask_painter.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/fake_audio_out.dart';

/// Flask 0's bottom Layer (Color 0) is hidden under a 1; pouring 0 → 1
/// completes Flask 1 and reveals it.
final _level = Level(
  flasks: [
    Flask([0, 1]),
    Flask([1, 1, 1]),
    Flask([0, 0, 0]),
  ],
  goalQueue: [1, 0],
  hidden: const [(0, 0)],
);

Finder _key(String k) => find.byKey(ValueKey(k));

/// Pouring Flask 1 onto Flask 0 completes it, revealing its two Hidden
/// Layers at once.
final _twoHidden = Level(
  flasks: [
    Flask([2, 2, 2]),
    Flask([1, 2]),
    Flask([1, 1, 1]),
  ],
  goalQueue: [2, 1],
  hidden: const [(0, 0), (0, 1)],
);

Future<FakeAudioOut> _pump(
  WidgetTester tester, {
  Level? level,
  bool smokeDrift = false,
  bool settle = true,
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
        introsSeen: Intro.values.toSet(),
        smokeDrift: smokeDrift,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return out;
}

/// Bands Flask [i] is painted with.
List<FluidBand> _bands(WidgetTester tester, int i) => tester
    .widgetList<CustomPaint>(
      find.descendant(of: _key('glass-$i'), matching: find.byType(CustomPaint)),
    )
    .map((c) => c.painter)
    .whereType<FlaskPainter>()
    .single
    .bands;

/// Swirls Flask [i] is painted with (slot → progress).
Map<int, double> _swirls(WidgetTester tester, int i) => tester
    .widgetList<CustomPaint>(
      find.descendant(of: _key('glass-$i'), matching: find.byType(CustomPaint)),
    )
    .map((c) => c.painter)
    .whereType<FlaskPainter>()
    .single
    .reveals;

/// Smoke drift clock Flask [i] is painted with.
double? _drift(WidgetTester tester, int i) => tester
    .widgetList<CustomPaint>(
      find.descendant(of: _key('glass-$i'), matching: find.byType(CustomPaint)),
    )
    .map((c) => c.painter)
    .whereType<FlaskPainter>()
    .single
    .smokeClock
    ?.value;

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a Hidden Layer is painted hidden until revealed', (
    tester,
  ) async {
    await _pump(tester);
    expect(_bands(tester, 0), const [
      FluidBand(0, 1, hidden: true),
      FluidBand(1, 1),
    ]);
    expect(_bands(tester, 2), const [FluidBand(0, 3)]);

    await _tap(tester, 'flask-0');
    await _tap(tester, 'flask-1');
    expect(_bands(tester, 0), const [FluidBand(0, 1)]);
  });

  testWidgets('Restart brings the smoke back at once, silently', (
    tester,
  ) async {
    final out = await _pump(tester);
    await _tap(tester, 'flask-0');
    await _tap(tester, 'flask-1');
    out.plays.clear();

    await tester.tap(_key('restart'));
    await tester.pumpAndSettle();
    await tester.tap(_key('restart-confirm'));
    await tester.pump();
    expect(_bands(tester, 0), const [
      FluidBand(0, 1, hidden: true),
      FluidBand(1, 1),
    ]);
    await tester.pumpAndSettle();
    expect(out.sfx, isEmpty);
  });

  testWidgets('Undo back to start keeps Restart: revealed Layers stay', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, 'flask-0');
    await _tap(tester, 'flask-1');
    await tester.tap(_key('undo'));
    await tester.pumpAndSettle();
    expect(_bands(tester, 0), const [FluidBand(0, 1), FluidBand(1, 1)]);

    await tester.tap(_key('restart'));
    await tester.pumpAndSettle();
    expect(_key('restart-popup'), findsOneWidget);
  });

  testWidgets('revealed Layers swirl in after the Pour lands, staggered '
      'bottom → top, one shimmer each', (tester) async {
    final out = await _pump(tester, level: _twoHidden);
    await _tap(tester, 'flask-1');
    out.plays.clear();
    await tester.tap(_key('flask-0'));
    await tester.pump();
    // Pour 1 Layer lands at 0.51 s; swirls start ~0.05 s later, 0.12 apart.
    await tester.pump(const Duration(milliseconds: 400));
    expect(_swirls(tester, 0), {0: 0.0, 1: 0.0}, reason: 'still smoke');
    expect(out.sfx.where((s) => s == Sfx.reveal), isEmpty);
    await tester.pump(const Duration(milliseconds: 250));
    final mid = _swirls(tester, 0);
    expect(mid[0], greaterThan(0));
    expect(mid[1], lessThan(mid[0]!));
    expect(out.sfx.where((s) => s == Sfx.reveal).length, 1);

    // Input is not blocked mid-swirl.
    await tester.tap(_key('flask-2'));
    await tester.pump();
    expect(out.sfx.last, Sfx.select);

    await tester.pumpAndSettle();
    expect(out.sfx.where((s) => s == Sfx.reveal).length, 2);
  });

  testWidgets('a Layer revealed by becoming top swirls once; Undo keeps it '
      'revealed with no swirl', (tester) async {
    final out = await _pump(tester);
    await _tap(tester, 'flask-0');
    await tester.tap(_key('flask-1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(_swirls(tester, 0).keys, [0]);
    await tester.pumpAndSettle();
    expect(out.sfx.where((s) => s == Sfx.reveal).length, 1);
    expect(_swirls(tester, 0), isEmpty);

    out.plays.clear();
    await _tap(tester, 'undo');
    expect(_swirls(tester, 0), isEmpty);
    expect(_bands(tester, 0), const [FluidBand(0, 1), FluidBand(1, 1)]);
    expect(out.sfx, [Sfx.undo]);
  });

  testWidgets('smoke drifts while Hidden Layers remain, then stops', (
    tester,
  ) async {
    await _pump(tester, smokeDrift: true, settle: false);
    await tester.pump(const Duration(milliseconds: 100));
    final t0 = _drift(tester, 0)!;
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_drift(tester, 0)! - t0, closeTo(1, 0.05));

    // Last Hidden Layer revealed: no more frames needed.
    await tester.tap(_key('flask-0'));
    await tester.pump();
    await tester.tap(_key('flask-1'));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('smoke stays still when drift is off or animations are '
      'reduced', (tester) async {
    await _pump(tester);
    expect(_drift(tester, 0) ?? 0, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _pump(tester, smokeDrift: true);
    expect(_drift(tester, 0) ?? 0, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
