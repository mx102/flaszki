// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get undo => 'Undo';

  @override
  String get restart => 'Restart';

  @override
  String get restartAsk => 'Restart this level?';

  @override
  String get cancel => 'Cancel';

  @override
  String get settings => 'Settings';

  @override
  String levelLabel(int number) {
    return 'Level $number';
  }

  @override
  String get solved => 'Solved';

  @override
  String get goalQueueNext => 'NEXT';

  @override
  String get deadEnd => 'No way to finish from here';

  @override
  String get colorblindPatterns => 'Colorblind patterns';

  @override
  String get sound => 'Sound';

  @override
  String get creditsAndLicenses => 'Credits and licenses';

  @override
  String get privacy => 'Privacy';

  @override
  String get version => 'Version';

  @override
  String get openSourceLicenses => 'Open-source licenses';

  @override
  String get hiddenIntro =>
      '? hides a Color. It shows once it reaches the top.';

  @override
  String get frozenFlaskIntro =>
      'At 0, the Flask marked ❄ freezes: nothing pours in or out for a few Pours.';

  @override
  String get frozenColorIntro =>
      'At 0, the Color marked ❄ freezes: it can\'t be poured for a few Pours.';

  @override
  String get shuffleIntro =>
      'At 0 on ⇄, some Flasks swap places. What\'s inside stays.';

  @override
  String get ok => 'OK';

  @override
  String get jumpPin => 'PIN';

  @override
  String get jumpWrongPin => 'Wrong PIN';

  @override
  String get jumpLevel => 'Jump to Level';

  @override
  String get jumpLevelRange => '1–9999';
}
