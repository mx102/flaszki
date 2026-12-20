import 'package:flaszki_logic/flaszki_logic.dart';

/// What a tap did; the view turns it into lift / shake / Pour animation.
sealed class TapEffect {
  const TapEffect();
}

/// Flask [index] is now selected (lifts).
class Selected extends TapEffect {
  const Selected(this.index);
  final int index;
}

/// Selection cleared.
class Deselected extends TapEffect {
  const Deselected();
}

/// Pour made; [outcome] lists Layers moved and seals (cascade included).
class Poured extends TapEffect {
  const Poured(
    this.from,
    this.to,
    this.outcome, {
    required this.before,
    this.hiddenBefore = const {},
    this.sealed = const {},
  });
  final int from, to;
  final PourOutcome outcome;

  /// The board just before the Pour.
  final BoardState before;

  /// Hidden Layers just before the Pour (`Game.hidden`), by Flask.
  final Map<int, Set<int>> hiddenBefore;

  /// Flasks the Pour sealed → their Color, in seal order.
  final Map<int, int> sealed;

  /// Color of the poured Layers.
  int get color => before.flasks[from].layers.last;
}

/// Invalid tap: [target] shakes; selection moved to it if it is not empty.
class Rejected extends TapEffect {
  const Rejected(this.target);
  final int target;
}

/// Tap on something an active Obstacle freezes (PRD v1.2 §5.6): a frozen
/// Flask as source or target, or a source whose top is the frozen Color.
/// Nothing poured; selection cleared; frost flash on [flask], no shake.
class RejectedFrozen extends TapEffect {
  const RejectedFrozen(this.flask);
  final int flask;
}

/// Tap ignored (Level Solved, Flask not on the board, or an empty Flask with
/// nothing selected).
class Ignored extends TapEffect {
  const Ignored();
}

/// Tap-tap Pour input over a [Game] (PRD §4.2). Plain Dart.
/// Flask indices are the stable indices of [BoardState].
class PlayController {
  PlayController(this.game);

  final Game game;
  int? _selected;

  int? get selected => _selected;
  BoardState get state => game.state;
  bool get isSolved => game.state.isSolved;
  bool get canUndo => game.canUndo;
  bool get canRestart => game.canRestart;

  TapEffect tapFlask(int i) {
    if (isSolved || !state.isOnBoard(i)) return const Ignored();
    final sel = _selected;
    if (sel == null) {
      // Frozen, even empty: rejected as a source (PRD v1.2 §3.1).
      if (game.isSourceBlocked(i)) return RejectedFrozen(i);
      // Nothing to pour: not an invalid Pour target, so no shake (§4.2).
      if (state.flasks[i].isEmpty) return const Ignored();
      _selected = i;
      return Selected(i);
    }
    if (sel == i) {
      _selected = null;
      return const Deselected();
    }
    if (game.isTargetBlocked(i)) {
      _selected = null;
      return RejectedFrozen(i);
    }
    final before = state;
    final hiddenBefore = game.hidden;
    final outcome = game.pour(sel, i);
    if (outcome != null) {
      _selected = null;
      return Poured(
        sel,
        i,
        outcome,
        before: before,
        hiddenBefore: layersByFlask(hiddenBefore),
        sealed: {for (final s in outcome.sealed) s: state.flasks[s].layers[0]},
      );
    }
    _selected = state.flasks[i].isEmpty ? null : i;
    return Rejected(i);
  }

  /// Tap on empty board: deselects. Returns whether anything changed.
  bool tapEmpty() => _deselect();

  /// Back / Esc: deselects; false = not handled (system default applies).
  bool back() => _deselect();

  /// Undo the last Pour; false if there is none.
  bool undo() {
    _selected = null;
    if (!game.canUndo) return false;
    game.undo();
    return true;
  }

  void restart() {
    _selected = null;
    game.restart();
  }

  bool _deselect() {
    if (_selected == null) return false;
    _selected = null;
    return true;
  }
}
