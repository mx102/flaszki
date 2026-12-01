// PRD v1.1 §4.1 / §4.2: the board draws the Game's Hidden Layers as smoke;
// Restart brings the smoke back instantly and silently.
import 'package:flaszki/src/audio/game_audio.dart';
import 'package:flaszki/src/l10n.dart';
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

Future<FakeAudioOut> _pump(WidgetTester tester) async {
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
            level: _level,
            params: curve(n),
            attempts: 1,
            usedFallback: false,
            report: const SolveReport(Solvability.solvable, 0, 0, null),
          ),
        ),
        deadEndRunner: (s) => SynchronousFuture(isDeadEnd(s)),
        audio: GameAudio(out, enabled: () => true, seed: 1),
        hiddenIntroSeen: true,
      ),
    ),
  );
  await tester.pumpAndSettle();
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
    await tester.pump();
    await tester.tap(_key('restart')); // confirm
    await tester.pump();
    expect(_bands(tester, 0), const [
      FluidBand(0, 1, hidden: true),
      FluidBand(1, 1),
    ]);
    await tester.pumpAndSettle();
    expect(out.sfx, isEmpty);
  });
}
