import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../save/save_store.dart';
import 'markdown_view.dart';
import 'style/style_a.dart';

/// `PRIVACY.md` as served on the Pages site (ADR 0007, deploy-web.yml).
final privacyUri = Uri.parse('https://flaszki.pages.dev/PRIVACY.md');

/// Opens a URL outside the app (default: `url_launcher`'s `launchUrl`).
typedef UrlOpener = Future<bool> Function(Uri url);

/// Starts a Level Jump from [context] (ADR 0005 v1.3 amendment).
typedef LevelJumpOpener = void Function(BuildContext context);

/// Settings sheet (PRD §4.6). Back/Esc close it (modal route). Every toggle
/// goes straight to [settings] (the app persists it).
Future<void> showSettingsSheet(
  BuildContext context, {
  required ValueNotifier<Settings> settings,
  required UrlOpener openUrl,
  String? version,
  LevelJumpOpener? onLevelJump,
}) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: StyleA.skyTop,
  showDragHandle: true,
  builder: (context) => SettingsSheet(
    settings: settings,
    openUrl: openUrl,
    version: version,
    onLevelJump: onLevelJump,
  ),
);

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.settings,
    required this.openUrl,
    this.version,
    this.onLevelJump,
  });

  final ValueNotifier<Settings> settings;
  final UrlOpener openUrl;
  final String? version;

  /// Hidden: long press on Open-source licenses; `null` = off.
  final LevelJumpOpener? onLevelJump;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings,
    builder: (context, s, _) => SafeArea(
      child: Column(
        key: const ValueKey('settings-sheet'),
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            key: const ValueKey('settings-patterns'),
            title: Text(context.l10n.colorblindPatterns),
            value: s.colorblindPatterns,
            onChanged: (v) =>
                settings.value = s.copyWith(colorblindPatterns: v),
          ),
          SwitchListTile(
            key: const ValueKey('settings-sound'),
            title: Text(context.l10n.sound),
            value: s.sound,
            onChanged: (v) => settings.value = s.copyWith(sound: v),
          ),
          ListTile(
            key: const ValueKey('settings-credits'),
            title: Text(context.l10n.creditsAndLicenses),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CreditsPage(
                  version: version,
                  openUrl: openUrl,
                  onLevelJump: onLevelJump,
                ),
              ),
            ),
          ),
          ListTile(
            key: const ValueKey('settings-privacy'),
            title: Text(context.l10n.privacy),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => openUrl(privacyUri),
          ),
          if (version != null)
            ListTile(
              key: const ValueKey('settings-version'),
              title: Text(context.l10n.version),
              trailing: Text(version!),
            ),
        ],
      ),
    ),
  );
}

/// `CREDITS.md` (bundled asset) + Flutter's license page.
class CreditsPage extends StatelessWidget {
  const CreditsPage({super.key, this.version, this.openUrl, this.onLevelJump});

  final String? version;
  final UrlOpener? openUrl;

  /// Hidden: long press on Open-source licenses; `null` = off.
  final LevelJumpOpener? onLevelJump;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.creditsAndLicenses)),
    body: FutureBuilder(
      future: rootBundle.loadString('CREDITS.md'),
      builder: (context, snap) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              key: const ValueKey('credits-licenses'),
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Flaszki',
                applicationVersion: version,
              ),
              onLongPress: onLevelJump == null
                  ? null
                  : () => onLevelJump!(context),
              child: Text(context.l10n.openSourceLicenses),
            ),
          ),
          const SizedBox(height: 16),
          SelectionArea(child: MarkdownView(snap.data ?? '', openUrl: openUrl)),
        ],
      ),
    ),
  );
}
