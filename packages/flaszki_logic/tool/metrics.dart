/// Dev metrics for Levels 1–N (default 500; ADR 0004). Not run in CI.
///
///     dart run tool/metrics.dart [maxLevel] [--levels] [--guessing [--k=16]]
///     dart compile exe tool/metrics.dart -o build/metrics && build/metrics
///
/// Re-verifies every Level by replaying the solver's solution through `Game`
/// (queue-order rules, Obstacles live) and exits 1 if any Level fails.
/// Reports per-config difficulty metrics (B − C, nodes, solution length),
/// wall time and, from Level 250, the Obstacle pass (draws, no-Obstacle
/// fallbacks, pass ms; blank below 250).
///
/// `--guessing` (opt-in, PRD v1.1 §3.4) then reports Forced Guesses along
/// the solver's solution for Levels ≥ 100 (see `guessing.dart`).
library;

import 'dart:io';

import 'package:flaszki_logic/flaszki_logic.dart';

import 'guessing.dart';

class _Row {
  _Row(this.n, this.g, this.ms, this.obstacleMs);
  final int n;
  final GeneratedLevel g;
  final double ms;

  /// Obstacle pass wall time; null below Level 250.
  final double? obstacleMs;
}

double _pct(List<double> xs, double p) {
  final s = [...xs]..sort();
  return s[((s.length - 1) * p).round()];
}

String _f(double x) => x.toStringAsFixed(2);

T _max<T extends num>(T a, T b) => a > b ? a : b;

void main(List<String> args) {
  final maxLevel =
      int.tryParse(
        args.firstWhere((a) => !a.startsWith('--'), orElse: () => ''),
      ) ??
      500;
  final perLevel = args.contains('--levels');
  // Warm up the JIT / caches so Level 1 is not an outlier.
  for (var n = 1; n <= 20; n++) {
    generate(n);
  }

  final rows = <_Row>[];
  final failures = <String>[];
  final sw = Stopwatch();
  for (var n = 1; n <= maxLevel; n++) {
    sw
      ..reset()
      ..start();
    final GeneratedLevel g;
    try {
      g = generate(n);
    } on StateError catch (e) {
      failures.add('$e');
      continue;
    }
    sw.stop();
    final ms = sw.elapsedMicroseconds / 1000;
    double? obstacleMs;
    if (n >= firstObstacleLevel) {
      // Timed again on its own (deterministic, same result).
      sw
        ..reset()
        ..start();
      placeObstacles(n, g.level, g.report.mergeLowerBound);
      sw.stop();
      obstacleMs = sw.elapsedMicroseconds / 1000;
    }
    rows.add(_Row(n, g, ms, obstacleMs));
    final game = Game(g.level);
    for (final p in g.solution) {
      if (game.pour(p.from, p.to) == null) break;
    }
    if (!game.state.isSolved) failures.add('Level $n: solution does not solve');
  }

  if (perLevel) {
    print(
      '| N | config | attempts | fallback | B−C | nodes | sol len | ms | '
      'Obstacle draws | no-Obstacle fallback | Obstacle pass ms |',
    );
    print('|---|---|---|---|---|---|---|---|---|---|---|');
    for (final r in rows) {
      final p = r.g.params;
      final o = r.obstacleMs == null
          ? ' | | '
          : ' ${r.g.obstacleDraws} | ${r.g.obstacleFallback} | '
                '${_f(r.obstacleMs!)} ';
      print(
        '| ${r.n} | ${p.colorCount}×${p.flasksPerColor}+'
        '${p.emptyFlasks} | ${r.g.attempts} | ${r.g.usedFallback} | '
        '${r.g.report.mergeLowerBound} | ${r.g.report.nodes} | '
        '${r.g.report.solutionLength} | ${_f(r.ms)} |$o|',
      );
    }
    print('');
  }

  print('Levels 1–$maxLevel, generatorVersion $generatorVersion');
  print(
    '| config | Levels | B−C avg | nodes avg/max | sol len avg | '
    'max attempts | fallbacks | ms p50 | ms p95 | ms max | '
    'Obstacle draws max | no-Obstacle fallbacks | Obstacle pass ms max |',
  );
  print('|---|---|---|---|---|---|---|---|---|---|---|---|---|');
  final byConfig = <String, List<_Row>>{};
  for (final r in rows) {
    final p = curve(r.n);
    byConfig
        .putIfAbsent('${p.colorCount}×${p.flasksPerColor}', () => [])
        .add(r);
  }
  final keys = byConfig.keys.toList()..sort();
  for (final k in [...keys, 'all']) {
    final rs = k == 'all' ? rows : byConfig[k]!;
    double avg(num Function(_Row) f) =>
        rs.fold<num>(0, (a, r) => a + f(r)) / rs.length;
    final nodes = rs.map((r) => r.g.report.nodes);
    final ms = [for (final r in rs) r.ms];
    final ob = [
      for (final r in rs)
        if (r.obstacleMs != null) r,
    ];
    final o = ob.isEmpty
        ? ' | | '
        : ' ${ob.map((r) => r.g.obstacleDraws).reduce(_max)} | '
              '${ob.where((r) => r.g.obstacleFallback).length} | '
              '${_f(ob.map((r) => r.obstacleMs!).reduce(_max))} ';
    print(
      '| $k | ${rs.length} | ${avg((r) => r.g.report.mergeLowerBound).toStringAsFixed(1)} | '
      '${avg((r) => r.g.report.nodes).round()}/${nodes.reduce((a, b) => a > b ? a : b)} | '
      '${avg((r) => r.g.report.solutionLength).toStringAsFixed(1)} | '
      '${rs.map((r) => r.g.attempts).reduce((a, b) => a > b ? a : b)} | '
      '${rs.where((r) => r.g.usedFallback).length} | ${_f(_pct(ms, .5))} | '
      '${_f(_pct(ms, .95))} | ${_f(_pct(ms, 1))} |$o|',
    );
  }
  final worst = rows.reduce((a, b) => a.ms >= b.ms ? a : b);
  final total = rows.fold<double>(0, (a, r) => a + r.ms);
  print('');
  print(
    'mean ${_f(total / rows.length)} ms/Level; worst Level ${worst.n} '
    '(${worst.g.params}) ${_f(worst.ms)} ms',
  );
  if (failures.isNotEmpty) {
    failures.forEach(stderr.writeln);
    exit(1);
  }
  print('all ${rows.length} Levels solvable in queue order');
  final withObstacles = [
    for (final r in rows)
      if (r.obstacleMs != null) r,
  ];
  if (withObstacles.isNotEmpty) {
    print(
      'no-Obstacle fallbacks, Levels $firstObstacleLevel–$maxLevel: '
      '${withObstacles.where((r) => r.g.obstacleFallback).length} '
      '(obstacleVersion $obstacleVersion)',
    );
  }
  if (args.contains('--guessing')) {
    final k = int.parse(
      args
          .firstWhere((a) => a.startsWith('--k='), orElse: () => '--k=16')
          .substring(4),
    );
    _guessing([for (final r in rows) (r.n, r.g)], k, perLevel);
  }
}

void _guessing(List<(int, GeneratedLevel)> levels, int k, bool perLevel) {
  final sw = Stopwatch()..start();
  final rows = [
    for (final (n, g) in levels)
      if (n >= 100) (n, measureLevel(n, g.level, g.report.solution!, k: k)),
  ];
  sw.stop();
  print('');
  if (rows.isEmpty) {
    print('--guessing: no Levels ≥ 100');
    return;
  }
  String pct(double x) => '${(x * 100).toStringAsFixed(1)}%';
  if (perLevel) {
    print('| N | hidden | Forced Guesses | path states | share |');
    print('|---|---|---|---|---|');
    for (final (n, m) in rows) {
      print(
        '| $n | ${hiddenLayers(n)} | ${m.forcedGuesses} | ${m.pathStates} | '
        '${pct(m.share)} |',
      );
    }
    print('');
  }
  print(
    'Forced Guesses, Levels ${rows.first.$1}–${rows.last.$1}, '
    'K = $k, nodeCap $defaultNodeCap',
  );
  print('| hidden | Levels | Forced Guesses avg/max | share | cap hits |');
  print('|---|---|---|---|---|');
  final byHidden = <int, List<LevelGuessing>>{};
  for (final (n, m) in rows) {
    byHidden.putIfAbsent(hiddenLayers(n), () => []).add(m);
  }
  final keys = byHidden.keys.toList()..sort();
  for (final h in keys) {
    final ms = byHidden[h]!;
    int sum(int Function(LevelGuessing) f) => ms.fold(0, (a, m) => a + f(m));
    final fg = sum((m) => m.forcedGuesses);
    print(
      '| $h | ${ms.length} | ${_f(fg / ms.length)}/'
      '${ms.map((m) => m.forcedGuesses).reduce((a, b) => a > b ? a : b)} | '
      '${pct(fg / sum((m) => m.pathStates))} | ${sum((m) => m.capHits)} |',
    );
  }
  print('');
  print('worst 10 by share:');
  final worst = [...rows]..sort((a, b) => b.$2.share.compareTo(a.$2.share));
  for (final (n, m) in worst.take(10)) {
    print(
      '  Level $n (${curve(n)}, ${hiddenLayers(n)} hidden): '
      '${m.forcedGuesses}/${m.pathStates} = ${pct(m.share)}',
    );
  }
  print('');
  print('guessing wall time ${_f(sw.elapsedMilliseconds / 1000)} s');
}
