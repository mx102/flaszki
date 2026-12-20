import 'dart:convert';

import 'package:flaszki/app.dart';
import 'package:flaszki/src/save/key_value_store.dart';
import 'package:flaszki/src/save/save_store.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

final _licenses = find.byKey(const ValueKey('credits-licenses'));
final _pin = find.byKey(const ValueKey('jump-pin'));
final _level = find.byKey(const ValueKey('jump-level'));
final _ok = find.byKey(const ValueKey('jump-ok'));

/// Level Jump (GLOSSARY, ADR 0005 v1.3 amendment).
void main() {
  late MemoryStore disk;

  /// Launches the app over [disk]; a new call = kill + relaunch.
  Future<void> launch(WidgetTester tester, {String jumpPin = '1234'}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox()); // kill
    await tester.pumpWidget(
      FlaszkiApp(
        levelSource: (n) => SynchronousFuture(generate(n)),
        save: SaveStore(disk),
        jumpPin: jumpPin,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openCredits(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-credits')));
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, Finder field, String text) async {
    await tester.enterText(field, text);
    await tester.tap(_ok);
    await tester.pumpAndSettle();
  }

  int savedLevelNumber() =>
      jsonDecode(disk.data['progress']!)['data']['levelNumber'] as int;

  setUp(() => disk = MemoryStore());

  testWidgets('long press → PIN → Level 42: plays Level 42 fresh, saved as '
      'progress, survives relaunch', (tester) async {
    await launch(tester);
    await tester.tap(find.byKey(const ValueKey('flask-0')));
    await tester.pump();
    await openCredits(tester);

    await tester.longPress(_licenses);
    await tester.pumpAndSettle();
    await enter(tester, _pin, '1234');
    await enter(tester, _level, '42');

    expect(find.byType(AlertDialog), findsNothing);
    expect(_licenses, findsNothing, reason: 'back on the Level screen');
    expect(find.text('Level 42'), findsOneWidget);
    expect(savedLevelNumber(), 42);
    final saved = Game.fromJson(jsonDecode(disk.data['level']!)['data']);
    expect(saved.toJson(), Game(generate(42).level).toJson());

    await launch(tester);
    expect(find.text('Level 42'), findsOneWidget);
  });

  testWidgets('no PIN built in: long press acts like a plain tap', (
    tester,
  ) async {
    await launch(tester, jumpPin: '');
    await openCredits(tester);
    await tester.longPress(_licenses);
    await tester.pumpAndSettle();
    expect(_pin, findsNothing);
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('wrong PIN: stays on the PIN step, field cleared', (
    tester,
  ) async {
    await launch(tester);
    await openCredits(tester);
    await tester.longPress(_licenses);
    await tester.pumpAndSettle();
    await enter(tester, _pin, '4321');
    expect(_level, findsNothing);
    expect(find.text('Wrong PIN'), findsOneWidget);
    expect(tester.widget<TextField>(_pin).controller!.text, isEmpty);
    await enter(tester, _pin, '1234');
    expect(_level, findsOneWidget);
  });

  testWidgets('Level Number outside 1–9999 is rejected; Cancel changes '
      'nothing', (tester) async {
    await launch(tester);
    await openCredits(tester);
    await tester.longPress(_licenses);
    await tester.pumpAndSettle();
    await enter(tester, _pin, '1234');
    expect(
      tester.widget<TextField>(_level).controller!.text,
      '1',
      reason: 'prefilled with the current Level',
    );
    await enter(tester, _level, '0');
    expect(_level, findsOneWidget);
    expect(find.text('1–9999'), findsOneWidget);
    await enter(tester, _level, '10000'); // capped at 4 digits → 1000
    expect(_level, findsNothing);
    expect(find.text('Level 1000'), findsOneWidget);

    await openCredits(tester);
    await tester.longPress(_licenses);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_licenses, findsOneWidget);
    expect(savedLevelNumber(), 1000);
  });

  testWidgets('short tap still opens the license page', (tester) async {
    await launch(tester);
    await openCredits(tester);
    await tester.tap(_licenses);
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    expect(_pin, findsNothing);
  });
}
