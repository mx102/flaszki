/// Difficulty curve (ADR 0004): a hand-written table that depends only on the
/// Level number. Part of the versioned generator algorithm: any change bumps
/// `generatorVersion`.
library;

import 'level.dart' show flaskCapacity;
import 'obstacle.dart' show ObstacleKind;

/// Shape of a Level before the deal.
class LevelParams {
  const LevelParams(
    this.colorCount,
    this.flasksPerColor, {
    this.emptyFlasks = 2,
  });

  /// Distinct Colors, `≤ maxColors`; Color ids `0..colorCount-1`.
  final int colorCount;

  /// Full Flasks per Color (same for every Color).
  final int flasksPerColor;

  /// Empty Flasks (2; 3 only via the generator's fallback).
  final int emptyFlasks;

  /// Flask capacity in Layers.
  int get capacity => flaskCapacity;

  /// Total Flasks on the board.
  int get flaskCount => colorCount * flasksPerColor + emptyFlasks;

  @override
  bool operator ==(Object other) =>
      other is LevelParams &&
      other.colorCount == colorCount &&
      other.flasksPerColor == flasksPerColor &&
      other.emptyFlasks == emptyFlasks;

  @override
  int get hashCode => Object.hash(colorCount, flasksPerColor, emptyFlasks);

  @override
  String toString() =>
      'LevelParams($colorCount×$flasksPerColor, $emptyFlasks empty)';
}

/// Endless-play cycle from Level 41, indexed by `(N − 41) mod 6`.
const List<LevelParams> _endless = [
  LevelParams(12, 1),
  LevelParams(10, 1),
  LevelParams(7, 2),
  LevelParams(11, 1),
  LevelParams(12, 1),
  LevelParams(6, 2),
];

const LevelParams _lateBreather = LevelParams(8, 1);

/// Ramp Levels 1–40 (×1): 3 Colors L1–3, then +1 every 4 Levels, capped at 12.
LevelParams _ramp(int n) {
  final colors = n <= 3 ? 3 : 4 + (n - 4) ~/ 4;
  return LevelParams(colors < 12 ? colors : 12, 1);
}

/// [LevelParams] for Level [n] (1-based).
LevelParams curve(int n) {
  if (n < 1) throw ArgumentError.value(n, 'n', 'Level numbers start at 1');
  final breather = n % 5 == 0;
  if (n <= 40) return _ramp(breather ? (n - 8 > 1 ? n - 8 : 1) : n);
  if (breather) return _lateBreather;
  return _endless[(n - 41) % 6];
}

/// Largest Hidden Layer count per Level (from Level 210).
const int maxHiddenLayers = 12;

/// Number of Hidden Layers in Level [n] (PRD v1.1 §3.1, ADR 0002 amendment):
/// 0 below Level 100, then +1 every 10 Levels up to [maxHiddenLayers];
/// Breathers (`n % 5 == 0`) get half, rounded up. Depends only on [n], not
/// on [curve]. Part of the versioned hidden pass: any change bumps
/// `hiddenLayerVersion`, not `generatorVersion`.
int hiddenLayers(int n) {
  if (n < 100) return 0;
  final steps = 1 + (n - 100) ~/ 10;
  final base = steps < maxHiddenLayers ? steps : maxHiddenLayers;
  return n % 5 == 0 ? (base + 1) ~/ 2 : base;
}

/// One Obstacle planned by [obstacles] before the Obstacle pass draws its
/// target and strike Pour k.
class ObstaclePlan {
  const ObstaclePlan(this.kind, this.durationOrCycle, this.lo, this.hi);

  final ObstacleKind kind;

  /// Duration D (Frozen kinds) or cycle length m (Shuffle).
  final int durationOrCycle;

  /// Strike window as percent of the deal's `B − C` (integer, so the pass
  /// computes it exactly on every platform).
  final int lo, hi;

  @override
  String toString() => 'ObstaclePlan($kind, $durationOrCycle, $lo%..$hi%)';
}

/// First Level with Obstacles.
const int firstObstacleLevel = 250;

/// The Obstacles of Level [n] (PRD v1.2 §4.1, ADR 0004 amendment): none
/// below Level 250 or on Breathers; else one kind per 10-Level block
/// (Frozen Flask → Frozen Color → Shuffle), tier `t = (n − 250) ~/ 30`,
/// `D = min(6, 2 + t)`, `m = min(Flask count, 3 + 2t)`, and 2 Obstacles
/// when `t ≥ 2` and `n % 10` is in 6..9. Depends only on [n]. Part of the
/// versioned Obstacle pass: any change bumps `obstacleVersion`.
List<ObstaclePlan> obstacles(int n) {
  if (n < firstObstacleLevel || n % 5 == 0) return const [];
  final kind = ObstacleKind.values[((n - firstObstacleLevel) ~/ 10) % 3];
  final t = (n - firstObstacleLevel) ~/ 30;
  final int size;
  if (kind == ObstacleKind.shuffle) {
    final flasks = curve(n).flaskCount;
    size = 3 + 2 * t < flasks ? 3 + 2 * t : flasks;
  } else {
    size = 2 + t < 6 ? 2 + t : 6;
  }
  if (t >= 2 && n % 10 >= 6) {
    return [ObstaclePlan(kind, size, 10, 35), ObstaclePlan(kind, size, 55, 85)];
  }
  return [ObstaclePlan(kind, size, 20, 60)];
}
