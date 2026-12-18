import 'package:flaszki/src/ui/anim/obstacle_fx.dart';
import 'package:flaszki_logic/flaszki_logic.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = FrozenFlask(k: 2, d: 2, flask: 0);
const _b = FrozenFlask(k: 5, d: 2, flask: 1);

List<ObstacleStatus> _at(int pours, {int? aGoneAt}) => [
  ObstacleStatus.at(_a, pours, aGoneAt),
  ObstacleStatus.at(_b, pours, null),
];

void main() {
  late List<ObstacleCueKind> cues;
  late ObstacleFx fx;
  var t = 0.0;

  void pour(List<ObstacleStatus> s) {
    t += 1;
    fx.pourMade(s, from: 2, to: 3, landsAt: t + 0.5, now: t);
    fx.advance(t + 0.5);
  }

  setUp(() {
    cues = [];
    t = 0;
    fx = ObstacleFx(onCue: (c) => cues.add(c.kind));
  });

  test('Countdown stepping to 1 ticks the warning', () {
    fx.reset(_at(0));
    pour(_at(1));
    expect(cues, [ObstacleCueKind.warning]);
  });

  test('next Countdown shown already at 1 after a release ticks too', () {
    fx.reset(_at(3));
    pour(_at(4)); // A released; B: 1 Pour to its strike
    expect(cues, [ObstacleCueKind.release, ObstacleCueKind.warning]);
  });

  test('next Countdown shown already at 1 after a Cancel ticks too', () {
    fx.reset(_at(3));
    pour(_at(4, aGoneAt: 4)); // A Cancelled
    expect(cues, [ObstacleCueKind.cancel, ObstacleCueKind.warning]);
  });

  test('a strike leaving n = 1 plays only the strike', () {
    const one = FrozenFlask(k: 1, d: 1, flask: 0);
    fx.reset([ObstacleStatus.at(one, 0, null)]);
    pour([ObstacleStatus.at(one, 1, null)]);
    expect(cues, [ObstacleCueKind.strike]);
  });
}
