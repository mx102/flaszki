/// Dead End check (PRD §4.4, ADR 0002).
library;

import 'board_state.dart';
import 'obstacle.dart';
import 'solver.dart';

/// Whether [state] is a proven Dead End: the exact-key solver exhausted the
/// search without a solution. Node cap hit (unknown) is not a Dead End, so a
/// solvable state is never reported.
///
/// [obstacles] is the Level's schedule and [pourCount] the Pours made to
/// reach [state] (PRD v1.2 §6): the search plays the Obstacles still to
/// strike or release, so being stuck while one is active is a Dead End.
bool isDeadEnd(
  BoardState state, {
  List<Obstacle> obstacles = const [],
  int pourCount = 0,
  int nodeCap = defaultNodeCap,
}) =>
    solve(
      state,
      nodeCap: nodeCap,
      visited: VisitedKey.exact,
      obstacles: obstacles,
      pourCount: pourCount,
    ).result ==
    Solvability.unsolvable;
