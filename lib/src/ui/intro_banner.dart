import 'package:material_ui/material_ui.dart';

import '../intro.dart';
import '../l10n.dart';
import 'style/style_a.dart';

/// The banner copy of an [Intro].
extension IntroText on Intro {
  String text(AppLocalizations l10n) => switch (this) {
    Intro.hiddenLayers => l10n.hiddenIntro,
    Intro.frozenFlask => l10n.frozenFlaskIntro,
    Intro.frozenColor => l10n.frozenColorIntro,
    Intro.shuffle => l10n.shuffleIntro,
  };
}

/// Non-modal first-time explanation of [intro]: same look and slot as the
/// Dead End banner, dismissed by OK. Only OK takes taps; elsewhere they
/// reach the Flasks underneath, so it never blocks play.
class IntroBanner extends StatelessWidget {
  const IntroBanner({super.key, required this.intro, required this.onOk});

  final Intro intro;
  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) => Stack(
    key: ValueKey('${intro.tag}-intro'),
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
                  intro.text(context.l10n),
                  style: StyleA.serifItalic.copyWith(fontSize: 16),
                ),
              ),
            ),
            // Own Material so its ink shows over the backdrop.
            Material(
              type: MaterialType.transparency,
              child: TextButton(
                key: ValueKey('${intro.tag}-intro-ok'),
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
