import 'package:flaszki_logic/flaszki_logic.dart';

/// What a first-time explanation banner explains: Hidden Layers (PRD v1.1
/// §4.4) or one Obstacle kind (PRD v1.2 §5.9). Each shows until dismissed
/// once.
enum Intro {
  hiddenLayers('hidden', 'hiddenIntroSeen'),
  frozenFlask('frozen-flask', 'frozenFlaskIntroSeen'),
  frozenColor('frozen-color', 'frozenColorIntroSeen'),
  shuffle('shuffle', 'shuffleIntroSeen');

  const Intro(this.tag, this.seenKey);

  /// Widget key prefix: `<tag>-intro`, `<tag>-intro-ok`.
  final String tag;

  /// Its "seen" flag's key in the `settings` JSON (PRD v1.2 §8).
  final String seenKey;

  /// The intro for an Obstacle's kind.
  static Intro of(Obstacle o) => switch (o.kind) {
    ObstacleKind.frozenFlask => frozenFlask,
    ObstacleKind.frozenColor => frozenColor,
    ObstacleKind.shuffle => shuffle,
  };
}
