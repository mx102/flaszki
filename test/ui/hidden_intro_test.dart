import 'package:flaszki/app.dart';
import 'package:flaszki/src/intro.dart';
import 'package:flaszki/src/l10n.dart';
import 'package:flaszki/src/save/key_value_store.dart';
import 'package:flaszki/src/save/save_store.dart';
import 'package:flaszki/src/ui/level_screen.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Solvable; pouring Flask 2 onto Flask 0 is a Dead End.
Level _level({bool hidden = false}) => Level(
  flasks: [
    Flask([1, 0, 1]),
    Flask([0, 0, 1]),
    Flask([0, 1]),
  ],
  goalQueue: [0, 1],
  hidden: hidden ? const [(0, 0)] : const [],
);

final _intro = find.byKey(const ValueKey('hidden-intro'));
const _copy = '? hides a Color. It shows once it reaches the top.';
Finder _flask(int i) => find.byKey(ValueKey('flask-$i'));

void main() {
  late MemoryStore disk;

  /// Launches the app over [disk]; a new call = kill + relaunch. Levels
  /// from [firstHidden] on have a Hidden Layer.
  Future<void> launch(WidgetTester tester, {int firstHidden = 1}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox()); // kill
    await tester.pumpWidget(
      FlaszkiApp(
        levelSource: (n) => SynchronousFuture(
          GeneratedLevel(
            levelNumber: n,
            level: _level(hidden: n >= firstHidden),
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

  setUp(() => disk = MemoryStore());

  testWidgets('shows on a Level with Hidden Layers, not on one without', (
    tester,
  ) async {
    await launch(tester, firstHidden: 2);
    expect(_intro, findsNothing);
    disk = MemoryStore(); // new player
    await launch(tester, firstHidden: 1);
    expect(_intro, findsOneWidget);
    expect(find.text(_copy), findsOneWidget);
  });

  testWidgets('OK dismisses; never shown again across relaunches', (
    tester,
  ) async {
    await launch(tester);
    await tester.tap(find.byKey(const ValueKey('hidden-intro-ok')));
    await tester.pumpAndSettle();
    expect(_intro, findsNothing);
    expect(
      SaveStore(disk).initial.settings.introsSeen.contains(Intro.hiddenLayers),
      isTrue,
    );

    await launch(tester);
    expect(_intro, findsNothing);
    disk.remove('level'); // a fresh Level with Hidden Layers
    await launch(tester);
    expect(_intro, findsNothing);
  });

  testWidgets('killed before dismiss → shows again', (tester) async {
    await launch(tester);
    expect(_intro, findsOneWidget);
    await launch(tester);
    expect(_intro, findsOneWidget);
    expect(
      SaveStore(disk).initial.settings.introsSeen.contains(Intro.hiddenLayers),
      isFalse,
    );
  });

  testWidgets('first Pour dismisses; a lift alone does not', (tester) async {
    await launch(tester);
    await tester.tap(_flask(2));
    await tester.pump();
    expect(_intro, findsOneWidget, reason: 'lifted, not poured');
    await tester.tap(_flask(1));
    await tester.pumpAndSettle();
    expect(_intro, findsNothing);
    expect(
      SaveStore(disk).initial.settings.introsSeen.contains(Intro.hiddenLayers),
      isTrue,
    );
    await launch(tester);
    expect(_intro, findsNothing);
  });

  testWidgets('Polish copy', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await launch(tester);
    expect(
      find.text('? skrywa kolor. Odsłoni się, gdy znajdzie się na wierzchu.'),
      findsOneWidget,
    );
  });

  testWidgets('never overlaps the Dead End banner', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LevelScreen(
          levelSource: (n) => SynchronousFuture(
            GeneratedLevel(
              levelNumber: n,
              level: _level(hidden: true),
              params: curve(n),
              attempts: 1,
              usedFallback: false,
              report: const SolveReport(Solvability.solvable, 0, 0, null),
            ),
          ),
          deadEndRunner: (q) => SynchronousFuture(q.isDeadEnd),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_intro, findsOneWidget);
    await tester.tap(_flask(2));
    await tester.pump();
    await tester.tap(_flask(0)); // Dead End
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dead-end')), findsOneWidget);
    expect(_intro, findsNothing);
  });

  testWidgets("doesn't block play: Flasks under it still take taps", (
    tester,
  ) async {
    // Level 150 shape: 10 Flasks in a 4×3 grid at 360×640; the bottom row
    // sits under the banner.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pours = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LevelScreen(
          levelSource: (n) => SynchronousFuture(
            GeneratedLevel(
              levelNumber: n,
              level: Level(
                flasks: [
                  Flask([1, 0, 1]),
                  Flask([0, 0, 1]),
                  for (var i = 0; i < 8; i++) Flask([]),
                ],
                goalQueue: [0, 1],
                hidden: const [(0, 0)],
              ),
              params: curve(n),
              attempts: 1,
              usedFallback: false,
              report: const SolveReport(Solvability.solvable, 0, 0, null),
            ),
          ),
          deadEndRunner: (q) => SynchronousFuture(q.isDeadEnd),
          onGameChanged: (g) => pours.add(g.pours.length),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final banner = tester.getRect(_intro);
    final ok = tester.getRect(find.byKey(const ValueKey('hidden-intro-ok')));
    Offset? under;
    var covered = 0;
    for (var i = 2; i < 10; i++) {
      final o = tester.getRect(_flask(i)).intersect(banner);
      if (o.width <= 0 || o.height <= 0) continue;
      covered++;
      if (!ok.contains(o.center)) under ??= o.center;
    }
    expect(covered, greaterThan(0), reason: 'banner covers bottom Flasks');
    expect(under, isNotNull);

    await tester.tap(_flask(0));
    await tester.pump();
    await tester.tapAt(under!);
    await tester.pumpAndSettle();
    expect(pours, [1], reason: 'the tap under the banner poured');
  });
}
