# Credits

Flaszki code is MIT; original assets are CC BY 4.0 (see [README](README.md)).

## Sounds

All sound effects are original work, synthesized by
[`tool/gen_sounds.py`](tool/gen_sounds.py) (numpy + ffmpeg Vorbis), by
Michał Dratkowski (Flaszki), licensed
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

| file | used for | license |
|---|---|---|
| `assets/audio/select_1.ogg` | Select: glass clink | CC BY 4.0 |
| `assets/audio/select_2.ogg` | Select: glass clink | CC BY 4.0 |
| `assets/audio/select_3.ogg` | Select: glass clink | CC BY 4.0 |
| `assets/audio/pour_1.ogg` | Pour: glug + splash | CC BY 4.0 |
| `assets/audio/pour_2.ogg` | Pour: glug + splash | CC BY 4.0 |
| `assets/audio/pour_3.ogg` | Pour: glug + splash | CC BY 4.0 |
| `assets/audio/invalid_1.ogg` | Invalid tap: muted tap | CC BY 4.0 |
| `assets/audio/seal_1.ogg` | Seal: cork pop | CC BY 4.0 |
| `assets/audio/seal_2.ogg` | Seal: cork pop | CC BY 4.0 |
| `assets/audio/seal_3.ogg` | Seal: cork pop | CC BY 4.0 |
| `assets/audio/queueAdvance_1.ogg` | Goal Queue advance: orb chime | CC BY 4.0 |
| `assets/audio/waitingCork_1.ogg` | Waiting Completed Flask: cork squeak | CC BY 4.0 |
| `assets/audio/waitingCork_2.ogg` | Waiting Completed Flask: cork squeak | CC BY 4.0 |
| `assets/audio/waitingCork_3.ogg` | Waiting Completed Flask: cork squeak | CC BY 4.0 |
| `assets/audio/solved_1.ogg` | Solved: chime arpeggio | CC BY 4.0 |
| `assets/audio/undo_1.ogg` | Undo: reverse swish | CC BY 4.0 |
| `assets/audio/reveal_1.ogg` | Hidden Layer revealed: soft glass shimmer | CC BY 4.0 |
| `assets/audio/reveal_2.ogg` | Hidden Layer revealed: soft glass shimmer | CC BY 4.0 |
| `assets/audio/reveal_3.ogg` | Hidden Layer revealed: soft glass shimmer | CC BY 4.0 |
| `assets/audio/obstacleWarning_1.ogg` | Obstacle warning: ice double tick | CC BY 4.0 |
| `assets/audio/obstacleWarning_2.ogg` | Obstacle warning: ice double tick | CC BY 4.0 |
| `assets/audio/freeze_1.ogg` | Frozen strike: ice crack + shimmer | CC BY 4.0 |
| `assets/audio/freeze_2.ogg` | Frozen strike: ice crack + shimmer | CC BY 4.0 |
| `assets/audio/freeze_3.ogg` | Frozen strike: ice crack + shimmer | CC BY 4.0 |
| `assets/audio/thaw_1.ogg` | Obstacle release: three falling drips | CC BY 4.0 |
| `assets/audio/thaw_2.ogg` | Obstacle release: three falling drips | CC BY 4.0 |
| `assets/audio/frozenTap_1.ogg` | Tap on something frozen: ice clink | CC BY 4.0 |
| `assets/audio/frozenTap_2.ogg` | Tap on something frozen: ice clink | CC BY 4.0 |
| `assets/audio/frozenTap_3.ogg` | Tap on something frozen: ice clink | CC BY 4.0 |
| `assets/audio/shuffle_1.ogg` | Shuffle strike: whoosh | CC BY 4.0 |
| `assets/audio/shuffle_2.ogg` | Shuffle strike: whoosh | CC BY 4.0 |

## Third-party assets

Third-party assets must be CC0, CC BY or OFL (fonts). List each one here:
name, author, source URL, license, and what it is used for.

- **EB Garamond** (regular + italic, variable `wght`) by The EB Garamond
  Project Authors (Georg Duffner, Octavio Pardo).
  Source: https://github.com/google/fonts/tree/main/ofl/ebgaramond
  (upstream https://github.com/octaviopardo/EBGaramond12).
  License: SIL Open Font License 1.1, see
  [assets/fonts/OFL-EBGaramond.txt](assets/fonts/OFL-EBGaramond.txt).
  Used for: "Level N", "Solved", "NEXT" and badges (Style A serif).

## App icon

The app icon (`assets/icon/`, the per-platform icon files, and the Play
listing `icon.png` and `featureGraphic.png` under `fastlane/metadata/`) is
original work drawn from `IconPainter` by `tool/render_icon.dart` and
`tool/render_store.dart`. It is **all rights reserved**, not CC BY (ADR 0003;
see README, Trademark).

## Software

Built with [Flutter](https://flutter.dev) (BSD-3-Clause). Sound plays via
[flutter_soloud](https://pub.dev/packages/flutter_soloud) (MIT; SoLoud and
miniaudio are zlib / public domain; Ogg Vorbis decoders BSD-3-Clause).
Dependency licenses are checked in CI.
