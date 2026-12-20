import 'dart:async';

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/game_audio.dart';
import '../l10n.dart';
import '../play/board_layout.dart';
import '../play/dead_end_checker.dart';
import '../play/goal_queue_view.dart';
import '../play/level_sequencer.dart';
import '../play/play_controller.dart';
import 'anim/juice.dart';
import 'anim/obstacle_fx.dart';
import 'board_view.dart';
import 'bottom_bar.dart';
import 'dead_end_banner.dart';
import 'frozen_color_chip.dart';
import 'goal_queue_strip.dart';
import '../intro.dart';
import 'intro_banner.dart';
import 'restart_popup.dart';
import 'style/style_a.dart';

/// Solved overlay auto-advance delay (PRD §4.5).
const solvedAutoAdvance = Duration(seconds: 2);

/// Board padding around the grid.
const double boardPadding = 8;

/// The Level screen (PRD §4): Goal Queue strip, board, bottom bar, Solved
/// overlay. Opens straight into Level [startLevel].
///
/// Seams: [onLevelStarted]/[onGameChanged]/[onSolved] for save (#24), audio and
/// Dead End (#25); [onOpenSettings] for the Settings sheet (#28);
/// [onJuice] for per-event animation cues (audio #29).
class LevelScreen extends StatefulWidget {
  const LevelScreen({
    super.key,
    required this.levelSource,
    this.startLevel = 1,
    this.initialGame,
    this.onLevelStarted,
    this.onGameChanged,
    this.onSolved,
    this.onOpenSettings,
    this.deadEndRunner,
    this.audio,
    this.onJuice,
    this.introsSeen = const {},
    this.onIntroDismissed,
    this.smokeDrift = false,
    this.warningPulse = false,
  });

  final LevelSource levelSource;
  final int startLevel;

  /// Saved Level [startLevel] in progress (#24); else it is generated.
  final Game? initialGame;

  /// Level N is in play with this [Game] (fresh, or restored later by #24).
  final void Function(int levelNumber, Game game)? onLevelStarted;

  /// Called after every tap effect that changed the Game (Pour, Undo,
  /// Restart).
  final void Function(Game game)? onGameChanged;
  final void Function(int levelNumber)? onSolved;
  final VoidCallback? onOpenSettings;

  /// Dead End check (#25); default [checkDeadEndOffThread].
  final DeadEndRunner? deadEndRunner;

  /// Sound effects (#29); `null` = silent.
  final GameAudio? audio;

  /// Pour / seal juice moments (pour start / stream / end, seal, orb pop,
  /// reverse reflow) as they play; see [JuiceCueKind].
  final void Function(JuiceCue cue)? onJuice;

  /// First-time explanations already dismissed; any other shows at the
  /// start of a Level carrying what it explains (Hidden Layers: PRD v1.1
  /// §4.4; an Obstacle kind: PRD v1.2 §5.9). One at a time: an Obstacle's
  /// wins over Hidden Layers'.
  final Set<Intro> introsSeen;

  /// [Intro] was dismissed: by OK; Hidden Layers' by the first Pour; an
  /// Obstacle's by the first Pour after its strike or by its Cancel.
  final void Function(Intro intro)? onIntroDismissed;

  /// Hidden Layer smoke drifts softly (PRD v1.1 §4.1) while any remain,
  /// unless the platform asks to reduce animations. Off = still smoke and
  /// no idle frames (tests).
  final bool smokeDrift;

  /// The Countdown pill pulses at n = 1 (PRD v1.2 §5.2), unless the
  /// platform asks to reduce animations (then a steady glow). Off = steady
  /// glow and no idle frames (tests).
  final bool warningPulse;

  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen>
    with TickerProviderStateMixin {
  late final LevelSequencer _seq = LevelSequencer(
    widget.levelSource,
    startLevel: widget.startLevel,
  );
  PlayController? _play;
  int _levelNumber = 0;
  int _flaskCount = 0;

  final Map<int, int> _shakes = {};
  Timer? _solvedTimer;

  /// Solved overlay goes to the app's Overlay so it covers the whole window,
  /// not just the portrait column and SafeArea (#59).
  final _solvedPortal = OverlayPortalController()..show();
  bool _advancing = false;
  bool _built = false;
  late final Set<Intro> _introsSeen = {...widget.introsSeen};

  /// The first-time explanation showing, if any.
  Intro? _intro;

  // Juice (#27): a view layer; the Game is already updated on tap.
  late final Juice _juice = Juice(
    onCue: (c) {
      widget.audio?.cue(c);
      widget.onJuice?.call(c);
    },
  );
  // Obstacles (PRD v1.2 §5): Countdown, strike / release, frost.
  late final ObstacleFx _obstacles = ObstacleFx(
    onCue: (c) => widget.audio?.obstacle(c),
  );
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<double> _smokeClock = ValueNotifier(0);
  double _driftBase = 0;
  late final Ticker _driftTicker = createTicker(
    (e) => _smokeClock.value = _driftBase + e.inMicroseconds / 1e6,
  );
  double _now = 0, _base = 0;
  Duration _reflow = reflowDuration;
  final GlobalKey _orbKey = GlobalKey(), _boardKey = GlobalKey();
  late final DeadEndChecker _deadEnd = DeadEndChecker(
    run: widget.deadEndRunner,
    revealDelay: reflowDuration,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  @override
  void initState() {
    super.initState();
    final restored = widget.initialGame;
    if (restored == null) {
      _seq.start().then(_begin);
    } else {
      _seq.resume();
      _beginGame(restored);
    }
  }

  @override
  void dispose() {
    _solvedTimer?.cancel();
    _deadEnd.dispose();
    _ticker.dispose();
    _driftTicker.dispose();
    _smokeClock.dispose();
    super.dispose();
  }

  void _update(VoidCallback f) => _built ? setState(f) : f();

  void _begin(GeneratedLevel g) => _beginGame(Game(g.level));

  void _beginGame(Game game) {
    if (!mounted) return;
    _update(() {
      _play = PlayController(game);
      _levelNumber = _seq.levelNumber;
      _flaskCount = game.level.flasks.length;
      _shakes.clear();
      _advancing = false;
      _solvedTimer?.cancel();
      _solvedTimer = null;
      _juice.clear();
      _obstacles.reset(game.obstacles, slots: game.slots);
      _intro = _introFor(game.level);
    });
    _deadEnd.stateChanged(DeadEndQuery.of(_play!.game));
    widget.onLevelStarted?.call(_levelNumber, _play!.game);
  }

  void _tapFlask(int i) {
    final play = _play;
    if (play == null) return;
    _juice.finishInvolving(i, _now);
    _obstacles.finishInvolving(i, _now);
    // Shuffle movers in flight (PRD v1.2 §5.5).
    if (_obstacles.shufflingAt(_now)) return;
    final effect = play.tapFlask(i);
    widget.audio?.tap(effect);
    _deadEnd.input();
    setState(() {
      if (effect is Rejected) {
        _shakes[effect.target] = (_shakes[effect.target] ?? 0) + 1;
      }
      if (effect is RejectedFrozen) {
        _obstacles.rejectedTap(effect.flask, _now);
        _runTicker();
      }
      if (effect is Poured) _startPour(effect);
    });
    if (effect is Poured && _pourDismissesIntro(play.game)) _dismissIntro();
    if (effect is Poured) {
      _deadEnd.stateChanged(DeadEndQuery.of(play.game), afterPour: true);
      widget.onGameChanged?.call(play.game);
      if (play.isSolved) _solved();
    }
  }

  Intro? _introFor(Level level) {
    final obstacle = level.obstacles.isEmpty
        ? null
        : Intro.of(level.obstacles.first);
    if (obstacle != null && !_introsSeen.contains(obstacle)) return obstacle;
    if (level.hidden.isNotEmpty && !_introsSeen.contains(Intro.hiddenLayers)) {
      return Intro.hiddenLayers;
    }
    return null;
  }

  /// Hidden Layers': any Pour. An Obstacle kind's (PRD v1.2 §5.9): the
  /// first Pour after any strike of it, or one that Cancels any of it; not
  /// those before (a Level carries a single kind).
  bool _pourDismissesIntro(Game game) {
    final intro = _intro;
    if (intro == null || intro == Intro.hiddenLayers) return true;
    return game.obstacles.any(
      (s) =>
          game.pours.length > s.obstacle.k ||
          s.phase == ObstaclePhase.cancelled,
    );
  }

  void _dismissIntro() {
    final intro = _intro;
    if (intro == null) return;
    setState(() {
      _intro = null;
      _introsSeen.add(intro);
    });
    widget.onIntroDismissed?.call(intro);
  }

  /// Hidden Layers before the Pour stay smoke for the whole Pour; any it
  /// revealed swirl in just after it lands (#54).
  void _startPour(Poured p) {
    FlaskLayers was(int f) => FlaskLayers(
      p.before.flasks[f].layers,
      hidden: p.hiddenBefore[f] ?? const {},
    );
    _reflow = reflowDuration;
    _juice.pour(
      from: p.from,
      to: p.to,
      color: p.color,
      layers: p.outcome.layersMoved,
      source: was(p.from),
      target: was(p.to),
      sealed: p.sealed,
      revealed: _play!.game.lastRevealed,
      now: _now,
    );
    _obstacles.pourMade(
      _play!.game.obstacles,
      slots: _play!.game.slots,
      from: p.from,
      to: p.to,
      landsAt: _now + PourTiming(p.outcome.layersMoved).landsAt,
      endsAt: _now + PourTiming(p.outcome.layersMoved).total,
      now: _now,
    );
    _runTicker();
  }

  /// Frozen Color chip on the Goal Queue strip (PRD v1.2 §5.1): while its
  /// Countdown shows, or fading out after a Cancel; gone at the release.
  Widget? _frozenColorChip() {
    final frost = _obstacles.colorFrostAt(_now)?.frost ?? 0;
    final c = _obstacles.countdown;
    final f = _obstacles.fadingAt(_now);
    final (status, opacity) = c != null
        ? (c, 1.0)
        : f != null
        ? (f.status, f.opacity)
        : (null, 0.0);
    if (status == null || status.obstacle is! FrozenColor) return null;
    return FrozenColorChip(
      key: const ValueKey('frozen-color-chip'),
      status: status,
      frost: frost,
      opacity: opacity,
      motion: widget.warningPulse,
    );
  }

  void _runTicker() {
    if (!_ticker.isActive) {
      _base = _now;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    _now = _base + elapsed.inMicroseconds / 1e6;
    _juice.advance(_now);
    _obstacles.advance(_now);
    if (!_juice.isActive && !_obstacles.isActive) _ticker.stop();
    setState(() {});
    _armSolved();
  }

  /// Undo / Restart moved the Game back: drop juice; sealed Flasks back on
  /// the board reflow in quickly. Undo across a Shuffle flies the Flasks
  /// back ([fly]); Restart snaps them (PRD v1.2 §5.7).
  void _rewound(BoardState before, {bool fly = false}) {
    final after = _play!.state;
    final restored = [
      for (var i = 0; i < after.flasks.length; i++)
        if (after.isOnBoard(i) && !before.isOnBoard(i)) i,
    ];
    _juice.clear(restored: restored);
    if (_ticker.isActive) _ticker.stop();
    _obstacles.reset(
      _play!.game.obstacles,
      slots: _play!.game.slots,
      flyAt: fly ? _now : null,
    );
    _reflow = restored.isEmpty ? reflowDuration : reverseReflowDuration;
    if (_obstacles.isActive) _runTicker();
  }

  /// NEXT orb centre in board coordinates (seal fly-in target).
  Offset? _orbInBoard() {
    final orb = _orbKey.currentContext?.findRenderObject();
    final board = _boardKey.currentContext?.findRenderObject();
    if (orb is! RenderBox || board is! RenderBox) return null;
    if (!orb.hasSize || !board.hasSize) return null;
    return board.globalToLocal(orb.localToGlobal(orb.size.center(Offset.zero)));
  }

  void _solved() {
    widget.onSolved?.call(_levelNumber);
    _solvedTimer?.cancel();
    _solvedTimer = null;
    _armSolved();
  }

  /// "Solved" shows (and its auto-advance counts) once the last seal has
  /// flown into the orb, so the overlay never hides the juice.
  void _armSolved() {
    final play = _play;
    if (play == null || !play.isSolved || _solvedTimer != null) return;
    if (_juice.isActive) return;
    _solvedTimer = Timer(solvedAutoAdvance, _advance);
    widget.audio?.solved(); // the overlay shows from this frame
  }

  void _advance() {
    if (_advancing) return;
    _advancing = true;
    _solvedTimer?.cancel();
    _seq.advance().then(_begin);
  }

  void _undo() => _rewind((play) {
    if (play.undo()) widget.audio?.undo();
  }, fly: true);

  /// Bottom bar Restart: asks first (PRD §4.6).
  Future<void> _restart() async {
    final play = _play;
    if (play == null || !await askRestart(context)) return;
    if (mounted && identical(play, _play)) _restartNow();
  }

  /// Banner Restart: no confirm (PRD §4.4).
  void _restartNow() => _rewind((play) => play.restart());

  /// Undo / Restart: [change] moves the Game back; drops juice, rechecks
  /// Dead End, saves.
  void _rewind(void Function(PlayController play) change, {bool fly = false}) {
    final play = _play;
    if (play == null) return;
    final before = play.state;
    setState(() {
      change(play);
      _rewound(before, fly: fly);
    });
    _deadEnd.stateChanged(DeadEndQuery.of(play.game));
    widget.onGameChanged?.call(play.game);
  }

  bool _back() {
    final handled = _play?.back() ?? false;
    if (handled) setState(() {});
    return handled;
  }

  /// Runs the drift clock only while it shows (Hidden Layers left).
  bool _syncDrift(BuildContext context, PlayController? play) {
    final on =
        widget.smokeDrift &&
        !MediaQuery.disableAnimationsOf(context) &&
        (play?.game.hidden.isNotEmpty ?? false);
    if (on && !_driftTicker.isActive) {
      _driftBase = _smokeClock.value;
      _driftTicker.start();
    } else if (!on && _driftTicker.isActive) {
      _driftTicker.stop();
    }
    return on;
  }

  @override
  Widget build(BuildContext context) {
    _built = true;
    final play = _play;
    final drift = _syncDrift(context, play);
    return PopScope(
      canPop: play?.selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: (node, e) {
          if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
            _back();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: OverlayPortal(
          controller: _solvedPortal,
          overlayChildBuilder: (context) =>
              play != null && play.isSolved && !_juice.isActive
              ? Positioned.fill(
                  // Same text style as the screen; Overlay has none (#59).
                  child: Material(
                    type: MaterialType.transparency,
                    child: _SolvedOverlay(onTap: _advance),
                  ),
                )
              : const SizedBox.shrink(),
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              child: play == null
                  ? const SizedBox.expand()
                  : Stack(
                      children: [
                        Column(
                          children: [
                            GoalQueueStrip(
                              // Seals still flying count as not yet taken.
                              queue: GoalQueueView.of([
                                for (final s in _juice.seals)
                                  if (_now < s.end) s.color,
                                ...play.state.goalQueue,
                              ]),
                              nextOrbKey: _orbKey,
                              pop: _juice.orbPop(_now),
                              trailing: _frozenColorChip(),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(boardPadding),
                                child: LayoutBuilder(
                                  builder: (context, box) => BoardView(
                                    key: _boardKey,
                                    state: play.state,
                                    hidden: play.game.hidden,
                                    smokeClock: drift ? _smokeClock : null,
                                    obstacles: _obstacles,
                                    pillMotion: widget.warningPulse,
                                    headroom: boardPadding,
                                    juice: _juice,
                                    now: _now,
                                    reflow: _reflow,
                                    orbCenter: _orbInBoard,
                                    metrics: fitBoard(
                                      _flaskCount,
                                      box.maxWidth,
                                      box.maxHeight,
                                    ),
                                    selected: play.selected,
                                    shakes: _shakes,
                                    onTapFlask: _tapFlask,
                                    onTapEmpty: () {
                                      if (play.tapEmpty()) setState(() {});
                                    },
                                  ),
                                ),
                              ),
                            ),
                            BottomBar(
                              levelNumber: _levelNumber,
                              canUndo: play.canUndo,
                              canRestart: play.canRestart,
                              onUndo: _undo,
                              onRestart: _restart,
                              onSettings: widget.onOpenSettings,
                            ),
                          ],
                        ),
                        // Shown once the Pour/seal animation ends (§4.4).
                        if (_deadEnd.showing &&
                            !play.isSolved &&
                            !_juice.isActive)
                          Positioned(
                            left: boardPadding,
                            right: boardPadding,
                            bottom: bottomBarHeight + boardPadding,
                            child: DeadEndBanner(
                              onUndo: _undo,
                              onRestart: _restartNow,
                            ),
                          ),
                        // Same slot; gone by the first Pour a Dead End needs.
                        if (_intro != null && !_deadEnd.showing)
                          Positioned(
                            left: boardPadding,
                            right: boardPadding,
                            bottom: bottomBarHeight + boardPadding,
                            child: IntroBanner(
                              intro: _intro!,
                              onOk: _dismissIntro,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Solved" over the board; tap anywhere advances (PRD §4.5).
class _SolvedOverlay extends StatelessWidget {
  const _SolvedOverlay({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('solved'),
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: ColoredBox(
      color: StyleA.scrim,
      child: Align(
        alignment: const Alignment(0, -0.16),
        child: Text(
          context.l10n.solved,
          style: StyleA.serifItalic.copyWith(
            fontSize: 48,
            color: StyleA.solved,
          ),
        ),
      ),
    ),
  );
}
