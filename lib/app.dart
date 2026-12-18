import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'src/audio/game_audio.dart';
import 'src/play/level_sequencer.dart';
import 'src/l10n.dart';
import 'src/save/save_store.dart';
import 'src/ui/color_fill.dart';
import 'src/ui/intro_banner.dart';
import 'src/ui/level_screen.dart';
import 'src/ui/settings_sheet.dart';
import 'src/ui/style/backdrop_painter.dart';
import 'src/ui/style/style_a.dart';

/// Widest portrait aspect of the game column (ADR 0006).
const double kPortraitAspect = 9 / 16;

/// Root widget: the Level screen in a portrait column, full height, centred
/// with background filling the sides on desktop/web (ADR 0006).
class FlaszkiApp extends StatefulWidget {
  const FlaszkiApp({
    super.key,
    this.levelSource = generateLevelOffThread,
    this.startLevel = 1,
    this.save,
    this.version,
    this.openUrl = launchUrl,
    this.audioOut,
    this.smokeDrift = false,
    this.warningPulse = false,
  });

  final LevelSource levelSource;

  /// Level to open when there is no [save].
  final int startLevel;

  /// Local save (#24): resumes from it and writes to it; `null` = none.
  final SaveStore? save;

  /// App version shown in Settings (`X.Y.Z+build`); `null` = hidden.
  final String? version;

  /// Opens the Privacy link.
  final UrlOpener openUrl;

  /// Sound output (#29); `null` = silent.
  final AudioOut? audioOut;

  /// Hidden Layer smoke drifts (PRD v1.1 §4.1); off in tests so they
  /// settle.
  final bool smokeDrift;

  /// Countdown pill pulses at n = 1 (PRD v1.2 §5.2); off in tests so they
  /// settle.
  final bool warningPulse;

  @override
  State<FlaszkiApp> createState() => _FlaszkiAppState();
}

class _FlaszkiAppState extends State<FlaszkiApp> {
  final _nav = GlobalKey<NavigatorState>();

  /// Live settings; every change is saved (#24 `settings` key). Sound (#29)
  /// reads `settings.value.sound`.
  late final ValueNotifier<Settings> _settings = ValueNotifier(
    widget.save?.settings ?? const Settings(),
  )..addListener(() => widget.save?.saveSettings(_settings.value));

  /// Sound effects, gated by the Sound toggle; muted while backgrounded.
  late final GameAudio? _audio = widget.audioOut == null
      ? null
      : GameAudio(widget.audioOut!, enabled: () => _settings.value.sound);
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onHide: () => _audio?.setBackgrounded(true),
    onShow: () => _audio?.setBackgrounded(false),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _settings.dispose();
    super.dispose();
  }

  void _openSettings() => showSettingsSheet(
    _nav.currentContext!,
    settings: _settings,
    openUrl: widget.openUrl,
    version: widget.version,
  );

  @override
  Widget build(BuildContext context) => Listener(
    // Any pointer down is the web audio unlock gesture (#29).
    onPointerDown: (_) => widget.audioOut?.unlock(),
    behavior: HitTestBehavior.translucent,
    child: _app(),
  );

  Widget _app() => MaterialApp(
    title: 'Flaszki',
    navigatorKey: _nav,
    debugShowCheckedModeBanner: false,
    // System locale, fallback English (first supported) (PRD §4.7).
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      brightness: Brightness.dark,
      fontFamily: StyleA.serif,
      // primaryContainer defaults to primary, so an ON Switch's thumb
      // (primaryContainer when hovered/focused/pressed) vanished into its
      // track (primary) (#60). M3 baseline dark value.
      colorScheme: const ColorScheme.dark(
        surface: StyleA.skyBottom,
        primaryContainer: Color(0xFF4F378B),
      ),
    ),
    color: StyleA.skyTop,
    home: ValueListenableBuilder(
      valueListenable: _settings,
      builder: (context, s, child) =>
          ColorblindPatterns(enabled: s.colorblindPatterns, child: child!),
      child: CustomPaint(
        painter: const BackdropPainter(),
        child: LayoutBuilder(
          builder: (context, box) => Center(
            child: SizedBox(
              key: const ValueKey('column'),
              width: math.min(box.maxWidth, box.maxHeight * kPortraitAspect),
              height: box.maxHeight,
              child: LevelScreen(
                levelSource: widget.levelSource,
                startLevel:
                    widget.save?.initial.levelNumber ?? widget.startLevel,
                initialGame: widget.save?.initial.game,
                onLevelStarted: widget.save?.levelStarted,
                onGameChanged: widget.save?.gameChanged,
                onSolved: widget.save?.solved,
                onOpenSettings: _openSettings,
                audio: _audio,
                smokeDrift: widget.smokeDrift,
                warningPulse: widget.warningPulse,
                introsSeen: _introsSeen(_settings.value),
                onIntroDismissed: (i) =>
                    _settings.value = _withIntroSeen(_settings.value, i),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The first-time explanations [s] marks as dismissed.
Set<Intro> _introsSeen(Settings s) => {
  if (s.hiddenIntroSeen) Intro.hiddenLayers,
  if (s.frozenFlaskIntroSeen) Intro.frozenFlask,
  if (s.frozenColorIntroSeen) Intro.frozenColor,
  if (s.shuffleIntroSeen) Intro.shuffle,
};

Settings _withIntroSeen(Settings s, Intro i) => switch (i) {
  Intro.hiddenLayers => s.copyWith(hiddenIntroSeen: true),
  Intro.frozenFlask => s.copyWith(frozenFlaskIntroSeen: true),
  Intro.frozenColor => s.copyWith(frozenColorIntroSeen: true),
  Intro.shuffle => s.copyWith(shuffleIntroSeen: true),
};
