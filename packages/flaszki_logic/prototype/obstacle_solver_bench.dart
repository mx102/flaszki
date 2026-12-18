// PROTOTYPE — throwaway. Answers "Solver cost with Obstacles"
// (mx102/flaszki#70). Not production; no tests, no polish.
//
// Copy of lib/src/solver.dart (ADR 0002) plus a simulated Obstacle
// (Frozen Flask / Frozen Color; Shuffle needs no simulation, #68). Obstacle
// state is a function of the Pour count p (#65): strike after Pour k, active
// for Pours k+1..k+D (i.e. while k <= p < k+D), Cancelled when the target is
// gone (Flask sealed / no Layer of the Color left).
//
// Variants compared:
//   ref   visited key includes phase (p while the Obstacle is pending, END
//         once released/cancelled); "identity" prunes relaxed while pending
//         (uniform Flask -> empty, >1 empty target), since a wasted Pour now
//         advances the Countdown and Flask identity matters for Frozen Flask.
//   depth phase in key, ADR 0002 prunes unchanged.
//   flat  no phase in key (board + queue only), prunes unchanged. Cheapest.
// Every variant only accepts real solutions (moves are checked against the
// actual p), so a wrong key/prune can only falsely reject, never accept an
// unsolvable Level.
//
// Run (from packages/flaszki_logic):
//   dart compile exe prototype/obstacle_solver_bench.dart -o /tmp/ob && /tmp/ob
//   dart compile js -O2 -DLEVELS=150 prototype/obstacle_solver_bench.dart -o /tmp/ob.js && node /tmp/ob.js
//   dart compile wasm -O2 -DLEVELS=150 ... (see RESULTS.md)
import 'dart:typed_data';

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flaszki_logic/src/prng.dart' show fmix32;

const int levels = int.fromEnvironment('LEVELS', defaultValue: 600);
const int firstLevel = 250;
const int nodeCap = defaultNodeCap;

const int kNone = 0, kFlask = 1, kColor = 2;

class Obs {
  const Obs(this.kind, this.target, this.k, this.d);
  final int kind, target, k, d;
}

enum Variant { ref, depth, flat }

class Res {
  Res(this.result, this.nodes, this.len);
  final Solvability result;
  final int nodes, len;
}

const int _cap = flaskCapacity;
const int _two52 = 0x10000000000000;
const int _two20 = 0x100000;
const int _end = 1000;

class _Frame {
  _Frame(this.moves);
  final List<int> moves;
  int next = 0;
  int src = -1, dst = 0, amount = 0, color = 0, queueBefore = 0;
  List<int> sealed = const [];
}

class OSolver {
  OSolver(BoardState s, this.obs, this.variant)
    : n = s.flasks.length,
      cells = Uint8List(s.flasks.length * _cap),
      heights = Int32List(s.flasks.length),
      colorLeft = Int32List(maxColors + 1),
      queue = s.goalQueue {
    for (var i = 0; i < n; i++) {
      final layers = s.flasks[i].layers;
      heights[i] = layers.length;
      for (var j = 0; j < layers.length; j++) {
        cells[i * _cap + j] = layers[j] + 1;
        colorLeft[layers[j] + 1]++;
      }
    }
  }

  final Obs obs;
  final Variant variant;
  final int n;
  final Uint8List cells;
  final Int32List heights;
  final Int32List colorLeft;
  final List<int> queue;
  int qi = 0;
  int p = 0; // Pours made (= Pour log length)
  final _hashes = <int>{};

  bool get cancelled => obs.kind == kFlask
      ? heights[obs.target] < 0
      : obs.kind == kColor
      ? colorLeft[obs.target + 1] == 0
      : true;
  bool get over => obs.kind == kNone || cancelled || p >= obs.k + obs.d;
  bool get active => !over && p >= obs.k;

  bool _completed(int i) => heights[i] == _cap && _uniform(i);
  bool _uniform(int i) {
    final b = i * _cap;
    for (var j = 1; j < heights[i]; j++) {
      if (cells[b + j] != cells[b]) return false;
    }
    return true;
  }

  int _topRun(int s) {
    final hs = heights[s];
    final col = cells[s * _cap + hs - 1];
    var run = 1;
    while (run < hs && cells[s * _cap + hs - 1 - run] == col) {
      run++;
    }
    return run;
  }

  List<int> _seal() {
    List<int>? sealed;
    while (qi < queue.length) {
      final head = queue[qi] + 1;
      var hit = -1;
      for (var i = 0; i < n; i++) {
        if (heights[i] == _cap && cells[i * _cap] == head && _completed(i)) {
          hit = i;
          break;
        }
      }
      if (hit < 0) break;
      (sealed ??= []).add(hit);
      heights[hit] = -1;
      colorLeft[head] -= _cap;
      qi++;
    }
    return sealed ?? const [];
  }

  int _code(int i) {
    var code = 0;
    for (var j = 0; j < heights[i]; j++) {
      code = code * 13 + cells[i * _cap + j];
    }
    return code;
  }

  bool _visit() {
    var k = 0;
    for (var i = 0; i < n; i++) {
      if (heights[i] < 0) continue;
      var code = _code(i);
      // Frozen Flask: identity of the target matters while pending.
      if (variant != Variant.flat && !over && obs.kind == kFlask &&
          i == obs.target) {
        code += 30000; // > 13^4: distinct code space
      }
      final a = fmix32(code + 1);
      final b = fmix32(code ^ 0x5bd1e995) % _two20;
      k = (k + a * _two20 + b) % _two52;
    }
    final phase = variant == Variant.flat || over ? _end : p;
    return _hashes.add((k + fmix32(qi + 77) + fmix32(phase + 9001)) % _two52);
  }

  List<int> _moves() {
    final moves = <int>[];
    final head = queue[qi] + 1;
    final act = active;
    final relax = variant == Variant.ref && !over;
    for (var s = 0; s < n; s++) {
      final hs = heights[s];
      if (hs <= 0 || _completed(s)) continue;
      if (act && obs.kind == kFlask && s == obs.target) continue;
      final col = cells[s * _cap + hs - 1];
      if (act && obs.kind == kColor && col == obs.target + 1) continue;
      final run = _topRun(s);
      final uniform = run == hs;
      var triedEmpty = false;
      for (var d = 0; d < n; d++) {
        if (d == s) continue;
        final hd = heights[d];
        if (hd < 0 || hd == _cap) continue;
        if (act && obs.kind == kFlask && d == obs.target) continue;
        int prio;
        if (hd == 0) {
          if (!relax && (uniform || triedEmpty)) continue;
          triedEmpty = true;
          prio = 1;
        } else {
          if (cells[d * _cap + hd - 1] != col) continue;
          final amount = run < _cap - hd ? run : _cap - hd;
          prio = (col == head && hd + amount == _cap && _uniform(d)) ? 3 : 2;
        }
        moves.add((prio << 16) | (s << 8) | d);
      }
    }
    moves.sort((a, b) => b - a);
    return moves;
  }

  void _apply(_Frame f, int move) {
    final s = (move >> 8) & 0xFF, d = move & 0xFF;
    final hs = heights[s], hd = heights[d];
    final col = cells[s * _cap + hs - 1];
    final run = _topRun(s);
    final amount = run < _cap - hd ? run : _cap - hd;
    for (var k = 0; k < amount; k++) {
      cells[d * _cap + hd + k] = col;
      cells[s * _cap + hs - 1 - k] = 0;
    }
    heights[s] = hs - amount;
    heights[d] = hd + amount;
    p++;
    f
      ..src = s
      ..dst = d
      ..amount = amount
      ..color = col
      ..queueBefore = qi
      ..sealed = _seal();
  }

  void _undo(_Frame f) {
    for (final i in f.sealed) {
      heights[i] = _cap;
      colorLeft[cells[i * _cap]] += _cap;
    }
    qi = f.queueBefore;
    final s = f.src, d = f.dst;
    final hs = heights[s], hd = heights[d];
    for (var k = 0; k < f.amount; k++) {
      cells[d * _cap + hd - 1 - k] = 0;
      cells[s * _cap + hs + k] = f.color;
    }
    heights[s] = hs + f.amount;
    heights[d] = hd - f.amount;
    p--;
    f.src = -1;
  }

  Res run() {
    _visit();
    var nodes = 1;
    final frames = [_Frame(_moves())];
    while (frames.isNotEmpty) {
      final top = frames.last;
      if (top.src >= 0) _undo(top);
      if (top.next == top.moves.length) {
        frames.removeLast();
        continue;
      }
      _apply(top, top.moves[top.next++]);
      if (qi == queue.length) return Res(Solvability.solvable, nodes, p);
      if (!_visit()) continue;
      if (nodes >= nodeCap) return Res(Solvability.unknown, nodes, 0);
      nodes++;
      frames.add(_Frame(_moves()));
    }
    return Res(Solvability.unsolvable, nodes, 0);
  }
}

// ---------------------------------------------------------------- bench --

const ks = [1, 3, 6, 12, 24];
const ds = [2, 4, 6];

class Stat {
  final nodes = <int>[];
  final us = <int>[];
  int solv = 0, unsolv = 0, capHit = 0;
  void add(Res r, int micros) {
    nodes.add(r.nodes);
    us.add(micros);
    switch (r.result) {
      case Solvability.solvable:
        solv++;
      case Solvability.unsolvable:
        unsolv++;
      case Solvability.unknown:
        capHit++;
    }
  }
}

String pct(List<int> xs, double q) {
  if (xs.isEmpty) return '-';
  final s = [...xs]..sort();
  return '${s[((s.length - 1) * q).round()]}';
}

String ms(List<int> us, double q) {
  if (us.isEmpty) return '-';
  final s = [...us]..sort();
  return (s[((s.length - 1) * q).round()] / 1000).toStringAsFixed(1);
}

String cfg(LevelParams p) =>
    'C${p.colorCount} x${p.flasksPerColor} E${p.emptyFlasks}';

void main() {
  final sw = Stopwatch()..start();
  // key: "cfg|kind|variant"
  final stats = <String, Stat>{};
  // ref solvable rate by kind|k|D, per cfg
  final rate = <String, List<int>>{};
  // verdict disagreements vs ref: "cfg|kind|variant" -> [falseReject, n]
  final disagree = <String, List<int>>{};
  // generator-pass estimate: per Level & kind, µs until the first draw
  // (seeded random order over the grid) that ref verifies; plus tries.
  final passUs = <String, List<int>>{};
  final passTries = <String, List<int>>{};
  final passNone = <String, int>{};
  final baseline = <String, Stat>{};
  var verdictHash = 0;

  for (var n = firstLevel; n < firstLevel + levels; n++) {
    final g = generate(n);
    final start = BoardState.initial(g.level);
    final c = cfg(g.params);
    final t0 = sw.elapsedMicroseconds;
    final b = OSolver(start, const Obs(kNone, 0, 0, 0), Variant.ref).run();
    (baseline[c] ??= Stat()).add(b, sw.elapsedMicroseconds - t0);

    for (final kind in [kFlask, kColor]) {
      final kn = kind == kFlask ? 'FrozenFlask' : 'FrozenColor';
      final targets = kind == kFlask
          ? g.level.flasks.length
          : g.params.colorCount;
      final grid = <Obs>[
        for (var t = 0; t < targets; t++)
          for (final k in ks)
            for (final d in ds) Obs(kind, t, k, d),
      ];
      final refOk = <Obs, bool>{};
      final refUs = <Obs, int>{};
      for (final v in Variant.values) {
        for (final o in grid) {
          final t = sw.elapsedMicroseconds;
          final r = OSolver(start, o, v).run();
          final dt = sw.elapsedMicroseconds - t;
          (stats['$c|$kn|${v.name}'] ??= Stat()).add(r, dt);
          final ok = r.result == Solvability.solvable;
          verdictHash = (verdictHash * 31 + r.result.index + r.nodes) % 1000000007;
          if (v == Variant.ref) {
            refOk[o] = ok;
            refUs[o] = dt;
            final rr = rate['$c|$kn|k${o.k}|D${o.d}'] ??= [0, 0];
            if (ok) rr[0]++;
            rr[1]++;
          } else {
            final dd = disagree['$c|$kn|${v.name}'] ??= [0, 0, 0];
            if (refOk[o]! && !ok) dd[0]++;
            if (!refOk[o]! && ok) dd[2]++; // ref hit the cap, variant solved
            dd[1]++;
          }
        }
      }
      // Generator pass estimate (ref variant): seeded order over the grid.
      final order = [...grid];
      Prng.seed([0x4F425354, n, kind]).shuffle(order);
      var acc = 0, tries = 0, found = false;
      for (final o in order) {
        tries++;
        acc += refUs[o]!;
        if (refOk[o]!) {
          found = true;
          break;
        }
      }
      if (!found) passNone['$c|$kn'] = (passNone['$c|$kn'] ?? 0) + 1;
      (passUs['$c|$kn'] ??= []).add(acc);
      (passTries['$c|$kn'] ??= []).add(tries);
    }
  }

  print('# PROTOTYPE results: solver cost with Obstacles (flaszki#70)\n');
  print('Levels $firstLevel..${firstLevel + levels - 1}, nodeCap $nodeCap, '
      'k in $ks, D in $ds, every target. Total ${sw.elapsedMilliseconds} ms. '
      'verdictHash $verdictHash\n');

  print('## Baseline (no Obstacle), same deals\n');
  print('| config | Levels | nodes p50/p95/max | ms p50/p95/max |');
  print('|---|---|---|---|');
  for (final e in baseline.entries) {
    final s = e.value;
    print('| ${e.key} | ${s.nodes.length} | ${pct(s.nodes, .5)}/'
        '${pct(s.nodes, .95)}/${pct(s.nodes, 1)} | ${ms(s.us, .5)}/'
        '${ms(s.us, .95)}/${ms(s.us, 1)} |');
  }

  print('\n## Per verify call, by variant\n');
  print('| config | Obstacle | variant | calls | solvable | unsolvable | '
      'cap hit | nodes p50/p95/max | ms p50/p95/max |');
  print('|---|---|---|---|---|---|---|---|---|');
  final keys = stats.keys.toList()..sort();
  for (final key in keys) {
    final s = stats[key]!;
    final parts = key.split('|');
    print('| ${parts[0]} | ${parts[1]} | ${parts[2]} | ${s.nodes.length} | '
        '${s.solv} | ${s.unsolv} | ${s.capHit} | ${pct(s.nodes, .5)}/'
        '${pct(s.nodes, .95)}/${pct(s.nodes, 1)} | ${ms(s.us, .5)}/'
        '${ms(s.us, .95)}/${ms(s.us, 1)} |');
  }

  print('\n## False rejects vs ref (ref solvable, variant not)\n');
  print('| config | Obstacle | variant | false rejects / calls | '
      'ref cap hit, variant solved |');
  print('|---|---|---|---|---|');
  final dk = disagree.keys.toList()..sort();
  for (final key in dk) {
    final d = disagree[key]!;
    final parts = key.split('|');
    print('| ${parts[0]} | ${parts[1]} | ${parts[2]} | ${d[0]} / ${d[1]} | '
        '${d[2]} |');
  }

  print('\n## ref solvable rate by k and D\n');
  print('| config | Obstacle | k | D | solvable / calls |');
  print('|---|---|---|---|---|');
  final rk = rate.keys.toList()..sort();
  for (final key in rk) {
    final r = rate[key]!;
    final parts = key.split('|');
    print('| ${parts[0]} | ${parts[1]} | ${parts[2]} | ${parts[3]} | '
        '${r[0]} / ${r[1]} (${(100 * r[0] / r[1]).toStringAsFixed(0)}%) |');
  }

  print('\n## Simulated Obstacle pass per Level (ref; random draws from the '
      'grid until one verifies)\n');
  print('| config | Obstacle | Levels | tries p50/p95/max | '
      'ms p50/p95/max | Levels with no solvable draw |');
  print('|---|---|---|---|---|---|');
  final pk = passUs.keys.toList()..sort();
  for (final key in pk) {
    final u = passUs[key]!, t = passTries[key]!;
    final parts = key.split('|');
    final none = passNone[key] ?? 0;
    print('| ${parts[0]} | ${parts[1]} | ${u.length} | ${pct(t, .5)}/'
        '${pct(t, .95)}/${pct(t, 1)} | ${ms(u, .5)}/${ms(u, .95)}/'
        '${ms(u, 1)} | (max-tries Levels: $none) |');
  }
}
