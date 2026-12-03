import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import 'style/style_a.dart';

/// Height of the bottom bar (PRD §4.1).
const double bottomBarHeight = 60;

/// Bottom bar: Undo, Restart (asks via [onRestart]'s popup), serif italic
/// "Level N", gear (PRD §4.6). Gear calls [onSettings] (Settings sheet =
/// #28). Buttons are small glass discs (Style A).
class BottomBar extends StatelessWidget {
  const BottomBar({
    super.key,
    required this.levelNumber,
    required this.canUndo,
    required this.canRestart,
    required this.onUndo,
    required this.onRestart,
    this.onSettings,
  });

  final int levelNumber;
  final bool canUndo;

  /// False at the Game's initial state (no Pours, nothing revealed).
  final bool canRestart;
  final VoidCallback onUndo;
  final VoidCallback onRestart;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: bottomBarHeight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          _GlassButton(
            key: const ValueKey('undo'),
            tooltip: context.l10n.undo,
            onPressed: canUndo ? onUndo : null,
            icon: Icons.undo,
          ),
          const SizedBox(width: 8),
          _GlassButton(
            key: const ValueKey('restart'),
            tooltip: context.l10n.restart,
            onPressed: canRestart ? onRestart : null,
            icon: Icons.restart_alt,
          ),
          Expanded(
            child: Text(
              context.l10n.levelLabel(levelNumber),
              textAlign: TextAlign.center,
              style: StyleA.serifItalic.copyWith(fontSize: 22),
            ),
          ),
          const SizedBox(width: 48),
          _GlassButton(
            key: const ValueKey('settings'),
            tooltip: context.l10n.settings,
            onPressed: onSettings,
            icon: Icons.settings,
          ),
        ],
      ),
    ),
  );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    const glass = Color(0xFFFFFFFF);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 0.6,
          colors: [
            glass.withValues(alpha: 0.25),
            glass.withValues(alpha: 0.06),
          ],
        ),
        border: Border.all(
          color: glass.withValues(alpha: enabled ? 0.33 : 0.15),
        ),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        iconSize: 22,
        color: StyleA.text,
        disabledColor: StyleA.text.withValues(alpha: 0.3),
        icon: Icon(icon),
      ),
    );
  }
}
