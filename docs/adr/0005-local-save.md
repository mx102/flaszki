---
status: accepted
---

# Local save: Level snapshot + Pour log; Level N follows the current generator

Progress is local-only (no accounts, no cloud sync, no level select). The app saves the **Level Number**, plus the in-progress Level as a **snapshot of its initial state** (Flasks + Goal Queue) and the list of Pours made so far. It does not save a seed to regenerate from. After an app update bumps `generatorVersion` (ADR 0002, 0004), the player keeps their Level Number and gets the **new** Level N. The in-progress Level finishes from its snapshot, and the next Level comes from the new generator. Old generators are never kept.

## Details

- **Resume**: closing the app mid-Level restores the exact board, Goal Queue position and Undo history. The current state is rebuilt by replaying the Pours over the snapshot. Undo drops the last Pour and replays; Restart clears the list.
- **Storage**: `shared_preferences` on all 6 targets (web: localStorage). JSON values in three keys, each with its own `schemaVersion`:
  - `progress` {levelNumber}
  - `level` {levelNumber, snapshot, pours}, discarded if its levelNumber doesn't match `progress`
  - `settings` {colorblind patterns, sound, music, haptics}
- **When written**: after every Pour, Undo and Restart, and on Solved (Level Number++, `level` cleared). The app doesn't rely on pause or close events. The pre-generated Level N+1 is not saved; it is regenerated on launch.
- **Missing or corrupt**: missing means a new player (Level 1, default settings). Each key falls back on its own and the failure is only logged, never a crash or a modal: bad `level` → start Level N fresh; bad `settings` → defaults; bad `progress` → Level 1 (v1.1: the Level Number of `level` if that passes, see amendment). A `schemaVersion` newer than the app knows (after a downgrade) counts as corrupt. Migrations run forward-only, one version at a time.
- **Web**: the browser may wipe localStorage (e.g. Safari after 7 days without a visit). This is accepted silently, since web is a secondary target (ADR 0001).

## Considered Options

- **Seed + Pour log**: smaller, but an update that changes the generator would break a Level in progress.
- **Keep old generators and store `generatorVersion` per player**: Level N would never change under a player, but code, golden tests and curves pile up forever. Without level select or replay, nobody can compare the old and new Level N anyway.

## Consequences

- "Level N is identical on every device" holds only between devices running the same `generatorVersion`.
- Color ids in a snapshot must stay stable across versions. A palette change must keep the 12 ids or migrate the `level` key.

## Amendment (v1.1): Hidden Layers and checksums

- **Revealed set**: `level` also stores `revealed`, the Hidden Layers already revealed. It is kept outside the Undo replay, because Undo never hides a Layer again. On load, the app adds the reveals the replay produces. An entry that isn't a Hidden Layer of the snapshot makes `level` corrupt.
- **Checksum**: every key is stored as `{schemaVersion, checksum, data}`. The checksum is a CRC-32 over `key|schemaVersion|data`. It catches corruption and discourages casual editing. It is not a security measure: the code is public (ADR 0003), so an HMAC key could not stay secret. A mismatch counts as corrupt. If `progress` is corrupt (or missing) but `level` passes, the Level Number comes from `level.levelNumber`; otherwise Level 1. The CRC is over the UTF-8 bytes of `"<key>|<schemaVersion>|<jsonEncode(data)>"`, written as 8 lowercase hex digits.
- **schemaVersion 2** for all three keys. The v1→v2 migration only wraps the fields in `data`; v1 is accepted without a checksum. After a downgrade, v1.0 treats v2 as corrupt, so it never quietly shows Hidden Layers' Colors.
- `settings` gains `hiddenIntroSeen`, the first-time Hidden Layers explanation flag (set on dismiss).
- A save made in v1.0 that is mid-Level at Level 100 or above finishes from its snapshot with no Hidden Layers, as the update rule above already says.

## Amendment (v1.2): Obstacles

- **Schedule in the snapshot**: `Level.toJson` gains `obstacles`, the Level's Obstacles in order, written only when non-empty, so the `level` payload of Levels without Obstacles is unchanged. No runtime Obstacle state is saved (Countdown, active, Cancelled, Shuffle positions): it is a pure function of the snapshot and the Pour log, rebuilt by the replay, so Undo and Restart need nothing new. Pours stay logged by Flask index, which is the Flask's identity across a Shuffle.
- **Shape**: tagged objects, e.g. `{"kind":"frozenFlask","k":12,"d":3,"flask":4}`, `{"kind":"frozenColor","k":30,"d":2,"color":7}`, `{"kind":"shuffle","k":20,"cycle":[1,5,3]}`.
- **Validation, shape only**: `level` is corrupt (start Level N fresh) on an unknown `kind`, k < 1 or d < 1, a Flask index out of range, a Color not in the Level, a cycle with < 2 entries, duplicates or bad indices, more than one kind, overlapping active spans, or a Pour in the log that is illegal under the Obstacles. Not checked against the ramp: the snapshot stands alone, so it survives an `obstacleVersion` bump.
- **schemaVersion 3 for `level` only** (v2→v3 leaves the fields unchanged). Without it v1.1 would ignore `obstacles` and silently resume the board Obstacle-free (Shuffled Flasks jumping back), then rewrite `level` without them. With it, a downgrade starts Level N fresh. `progress` and `settings` stay at 2: new Obstacle intro flags in `settings` default to off when missing and are ignored by v1.1, so a bump would only wipe settings on a downgrade.
- A save made in v1.1 that is mid-Level at Level 250 or above finishes from its snapshot with no Obstacles; likewise, after an `obstacleVersion` bump the snapshot keeps its own schedule. Both follow the update rule above.

## Amendment (v1.3): Level Jump

- **Exception to "no level select"**: a hidden tester tool. Long-pressing "Open source licenses" on the Credits screen asks for a 4-digit PIN, then a Level Number (1–9999, the current one included). Confirming overwrites `progress` with N, drops `level` and the pre-generated N+1, and starts Level N fresh. There is no sandbox: the player's progress really changes.
- **The PIN is a deterrent, not security**: it is compiled in with `--dart-define=JUMP_PIN`, so it sits in plain text in the APK and the web JS, and the code is public (ADR 0003). There is no lockout, and the PIN is asked for on every long press. Builds without the PIN ignore the long press completely.
