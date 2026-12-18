// PRD v1.2 §5.1, 5.2, 5.4, 5.6–5.8, §7: a Frozen Color on screen (look
// variant A, Rime + badge).
import 'package:flaszki/src/audio/game_audio.dart';
import 'package:flaszki/src/l10n.dart';
import 'package:flaszki/src/ui/countdown_pill.dart';
import 'package:flaszki/src/ui/frozen_color_chip.dart';
import 'package:flaszki/src/ui/intro_banner.dart';
import 'package:flaszki/src/ui/level_screen.dart';
import 'package:flaszki/src/ui/shake.dart';
import 'package:flaszki/src/ui/style/flask_painter.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/fake_audio_out.dart';

/// 0:[b ?a a a] 1:[a b b b] 2:[] 3:[]; red (a = 0) freezes after Pour #1
/// for 2 Pours. Script: 1→2 (strike), 2→3 (n = 1), 3→2 (release).
final _level = Level(
  flasks: [
    Flask([1, 0, 0, 0]),
    Flask([0, 1, 1, 1]),
    Flask([]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  hidden: const [(0, 1)],
  obstacles: [const FrozenColor(k: 1, d: 2, color: 0)],
);

/// Red (0) leaves the board with Pour #1 (1→0 completes and seals it),
/// before its strike at #2: Cancelled.
final _sealsBeforeStrike = Level(
  flasks: [
    Flask([0, 0, 0]),
    Flask([1, 1, 1, 0]),
    Flask([1]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  obstacles: [const FrozenColor(k: 2, d: 2, color: 0)],
);

Finder _key(String k) => find.byKey(ValueKey(k));

Future<FakeAudioOut> _pump(WidgetTester tester, {Level? level}) async {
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
      ),
    ),
  );
  await tester.pumpAndSettle();
  return out;
}

Finder get _chip => _key('frozen-color-chip');

Finder get _chipPill =>
    find.descendant(of: _chip, matching: find.byType(CountdownPill));

CountdownPill _pill(WidgetTester tester) =>
    tester.widget<CountdownPill>(_chipPill);

FlaskPainter _painter(WidgetTester tester, int i) => tester
    .widgetList<CustomPaint>(
      find.descendant(of: _key('glass-$i'), matching: find.byType(CustomPaint)),
    )
    .map((c) => c.painter)
    .whereType<FlaskPainter>()
    .single;

double _orbFrost(WidgetTester tester) {
  final p = tester
      .widget<CustomPaint>(
        find.descendant(
          of: _key('frozen-color-orb'),
          matching: find.byType(CustomPaint),
        ),
      )
      .foregroundPainter;
  return p is OrbFrostPainter ? p.frost : 0;
}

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
  testWidgets('a chip at the right end of the Goal Queue strip: an orb of '
      'the Color with the ❄ n pill under it', (tester) async {
    await _pump(tester);
    expect(find.byType(CountdownPill), findsOneWidget);
    final pill = _pill(tester);
    expect(pill.glyph, CountdownGlyph.snow);
    expect(pill.n, 1);
    expect(pill.warning, isTrue);

    final orb = tester.getRect(_key('frozen-color-orb'));
    final strip = tester.getRect(_key('orb-next'));
    expect(orb.center.dx, greaterThan(300), reason: 'right end');
    expect(orb.center.dy, lessThan(strip.bottom + 20));
    final p = tester.getRect(_chipPill);
    expect(p.top, greaterThanOrEqualTo(orb.bottom - 0.5));
    expect(p.center.dx, closeTo(orb.center.dx, 0.5));
  });

  testWidgets('strike: every Layer of the Color frosts over with a flash, '
      'the chip orb frosts, ice crack; the pill turns icy with a drop', (
    tester,
  ) async {
    final out = await _pump(tester);
    expect(_painter(tester, 0).frozenColor, isNull);
    expect(_orbFrost(tester), 0);
    out.plays.clear();

    await _tap(tester, 'flask-1');
    await tester.tap(_key('flask-2'));
    await tester.pump();
    expect(_painter(tester, 0).colorFrost, 0, reason: 'Pour in flight');
    // Three Layers: lands at 0.26 + 0.47 s.
    await tester.pump(const Duration(milliseconds: 800));
    final mid = _painter(tester, 0);
    expect(mid.frozenColor, 0);
    expect(mid.colorFrost, inExclusiveRange(0, 1));
    expect(mid.colorFlash, greaterThan(0));
    expect(_obstacleSfx(out), [Sfx.freeze]);

    await tester.pumpAndSettle();
    for (final i in [0, 1]) {
      expect(_painter(tester, i).frozenColor, 0);
      expect(_painter(tester, i).colorFrost, 1);
      expect(_painter(tester, i).colorFlash, 0);
    }
    expect(_orbFrost(tester), 1);
    final pill = _pill(tester);
    expect(pill.glyph, CountdownGlyph.drop);
    expect(pill.n, 2);
    expect(_obstacleSfx(out), [Sfx.freeze]);
  });

  testWidgets('a tap on a source whose top is the frozen Color: frost flash '
      'on that Flask and an ice clink, no shake, selection cleared', (
    tester,
  ) async {
    final out = await _pump(tester);
    await _pour(tester, 1, 2); // strike
    out.plays.clear();
    Shake shake() => tester.widget<Shake>(
      find.ancestor(of: _key('glass-0'), matching: find.byType(Shake)),
    );

    await tester.tap(_key('flask-0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_painter(tester, 0).flash, greaterThan(0));
    expect(out.sfx, [Sfx.frozenTap]);
    expect(shake().trigger, 0);
    await tester.pumpAndSettle();
    expect(_painter(tester, 0).flash, 0);
    final lift = tester.widget<AnimatedSlide>(
      find.ancestor(of: _key('glass-0'), matching: find.byType(AnimatedSlide)),
    );
    expect(lift.offset, Offset.zero, reason: 'nothing selected');
  });

  testWidgets('release: the chip goes, the frost thaws, three falling drips '
      'sound', (tester) async {
    final out = await _pump(tester);
    await _pour(tester, 1, 2); // strike
    await _pour(tester, 2, 3); // n = 1
    expect(_pill(tester).warning, isTrue);
    expect(_obstacleSfx(out), [Sfx.freeze, Sfx.obstacleWarning]);
    out.plays.clear();

    await _tap(tester, 'flask-3');
    await tester.tap(_key('flask-2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(_chip, findsNothing);
    expect(_painter(tester, 0).colorFrost, inExclusiveRange(0, 1));
    expect(_obstacleSfx(out), [Sfx.thaw]);

    await tester.pumpAndSettle();
    expect(_painter(tester, 0).frozenColor, isNull);
    expect(_painter(tester, 1).frozenColor, isNull);
    expect(_obstacleSfx(out), [Sfx.thaw]);
  });

  testWidgets('Undo and Restart across a strike or release: frost changes '
      'at once, no Obstacle sounds', (tester) async {
    final out = await _pump(tester);
    await _pour(tester, 1, 2); // strike
    out.plays.clear();

    await tester.tap(_key('undo'));
    await tester.pump();
    expect(_painter(tester, 0).frozenColor, isNull);
    expect(_orbFrost(tester), 0);
    expect(_pill(tester).glyph, CountdownGlyph.snow);
    await tester.pumpAndSettle();
    expect(out.sfx, [Sfx.undo]);

    await _pour(tester, 1, 2);
    await _pour(tester, 2, 3);
    await _pour(tester, 3, 2); // release
    out.plays.clear();
    await tester.tap(_key('undo'));
    await tester.pump();
    expect(_painter(tester, 0).colorFrost, 1);
    expect(_painter(tester, 0).colorFlash, 0);
    expect(_orbFrost(tester), 1);
    expect(_pill(tester).glyph, CountdownGlyph.drop);
    expect(_pill(tester).n, 1);
    await tester.pumpAndSettle();
    expect(out.sfx, [Sfx.undo]);

    await _tap(tester, 'restart');
    await tester.tap(_key('restart-confirm'));
    await tester.pump();
    expect(_painter(tester, 0).frozenColor, isNull);
    expect(_pill(tester).n, 1);
    await tester.pumpAndSettle();
    expect(out.sfx, [Sfx.undo]);
  });

  testWidgets('Cancel: the chip fades out in ~0.3 s, silently', (tester) async {
    final out = await _pump(tester, level: _sealsBeforeStrike);
    expect(_pill(tester).n, 2);
    out.plays.clear();

    await _tap(tester, 'flask-1');
    await tester.tap(_key('flask-0')); // completes and seals red
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520)); // landed
    await tester.pump(const Duration(milliseconds: 150));
    final fading = tester.widget<Opacity>(
      find.descendant(of: _chip, matching: find.byType(Opacity)).first,
    );
    expect(fading.opacity, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_chip, findsNothing);
    await tester.pumpAndSettle();
    expect(_obstacleSfx(out), isEmpty);
  });
}
