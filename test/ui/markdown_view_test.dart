import 'dart:io';

import 'package:flaszki/src/ui/markdown_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Finder exactly(String s) => find.byWidgetPredicate(
    (w) => w is Text && (w.data ?? w.textSpan?.toPlainText()) == s,
  );

  Future<void> show(WidgetTester tester, String md, {List<Uri>? opened}) async {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MarkdownView(
              md,
              openUrl: (u) async {
                opened?.add(u);
                return true;
              },
            ),
          ),
        ),
      ),
    );
  }

  String shown(WidgetTester tester) => tester
      .widgetList<RichText>(find.byType(RichText))
      .map((r) => r.text.toPlainText())
      .join('\n');

  testWidgets('CREDITS.md renders formatted, no raw markdown', (tester) async {
    await show(tester, File('CREDITS.md').readAsStringSync());
    for (final raw in ['# ', '**', '|---|', '](', '`']) {
      expect(shown(tester), isNot(contains(raw)), reason: 'raw md "$raw"');
    }
    expect(exactly('Third-party assets'), findsOneWidget); // heading
    expect(find.byType(Table), findsOneWidget);
    expect(exactly('assets/audio/select_1.ogg'), findsOneWidget); // cell
    final body = Theme.of(tester.element(exactly('Sounds'))).textTheme;
    final heading = tester.widget<Text>(exactly('Sounds'));
    expect(
      heading.textSpan!.style!.fontSize,
      greaterThan(body.bodyMedium!.fontSize!),
    );
  });

  testWidgets('absolute links open; relative links do not', (tester) async {
    final opened = <Uri>[];
    await show(
      tester,
      'See [site](https://flutter.dev) and [readme](README.md).',
      opened: opened,
    );
    await tester.tapOnText(find.textRange.ofSubstring('site'));
    await tester.tapOnText(find.textRange.ofSubstring('readme'));
    expect(opened, [Uri.parse('https://flutter.dev')]);
  });
}
