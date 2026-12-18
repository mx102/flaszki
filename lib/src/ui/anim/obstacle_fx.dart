/// Obstacle presentation (PRD v1.2 §5): Countdown, strike / release /
/// Cancel moments and the frost they leave, as a view layer over the Game.
library;

import 'dart:math' as math;

import 'package:flaszki_logic/flaszki_logic.dart';

/// Obstacle moments a Pour can cause (audio, PRD v1.2 §7).
enum ObstacleCueKind {
  /// A Countdown reached n = 1 (before the strike or the release).
  warning,

  /// The Obstacle struck (a Shuffle too).
  strike,

  /// Its active span ended.
  release,

  /// Its target left the board for good (silent).
  cancel,
}

class ObstacleCue {
  const ObstacleCue(this.kind, this.obstacle);

  final ObstacleCueKind kind;
  final Obstacle obstacle;

  @override
  String toString() => 'ObstacleCue(${kind.name}, $obstacle)';
}

/// Obstacle one-shot timings (seconds).
abstract final class ObstacleTiming {
  /// Strike: white flash fades out.
  static const double flash = 0.45;

  /// Strike: rime grows up from the bottom.
  static const double rime = 0.5;

  /// Release / Cancel: the frost thaws.
  static const double thaw = 0.6;

  /// Release / Cancel: drips fall.
  static const double drips = 0.9;

  /// Cancel: the pill fades out (PRD v1.2 §5.1).
  static const double fade = 0.3;

  /// Tap on something frozen: frost flash fades out.
  static const double tapFlash = 0.45;

  /// Shuffle: the movers fly to their new slots (PRD v1.2 §5.5).
  static const double shuffle = 0.8;
}

/// Shuffle movers in flight: where each Flask was ([from], slot → Flask)
/// and the flight's progress [t] 0..1 (linear).
class ShuffleFlight {
  const ShuffleFlight(this.from, this.t);

  final List<int> from;
  final double t;
}

/// How one Flask's frost looks at a moment.
class FrostLook {
  const FrostLook({this.frost = 0, this.flash = 0, this.thaw});

  /// Rime amount 0..1: grows at the strike, shrinks while thawing.
  final double frost;

  /// White flash 0..1 (strike or a tap on something frozen).
  final double flash;

  /// Drips progress 0..1 while thawing; null otherwise.
  final double? thaw;

  static const none = FrostLook();
}

/// A pill fading out after a Cancel.
class FadingPill {
  const FadingPill(this.status, this.opacity);

  final ObstacleStatus status;
  final double opacity;
}

/// The Obstacle view layer (PRD v1.2 §5): what the board shows of the
/// Game's Obstacles at a time, in seconds. Like `Juice` it never gates
/// input; the Game is already past the Pour.
///
/// A Pour's Obstacle change shows when that Pour lands ([pourMade]): the
/// Countdown steps, and strike / release / Cancel play their one-shots and
/// [onCue]s. Undo / Restart / a new Level ([reset]) change it at once and
/// silently.
class ObstacleFx {
  ObstacleFx({this.onCue});

  /// Fired as each moment plays (audio).
  void Function(ObstacleCue cue)? onCue;

  List<ObstacleStatus> _shown = const [];
  List<int>? _slots;
  _Pending? _pending;
  final Map<int, double> _tapFlashAt = {};
  ({Obstacle obstacle, double at})? _strike, _thaw;
  ({ObstacleStatus status, double at})? _fade;
  ({List<int> from, double at})? _flight;
  double _now = 0;

  /// The Countdown shown: the first Obstacle not released or Cancelled.
  ObstacleStatus? get countdown {
    for (final s in _shown) {
      if (s.isLive) return s;
    }
    return null;
  }

  /// Something still moves (a one-shot or a Pour not landed yet).
  bool get isActive =>
      _pending != null ||
      _tapFlashAt.values.any((t) => _now < t + ObstacleTiming.tapFlash) ||
      (_strike != null &&
          _now <
              _strike!.at +
                  math.max(ObstacleTiming.flash, ObstacleTiming.rime)) ||
      (_thaw != null && _now < _thaw!.at + ObstacleTiming.drips) ||
      (_fade != null && _now < _fade!.at + ObstacleTiming.fade) ||
      shufflingAt(_now);

  /// Board slot → Flask as shown (`Game.slots`, PRD v1.2 §3.3); null:
  /// the starting order.
  List<int>? get slots => _slots;

  /// A Shuffle's movers are about to fly or flying: taps are blocked
  /// (PRD v1.2 §5.5).
  bool shufflingAt(double now) {
    final f = _flight;
    return f != null && now < f.at + ObstacleTiming.shuffle;
  }

  /// The Shuffle flight at [now], once started; null otherwise.
  ShuffleFlight? flightAt(double now) {
    final f = _flight;
    if (f == null || now < f.at || now >= f.at + ObstacleTiming.shuffle) {
      return null;
    }
    return ShuffleFlight(f.from, (now - f.at) / ObstacleTiming.shuffle);
  }

  /// Shows [statuses] and [slots] at once, silently: Level start, Undo,
  /// Restart. With [flyAt] (Undo), Flasks whose slot changed fly there from
  /// [flyAt]; else they snap.
  void reset(List<ObstacleStatus> statuses, {List<int>? slots, double? flyAt}) {
    _shown = statuses;
    _flight = null;
    if (flyAt != null) {
      _now = flyAt;
      _fly(slots, flyAt);
    }
    _slots = slots;
    _pending = null;
    _tapFlashAt.clear();
    _strike = _thaw = null;
    _fade = null;
  }

  /// A Pour between [from] and [to] left the Game's Obstacles at
  /// [statuses] and the board at [slots]; it lands at [landsAt] and its
  /// source is back home at [endsAt] (a Shuffle flies from there).
  void pourMade(
    List<ObstacleStatus> statuses, {
    List<int>? slots,
    required int from,
    required int to,
    required double landsAt,
    double? endsAt,
    required double now,
  }) {
    _flush(now);
    _pending = _Pending(
      statuses,
      slots ?? _slots,
      {from, to},
      landsAt,
      (endsAt ?? landsAt) - landsAt,
    );
    advance(now);
  }

  /// A tap touched [flask]: a Pour in flight that involves it lands now.
  void finishInvolving(int flask, double now) {
    if (_pending?.flasks.contains(flask) ?? false) _flush(now);
  }

  /// A tap on something frozen ([flask]): frost flash. Any change still in
  /// flight shows first, so the frost is there.
  void rejectedTap(int flask, double now) {
    _flush(now);
    _tapFlashAt[flask] = now;
  }

  /// Moves time to [now]: a Pour that landed shows its change.
  void advance(double now) {
    _now = now;
    final p = _pending;
    // Shows as of when it landed, though frames may come later.
    if (p != null && now >= p.landsAt) _flush(p.landsAt, settled: true);
  }

  /// Shows the Pour in flight as of [now]; [settled]: it landed on its own,
  /// so a Shuffle waits for the source to get back home.
  void _flush(double now, {bool settled = false}) {
    final p = _pending;
    if (p == null) return;
    _pending = null;
    _fly(p.slots, settled ? now + p.settle : now);
    _slots = p.slots;
    _show(p.statuses, now);
  }

  /// Flasks whose slot changes from the shown [_slots] to [next] fly from
  /// [at].
  void _fly(List<int>? next, double at) {
    final prev = _slots;
    if (prev == null || next == null || prev.length != next.length) return;
    for (var i = 0; i < prev.length; i++) {
      if (prev[i] != next[i]) {
        _flight = (from: prev, at: at);
        return;
      }
    }
  }

  void _show(List<ObstacleStatus> next, double now) {
    final prev = _shown;
    _shown = next;
    for (var i = 0; i < next.length && i < prev.length; i++) {
      final a = prev[i], b = next[i];
      if (a.phase == b.phase) continue;
      final o = b.obstacle;
      switch ((a.phase, b.phase)) {
        case (ObstaclePhase.pending, ObstaclePhase.active):
          _strike = (obstacle: o, at: now);
          _thaw = null;
          _cue(ObstacleCueKind.strike, o);
        case (ObstaclePhase.pending, ObstaclePhase.released):
          _cue(ObstacleCueKind.strike, o); // Shuffle
        case (ObstaclePhase.active, ObstaclePhase.released):
          _thaw = (obstacle: o, at: now);
          _cue(ObstacleCueKind.release, o);
        case (_, ObstaclePhase.cancelled):
          if (a.phase == ObstaclePhase.active) _thaw = (obstacle: o, at: now);
          if (a.isLive) _fade = (status: a, at: now);
          _cue(ObstacleCueKind.cancel, o);
        default:
          break;
      }
    }
    // Warning: the pill shown reaches n = 1, by stepping or by taking over
    // from a Countdown just released / Cancelled; not when its own strike
    // leaves it at 1 (the strike cue plays). A Level starting at n = 1
    // (k = 1) shows silently via [reset]: n starts there, never reaches it.
    final c = countdown;
    if (c != null && c.countdown == 1) {
      final i = next.indexOf(c);
      final was = i < prev.length ? prev[i] : null;
      final struck =
          was?.phase == ObstaclePhase.pending &&
          c.phase == ObstaclePhase.active;
      if (!struck && was?.countdown != 1) {
        _cue(ObstacleCueKind.warning, c.obstacle);
      }
    }
  }

  /// The Obstacle whose frost shows (active, or thawing) and its amount.
  ({Obstacle obstacle, double frost})? frozenAt(double now) {
    final c = countdown;
    if (c != null && c.phase == ObstaclePhase.active) {
      final s = _strike;
      final grow = s != null && identical(s.obstacle, c.obstacle)
          ? _ease(_clamp01((now - s.at) / ObstacleTiming.rime))
          : 1.0;
      return (obstacle: c.obstacle, frost: grow);
    }
    final t = _thaw;
    if (t != null && now < t.at + ObstacleTiming.drips) {
      return (
        obstacle: t.obstacle,
        frost: _left(t.at, ObstacleTiming.thaw, now),
      );
    }
    return null;
  }

  /// Flask [flask]'s frost at [now] (Frozen Flask; a frost flash on any
  /// Flask tapped while frozen).
  FrostLook flaskAt(int flask, double now) {
    var flash = 0.0;
    final tap = _tapFlashAt[flask];
    if (tap != null) flash = _left(tap, ObstacleTiming.tapFlash, now);
    var frost = 0.0;
    double? thaw;
    final f = frozenAt(now);
    if (f?.obstacle case FrozenFlask(flask: final target)
        when target == flask) {
      frost = f!.frost;
      final s = _strike;
      if (s != null && identical(s.obstacle, f.obstacle)) {
        final k = _left(s.at, ObstacleTiming.flash, now);
        if (k > flash) flash = k;
      }
      final t = _thaw;
      if (t != null && identical(t.obstacle, f.obstacle)) {
        thaw = _clamp01((now - t.at) / ObstacleTiming.drips);
      }
    }
    if (flash == 0 && frost == 0 && thaw == null) return FrostLook.none;
    return FrostLook(frost: frost, flash: flash, thaw: thaw);
  }

  /// The Frozen Color's frost at [now] (PRD v1.2 §5.4): its Color, the
  /// frost amount (grows at the strike, thaws at the release / Cancel) and
  /// the strike's white flash; null when no Color is frozen or thawing.
  ({int color, double frost, double flash})? colorFrostAt(double now) {
    final f = frozenAt(now);
    if (f?.obstacle case final FrozenColor o) {
      final s = _strike;
      final flash = s != null && identical(s.obstacle, o)
          ? _left(s.at, ObstacleTiming.flash, now)
          : 0.0;
      return (color: o.color, frost: f!.frost, flash: flash);
    }
    return null;
  }

  /// The pill of an Obstacle just Cancelled, fading out.
  FadingPill? fadingAt(double now) {
    final f = _fade;
    if (f == null) return null;
    final k = _left(f.at, ObstacleTiming.fade, now);
    return k > 0 ? FadingPill(f.status, k) : null;
  }

  void _cue(ObstacleCueKind kind, Obstacle o) =>
      onCue?.call(ObstacleCue(kind, o));
}

class _Pending {
  _Pending(this.statuses, this.slots, this.flasks, this.landsAt, this.settle);

  final List<ObstacleStatus> statuses;
  final List<int>? slots;

  /// From landing until the source is back home.
  final double settle;
  final Set<int> flasks;
  final double landsAt;
}

double _clamp01(double x) => x < 0 ? 0 : (x > 1 ? 1 : x);

/// 1 → 0 over [duration] from [start]; exactly 0 from its end on.
double _left(double start, double duration, double now) =>
    now >= start + duration ? 0 : 1 - _clamp01((now - start) / duration);

double _ease(double t) => 1 - (1 - t) * (1 - t) * (1 - t);
