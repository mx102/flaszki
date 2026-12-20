// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get undo => 'Cofnij';

  @override
  String get restart => 'Od nowa';

  @override
  String get restartAsk => 'Zacząć od nowa?';

  @override
  String get cancel => 'Anuluj';

  @override
  String get settings => 'Ustawienia';

  @override
  String levelLabel(int number) {
    return 'Poziom $number';
  }

  @override
  String get solved => 'Rozwiązane';

  @override
  String get goalQueueNext => 'NASTĘPNY';

  @override
  String get deadEnd => 'Stąd nie da się już ukończyć poziomu';

  @override
  String get colorblindPatterns => 'Wzory dla daltonistów';

  @override
  String get sound => 'Dźwięk';

  @override
  String get creditsAndLicenses => 'Autorzy i licencje';

  @override
  String get privacy => 'Prywatność';

  @override
  String get version => 'Wersja';

  @override
  String get openSourceLicenses => 'Licencje open source';

  @override
  String get hiddenIntro =>
      '? skrywa kolor. Odsłoni się, gdy znajdzie się na wierzchu.';

  @override
  String get frozenFlaskIntro =>
      'Gdy ❄ dojdzie do 0, oznaczona flaszka zamarznie: przez kilka ruchów nic nie wleje się ani nie wyleje.';

  @override
  String get frozenColorIntro =>
      'Gdy ❄ dojdzie do 0, oznaczony kolor zamarznie: przez kilka ruchów nie da się go przelać.';

  @override
  String get shuffleIntro =>
      'Gdy ⇄ dojdzie do 0, część flaszek zamieni się miejscami. Zawartość zostaje.';

  @override
  String get ok => 'OK';

  @override
  String get jumpPin => 'PIN';

  @override
  String get jumpWrongPin => 'Zły PIN';

  @override
  String get jumpLevel => 'Przejdź do poziomu';

  @override
  String get jumpLevelRange => '1–9999';
}
