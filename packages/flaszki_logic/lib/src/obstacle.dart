import 'board_state.dart';
import 'level.dart';

/// Kind of an Obstacle (PRD v1.2 §3); its [name] is the JSON `kind` tag
/// (§8).
enum ObstacleKind { frozenFlask, frozenColor, shuffle }

/// An Obstacle of a Level (PRD v1.2 §2–3): strikes right after Pour #[k],
/// stays active during Pours k+1 … k+[duration], and is released right after
/// Pour #k+duration lands. Immutable; its runtime state is derived by `Game`
/// from the Pour log.
///
/// Per-kind rules plug in through [blocksSource], [blocksTarget] and
/// [isGone]; `Game` applies them generically.
sealed class Obstacle {
  const Obstacle({required this.k});

  /// Parses the tagged shape of PRD v1.2 §8 against [flasks] (range checks).
  /// Throws [FormatException] on an unknown kind, k < 1, d < 1, a Flask
  /// index out of range, a Color not in the Level or a bad cycle.
  factory Obstacle.fromJson(Object? json, List<Flask> flasks) {
    if (json is! Map) throw FormatException('Obstacle: not a map $json');
    final k = _int(json['k'], min: 1);
    int flask(Object? f) {
      final i = _int(f, min: 0);
      if (i >= flasks.length) throw FormatException('Obstacle: bad Flask $f');
      return i;
    }

    switch (ObstacleKind.values.asNameMap()[json['kind']]) {
      case ObstacleKind.frozenFlask:
        return FrozenFlask(
          k: k,
          d: _int(json['d'], min: 1),
          flask: flask(json['flask']),
        );
      case ObstacleKind.frozenColor:
        final color = _int(json['color'], min: 0);
        if (!flasks.any((f) => f.layers.contains(color))) {
          throw FormatException('Obstacle: Color $color not in the Level');
        }
        return FrozenColor(k: k, d: _int(json['d'], min: 1), color: color);
      case ObstacleKind.shuffle:
        final cycle = json['cycle'];
        if (cycle is! List || cycle.length < 2) {
          throw FormatException('Obstacle: bad cycle $cycle');
        }
        final parsed = [for (final f in cycle) flask(f)];
        if (parsed.toSet().length != parsed.length) {
          throw FormatException('Obstacle: duplicate in cycle $cycle');
        }
        return Shuffle(k: k, cycle: parsed);
      case null:
        throw FormatException('Obstacle: unknown kind ${json['kind']}');
    }
  }

  /// The Pour after which it strikes (1-based Pour count).
  final int k;

  /// Pours it stays active for after the strike (0: released at the strike).
  int get duration;

  /// Its kind; `kind.name` is the JSON tag.
  ObstacleKind get kind;

  /// While active: whether Flask [from] may not be poured out of.
  bool blocksSource(BoardState state, int from) => false;

  /// While active: whether Flask [to] may not be poured into.
  bool blocksTarget(BoardState state, int to) => false;

  /// Whether its target has left the board for good in [state] (→ Cancelled
  /// if that happens before the release, PRD v1.2 §2.5).
  bool isGone(BoardState state) => false;

  Map<String, Object?> toJson();

  static int _int(Object? v, {required int min}) {
    if (v is int && v >= min) return v;
    throw FormatException('Obstacle: bad value $v');
  }
}

/// A Frozen kind (Frozen Flask, Frozen Color): active for [d] Pours after
/// its strike.
sealed class FrozenObstacle extends Obstacle {
  const FrozenObstacle({required super.k, required this.d});

  final int d;

  @override
  int get duration => d;
}

/// Frozen Flask (PRD v1.2 §3.1): no Pour in or out of [flask] while active.
/// Gone once [flask] is sealed; an emptied Flask stays frozen.
final class FrozenFlask extends FrozenObstacle {
  const FrozenFlask({required super.k, required super.d, required this.flask});

  /// Target, by index in the Level's starting Flasks (its identity).
  final int flask;

  @override
  ObstacleKind get kind => ObstacleKind.frozenFlask;

  @override
  bool blocksSource(BoardState state, int from) => from == flask;

  @override
  bool blocksTarget(BoardState state, int to) => to == flask;

  @override
  bool isGone(BoardState state) => state.sealed.contains(flask);

  @override
  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'k': k,
    'd': d,
    'flask': flask,
  };

  @override
  bool operator ==(Object other) =>
      other is FrozenFlask &&
      other.k == k &&
      other.d == d &&
      other.flask == flask;

  @override
  int get hashCode => Object.hash(kind, k, d, flask);

  @override
  String toString() => 'FrozenFlask(k: $k, d: $d, flask: $flask)';
}

/// Frozen Color (PRD v1.2 §3.2): no Pour may move a Layer of [color] while
/// active. Gone once no Layer of [color] is left on the board (Hidden Layers
/// included); a seal still happens.
final class FrozenColor extends FrozenObstacle {
  const FrozenColor({required super.k, required super.d, required this.color});

  final int color;

  @override
  ObstacleKind get kind => ObstacleKind.frozenColor;

  /// A Pour moves the source's top Layers; a buried [color] restricts
  /// nothing. Pouring onto a frozen top needs a source of that Color, so
  /// the target needs no rule of its own.
  @override
  bool blocksSource(BoardState state, int from) =>
      state.flasks[from].topColor == color;

  /// Sealed Flasks keep their content but are off the board; Hidden Layers
  /// hold their true Color in [state].
  @override
  bool isGone(BoardState state) => !Iterable.generate(state.flasks.length)
      .any((i) => state.isOnBoard(i) && state.flasks[i].layers.contains(color));

  @override
  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'k': k,
    'd': d,
    'color': color,
  };

  @override
  bool operator ==(Object other) =>
      other is FrozenColor &&
      other.k == k &&
      other.d == d &&
      other.color == color;

  @override
  int get hashCode => Object.hash(kind, k, d, color);

  @override
  String toString() => 'FrozenColor(k: $k, d: $d, color: $color)';
}

/// Shuffle (PRD v1.2 §3.3): no active span, released at its strike, when
/// each survivor of [cycle] takes the slot of the next one (`Game.slots`).
/// Gone once fewer than 2 survivors are left.
final class Shuffle extends Obstacle {
  Shuffle({required super.k, required Iterable<int> cycle})
    : cycle = List.unmodifiable(cycle);

  /// Ordered starting-Flask indices that swap slots at the strike.
  final List<int> cycle;

  @override
  int get duration => 0;

  @override
  ObstacleKind get kind => ObstacleKind.shuffle;

  /// Flasks of [cycle] not sealed in [state], in cycle order.
  List<int> survivors(BoardState state) => [
    for (final f in cycle)
      if (!state.sealed.contains(f)) f,
  ];

  @override
  bool isGone(BoardState state) => survivors(state).length < 2;

  @override
  Map<String, Object?> toJson() => {'kind': kind.name, 'k': k, 'cycle': cycle};

  @override
  bool operator ==(Object other) =>
      other is Shuffle && other.k == k && listEquals(other.cycle, cycle);

  @override
  int get hashCode => Object.hash(kind, k, Object.hashAll(cycle));

  @override
  String toString() => 'Shuffle(k: $k, cycle: $cycle)';
}

/// Schedule checks across a Level's Obstacles (PRD v1.2 §8): a single kind,
/// in strike order, spans not overlapping (k₂ > k₁ + D₁). Throws
/// [FormatException].
void validateObstacleSchedule(List<Obstacle> obstacles) {
  for (var i = 1; i < obstacles.length; i++) {
    final a = obstacles[i - 1];
    final b = obstacles[i];
    if (a.kind != b.kind) {
      throw const FormatException('Obstacles: more than one kind');
    }
    if (b.k <= a.k + a.duration) {
      throw const FormatException('Obstacles: overlapping active spans');
    }
  }
}

/// Where an Obstacle stands at a Pour count (PRD v1.2 §2).
enum ObstaclePhase {
  /// Before its strike; the Countdown counts Pours to the strike.
  pending,

  /// Struck and restricting; the Countdown counts Pours to the release.
  active,

  /// Past its active span (a Shuffle at its strike).
  released,

  /// Its target left the board for good before the release (§2.5).
  cancelled,
}

/// An Obstacle's runtime state, derived by `Game` from the Level and the
/// Pour log.
class ObstacleStatus {
  const ObstacleStatus(this.obstacle, this.phase, this.countdown);

  /// Derives the state of [obstacle] after [pourCount] Pours, given the
  /// Pour count at which its target went for good ([goneAt], null if not).
  factory ObstacleStatus.at(Obstacle obstacle, int pourCount, int? goneAt) {
    final release = obstacle.k + obstacle.duration;
    if (goneAt != null && goneAt <= pourCount && goneAt <= release) {
      return ObstacleStatus(obstacle, ObstaclePhase.cancelled, null);
    }
    if (pourCount < obstacle.k) {
      return ObstacleStatus(
        obstacle,
        ObstaclePhase.pending,
        obstacle.k - pourCount,
      );
    }
    if (pourCount < release) {
      return ObstacleStatus(
        obstacle,
        ObstaclePhase.active,
        release - pourCount,
      );
    }
    return ObstacleStatus(obstacle, ObstaclePhase.released, null);
  }

  final Obstacle obstacle;
  final ObstaclePhase phase;

  /// Countdown n: Pours left to the strike (pending) or the release
  /// (active); null once released or Cancelled.
  final int? countdown;

  /// Not yet released or Cancelled.
  bool get isLive =>
      phase == ObstaclePhase.pending || phase == ObstaclePhase.active;

  @override
  String toString() => 'ObstacleStatus($obstacle, $phase, $countdown)';
}
