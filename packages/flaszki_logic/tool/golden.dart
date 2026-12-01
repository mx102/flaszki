/// Golden runner for Levels 1–100 and Hidden Layers of Levels 100–200
/// (ADR 0002), for AOT checks:
///
///     dart compile exe tool/golden.dart -o build/golden && build/golden
///
/// Exits 1 on any mismatch with `test/golden_levels.dart`. `--print` prints
/// fresh tables to paste there after an intentional `generatorVersion` or
/// `hiddenLayerVersion` bump.
library;

import 'dart:io';

import 'package:flaszki_logic/flaszki_logic.dart';

import '../test/golden_levels.dart';

String _hex(int h) => '0x${h.toRadixString(16).padLeft(8, '0')}';

void main(List<String> args) {
  final got = [for (var n = 1; n <= 100; n++) levelHash(generate(n).level)];
  final gotHidden = [
    for (var n = 100; n <= 200; n++) hiddenHash(generate(n).level),
  ];
  if (args.contains('--print')) {
    print('const int goldenGeneratorVersion = $generatorVersion;');
    print('const List<int> goldenHashes = [');
    for (final h in got) {
      print('  ${_hex(h)},');
    }
    print('];');
    print('');
    print('const int goldenHiddenLayerVersion = $hiddenLayerVersion;');
    print('const List<int> goldenHiddenHashes = [');
    for (var i = 0; i < gotHidden.length; i++) {
      print('  ${_hex(gotHidden[i])}, // ${100 + i}');
    }
    print('];');
    return;
  }
  var bad = 0;
  if (generatorVersion != goldenGeneratorVersion) {
    stderr.writeln(
      'generatorVersion $generatorVersion != golden '
      '$goldenGeneratorVersion',
    );
    bad++;
  }
  if (hiddenLayerVersion != goldenHiddenLayerVersion) {
    stderr.writeln(
      'hiddenLayerVersion $hiddenLayerVersion != golden '
      '$goldenHiddenLayerVersion',
    );
    bad++;
  }
  for (var n = 1; n <= 100; n++) {
    final want = n <= goldenHashes.length ? goldenHashes[n - 1] : null;
    if (got[n - 1] != want) {
      stderr.writeln(
        'Level $n: got ${got[n - 1].toRadixString(16)}, '
        'want ${want?.toRadixString(16)}',
      );
      bad++;
    }
  }
  for (var n = 100; n <= 200; n++) {
    final i = n - 100;
    final want = i < goldenHiddenHashes.length ? goldenHiddenHashes[i] : null;
    if (gotHidden[i] != want) {
      stderr.writeln(
        'Level $n hidden: got ${gotHidden[i].toRadixString(16)}, '
        'want ${want?.toRadixString(16)}',
      );
      bad++;
    }
  }
  if (bad > 0) exit(1);
  print(
    'golden OK: Levels 1–100 (generatorVersion $generatorVersion), '
    'Hidden Layers 100–200 (hiddenLayerVersion $hiddenLayerVersion)',
  );
}
