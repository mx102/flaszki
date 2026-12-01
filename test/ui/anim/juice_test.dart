import 'package:flaszki/src/ui/anim/juice.dart';
import 'package:flaszki/src/ui/style/flask_painter.dart';
import 'package:flutter_test/flutter_test.dart';

List<FluidBand> _round(List<FluidBand> bs) => [
  for (final b in bs)
    FluidBand(b.color, (b.layers * 1e6).round() / 1e6, hidden: b.hidden),
];

void main() {
  group('PourTiming (PRD §5: 0.26 + (0.14 + 0.11 × Layers) + 0.24 s)', () {
    test('1 Layer ≈ 0.75 s, 3 Layers ≈ 0.97 s', () {
      expect(PourTiming(1).move, closeTo(0.26, 1e-9));
      expect(PourTiming(1).pour, closeTo(0.25, 1e-9));
      expect(PourTiming(1).back, closeTo(0.24, 1e-9));
      expect(PourTiming(1).total, closeTo(0.75, 1e-9));
      expect(PourTiming(3).total, closeTo(0.97, 1e-9));
      expect(PourTiming(3).landsAt, closeTo(0.73, 1e-9));
    });
  });

  group('PourAnim frame', () {
    // Source [0, 1, 1] pours two 1s into empty target.
    final a = PourAnim(
      from: 0,
      to: 2,
      color: 1,
      layers: 2,
      source: const FlaskLayers([0, 1, 1]),
      target: const FlaskLayers([]),
      start: 10,
    );
    final tm = PourTiming(2);

    test('starts at rest, Layers untouched', () {
      final f = a.frameAt(10);
      expect(f.approach, 0);
      expect(f.tilt, 0);
      expect(f.source, const [FluidBand(0, 1), FluidBand(1, 2)]);
      expect(f.target, isEmpty);
      expect(f.stream, 0);
    });

    test('mid-pour: half the Layers moved, stream on', () {
      final f = a.frameAt(10 + tm.move + tm.pour / 2);
      expect(f.approach, 1);
      expect(f.progress, closeTo(0.5, 1e-9));
      expect(_round(f.source), const [FluidBand(0, 1), FluidBand(1, 1)]);
      expect(_round(f.target), const [FluidBand(1, 1)]);
      expect(f.stream, greaterThan(0));
    });

    test('tilts more as the source empties', () {
      final early = a.frameAt(10 + tm.move + 0.01).tilt;
      final late = a.frameAt(10 + tm.landsAt - 0.01).tilt;
      expect(early, greaterThan(1));
      expect(late, greaterThan(early));
    });

    test('lands: target surface wobbles, decaying; done at total', () {
      final w1 = a.frameAt(10 + tm.landsAt + 0.02).wobble;
      final w2 = a.frameAt(10 + tm.landsAt + 0.2).wobble;
      expect(w1, greaterThan(w2));
      expect(w2, greaterThan(0));
      final end = a.frameAt(10 + tm.total);
      expect(end.done, isTrue);
      expect(end.approach, 0);
      expect(end.tilt, 0);
      expect(end.wobble, 0);
      expect(end.source, const [FluidBand(0, 1)]);
      expect(end.target, const [FluidBand(1, 2)]);
    });

    test('Hidden Layers stay hidden through the whole Pour', () {
      // Source [5, 5, 1] (slots 0, 1 hidden) onto target [0, 1] (slot 0
      // hidden). The Swirl reveal of the new source top is #54's job.
      final h = PourAnim(
        from: 0,
        to: 1,
        color: 1,
        layers: 1,
        source: const FlaskLayers([5, 5, 1], hidden: {0, 1}),
        target: const FlaskLayers([0, 1], hidden: {0}),
        start: 0,
      );
      final t = PourTiming(1);
      for (final at in [0.0, t.move + t.pour / 2, t.total]) {
        final f = h.frameAt(at);
        expect(f.source.take(2), const [
          FluidBand(5, 1, hidden: true),
          FluidBand(5, 1, hidden: true),
        ], reason: 't $at');
        expect(f.target.first, const FluidBand(0, 1, hidden: true));
      }
      expect(h.frameAt(t.total).target, const [
        FluidBand(0, 1, hidden: true),
        FluidBand(1, 2),
      ]);
    });

    group('a Pour moving a Hidden Layer (PRD v1.1 §4.1, §7)', () {
      // Source [0, 1, 1?, 1] pours its run of three 1s (slot 2 hidden) into
      // an empty target: it lands in target slot 1, still smoke.
      final m = PourAnim(
        from: 0,
        to: 1,
        color: 1,
        layers: 3,
        source: const FlaskLayers([0, 1, 1, 1], hidden: {2}),
        target: const FlaskLayers([]),
        start: 0,
      );
      final t = PourTiming(3);
      PourFrame at(double moved) => m.frameAt(t.move + t.pour * moved / 3);

      test('the source drains from the top, past the Hidden Layer', () {
        expect(_round(at(0.5).source), const [
          FluidBand(0, 1),
          FluidBand(1, 1),
          FluidBand(1, 1, hidden: true),
          FluidBand(1, 0.5),
        ]);
        expect(_round(at(1.5).source), const [
          FluidBand(0, 1),
          FluidBand(1, 1),
          FluidBand(1, 0.5, hidden: true),
        ]);
        expect(_round(at(2.5).source), const [
          FluidBand(0, 1),
          FluidBand(1, 0.5),
        ]);
      });

      test('the moved Hidden Layer is smoke in the target, never Color', () {
        expect(_round(at(0.5).target), const [FluidBand(1, 0.5)]);
        expect(_round(at(1.5).target), const [
          FluidBand(1, 1),
          FluidBand(1, 0.5, hidden: true),
        ]);
        expect(_round(at(2.5).target), const [
          FluidBand(1, 1),
          FluidBand(1, 1, hidden: true),
          FluidBand(1, 0.5),
        ]);
      });

      test('landed and done: still smoke (the Swirl reveals it)', () {
        const after = [
          FluidBand(1, 1),
          FluidBand(1, 1, hidden: true),
          FluidBand(1, 1),
        ];
        expect(_round(m.frameAt(t.landsAt).target), after);
        expect(m.frameAt(t.total).target, after);
        expect(m.frameAt(t.total).source, const [FluidBand(0, 1)]);
      });
    });
  });

  group('Juice timeline', () {
    late List<JuiceCue> cues;
    late Juice juice;
    setUp(() {
      cues = [];
      juice = Juice(onCue: cues.add);
    });

    void pour(
      int from,
      int to,
      double now, {
      int layers = 1,
      List<int> sealed = const [],
    }) => juice.pour(
      from: from,
      to: to,
      color: 3,
      layers: layers,
      source: FlaskLayers(List.filled(layers, 3)),
      target: const FlaskLayers([]),
      sealed: {for (final s in sealed) s: 3},
      now: now,
    );

    List<String> kinds() => [for (final c in cues) '${c.kind.name}:${c.flask}'];

    test('cues fire in order as time passes: start, stream, end', () {
      pour(0, 1, 0);
      expect(kinds(), ['pourStart:0']);
      juice.advance(0.1);
      expect(kinds(), ['pourStart:0']);
      juice.advance(0.3);
      expect(kinds(), ['pourStart:0', 'streamStart:0', 'glug:1']);
      juice.advance(0.6);
      expect(kinds(), ['pourStart:0', 'streamStart:0', 'glug:1', 'pourEnd:1']);
      expect(juice.isActive, isTrue, reason: 'still returning');
      juice.advance(0.75);
      expect(juice.isActive, isFalse);
      expect(juice.pourOf(0), isNull);
    });

    test('Pours on other Flasks overlap', () {
      pour(0, 1, 0);
      pour(2, 3, 0.1);
      juice.advance(0.4);
      expect(juice.pourOf(0)!.frameAt(0.4).progress, greaterThan(0));
      expect(juice.pourOf(3)!.frameAt(0.4).approach, greaterThan(0));
    });

    test('a new Pour on an animating Flask finishes the old one first', () {
      pour(0, 1, 0);
      pour(1, 2, 0.1);
      expect(kinds(), ['pourStart:0', 'pourEnd:1', 'pourStart:1']);
      expect(juice.pourOf(0), isNull);
      expect(juice.pourOf(1)!.from, 1);
    });

    test('one glug per Layer, spread over the stream, target fill rising', () {
      pour(0, 1, 0, layers: 3);
      final tm = PourTiming(3);
      juice.advance(tm.move);
      final glugs = cues.where((c) => c.kind == JuiceCueKind.glug);
      expect([for (final g in glugs) g.fill], [1]);
      juice.advance(tm.move + tm.pour / 3 - 0.01);
      expect(glugs.length, 1);
      juice.advance(tm.move + tm.pour / 3);
      expect([for (final g in glugs) g.fill], [1, 2]);
      juice.advance(tm.move + tm.pour * 2 / 3);
      expect([for (final g in glugs) g.fill], [1, 2, 3]);
      juice.advance(tm.total);
      expect(glugs.length, 3);
    });

    test('a Pour cut short plays no more glugs', () {
      pour(0, 1, 0, layers: 3);
      final tm = PourTiming(3);
      juice.advance(tm.move + 0.01);
      juice.finishInvolving(1, tm.move + 0.02);
      juice.advance(5);
      expect(kinds(), ['pourStart:0', 'streamStart:0', 'glug:1', 'pourEnd:1']);
    });

    test('target left Completed but waiting cues its cork when it lands', () {
      juice.pour(
        from: 0,
        to: 1,
        color: 3,
        layers: 1,
        source: const FlaskLayers([3]),
        target: const FlaskLayers([3, 3, 3]),
        now: 0,
      );
      juice.advance(PourTiming(1).landsAt - 0.01);
      expect(kinds(), isNot(contains('waiting:1')));
      juice.advance(PourTiming(1).landsAt);
      expect(kinds().sublist(kinds().length - 2), ['pourEnd:1', 'waiting:1']);
    });

    test('a sealed or still-mixed target cues no waiting cork', () {
      juice.pour(
        from: 0,
        to: 1,
        color: 3,
        layers: 1,
        source: const FlaskLayers([3]),
        target: const FlaskLayers([3, 3, 3]),
        sealed: const {1: 3},
        now: 0,
      );
      juice.pour(
        from: 2,
        to: 4,
        color: 3,
        layers: 1,
        source: const FlaskLayers([3]),
        target: const FlaskLayers([5, 3, 3]),
        now: 0,
      );
      juice.advance(5);
      expect(kinds().where((k) => k.startsWith('waiting')), isEmpty);
    });

    test('finishInvolving cuts a Pour short; end cue fires once', () {
      pour(0, 1, 0);
      juice.finishInvolving(0, 0.05);
      juice.advance(1);
      expect(kinds(), ['pourStart:0', 'pourEnd:1']);
      expect(juice.isActive, isFalse);
    });

    test('seal: Flask stays a ghost from land through cork + fly; '
        'orb pops at the end', () {
      pour(0, 1, 0, sealed: [1]);
      final tm = PourTiming(1);
      expect(juice.ghosts(0), {1});
      juice.advance(tm.landsAt + 0.01);
      expect(kinds().last, 'seal:1');
      final s = juice.sealOf(1)!;
      expect(s.frameAt(tm.landsAt + 0.01).fly, 0);
      expect(s.frameAt(tm.landsAt + SealTiming.cork + 0.2).fly, greaterThan(0));
      final end = tm.landsAt + SealTiming.total;
      juice.advance(end + 0.01);
      expect(kinds().last, 'orbPop:1');
      expect(juice.ghosts(end + 0.01), isEmpty);
      expect(juice.orbPop(end + 0.05), greaterThan(0));
      expect(juice.orbPop(end + 1), 0);
    });

    test('cascade seals are staggered', () {
      pour(0, 1, 0, sealed: [1, 4]);
      final a = juice.sealOf(1)!.start, b = juice.sealOf(4)!.start;
      expect(b - a, closeTo(SealTiming.stagger, 1e-9));
    });

    test('early-finished Pour starts its seal at once', () {
      pour(0, 1, 0, sealed: [1]);
      juice.finishInvolving(1, 0.1);
      expect(juice.sealOf(1)!.start, closeTo(0.1, 1e-9));
    });

    group('reveal (PRD v1.1 §4.2)', () {
      void revealPour(double now, List<(int, int)> revealed) => juice.pour(
        from: 0,
        to: 1,
        color: 3,
        layers: 1,
        source: const FlaskLayers([5, 3]),
        target: const FlaskLayers([3, 3, 3]),
        revealed: revealed,
        now: now,
      );

      /// Start and length of Layer [j]'s swirl in Flask [f], read back from
      /// its progress at two moments mid-swirl.
      (double, double) swirl(int f, int j) {
        final t1 = PourTiming(1).landsAt + 0.35, t2 = t1 + 0.1;
        final p1 = juice.revealsOf(f, t1)[j]!, p2 = juice.revealsOf(f, t2)[j]!;
        final length = (t2 - t1) / (p2 - p1);
        return (t1 - p1 * length, length);
      }

      test('swirls start just after the Pour lands, ~0.6 s each', () {
        revealPour(0, const [(0, 0)]);
        final lands = PourTiming(1).landsAt;
        expect(juice.revealsOf(0, lands - 0.01), {0: 0.0});
        final (start, length) = swirl(0, 0);
        expect(start - lands, inInclusiveRange(0, 0.1));
        expect(length, closeTo(0.6, 0.05));
        expect(juice.revealsOf(0, start + length + 0.01), isEmpty);
      });

      test('several at once are staggered ~0.12 s, bottom → top', () {
        revealPour(0, const [(1, 2), (1, 0), (1, 1)]);
        final starts = [for (var j = 0; j < 3; j++) swirl(1, j).$1];
        expect(starts[1] - starts[0], closeTo(0.12, 1e-9));
        expect(starts[2] - starts[1], closeTo(0.12, 1e-9));
      });

      test('one reveal cue per revealed Layer, as each swirl starts', () {
        revealPour(0, const [(0, 0), (1, 0), (1, 1)]);
        juice.advance(swirl(1, 0).$1 - 0.001);
        expect(kinds().where((k) => k.startsWith('reveal')), isEmpty);
        juice.advance(10);
        expect(kinds().where((k) => k.startsWith('reveal')), [
          'reveal:0',
          'reveal:1',
          'reveal:1',
        ]);
        expect(juice.isActive, isFalse);
      });

      test('keeps the juice active until the last swirl ends', () {
        revealPour(0, const [(1, 0), (1, 1), (1, 2)]);
        final (start, length) = swirl(1, 2);
        final end = start + length;
        juice.advance(end - 0.01);
        expect(juice.isActive, isTrue);
        juice.advance(end + 0.01);
        expect(juice.isActive, isFalse);
      });

      test('a new Pour on the Flask ends its swirl, still cued once', () {
        revealPour(0, const [(0, 0)]);
        pour(0, 2, 0.1);
        expect(juice.revealsOf(0, 0.2), isEmpty);
        juice.advance(10);
        expect(kinds().where((k) => k == 'reveal:0').length, 1);
      });

      test('Undo / Restart drop swirls silently', () {
        revealPour(0, const [(0, 0)]);
        juice.clear();
        juice.advance(10);
        expect(juice.revealsOf(0, 1), isEmpty);
        expect(kinds().where((k) => k.startsWith('reveal')), isEmpty);
      });
    });

    test('clear (Undo/Restart) drops everything; reverse reflow cue', () {
      pour(0, 1, 0, sealed: [1]);
      juice.clear(restored: [1]);
      expect(juice.isActive, isFalse);
      expect(juice.ghosts(0.1), isEmpty);
      expect(kinds().last, 'reverseReflow:1');
    });
  });
}
