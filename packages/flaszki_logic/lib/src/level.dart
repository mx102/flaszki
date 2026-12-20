import 'obstacle.dart';

/// Number of distinct Colors in the game; Color ids are `0..maxColors-1`.
const int maxColors = 12;

/// Uniform Flask capacity in Layers (PRD §2).
const int flaskCapacity = 4;

/// A Flask: its Layers as Color ids, bottom → top. Immutable.
class Flask {
  Flask(Iterable<int> layers) : layers = List.unmodifiable(layers);

  final List<int> layers;

  bool get isEmpty => layers.isEmpty;
  bool get isFull => layers.length >= flaskCapacity;
  int get freeSpace => flaskCapacity - layers.length;

  /// Color of the top Layer; null when empty.
  int? get topColor => layers.isEmpty ? null : layers.last;

  /// Number of contiguous same-Color Layers at the top.
  int get topRun {
    if (layers.isEmpty) return 0;
    var n = 1;
    while (n < layers.length && layers[layers.length - 1 - n] == layers.last) {
      n++;
    }
    return n;
  }

  /// Completed Flask: full and single-Color.
  bool get isCompleted => isFull && topRun == layers.length;

  @override
  bool operator ==(Object other) =>
      other is Flask && listEquals(other.layers, layers);

  @override
  int get hashCode => Object.hashAll(layers);

  @override
  String toString() => 'Flask$layers';
}

/// A Layer's position in a Level's initial snapshot: Flask index, then Layer
/// index (0 = bottom).
typedef LayerPosition = (int flask, int layer);

/// Orders Layer positions by Flask, then Layer (bottom first).
int compareLayerPositions(LayerPosition a, LayerPosition b) =>
    a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2;

/// Layer indices of [positions], grouped by Flask.
Map<int, Set<int>> layersByFlask(Iterable<LayerPosition> positions) {
  final out = <int, Set<int>>{};
  for (final (f, j) in positions) {
    (out[f] ??= {}).add(j);
  }
  return out;
}

/// A Level: initial Flasks plus Goal Queue (head first), plus the positions
/// of its Hidden Layers (PRD v1.1 §3.3) and its Obstacles (PRD v1.2).
/// Immutable.
class Level {
  Level({
    required Iterable<Flask> flasks,
    required Iterable<int> goalQueue,
    Iterable<LayerPosition> hidden = const [],
    Iterable<Obstacle> obstacles = const [],
  }) : flasks = List.unmodifiable(flasks),
       goalQueue = List.unmodifiable(goalQueue),
       hidden = List.unmodifiable(hidden.toList()..sort(compareLayerPositions)),
       obstacles = List.unmodifiable(obstacles);

  /// Parses `{flasks: [[int]], goalQueue: [int], hidden?: [[int, int]],
  /// obstacles?: [{kind, ...}]}`. Throws [FormatException] on bad shape,
  /// Color ids outside 0–11, Flasks over capacity, a hidden position that is
  /// duplicated or not a non-top Layer, or a corrupt Obstacle schedule
  /// (PRD v1.2 §8).
  factory Level.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Level: not a map');
    final flasks = json['flasks'];
    final queue = json['goalQueue'];
    if (flasks is! List || queue is! List) {
      throw const FormatException('Level: missing flasks/goalQueue');
    }
    final parsed = [
      for (final f in flasks)
        if (f is List && f.length <= flaskCapacity)
          Flask(f.map(_color))
        else
          throw FormatException('Level: bad Flask $f'),
    ];
    final hidden = json['hidden'] ?? const [];
    if (hidden is! List) throw const FormatException('Level: bad hidden');
    final positions = <LayerPosition>[];
    for (final h in hidden) {
      final pos = _position(h, parsed);
      if (positions.contains(pos)) {
        throw FormatException('Level: duplicate hidden $h');
      }
      positions.add(pos);
    }
    final obstacles = json['obstacles'] ?? const [];
    if (obstacles is! List) throw const FormatException('Level: bad obstacles');
    final schedule = [for (final o in obstacles) Obstacle.fromJson(o, parsed)];
    validateObstacleSchedule(schedule);
    return Level(
      flasks: parsed,
      goalQueue: queue.map(_color),
      hidden: positions,
      obstacles: schedule,
    );
  }

  final List<Flask> flasks;
  final List<int> goalQueue;

  /// Hidden Layers in the initial snapshot, sorted by (Flask, Layer). Empty
  /// below Level 100.
  final List<LayerPosition> hidden;

  /// Obstacle schedule in strike order. Empty below Level 250 and on
  /// Breathers.
  final List<Obstacle> obstacles;

  /// `hidden` and `obstacles` are written only when non-empty, so JSON of
  /// Levels without them is byte-identical to v1.0 / v1.1.
  Map<String, Object?> toJson() => {
    'flasks': [for (final f in flasks) f.layers],
    'goalQueue': goalQueue,
    if (hidden.isNotEmpty)
      'hidden': [
        for (final (f, l) in hidden) [f, l],
      ],
    if (obstacles.isNotEmpty)
      'obstacles': [for (final o in obstacles) o.toJson()],
  };

  /// A non-top Layer of a Flask in [flasks].
  static LayerPosition _position(Object? h, List<Flask> flasks) {
    if (h is List && h.length == 2) {
      final [f, l] = h;
      if (f is int &&
          l is int &&
          f >= 0 &&
          f < flasks.length &&
          l >= 0 &&
          l < flasks[f].layers.length - 1) {
        return (f, l);
      }
    }
    throw FormatException('Level: bad hidden $h');
  }

  static int _color(Object? c) {
    if (c is int && c >= 0 && c < maxColors) return c;
    throw FormatException('Level: bad Color id $c');
  }

  @override
  bool operator ==(Object other) =>
      other is Level &&
      listEquals(other.flasks, flasks) &&
      listEquals(other.goalQueue, goalQueue) &&
      listEquals(other.hidden, hidden) &&
      listEquals(other.obstacles, obstacles);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(flasks),
    Object.hashAll(goalQueue),
    Object.hashAll(hidden),
    Object.hashAll(obstacles),
  );
}

/// Element-wise list equality.
bool listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
