import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import 'style/style_a.dart';

/// Non-modal first-time explanation of Hidden Layers (PRD v1.1 §4.4): same
/// look and slot as the Dead End banner, dismissed by OK. Only OK takes
/// taps; elsewhere they reach the Flasks underneath, so it never blocks
/// play.
class HiddenIntroBanner extends StatelessWidget {
  const HiddenIntroBanner({super.key, required this.onOk});

  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) => Stack(
    key: const ValueKey('hidden-intro'),
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: Material(
            color: StyleA.skyBottom.withValues(alpha: 0.92),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: StyleA.orbOutline.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: IgnorePointer(
                child: Text(
                  context.l10n.hiddenIntro,
                  style: StyleA.serifItalic.copyWith(fontSize: 16),
                ),
              ),
            ),
            // Own Material so its ink shows over the backdrop.
            Material(
              type: MaterialType.transparency,
              child: TextButton(
                key: const ValueKey('hidden-intro-ok'),
                onPressed: onOk,
                child: Text(
                  context.l10n.ok,
                  style: const TextStyle(color: StyleA.text),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
