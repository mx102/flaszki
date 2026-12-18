import 'board_state.dart';
import 'level.dart';
import 'obstacle.dart';

/// One Pour in the log: stable Flask indices (positions in the Level).
class Pour {
  const Pour(this.from, this.to);

  final int from;
  final int to;

  @override
  bool operator ==(Object other) =>
      other is Pour && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'Pour($from → $to)';
}

/// A Level in play: initial snapshot + Pour log (PRD §2, §7, ADR 0005).
/// Current [state] is the snapshot with the log replayed.
class Game {
  Game(this.level)
    : _state = BoardState.initial(level),
      _goneAt = List.filled(level.obstacles.length, null),
      _shuffled = List.filled(level.obstacles.length, null);

  /// Restores from [toJson] output by replaying the Pour log; revealed =
  /// stored `revealed` ∪ what the replay reveals. Throws [FormatException]
  /// on bad shape, bad snapshot, an illegal Pour (Obstacles included) or a
  /// `revealed` entry not in `Level.hidden`.
  factory Game.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Game: not a map');
    final pours = json['pours'];
    if (pours is! List) throw const FormatException('Game: missing pours');
    final revealed = json['revealed'] ?? const [];
    if (revealed is! List) throw const FormatException('Game: bad revealed');
    final g = Game(Level.fromJson(json['snapshot']));
    for (final r in revealed) {
      final pos = switch (r) {
        [final int f, final int l] => (f, l),
        _ => null,
      };
      if (pos == null || !g.level.hidden.contains(pos)) {
        throw FormatException('Game: bad revealed $r');
      }
      g._revealed.add(pos);
    }
    for (final p in pours) {
      if (p is! List || p.length != 2 || p[0] is! int || p[1] is! int) {
        throw FormatException('Game: bad Pour $p');
      }
      if (g.pour(p[0] as int, p[1] as int) == null) {
        throw FormatException('Game: illegal Pour $p');
      }
    }
    g._lastRevealed = const [];
    return g;
  }

  /// `{snapshot: Level.toJson(), pours: [[from, to], ...],
  /// revealed?: [[flask, layer], ...]}`; `revealed` only when non-empty, so
  /// the payload of Levels 1–99 is unchanged (ADR 0005).
  Map<String, Object?> toJson() => {
    'snapshot': level.toJson(),
    'pours': [
      for (final p in _pours) [p.from, p.to],
    ],
    if (_revealed.isNotEmpty)
      'revealed': [
        for (final (f, l) in revealed) [f, l],
      ],
  };

  /// Initial snapshot (Flasks + Goal Queue).
  final Level level;

  final List<Pour> _pours = [];
  BoardState _state;

  BoardState get state => _state;

  /// Pours made so far, oldest first. Unmodifiable view.
  List<Pour> get pours => List.unmodifiable(_pours);

  bool get canUndo => _pours.isNotEmpty;

  /// Not at the initial state: a Pour made or a Hidden Layer revealed
  /// (Undo keeps revealed Layers, PRD §4.6).
  bool get canRestart => canUndo || _revealed.isNotEmpty;

  final Set<LayerPosition> _revealed = {};
  List<LayerPosition> _lastRevealed = const [];

  /// Hidden Layers still hidden, sorted. A Hidden Layer never moves before
  /// it is revealed, so these are also its positions on the current board.
  List<LayerPosition> get hidden =>
      List.unmodifiable(level.hidden.where((p) => !_revealed.contains(p)));

  /// Revealed Hidden Layers as positions in the initial snapshot, sorted;
  /// always a subset of `level.hidden` (PRD v1.1 §6).
  List<LayerPosition> get revealed =>
      List.unmodifiable(level.hidden.where(_revealed.contains));

  /// Layers revealed by the last [pour], as positions on the current board
  /// ([state]), bottom → top. Empty after [undo], [restart] or a Pour that
  /// revealed nothing.
  List<LayerPosition> get lastRevealed => _lastRevealed;

  /// Per Obstacle of the Level: the Pour count at which its target went for
  /// good, or null. A pure function of the log (trimmed on Undo).
  final List<int?> _goneAt;

  /// Per Obstacle of the Level: the survivors of a Shuffle that struck, in
  /// cycle order, or null. A pure function of the log (trimmed on Undo).
  final List<List<int>?> _shuffled;

  /// Board slot → Flask (index in the Level's starting Flasks). Starts in
  /// the starting order; each Shuffle that struck moves its survivors one
  /// step along its cycle (PRD v1.2 §3.3).
  List<int> get slots {
    final at = List.generate(level.flasks.length, (i) => i); // Flask → slot
    for (final s in _shuffled) {
      if (s == null) continue;
      final from = [for (final f in s) at[f]];
      for (var i = 0; i < s.length; i++) {
        at[s[i]] = from[(i + 1) % s.length];
      }
    }
    final out = List.filled(at.length, 0);
    for (var f = 0; f < at.length; f++) {
      out[at[f]] = f;
    }
    return List.unmodifiable(out);
  }

  /// Board slot of Flask [flask].
  int slotOf(int flask) => slots.indexOf(flask);

  /// State of every Obstacle of the Level, in schedule order.
  List<ObstacleStatus> get obstacles => [
    for (var i = 0; i < level.obstacles.length; i++)
      ObstacleStatus.at(level.obstacles[i], _pours.length, _goneAt[i]),
  ];

  /// The Obstacle whose Countdown shows: the first one not yet released or
  /// Cancelled (PRD v1.2 §2.8). Null when none is left.
  ObstacleStatus? get currentObstacle {
    for (final s in obstacles) {
      if (s.isLive) return s;
    }
    return null;
  }

  Iterable<Obstacle> get _active => [
    for (final s in obstacles)
      if (s.phase == ObstaclePhase.active) s.obstacle,
  ];

  /// Whether an active Obstacle forbids pouring out of Flask [flask].
  bool isSourceBlocked(int flask) =>
      _active.any((o) => o.blocksSource(_state, flask));

  /// Whether an active Obstacle forbids pouring into Flask [flask].
  bool isTargetBlocked(int flask) =>
      _active.any((o) => o.blocksTarget(_state, flask));

  /// Applies and logs a Pour; returns null (nothing logged) if illegal or
  /// blocked by an active Obstacle.
  PourOutcome? pour(int from, int to) {
    if (!_state.canPour(from, to) ||
        isSourceBlocked(from) ||
        isTargetBlocked(to)) {
      return null;
    }
    final r = _state.pour(from, to);
    _pours.add(Pour(from, to));
    for (var i = 0; i < _goneAt.length; i++) {
      if (_goneAt[i] == null && level.obstacles[i].isGone(r.state)) {
        _goneAt[i] = _pours.length;
      }
      if (level.obstacles[i] case final Shuffle o
          when o.k == _pours.length && _goneAt[i] == null) {
        _shuffled[i] = o.survivors(r.state);
      }
    }
    final now = <LayerPosition>[];
    // Unrevealed Layers never moved, so their current and snapshot
    // positions agree; [shown] is where a revealed one sits after the Pour.
    void reveal(LayerPosition at, [LayerPosition? shown]) {
      if (level.hidden.contains(at) && _revealed.add(at)) now.add(shown ?? at);
    }

    // Moved in the Pour: the run keeps its order, Layer `left + i` of the
    // source lands in Layer `base + i` of the target.
    final left = r.state.flasks[from].layers.length;
    final base = _state.flasks[to].layers.length;
    for (var i = 0; i < r.layersMoved; i++) {
      reveal((from, left + i), (to, base + i));
    }
    // Became the top Layer.
    reveal((from, left - 1));
    // Target became a Completed Flask: all its Layers show (the source only
    // loses Layers, so it can't become Completed).
    if (r.state.flasks[to].isCompleted) {
      for (var i = 0; i < base; i++) {
        reveal((to, i));
      }
    }
    now.sort(compareLayerPositions);
    _lastRevealed = List.unmodifiable(now);
    _state = r.state;
    return r;
  }

  /// Drops the last Pour and replays the log (reverts its seals). Revealed
  /// Layers stay revealed.
  void undo() {
    if (_pours.isEmpty) return;
    _pours.removeLast();
    for (var i = 0; i < _goneAt.length; i++) {
      if ((_goneAt[i] ?? 0) > _pours.length) _goneAt[i] = null;
      if (level.obstacles[i].k > _pours.length) _shuffled[i] = null;
    }
    _state = _replay(level, _pours);
    _lastRevealed = const [];
  }

  /// Back to the initial state; clears the log (and so Undo history) and
  /// hides every Hidden Layer again.
  void restart() {
    _pours.clear();
    _goneAt.fillRange(0, _goneAt.length, null);
    _shuffled.fillRange(0, _shuffled.length, null);
    _revealed.clear();
    _lastRevealed = const [];
    _state = BoardState.initial(level);
  }

  static BoardState _replay(Level level, Iterable<Pour> pours) {
    var s = BoardState.initial(level);
    for (final p in pours) {
      s = s.pour(p.from, p.to).state;
    }
    return s;
  }
}
