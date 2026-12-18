import 'dart:convert';

import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter/foundation.dart';

import 'crc32.dart';
import 'key_value_store.dart';

/// Player settings (PRD §4.6, §7). `music`/`haptics` reserved;
/// [hiddenIntroSeen] is the v1.1 first-time explanation flag (§4.4, §6);
/// the `*IntroSeen` Obstacle flags are v1.2's (PRD v1.2 §5.9, §8).
@immutable
class Settings {
  const Settings({
    this.colorblindPatterns = false,
    this.sound = true,
    this.music = false,
    this.haptics = false,
    this.hiddenIntroSeen = false,
    this.frozenFlaskIntroSeen = false,
    this.frozenColorIntroSeen = false,
    this.shuffleIntroSeen = false,
  });

  /// Missing fields take their defaults; a wrong type throws
  /// [FormatException].
  factory Settings.fromJson(Map<String, Object?> json) {
    bool flag(String k, bool fallback) => switch (json[k]) {
      null => fallback,
      final bool b => b,
      final v => throw FormatException('$k: $v'),
    };
    const d = Settings();
    return Settings(
      colorblindPatterns: flag('colorblindPatterns', d.colorblindPatterns),
      sound: flag('sound', d.sound),
      music: flag('music', d.music),
      haptics: flag('haptics', d.haptics),
      hiddenIntroSeen: flag('hiddenIntroSeen', d.hiddenIntroSeen),
      frozenFlaskIntroSeen: flag(
        'frozenFlaskIntroSeen',
        d.frozenFlaskIntroSeen,
      ),
      frozenColorIntroSeen: flag(
        'frozenColorIntroSeen',
        d.frozenColorIntroSeen,
      ),
      shuffleIntroSeen: flag('shuffleIntroSeen', d.shuffleIntroSeen),
    );
  }

  final bool colorblindPatterns;
  final bool sound;
  final bool music;
  final bool haptics;

  /// The Hidden Layers explanation banner was dismissed; never shown again.
  final bool hiddenIntroSeen;

  /// The explanation banner of that Obstacle kind was dismissed.
  final bool frozenFlaskIntroSeen;
  final bool frozenColorIntroSeen;
  final bool shuffleIntroSeen;

  Settings copyWith({
    bool? colorblindPatterns,
    bool? sound,
    bool? music,
    bool? haptics,
    bool? hiddenIntroSeen,
    bool? frozenFlaskIntroSeen,
    bool? frozenColorIntroSeen,
    bool? shuffleIntroSeen,
  }) => Settings(
    colorblindPatterns: colorblindPatterns ?? this.colorblindPatterns,
    sound: sound ?? this.sound,
    music: music ?? this.music,
    haptics: haptics ?? this.haptics,
    hiddenIntroSeen: hiddenIntroSeen ?? this.hiddenIntroSeen,
    frozenFlaskIntroSeen: frozenFlaskIntroSeen ?? this.frozenFlaskIntroSeen,
    frozenColorIntroSeen: frozenColorIntroSeen ?? this.frozenColorIntroSeen,
    shuffleIntroSeen: shuffleIntroSeen ?? this.shuffleIntroSeen,
  );

  Map<String, Object?> toJson() => {
    'colorblindPatterns': colorblindPatterns,
    'sound': sound,
    'music': music,
    'haptics': haptics,
    'hiddenIntroSeen': hiddenIntroSeen,
    'frozenFlaskIntroSeen': frozenFlaskIntroSeen,
    'frozenColorIntroSeen': frozenColorIntroSeen,
    'shuffleIntroSeen': shuffleIntroSeen,
  };

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.colorblindPatterns == colorblindPatterns &&
      other.sound == sound &&
      other.music == music &&
      other.haptics == haptics &&
      other.hiddenIntroSeen == hiddenIntroSeen &&
      other.frozenFlaskIntroSeen == frozenFlaskIntroSeen &&
      other.frozenColorIntroSeen == frozenColorIntroSeen &&
      other.shuffleIntroSeen == shuffleIntroSeen;

  @override
  int get hashCode => Object.hash(
    colorblindPatterns,
    sound,
    music,
    haptics,
    hiddenIntroSeen,
    frozenFlaskIntroSeen,
    frozenColorIntroSeen,
    shuffleIntroSeen,
  );
}

/// What the app resumes into.
class SaveData {
  const SaveData({
    required this.levelNumber,
    this.game,
    required this.settings,
  });

  final int levelNumber;

  /// Level [levelNumber] in progress, rebuilt from its snapshot + Pours.
  final Game? game;
  final Settings settings;
}

const progressKey = 'progress';
const levelKey = 'level';
const settingsKey = 'settings';

/// Current `schemaVersion` per key. `level` v3 (v1.2) may carry Obstacles
/// in its snapshot; a downgraded v1.1 treats it as newer → Level N fresh.
const schemaVersions = {progressKey: 2, levelKey: 3, settingsKey: 2};

/// From this `schemaVersion` on, a key is stored as
/// `{"schemaVersion":v,"checksum":"<8 hex>","data":{…}}` (ADR 0005 v1.1);
/// before it, the fields sat flat beside `schemaVersion`, with no checksum.
const checksummedSince = 2;

/// One forward step: fields at schemaVersion v → v+1 (the envelope —
/// `schemaVersion`, `checksum`, `data` — is handled by [SaveStore]).
typedef Migration = Map<String, Object?> Function(Map<String, Object?> json);

/// A step whose fields keep their shape (only the envelope changes).
Map<String, Object?> _fieldsUnchanged(Map<String, Object?> fields) => fields;

/// Per key, `{v: step v→v+1}`. Bump [schemaVersions] and add a step here
/// whenever a key's shape changes; migrations run one version at a time.
/// v1→v2 only moves the fields into `data` (the envelope does that);
/// `level` v2→v3 keeps its fields (a v2 snapshot has no `obstacles`).
const Map<String, Map<int, Migration>> saveMigrations = {
  progressKey: {1: _fieldsUnchanged},
  levelKey: {1: _fieldsUnchanged, 2: _fieldsUnchanged},
  settingsKey: {1: _fieldsUnchanged},
};

/// CRC-32 over `"<key>|<schemaVersion>|<jsonEncode(data)>"`: detects
/// corruption and discourages casual edits; not a security measure.
String _checksum(String key, int schemaVersion, Map<String, Object?> data) =>
    crc32Hex('$key|$schemaVersion|${jsonEncode(data)}');

/// Local save (ADR 0005, PRD §7): three JSON keys, each with its own
/// `schemaVersion`; each falls back on its own (logged only) when missing,
/// corrupt or newer than this app knows.
class SaveStore {
  SaveStore(
    this._kv, {
    void Function(String)? log,
    this.migrations = saveMigrations,
  }) : _log = log ?? debugPrint;

  final KeyValueStore _kv;
  final void Function(String) _log;
  final Map<String, Map<int, Migration>> migrations;

  /// Loaded once, at launch.
  late final SaveData initial = _load();

  int _levelNumber = 1;

  /// Level [levelNumber] is in play with [game] (fresh or restored).
  void levelStarted(int levelNumber, Game game) {
    _levelNumber = levelNumber;
    _write(progressKey, {'levelNumber': levelNumber});
    gameChanged(game);
  }

  /// After every Pour, Undo and Restart.
  void gameChanged(Game game) =>
      _write(levelKey, {'levelNumber': _levelNumber, ...game.toJson()});

  /// On Solved: Level Number++, `level` cleared.
  void solved(int levelNumber) {
    _levelNumber = levelNumber + 1;
    _write(progressKey, {'levelNumber': _levelNumber});
    _kv.remove(levelKey);
  }

  void _write(String key, Map<String, Object?> data) {
    final v = schemaVersions[key]!;
    _kv.setString(
      key,
      jsonEncode({
        'schemaVersion': v,
        'checksum': _checksum(key, v, data),
        'data': data,
      }),
    );
  }

  /// Current settings (as loaded, then as last saved).
  Settings get settings => _settings ?? initial.settings;
  Settings? _settings;

  /// Settings sheet (#28) calls this on every toggle.
  void saveSettings(Settings s) {
    _settings = s;
    _write(settingsKey, s.toJson());
  }

  SaveData _load() {
    int levelNumber(Map<String, Object?> j) {
      final n = j['levelNumber'];
      if (n is! int || n < 1) throw const FormatException('levelNumber');
      return n;
    }

    final progress = _read(progressKey, levelNumber);
    // Bad/missing `progress` but `level` passes → its Level Number.
    final level = _read(levelKey, (j) => (levelNumber(j), Game.fromJson(j)));
    var n = progress ?? level?.$1 ?? 1;
    var game = level?.$2;
    if (level != null && level.$1 != n) {
      _log('save: discarding `$levelKey` (levelNumber ${level.$1} ≠ $n)');
      game = null;
    }
    if (game != null && game.state.isSolved) {
      n++; // killed between the last Pour and the Solved write
      game = null;
    }
    final settings = _read(settingsKey, Settings.fromJson) ?? const Settings();
    _levelNumber = n;
    return SaveData(levelNumber: n, game: game, settings: settings);
  }

  /// Reads [key], checking its checksum (v2+) and migrating it forward to
  /// the current `schemaVersion`. `null` if missing; logs and returns
  /// `null` if corrupt (incl. checksum mismatch) or newer.
  T? _read<T>(String key, T Function(Map<String, Object?>) parse) {
    final raw = _kv.getString(key);
    if (raw == null) return null;
    try {
      var json = jsonDecode(raw);
      if (json is! Map<String, Object?>) throw const FormatException('shape');
      final stored = json['schemaVersion'];
      final current = schemaVersions[key]!;
      if (stored is! int || stored > current) {
        throw FormatException('schemaVersion $stored (app knows $current)');
      }
      if (stored >= checksummedSince) {
        final data = json['data'];
        if (data is! Map<String, Object?>) throw const FormatException('data');
        if (json['checksum'] != _checksum(key, stored, data)) {
          throw const FormatException('checksum mismatch');
        }
        json = data;
      } else {
        json = {...json}..remove('schemaVersion');
      }
      for (var v = stored; v < current; v++) {
        final step = migrations[key]?[v];
        if (step == null) throw FormatException('no migration from v$v');
        json = step(json);
      }
      return parse(json);
    } on Object catch (e) {
      _log('save: discarding `$key` ($e)');
      return null;
    }
  }
}
