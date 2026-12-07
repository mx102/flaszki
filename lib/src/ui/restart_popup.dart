import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import 'style/style_a.dart';

/// Asks before the bottom bar Restart (PRD §4.6): true = restart. Tap
/// outside, Back and Esc cancel (modal route); no key confirms.
Future<bool> askRestart(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      barrierColor: StyleA.scrim,
      builder: (_) => const RestartPopup(),
    ) ??
    false;

/// Dark glass card, serif italic title, Cancel / Restart (armed tint).
/// Restart takes no focus, so no key path (Tab + Enter/Space) confirms.
class RestartPopup extends StatefulWidget {
  const RestartPopup({super.key});

  @override
  State<RestartPopup> createState() => _RestartPopupState();
}

class _RestartPopupState extends State<RestartPopup> {
  final _confirmFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  @override
  void dispose() {
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void close(bool restart) => Navigator.of(context).pop(restart);
    return Center(
      child: Material(
        key: const ValueKey('restart-popup'),
        color: StyleA.skyBottom.withValues(alpha: 0.92),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: StyleA.orbOutline.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    context.l10n.restartAsk,
                    style: StyleA.serifItalic.copyWith(fontSize: 22),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('restart-cancel'),
                      onPressed: () => close(false),
                      child: Text(
                        context.l10n.cancel,
                        style: const TextStyle(color: StyleA.text),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('restart-confirm'),
                      focusNode: _confirmFocus,
                      onPressed: () => close(true),
                      child: Text(
                        context.l10n.restart,
                        style: const TextStyle(color: StyleA.armed),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
