// PRD v1.2 §5.9: first-time explanation per Obstacle kind.
import 'package:flaszki/app.dart';
import 'package:flaszki/src/intro.dart';
import 'package:flaszki/src/save/key_value_store.dart';
import 'package:flaszki/src/save/save_store.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom → top 0:[a a a b] 1:[b b b a] 2:[] 3:[]. Script before the
/// strike (k = 2): 0→2, 1→3; then 2→1 (b onto b) is the first Pour after
/// it. Flask 0 and Color a freeze; Flasks 2 and 3 swap slots.
Level _board(List<Obstacle> obstacles) => Level(
  flasks: [
    Flask([0, 0, 0, 1]),
    Flask([1, 1, 1, 0]),
    Flask([]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  obstacles: obstacles,
);

final _frozenFlask = _board(const [FrozenFlask(k: 2, d: 2, flask: 0)]);
final _frozenColor = _board(const [FrozenColor(k: 2, d: 2, color: 0)]);
final _shuffle = _board([
  Shuffle(k: 2, cycle: const [2, 3]),
]);
final _plain = _board(const []);

/// Color 0 leaves the board with Pour #1 (1→0 seals it), before its strike
/// at #2: Cancelled.
final _cancelledBeforeStrike = Level(
  flasks: [
    Flask([0, 0, 0]),
    Flask([1, 1, 1, 0]),
    Flask([1]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  obstacles: const [FrozenColor(k: 2, d: 2, color: 0)],
);

/// Two Frozen Flasks; Pour #1 (1→0) seals Flask 0, Cancelling the second
/// before the first strikes.
final _secondCancelledFirst = Level(
  flasks: [
    Flask([0, 0, 0]),
    Flask([1, 1, 1, 0]),
    Flask([1]),
    Flask([]),
  ],
  goalQueue: [0, 1],
  obstacles: const [
    FrozenFlask(k: 3, d: 1, flask: 3),
    FrozenFlask(k: 6, d: 1, flask: 0),
  ],
);

Finder _intro(String kind) => find.byKey(ValueKey('$kind-intro'));
Finder _ok(String kind) => find.byKey(ValueKey('$kind-intro-ok'));
final _anyIntro = find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.endsWith('-intro'),
);

const _en = {
  'frozen-flask':
      'At 0, the Flask marked ❄ freezes: nothing pours in or out for a few '
      'Pours.',
  'frozen-color':
      "At 0, the Color marked ❄ freezes: it can't be poured for a few Pours.",
  'shuffle': "At 0 on ⇄, some Flasks swap places. What's inside stays.",
};
const _pl = {
  'frozen-flask':
      'Gdy ❄ dojdzie do 0, oznaczona flaszka zamarznie: przez kilka ruchów '
      'nic nie wleje się ani nie wyleje.',
  'frozen-color':
      'Gdy ❄ dojdzie do 0, oznaczony kolor zamarznie: przez kilka ruchów nie '
      'da się go przelać.',
  'shuffle':
      'Gdy ⇄ dojdzie do 0, część flaszek zamieni się miejscami. Zawartość '
      'zostaje.',
};

final _levels = {
  'frozen-flask': _frozenFlask,
  'frozen-color': _frozenColor,
  'shuffle': _shuffle,
};

bool _seen(Settings s, String kind) => switch (kind) {
  'frozen-flask' => s.introsSeen.contains(Intro.frozenFlask),
  'frozen-color' => s.introsSeen.contains(Intro.frozenColor),
  'shuffle' => s.introsSeen.contains(Intro.shuffle),
  _ => throw ArgumentError(kind),
};

void main() {
  late MemoryStore disk;

  /// Launches the app over [disk] on Level 1 = [level]; a new call = kill +
  /// relaunch.
  Future<void> launch(WidgetTester tester, Level level) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox()); // kill
    await tester.pumpWidget(
      FlaszkiApp(
        levelSource: (n) => SynchronousFuture(
          GeneratedLevel(
            levelNumber: n,
            level: level,
            params: curve(n),
            attempts: 1,
            usedFallback: false,
            report: const SolveReport(Solvability.solvable, 0, 0, null),
          ),
        ),
        save: SaveStore(disk),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Pours by Flask identity: taps where Flask [from], then [to], is drawn
  /// (a Shuffle moves them).
  Future<void> pour(WidgetTester tester, int from, int to) async {
    for (final f in [from, to]) {
      await tester.tapAt(
        tester.getCenter(find.byKey(ValueKey('glass-$f'))) +
            const Offset(0, -20), // clear of a banner over the bottom row
      );
      await tester.pumpAndSettle();
    }
  }

  Settings saved() => SaveStore(disk).initial.settings;

  setUp(() => disk = MemoryStore());

  for (final kind in _levels.keys) {
    group(kind, () {
      testWidgets('shows on a Level carrying that kind, EN copy', (
        tester,
      ) async {
        await launch(tester, _levels[kind]!);
        expect(_intro(kind), findsOneWidget);
        expect(find.text(_en[kind]!), findsOneWidget);
      });

      testWidgets('PL copy', (tester) async {
        tester.platformDispatcher.localesTestValue = const [Locale('pl')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        await launch(tester, _levels[kind]!);
        expect(find.text(_pl[kind]!), findsOneWidget);
      });

      testWidgets("Pours before the strike don't dismiss; the first Pour "
          'after it does, once across relaunches', (tester) async {
        await launch(tester, _levels[kind]!);
        await pour(tester, 0, 2);
        await pour(tester, 1, 3); // strike
        expect(_intro(kind), findsOneWidget);
        expect(_seen(saved(), kind), isFalse);
        await pour(tester, 2, 1);
        expect(_intro(kind), findsNothing);
        expect(_seen(saved(), kind), isTrue);

        disk.remove('level'); // a fresh Level of that kind
        await launch(tester, _levels[kind]!);
        expect(_intro(kind), findsNothing);
      });

      testWidgets('OK dismisses; sets only its own flag', (tester) async {
        await launch(tester, _levels[kind]!);
        await tester.tap(_ok(kind));
        await tester.pumpAndSettle();
        expect(_intro(kind), findsNothing);
        final s = saved();
        for (final k in _levels.keys) {
          expect(_seen(s, k), k == kind, reason: k);
        }
        expect(s.introsSeen.contains(Intro.hiddenLayers), isFalse);

        await launch(tester, _levels[kind]!);
        expect(_intro(kind), findsNothing);
        for (final other in _levels.keys.where((k) => k != kind)) {
          disk.remove('level');
          await launch(tester, _levels[other]!);
          expect(_intro(other), findsOneWidget, reason: other);
        }
      });
    });
  }

  testWidgets('not on a Level without Obstacles', (tester) async {
    await launch(tester, _plain);
    expect(_anyIntro, findsNothing);
  });

  testWidgets('killed, or Restarted, before a dismissal → shows again', (
    tester,
  ) async {
    await launch(tester, _frozenFlask);
    await pour(tester, 0, 2);
    await launch(tester, _frozenFlask);
    expect(_intro('frozen-flask'), findsOneWidget);
    expect(saved().introsSeen.contains(Intro.frozenFlask), isFalse);

    await tester.tap(find.byKey(const ValueKey('restart')));
    await tester.pumpAndSettle();
    final confirm = find.byKey(const ValueKey('restart-confirm'));
    if (confirm.evaluate().isNotEmpty) {
      await tester.tap(confirm);
      await tester.pumpAndSettle();
    }
    expect(_intro('frozen-flask'), findsOneWidget);
    expect(saved().introsSeen.contains(Intro.frozenFlask), isFalse);
  });

  testWidgets('the Obstacle being Cancelled dismisses it', (tester) async {
    await launch(tester, _cancelledBeforeStrike);
    expect(_intro('frozen-color'), findsOneWidget);
    await pour(tester, 1, 0); // seals Color 0 → Cancelled
    expect(_intro('frozen-color'), findsNothing);
    expect(saved().introsSeen.contains(Intro.frozenColor), isTrue);
  });
  testWidgets('any Obstacle of the kind being Cancelled dismisses it', (
    tester,
  ) async {
    await launch(tester, _secondCancelledFirst);
    expect(_intro('frozen-flask'), findsOneWidget);
    await pour(tester, 1, 0); // seals Flask 0 → second Cancelled
    expect(_intro('frozen-flask'), findsNothing);
    expect(saved().introsSeen.contains(Intro.frozenFlask), isTrue);
  });
}
