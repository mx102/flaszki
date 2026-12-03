import 'package:flaszki/app.dart';
import 'package:flaszki/src/play/level_sequencer.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<GeneratedLevel> _sync(int n) => SynchronousFuture(generate(n));

LevelSource _fixed(Level level) =>
    (n) => SynchronousFuture(
      GeneratedLevel(
        levelNumber: n,
        level: level,
        params: curve(n),
        attempts: 1,
        usedFallback: false,
        report: const SolveReport(Solvability.unknown, 0, 0, null),
      ),
    );

Finder _flask(int i) => find.byKey(ValueKey('flask-$i'));
Finder _glass(int i) => find.byKey(ValueKey('glass-$i'));

Future<void> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  LevelSource source = _sync,
  int startLevel = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FlaszkiApp(levelSource: source, startLevel: startLevel),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapFlask(WidgetTester tester, int i) async {
  await tester.tap(_flask(i));
  await tester.pump();
}

/// Glass rows for 16 and 17 Flasks.
Level _bigLevel(int flasks) => Level(
  flasks: [
    for (var i = 0; i < flasks - 3; i++) Flask(List.filled(4, i % 12)),
    Flask([]),
    Flask([]),
    Flask([]),
  ],
  goalQueue: [for (var i = 0; i < flasks - 3; i++) i % 12],
);

/// Two Colors, two empty Flasks: Pour 0 → 2 is legal.
final _twoColors = Level(
  flasks: [
    Flask([0, 0, 0, 1]),
    Flask([1, 1, 1, 0]),
    Flask([]),
    Flask([]),
  ],
  goalQueue: [0, 1],
);

Finder _layers(int f) =>
    find.byWidgetPredicate((w) => '${w.key}'.contains("'layer-$f-"));

final _popup = find.byKey(const ValueKey('restart-popup'));

Future<void> _pour(WidgetTester tester, int from, int to) async {
  await _tapFlask(tester, from);
  await _tapFlask(tester, to);
  await tester.pumpAndSettle();
}

Future<void> _openRestart(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('restart')));
  await tester.pumpAndSettle();
  expect(_popup, findsOneWidget);
}

void main() {
  testWidgets('opens straight into Level 1 with Goal Queue and bar', (
    tester,
  ) async {
    await _pumpApp(tester);
    final g = generate(1);
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('NEXT'), findsOneWidget);
    for (var i = 0; i < g.level.flasks.length; i++) {
      expect(_flask(i), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('undo')), findsOneWidget);
    expect(find.byKey(const ValueKey('restart')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings')), findsOneWidget);
  });

  for (final n in [16, 17]) {
    testWidgets('$n Flasks fit 320×568 with Layers ≥ 15 px', (tester) async {
      await _pumpApp(
        tester,
        size: const Size(320, 568),
        source: _fixed(_bigLevel(n)),
      );
      final screen = tester.getRect(find.byType(FlaszkiApp));
      for (var i = 0; i < n; i++) {
        final cell = tester.getRect(_flask(i));
        expect(screen.contains(cell.topLeft), isTrue, reason: 'cell $i');
        expect(
          screen.contains(cell.bottomRight - const Offset(0.01, 0.01)),
          isTrue,
          reason: 'cell $i',
        );
      }
      final layer = tester.getSize(find.byKey(const ValueKey('layer-0-0')));
      expect(layer.height, greaterThanOrEqualTo(15));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tap lifts, tap again lowers', (tester) async {
    await _pumpApp(tester);
    final y0 = tester.getRect(_glass(0)).top;
    await _tapFlask(tester, 0);
    await tester.pumpAndSettle();
    expect(tester.getRect(_glass(0)).top, lessThan(y0));
    await _tapFlask(tester, 0);
    await tester.pumpAndSettle();
    expect(tester.getRect(_glass(0)).top, y0);
  });

  testWidgets('Esc deselects', (tester) async {
    await _pumpApp(tester);
    final y0 = tester.getRect(_glass(0)).top;
    await _tapFlask(tester, 0);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tester.getRect(_glass(0)).top, y0);
  });

  testWidgets('Android Back deselects instead of leaving', (tester) async {
    await _pumpApp(tester);
    final y0 = tester.getRect(_glass(0)).top;
    await _tapFlask(tester, 0);
    await tester.pumpAndSettle();
    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(handled, isTrue);
    expect(tester.getRect(_glass(0)).top, y0);
    expect(_flask(0), findsOneWidget);
  });

  testWidgets('invalid target shakes and takes the selection', (tester) async {
    // 0:[a b] 1:[c] full-ish differing tops; 2: empty.
    final level = Level(
      flasks: [
        Flask([0, 0, 0, 1]),
        Flask([1, 1, 1, 0]),
        Flask([]),
        Flask([]),
      ],
      goalQueue: [0, 1],
    );
    await _pumpApp(tester, source: _fixed(level));
    final y1 = tester.getRect(_glass(1)).top;
    await _tapFlask(tester, 0);
    await _tapFlask(tester, 1);
    await tester.pumpAndSettle();
    expect(tester.getRect(_glass(1)).top, lessThan(y1));
  });

  testWidgets('Pour, Undo, Restart via popup', (tester) async {
    await _pumpApp(tester, source: _fixed(_twoColors));
    expect(_layers(2), findsNothing);
    await _pour(tester, 0, 2);
    expect(_layers(2), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('undo')));
    await tester.pumpAndSettle();
    expect(_layers(2), findsNothing);

    await _pour(tester, 0, 2);
    await _openRestart(tester);
    expect(find.text('Restart this level?'), findsOneWidget);
    expect(_layers(2), findsOneWidget, reason: 'popup only asks');
    await tester.tap(find.byKey(const ValueKey('restart-cancel')));
    await tester.pumpAndSettle();
    expect(_popup, findsNothing);
    expect(_layers(2), findsOneWidget);

    await _openRestart(tester);
    await tester.tap(find.byKey(const ValueKey('restart-confirm')));
    await tester.pumpAndSettle();
    expect(_popup, findsNothing);
    expect(_layers(2), findsNothing);
  });

  final dismissals = <String, Future<void> Function(WidgetTester)>{
    'tap outside': (t) => t.tapAt(const Offset(10, 10)),
    'Android Back': (t) => t.binding.handlePopRoute(),
    'Esc': (t) => t.sendKeyEvent(LogicalKeyboardKey.escape),
  };
  for (final MapEntry(key: how, value: dismiss) in dismissals.entries) {
    testWidgets('$how cancels the Restart popup, keeps the selection', (
      tester,
    ) async {
      await _pumpApp(tester, source: _fixed(_twoColors));
      await _pour(tester, 0, 2);
      await _tapFlask(tester, 1);
      await tester.pumpAndSettle();
      final lifted = tester.getRect(_glass(1)).top;
      await _openRestart(tester);
      await dismiss(tester);
      await tester.pumpAndSettle();
      expect(_popup, findsNothing);
      expect(_layers(2), findsOneWidget, reason: 'not restarted');
      expect(tester.getRect(_glass(1)).top, lifted, reason: 'still selected');
    });
  }

  testWidgets('Restart is disabled until the first Pour and after Restart', (
    tester,
  ) async {
    await _pumpApp(tester, source: _fixed(_twoColors));
    await tester.tap(find.byKey(const ValueKey('restart')));
    await tester.pumpAndSettle();
    expect(_popup, findsNothing);

    await _pour(tester, 0, 2);
    await tester.tap(find.byKey(const ValueKey('undo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restart')));
    await tester.pumpAndSettle();
    expect(_popup, findsNothing, reason: 'Undo back to start, nothing shown');

    await _pour(tester, 0, 2);
    await _openRestart(tester);
    await tester.tap(find.byKey(const ValueKey('restart-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restart')));
    await tester.pumpAndSettle();
    expect(_popup, findsNothing);
  });

  testWidgets('no key confirms the Restart popup', (tester) async {
    await _pumpApp(tester, source: _fixed(_twoColors));
    await _pour(tester, 0, 2);
    await _openRestart(tester);
    for (final k in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.space,
    ]) {
      await tester.sendKeyEvent(k);
      await tester.pumpAndSettle();
    }
    expect(_popup, findsOneWidget);
    expect(_layers(2), findsOneWidget);
  });

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
    testWidgets('Tab then ${key.keyLabel} never confirms the Restart popup', (
      tester,
    ) async {
      await _pumpApp(tester, source: _fixed(_twoColors));
      await _pour(tester, 0, 2);
      for (var tabs = 1; tabs <= 6; tabs++) {
        if (_popup.evaluate().isEmpty) await _openRestart(tester);
        for (var i = 0; i < tabs; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(
          _layers(2),
          findsOneWidget,
          reason: 'not restarted ($tabs Tabs)',
        );
      }
    });
  }

  testWidgets('waiting Completed Flask shows cork + #N badge', (tester) async {
    final level = Level(
      flasks: [
        Flask([1, 1, 1, 0]),
        Flask([0, 0, 0, 1]),
        Flask([]),
        Flask([2, 2, 2, 2]),
        Flask([2, 2, 2, 2]),
      ],
      goalQueue: [0, 2, 1, 2],
    );
    await _pumpApp(tester, source: _fixed(level));
    expect(find.byKey(const ValueKey('cork-3')), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('#4'), findsOneWidget);
  });

  testWidgets('waiting Flask sealed in a cascade keeps its cork (#58)', (
    tester,
  ) async {
    // 3 waits; Pour 1 → 0 seals 0, then the cascade seals 3.
    final level = Level(
      flasks: [
        Flask([0, 0, 0]),
        Flask([1, 0]),
        Flask([]),
        Flask([2, 2, 2, 2]),
        Flask([1, 1, 1]),
      ],
      goalQueue: [0, 2, 1],
    );
    await _pumpApp(tester, source: _fixed(level));
    double? corkOpacity() {
      final f = find.descendant(
        of: find.byKey(const ValueKey('cork-3')),
        matching: find.byType(Opacity),
      );
      return f.evaluate().isEmpty ? null : tester.widget<Opacity>(f).opacity;
    }

    await _tapFlask(tester, 1);
    await _tapFlask(tester, 0);
    var frames = 0;
    for (double? o; (o = corkOpacity()) != null; frames++) {
      expect(o, closeTo(0.9, 1e-9), reason: 'frame $frames');
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(frames, greaterThan(10), reason: 'cork seen through the Pour');
    await tester.pumpAndSettle();
  });

  testWidgets('badges follow the shown Goal Queue through a cascade (#58)', (
    tester,
  ) async {
    // 3 waits #2, 5 waits #4; Pour 1 → 0 seals 0, then 3: 5 ends #2.
    final level = Level(
      flasks: [
        Flask([0, 0, 0]),
        Flask([1, 0]),
        Flask([]),
        Flask([2, 2, 2, 2]),
        Flask([1, 1, 1]),
        Flask([3, 3, 3, 3]),
      ],
      goalQueue: [0, 2, 1, 3],
    );
    await _pumpApp(tester, source: _fixed(level));
    Finder badge(int f, String text) => find.descendant(
      of: find.byKey(ValueKey('badge-$f')),
      matching: find.text(text),
    );
    expect(badge(3, '#2'), findsOneWidget);
    expect(badge(5, '#4'), findsOneWidget);
    await _tapFlask(tester, 1);
    await _tapFlask(tester, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(badge(3, '#2'), findsOneWidget, reason: 'mid-Pour');
    expect(badge(5, '#4'), findsOneWidget, reason: 'mid-Pour');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('badge-3')), findsNothing);
    expect(badge(5, '#2'), findsOneWidget);
  });

  testWidgets('cork drops on a new waiting Flask only once the Pour lands '
      '(#58)', (tester) async {
    // Pour 4 → 3 completes 3 (Color 2) while 0 heads the queue: 3 waits.
    final level = Level(
      flasks: [
        Flask([1, 1, 1, 0]),
        Flask([0, 0, 0, 1]),
        Flask([]),
        Flask([2, 2, 2]),
        Flask([1, 2]),
      ],
      goalQueue: [0, 2, 1],
    );
    await _pumpApp(tester, source: _fixed(level));
    final cork = find.byKey(const ValueKey('cork-3'));
    double? corkOpacity() => cork.evaluate().isEmpty
        ? null
        : tester
              .widget<Opacity>(
                find.descendant(of: cork, matching: find.byType(Opacity)),
              )
              .opacity;
    await _tapFlask(tester, 4);
    await _tapFlask(tester, 3);
    await tester.pump(const Duration(milliseconds: 100));
    expect(corkOpacity() ?? 0, 0, reason: 'no cork before the Pour lands');
    expect(find.byKey(const ValueKey('badge-3')), findsNothing);
    await tester.pumpAndSettle();
    expect(corkOpacity(), 0.9);
    expect(find.byKey(const ValueKey('badge-3')), findsOneWidget);
  });

  testWidgets('Seal removes the Flask; Solved → tap → Level 2; auto → 3', (
    tester,
  ) async {
    await _pumpApp(tester);
    final g = generate(1);
    for (final p in g.report.solution!) {
      await _tapFlask(tester, p.from);
      await _tapFlask(tester, p.to);
    }
    await tester.pumpAndSettle();
    expect(find.text('Solved'), findsOneWidget);
    expect(_flask(0), findsNothing);
    await tester.tapAt(const Offset(10, 300));
    await tester.pumpAndSettle();
    expect(find.text('Solved'), findsNothing);
    expect(find.text('Level 2'), findsOneWidget);

    final g2 = generate(2);
    for (final p in g2.report.solution!) {
      await _tapFlask(tester, p.from);
      await _tapFlask(tester, p.to);
    }
    // Solved shows once the last seal has flown (juice #27).
    await tester.pumpAndSettle();
    expect(find.text('Solved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Level 3'), findsOneWidget);
  });
}
