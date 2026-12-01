import 'board_state.dart';
import 'level.dart';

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
  Game(this.level) : _state = BoardState.initial(level);

  /// Restores from [toJson] output by replaying the Pour log; revealed =
  /// stored `revealed` ∪ what the replay reveals. Throws [FormatException]
  /// on bad shape, bad snapshot, an illegal Pour or a `revealed` entry not
  /// in `Level.hidden`.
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

  /// Applies and logs a Pour; returns null (nothing logged) if illegal.
  PourOutcome? pour(int from, int to) {
    if (!_state.canPour(from, to)) return null;
    final r = _state.pour(from, to);
    _pours.add(Pour(from, to));
    final now = <LayerPosition>[];
    void reveal(LayerPosition at) {
      if (level.hidden.contains(at) && _revealed.add(at)) now.add(at);
    }

    // Moved in the Pour: the run keeps its order, Layer `left + i` of the
    // source lands in slot `base + i` of the target. Unrevealed Layers never
    // moved, so current and snapshot positions agree.
    final left = r.state.flasks[from].layers.length;
    final base = _state.flasks[to].layers.length;
    for (var i = 0; i < r.layersMoved; i++) {
      if (level.hidden.contains((from, left + i)) &&
          _revealed.add((from, left + i))) {
        now.add((to, base + i));
      }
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
    now.sort(_compare);
    _lastRevealed = List.unmodifiable(now);
    _state = r.state;
    return r;
  }

  /// Drops the last Pour and replays the log (reverts its seals). Revealed
  /// Layers stay revealed.
  void undo() {
    if (_pours.isEmpty) return;
    _pours.removeLast();
    _state = _replay(level, _pours);
    _lastRevealed = const [];
  }

  /// Back to the initial state; clears the log (and so Undo history) and
  /// hides every Hidden Layer again.
  void restart() {
    _pours.clear();
    _revealed.clear();
    _lastRevealed = const [];
    _state = BoardState.initial(level);
  }

  static int _compare(LayerPosition a, LayerPosition b) =>
      a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2;

  static BoardState _replay(Level level, Iterable<Pour> pours) {
    var s = BoardState.initial(level);
    for (final p in pours) {
      s = s.pour(p.from, p.to).state;
    }
    return s;
  }
}
