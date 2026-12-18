# PROTOTYPE results — solver cost with Obstacles (flaszki#70)

Throwaway, never merged. Machine: Apple M4, Dart 3.14.0, Node 26.7 (V8 stands in for Chrome).
Bench: `prototype/obstacle_solver_bench.dart` (copy of `lib/src/solver.dart` + simulated Frozen Flask / Frozen Color).
Real Levels from `generate(n)` (Levels ≥ 250 curve: C12/C11/C10/C8 ×1, C7/C6 ×2, 2 empty), each with every target × k ∈ {1,3,6,12,24} × D ∈ {2,4,6}. nodeCap 50 000.
Shuffle not simulated: it changes only slots, never solvability (#68).

## Variants

- **ref**: visited key = board hash + queue pos + phase (Pours made while the Obstacle is pending; one END value once released or Cancelled) + Frozen Flask target identity; ADR 0002 identity prunes (uniform→empty, >1 empty target) relaxed while pending, because a wasted Pour now advances the Countdown.
- **depth**: same key, ADR prunes unchanged.
- **flat**: ADR 0002 key unchanged (no phase); Obstacle only in move generation.

All three only return real paths (moves are checked against the actual Pour count), so none can accept an unsolvable Level; a weaker key/prune can only reject falsely.

## Summary (hardest config, C12 ×1 E2; per verify call)

| variant | AOT p95 / max ms | wasm p95 / max | dart2js p95 / max | cap hits | false rejects vs ref |
|---|---|---|---|---|---|
| baseline (no Obstacle) | 0.6 / 3.4 | 0.8 / 2.6 | 5 / 16 | 0 | – |
| flat | 0.6 / 7.6 | 1.5 / 7.7 | 9 / 50 | 0 | 50 / 62 400 |
| depth | 1.8 / 50.5 | 2.4 / 61.6 | 16 / 317 | 7 | 12 / 62 400 |
| ref | 1.2 / 65.3 | 2.4 / 62.8 | 14 / 426 | 73 | – |

(AOT over Levels 250–849; wasm/dart2js over 250–399.) verdictHash identical on AOT, wasm and dart2js (72291432 for 250–399): deterministic.

Findings:
- Obstacles almost never make an accepted deal unsolvable: ref proved **0** unsolvable out of ~270 000 (target, k, D) draws; only failures are cap hits (≤ 0.15%, C12/C11 ×1, Frozen Flask, late k). A seeded Obstacle pass needs 1 draw at p95 and max in every config.
- Cost stays inside ADR 0002's budget on AOT/wasm in every variant (max ~65 ms on M4). dart2js worst single call: flat 50 ms, depth/ref 317–426 ms (same order as ADR 0002's accepted 444 ms dart2js tail; hidden by pre-generation).
- flat is ~8× cheaper in the tail and changes nothing in the key; its extra false rejects (~0.1%) just cost one redraw.
- Exactness (needed by a Dead End check, not by the generator) requires the ref semantics: phase in key, Frozen Flask identity in key, identity prunes off while pending.


## Raw: aot600


Levels 250..849, nodeCap 50000, k in [1, 3, 6, 12, 24], D in [2, 4, 6], every target. Total 107599 ms. verdictHash 932651508

## Baseline (no Obstacle), same deals

| config | Levels | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|
| C8 x1 E2 | 120 | 39/71/180 | 0.0/0.1/0.1 |
| C12 x1 E2 | 160 | 124/603/3078 | 0.1/0.6/3.4 |
| C10 x1 E2 | 80 | 64/407/742 | 0.1/0.4/0.7 |
| C7 x2 E2 | 80 | 75/165/1317 | 0.1/0.2/1.8 |
| C11 x1 E2 | 80 | 79/385/1749 | 0.1/0.4/2.1 |
| C6 x2 E2 | 80 | 57/85/131 | 0.1/0.1/0.2 |

## Per verify call, by variant

| config | Obstacle | variant | calls | solvable | unsolvable | cap hit | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 12000 | 12000 | 0 | 0 | 74/545/6996 | 0.0/0.4/7.2 |
| C10 x1 E2 | FrozenColor | flat | 12000 | 12000 | 0 | 0 | 65/407/1329 | 0.0/0.3/1.5 |
| C10 x1 E2 | FrozenColor | ref | 12000 | 12000 | 0 | 0 | 75/529/3751 | 0.0/0.4/2.4 |
| C10 x1 E2 | FrozenFlask | depth | 14400 | 14390 | 10 | 0 | 74/545/11966 | 0.0/0.4/8.6 |
| C10 x1 E2 | FrozenFlask | flat | 14400 | 14384 | 16 | 0 | 65/407/1323 | 0.0/0.3/1.5 |
| C10 x1 E2 | FrozenFlask | ref | 14400 | 14400 | 0 | 0 | 75/527/7999 | 0.0/0.4/5.1 |
| C11 x1 E2 | FrozenColor | depth | 13200 | 13197 | 3 | 0 | 96/785/28906 | 0.1/0.6/26.9 |
| C11 x1 E2 | FrozenColor | flat | 13200 | 13180 | 20 | 0 | 87/473/2474 | 0.0/0.3/2.6 |
| C11 x1 E2 | FrozenColor | ref | 13200 | 13200 | 0 | 0 | 93/817/34472 | 0.1/0.6/32.7 |
| C11 x1 E2 | FrozenFlask | depth | 15600 | 15589 | 11 | 0 | 95/797/47530 | 0.1/0.6/43.0 |
| C11 x1 E2 | FrozenFlask | flat | 15600 | 15563 | 37 | 0 | 87/469/3567 | 0.0/0.3/3.7 |
| C11 x1 E2 | FrozenFlask | ref | 15600 | 15594 | 0 | 6 | 93/802/50000 | 0.1/0.6/47.8 |
| C12 x1 E2 | FrozenColor | depth | 28800 | 28799 | 1 | 0 | 138/1941/39035 | 0.1/1.8/39.8 |
| C12 x1 E2 | FrozenColor | flat | 28800 | 28789 | 11 | 0 | 125/692/6419 | 0.1/0.6/6.4 |
| C12 x1 E2 | FrozenColor | ref | 28800 | 28777 | 0 | 23 | 131/1416/50000 | 0.1/1.2/53.2 |
| C12 x1 E2 | FrozenFlask | depth | 33600 | 33582 | 11 | 7 | 137/1941/50000 | 0.1/1.8/50.5 |
| C12 x1 E2 | FrozenFlask | flat | 33600 | 33561 | 39 | 0 | 124/683/6615 | 0.1/0.6/7.6 |
| C12 x1 E2 | FrozenFlask | ref | 33600 | 33550 | 0 | 50 | 132/1493/50000 | 0.1/1.2/65.3 |
| C6 x2 E2 | FrozenColor | depth | 7200 | 7200 | 0 | 0 | 64/106/159 | 0.0/0.1/0.3 |
| C6 x2 E2 | FrozenColor | flat | 7200 | 7200 | 0 | 0 | 57/95/142 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenColor | ref | 7200 | 7200 | 0 | 0 | 65/106/159 | 0.0/0.1/0.3 |
| C6 x2 E2 | FrozenFlask | depth | 16800 | 16800 | 0 | 0 | 64/106/160 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenFlask | flat | 16800 | 16800 | 0 | 0 | 57/95/160 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenFlask | ref | 16800 | 16800 | 0 | 0 | 65/105/160 | 0.0/0.1/0.2 |
| C7 x2 E2 | FrozenColor | depth | 8400 | 8400 | 0 | 0 | 82/189/1343 | 0.1/0.2/1.8 |
| C7 x2 E2 | FrozenColor | flat | 8400 | 8400 | 0 | 0 | 75/166/1333 | 0.1/0.2/2.0 |
| C7 x2 E2 | FrozenColor | ref | 8400 | 8400 | 0 | 0 | 83/213/1343 | 0.1/0.2/1.8 |
| C7 x2 E2 | FrozenFlask | depth | 19200 | 19200 | 0 | 0 | 83/205/1343 | 0.1/0.2/2.2 |
| C7 x2 E2 | FrozenFlask | flat | 19200 | 19200 | 0 | 0 | 75/193/1856 | 0.1/0.2/2.7 |
| C7 x2 E2 | FrozenFlask | ref | 19200 | 19200 | 0 | 0 | 83/213/1343 | 0.1/0.2/2.4 |
| C8 x1 E2 | FrozenColor | depth | 14400 | 14400 | 0 | 0 | 46/120/1317 | 0.0/0.1/0.7 |
| C8 x1 E2 | FrozenColor | flat | 14400 | 14399 | 1 | 0 | 40/84/849 | 0.0/0.0/0.7 |
| C8 x1 E2 | FrozenColor | ref | 14400 | 14400 | 0 | 0 | 50/89/1294 | 0.0/0.0/0.8 |
| C8 x1 E2 | FrozenFlask | depth | 18000 | 17979 | 21 | 0 | 46/115/1592 | 0.0/0.1/0.8 |
| C8 x1 E2 | FrozenFlask | flat | 18000 | 17962 | 38 | 0 | 40/82/592 | 0.0/0.0/0.4 |
| C8 x1 E2 | FrozenFlask | ref | 18000 | 18000 | 0 | 0 | 50/89/3810 | 0.0/0.0/2.2 |

## False rejects vs ref (ref solvable, variant not)

| config | Obstacle | variant | false rejects / calls | ref cap hit, variant solved |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 0 / 12000 | 0 |
| C10 x1 E2 | FrozenColor | flat | 0 / 12000 | 0 |
| C10 x1 E2 | FrozenFlask | depth | 10 / 14400 | 0 |
| C10 x1 E2 | FrozenFlask | flat | 16 / 14400 | 0 |
| C11 x1 E2 | FrozenColor | depth | 3 / 13200 | 0 |
| C11 x1 E2 | FrozenColor | flat | 20 / 13200 | 0 |
| C11 x1 E2 | FrozenFlask | depth | 11 / 15600 | 6 |
| C11 x1 E2 | FrozenFlask | flat | 37 / 15600 | 6 |
| C12 x1 E2 | FrozenColor | depth | 1 / 28800 | 23 |
| C12 x1 E2 | FrozenColor | flat | 11 / 28800 | 23 |
| C12 x1 E2 | FrozenFlask | depth | 11 / 33600 | 43 |
| C12 x1 E2 | FrozenFlask | flat | 39 / 33600 | 50 |
| C6 x2 E2 | FrozenColor | depth | 0 / 7200 | 0 |
| C6 x2 E2 | FrozenColor | flat | 0 / 7200 | 0 |
| C6 x2 E2 | FrozenFlask | depth | 0 / 16800 | 0 |
| C6 x2 E2 | FrozenFlask | flat | 0 / 16800 | 0 |
| C7 x2 E2 | FrozenColor | depth | 0 / 8400 | 0 |
| C7 x2 E2 | FrozenColor | flat | 0 / 8400 | 0 |
| C7 x2 E2 | FrozenFlask | depth | 0 / 19200 | 0 |
| C7 x2 E2 | FrozenFlask | flat | 0 / 19200 | 0 |
| C8 x1 E2 | FrozenColor | depth | 0 / 14400 | 0 |
| C8 x1 E2 | FrozenColor | flat | 1 / 14400 | 0 |
| C8 x1 E2 | FrozenFlask | depth | 21 / 18000 | 0 |
| C8 x1 E2 | FrozenFlask | flat | 38 / 18000 | 0 |

## ref solvable rate by k and D

| config | Obstacle | k | D | solvable / calls |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | k12 | D2 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D4 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D6 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D2 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D4 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D6 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D2 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D4 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D6 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D2 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D4 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D6 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D2 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D4 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D6 | 800 / 800 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D2 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D4 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D6 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D2 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D4 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D6 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D2 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D4 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D6 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D2 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D4 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D6 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D2 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D4 | 960 / 960 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D6 | 960 / 960 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D2 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D4 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D6 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D2 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D4 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D6 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D2 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D4 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D6 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D2 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D4 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D6 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D2 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D4 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D6 | 880 / 880 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D2 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D4 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D6 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D2 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D4 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D6 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D2 | 1038 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D4 | 1038 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D6 | 1038 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D2 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D4 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D6 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D2 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D4 | 1040 / 1040 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D6 | 1040 / 1040 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D2 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D4 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D6 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D2 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D4 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D6 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D2 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D4 | 1909 / 1920 (99%) |
| C12 x1 E2 | FrozenColor | k24 | D6 | 1908 / 1920 (99%) |
| C12 x1 E2 | FrozenColor | k3 | D2 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D4 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D6 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D2 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D4 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D6 | 1920 / 1920 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D2 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D4 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D6 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D2 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D4 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D6 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k24 | D2 | 2232 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k24 | D4 | 2219 / 2240 (99%) |
| C12 x1 E2 | FrozenFlask | k24 | D6 | 2219 / 2240 (99%) |
| C12 x1 E2 | FrozenFlask | k3 | D2 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D4 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D6 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D2 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D4 | 2240 / 2240 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D6 | 2240 / 2240 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D2 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D4 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D6 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D2 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D4 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D6 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D2 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D4 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D6 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D2 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D4 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D6 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D2 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D4 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D6 | 480 / 480 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D2 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D4 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D6 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D2 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D4 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D6 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D2 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D4 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D6 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D2 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D4 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D6 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D2 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D4 | 1120 / 1120 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D6 | 1120 / 1120 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D2 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D4 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D6 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D2 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D4 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D6 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D2 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D4 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D6 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D2 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D4 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D6 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D2 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D4 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D6 | 560 / 560 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D2 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D4 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D6 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D2 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D4 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D6 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D2 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D4 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D6 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D2 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D4 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D6 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D2 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D4 | 1280 / 1280 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D6 | 1280 / 1280 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D2 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D4 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D6 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D2 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D4 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D6 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D2 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D4 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D6 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D2 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D4 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D6 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D2 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D4 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D6 | 960 / 960 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D2 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D4 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D6 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D2 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D4 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D6 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D2 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D4 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D6 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D2 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D4 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D6 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D2 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D4 | 1200 / 1200 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D6 | 1200 / 1200 (100%) |

## Simulated Obstacle pass per Level (ref; random draws from the grid until one verifies)

| config | Obstacle | Levels | tries p50/p95/max | ms p50/p95/max | Levels with no solvable draw |
|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | 80 | 1/1/1 | 0.0/0.3/0.7 | 0 |
| C10 x1 E2 | FrozenFlask | 80 | 1/1/1 | 0.0/0.4/1.1 | 0 |
| C11 x1 E2 | FrozenColor | 80 | 1/1/1 | 0.1/0.5/5.4 | 0 |
| C11 x1 E2 | FrozenFlask | 80 | 1/1/1 | 0.1/0.6/2.3 | 0 |
| C12 x1 E2 | FrozenColor | 160 | 1/1/1 | 0.1/0.7/12.7 | 0 |
| C12 x1 E2 | FrozenFlask | 160 | 1/1/1 | 0.1/1.2/27.4 | 0 |
| C6 x2 E2 | FrozenColor | 80 | 1/1/1 | 0.0/0.1/0.1 | 0 |
| C6 x2 E2 | FrozenFlask | 80 | 1/1/1 | 0.0/0.1/0.1 | 0 |
| C7 x2 E2 | FrozenColor | 80 | 1/1/1 | 0.1/0.2/1.7 | 0 |
| C7 x2 E2 | FrozenFlask | 80 | 1/1/1 | 0.1/0.2/1.7 | 0 |
| C8 x1 E2 | FrozenColor | 120 | 1/1/1 | 0.0/0.0/0.3 | 0 |
| C8 x1 E2 | FrozenFlask | 120 | 1/1/1 | 0.0/0.0/2.2 | 0 |

## Raw: wasm150


Levels 250..399, nodeCap 50000, k in [1, 3, 6, 12, 24], D in [2, 4, 6], every target. Total 29884 ms. verdictHash 72291432

## Baseline (no Obstacle), same deals

| config | Levels | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|
| C8 x1 E2 | 30 | 38/63/86 | 0.0/0.1/0.2 |
| C12 x1 E2 | 40 | 135/752/2034 | 0.1/0.8/2.6 |
| C10 x1 E2 | 20 | 78/236/742 | 0.1/0.3/0.8 |
| C7 x2 E2 | 20 | 72/105/113 | 0.1/0.2/0.2 |
| C11 x1 E2 | 20 | 92/176/483 | 0.1/0.2/0.6 |
| C6 x2 E2 | 20 | 58/72/80 | 0.1/0.1/0.1 |

## Per verify call, by variant

| config | Obstacle | variant | calls | solvable | unsolvable | cap hit | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 3000 | 3000 | 0 | 0 | 86/742/6996 | 0.0/0.7/6.4 |
| C10 x1 E2 | FrozenColor | flat | 3000 | 3000 | 0 | 0 | 78/336/958 | 0.0/0.3/1.9 |
| C10 x1 E2 | FrozenColor | ref | 3000 | 3000 | 0 | 0 | 86/748/3751 | 0.0/0.6/2.7 |
| C10 x1 E2 | FrozenFlask | depth | 3600 | 3597 | 3 | 0 | 87/742/11966 | 0.0/0.7/10.2 |
| C10 x1 E2 | FrozenFlask | flat | 3600 | 3596 | 4 | 0 | 78/358/957 | 0.0/0.3/1.0 |
| C10 x1 E2 | FrozenFlask | ref | 3600 | 3600 | 0 | 0 | 86/747/7999 | 0.0/0.6/5.8 |
| C11 x1 E2 | FrozenColor | depth | 3300 | 3300 | 0 | 0 | 103/485/1464 | 0.1/0.4/1.2 |
| C11 x1 E2 | FrozenColor | flat | 3300 | 3299 | 1 | 0 | 92/440/898 | 0.0/0.4/0.8 |
| C11 x1 E2 | FrozenColor | ref | 3300 | 3300 | 0 | 0 | 97/235/515 | 0.1/0.2/0.6 |
| C11 x1 E2 | FrozenFlask | depth | 3900 | 3898 | 2 | 0 | 102/485/1508 | 0.1/0.4/1.6 |
| C11 x1 E2 | FrozenFlask | flat | 3900 | 3897 | 3 | 0 | 92/443/3567 | 0.1/0.4/4.5 |
| C11 x1 E2 | FrozenFlask | ref | 3900 | 3900 | 0 | 0 | 98/247/515 | 0.1/0.2/0.6 |
| C12 x1 E2 | FrozenColor | depth | 7200 | 7199 | 1 | 0 | 136/2146/27360 | 0.1/2.4/33.2 |
| C12 x1 E2 | FrozenColor | flat | 7200 | 7189 | 11 | 0 | 133/1409/6419 | 0.1/1.5/7.6 |
| C12 x1 E2 | FrozenColor | ref | 7200 | 7200 | 0 | 0 | 138/2051/30892 | 0.1/2.3/39.6 |
| C12 x1 E2 | FrozenFlask | depth | 8400 | 8395 | 5 | 0 | 135/2121/39746 | 0.1/2.3/61.6 |
| C12 x1 E2 | FrozenFlask | flat | 8400 | 8380 | 20 | 0 | 132/1238/6414 | 0.1/1.4/7.7 |
| C12 x1 E2 | FrozenFlask | ref | 8400 | 8389 | 0 | 11 | 138/2055/50000 | 0.1/2.4/62.8 |
| C6 x2 E2 | FrozenColor | depth | 1800 | 1800 | 0 | 0 | 65/92/134 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenColor | flat | 1800 | 1800 | 0 | 0 | 57/80/134 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenColor | ref | 1800 | 1800 | 0 | 0 | 65/92/134 | 0.1/0.1/0.2 |
| C6 x2 E2 | FrozenFlask | depth | 4200 | 4200 | 0 | 0 | 65/92/106 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenFlask | flat | 4200 | 4200 | 0 | 0 | 57/80/103 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenFlask | ref | 4200 | 4200 | 0 | 0 | 65/92/106 | 0.1/0.1/0.2 |
| C7 x2 E2 | FrozenColor | depth | 2100 | 2100 | 0 | 0 | 80/118/255 | 0.1/0.1/0.3 |
| C7 x2 E2 | FrozenColor | flat | 2100 | 2100 | 0 | 0 | 72/113/315 | 0.1/0.1/0.4 |
| C7 x2 E2 | FrozenColor | ref | 2100 | 2100 | 0 | 0 | 80/118/255 | 0.1/0.1/0.4 |
| C7 x2 E2 | FrozenFlask | depth | 4800 | 4800 | 0 | 0 | 80/118/902 | 0.1/0.1/1.5 |
| C7 x2 E2 | FrozenFlask | flat | 4800 | 4800 | 0 | 0 | 72/113/1856 | 0.1/0.1/3.3 |
| C7 x2 E2 | FrozenFlask | ref | 4800 | 4800 | 0 | 0 | 80/118/902 | 0.1/0.1/1.6 |
| C8 x1 E2 | FrozenColor | depth | 3600 | 3600 | 0 | 0 | 47/102/478 | 0.0/0.1/0.3 |
| C8 x1 E2 | FrozenColor | flat | 3600 | 3599 | 1 | 0 | 40/83/849 | 0.0/0.0/0.8 |
| C8 x1 E2 | FrozenColor | ref | 3600 | 3600 | 0 | 0 | 49/79/191 | 0.0/0.0/0.2 |
| C8 x1 E2 | FrozenFlask | depth | 4500 | 4498 | 2 | 0 | 46/100/545 | 0.0/0.1/0.4 |
| C8 x1 E2 | FrozenFlask | flat | 4500 | 4492 | 8 | 0 | 40/82/549 | 0.0/0.0/0.4 |
| C8 x1 E2 | FrozenFlask | ref | 4500 | 4500 | 0 | 0 | 49/79/152 | 0.0/0.0/0.3 |

## False rejects vs ref (ref solvable, variant not)

| config | Obstacle | variant | false rejects / calls | ref cap hit, variant solved |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 0 / 3000 | 0 |
| C10 x1 E2 | FrozenColor | flat | 0 / 3000 | 0 |
| C10 x1 E2 | FrozenFlask | depth | 3 / 3600 | 0 |
| C10 x1 E2 | FrozenFlask | flat | 4 / 3600 | 0 |
| C11 x1 E2 | FrozenColor | depth | 0 / 3300 | 0 |
| C11 x1 E2 | FrozenColor | flat | 1 / 3300 | 0 |
| C11 x1 E2 | FrozenFlask | depth | 2 / 3900 | 0 |
| C11 x1 E2 | FrozenFlask | flat | 3 / 3900 | 0 |
| C12 x1 E2 | FrozenColor | depth | 1 / 7200 | 0 |
| C12 x1 E2 | FrozenColor | flat | 11 / 7200 | 0 |
| C12 x1 E2 | FrozenFlask | depth | 5 / 8400 | 11 |
| C12 x1 E2 | FrozenFlask | flat | 20 / 8400 | 11 |
| C6 x2 E2 | FrozenColor | depth | 0 / 1800 | 0 |
| C6 x2 E2 | FrozenColor | flat | 0 / 1800 | 0 |
| C6 x2 E2 | FrozenFlask | depth | 0 / 4200 | 0 |
| C6 x2 E2 | FrozenFlask | flat | 0 / 4200 | 0 |
| C7 x2 E2 | FrozenColor | depth | 0 / 2100 | 0 |
| C7 x2 E2 | FrozenColor | flat | 0 / 2100 | 0 |
| C7 x2 E2 | FrozenFlask | depth | 0 / 4800 | 0 |
| C7 x2 E2 | FrozenFlask | flat | 0 / 4800 | 0 |
| C8 x1 E2 | FrozenColor | depth | 0 / 3600 | 0 |
| C8 x1 E2 | FrozenColor | flat | 1 / 3600 | 0 |
| C8 x1 E2 | FrozenFlask | depth | 2 / 4500 | 0 |
| C8 x1 E2 | FrozenFlask | flat | 8 / 4500 | 0 |

## ref solvable rate by k and D

| config | Obstacle | k | D | solvable / calls |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | k12 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D6 | 240 / 240 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D6 | 260 / 260 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k24 | D2 | 557 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k24 | D4 | 556 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k24 | D6 | 556 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k3 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D6 | 560 / 560 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D6 | 280 / 280 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D6 | 320 / 320 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D6 | 300 / 300 (100%) |

## Simulated Obstacle pass per Level (ref; random draws from the grid until one verifies)

| config | Obstacle | Levels | tries p50/p95/max | ms p50/p95/max | Levels with no solvable draw |
|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | 20 | 1/1/1 | 0.0/0.4/0.6 | 0 |
| C10 x1 E2 | FrozenFlask | 20 | 1/1/1 | 0.1/0.2/0.7 | 0 |
| C11 x1 E2 | FrozenColor | 20 | 1/1/1 | 0.1/0.3/0.4 | 0 |
| C11 x1 E2 | FrozenFlask | 20 | 1/1/1 | 0.1/0.2/0.5 | 0 |
| C12 x1 E2 | FrozenColor | 40 | 1/1/1 | 0.1/0.6/6.6 | 0 |
| C12 x1 E2 | FrozenFlask | 40 | 1/1/1 | 0.1/2.2/2.5 | 0 |
| C6 x2 E2 | FrozenColor | 20 | 1/1/1 | 0.1/0.1/0.1 | 0 |
| C6 x2 E2 | FrozenFlask | 20 | 1/1/1 | 0.0/0.1/0.1 | 0 |
| C7 x2 E2 | FrozenColor | 20 | 1/1/1 | 0.1/0.1/0.1 | 0 |
| C7 x2 E2 | FrozenFlask | 20 | 1/1/1 | 0.1/0.1/0.1 | 0 |
| C8 x1 E2 | FrozenColor | 30 | 1/1/1 | 0.0/0.0/0.0 | 0 |
| C8 x1 E2 | FrozenFlask | 30 | 1/1/1 | 0.0/0.1/0.1 | 0 |

## Raw: js150


Levels 250..399, nodeCap 50000, k in [1, 3, 6, 12, 24], D in [2, 4, 6], every target. Total 201887 ms. verdictHash 72291432

## Baseline (no Obstacle), same deals

| config | Levels | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|
| C8 x1 E2 | 30 | 38/63/86 | 0.0/1.0/2.0 |
| C12 x1 E2 | 40 | 135/752/2034 | 1.0/5.0/16.0 |
| C10 x1 E2 | 20 | 78/236/742 | 1.0/2.0/5.0 |
| C7 x2 E2 | 20 | 72/105/113 | 0.0/1.0/1.0 |
| C11 x1 E2 | 20 | 92/176/483 | 0.0/1.0/3.0 |
| C6 x2 E2 | 20 | 58/72/80 | 0.0/1.0/1.0 |

## Per verify call, by variant

| config | Obstacle | variant | calls | solvable | unsolvable | cap hit | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 3000 | 3000 | 0 | 0 | 86/742/6996 | 1.0/5.0/46.0 |
| C10 x1 E2 | FrozenColor | flat | 3000 | 3000 | 0 | 0 | 78/336/958 | 0.0/2.0/7.0 |
| C10 x1 E2 | FrozenColor | ref | 3000 | 3000 | 0 | 0 | 86/748/3751 | 0.0/5.0/22.0 |
| C10 x1 E2 | FrozenFlask | depth | 3600 | 3597 | 3 | 0 | 87/742/11966 | 1.0/5.0/73.0 |
| C10 x1 E2 | FrozenFlask | flat | 3600 | 3596 | 4 | 0 | 78/358/957 | 0.0/2.0/7.0 |
| C10 x1 E2 | FrozenFlask | ref | 3600 | 3600 | 0 | 0 | 86/747/7999 | 0.0/5.0/43.0 |
| C11 x1 E2 | FrozenColor | depth | 3300 | 3300 | 0 | 0 | 103/485/1464 | 1.0/3.0/10.0 |
| C11 x1 E2 | FrozenColor | flat | 3300 | 3299 | 1 | 0 | 92/440/898 | 0.0/3.0/6.0 |
| C11 x1 E2 | FrozenColor | ref | 3300 | 3300 | 0 | 0 | 97/235/515 | 0.0/2.0/4.0 |
| C11 x1 E2 | FrozenFlask | depth | 3900 | 3898 | 2 | 0 | 102/485/1508 | 0.0/3.0/10.0 |
| C11 x1 E2 | FrozenFlask | flat | 3900 | 3897 | 3 | 0 | 92/443/3567 | 0.0/3.0/30.0 |
| C11 x1 E2 | FrozenFlask | ref | 3900 | 3900 | 0 | 0 | 98/247/515 | 0.0/2.0/5.0 |
| C12 x1 E2 | FrozenColor | depth | 7200 | 7199 | 1 | 0 | 136/2146/27360 | 1.0/16.0/228.0 |
| C12 x1 E2 | FrozenColor | flat | 7200 | 7189 | 11 | 0 | 133/1409/6419 | 1.0/9.0/50.0 |
| C12 x1 E2 | FrozenColor | ref | 7200 | 7200 | 0 | 0 | 138/2051/30892 | 1.0/13.0/267.0 |
| C12 x1 E2 | FrozenFlask | depth | 8400 | 8395 | 5 | 0 | 135/2121/39746 | 1.0/16.0/317.0 |
| C12 x1 E2 | FrozenFlask | flat | 8400 | 8380 | 20 | 0 | 132/1238/6414 | 1.0/9.0/48.0 |
| C12 x1 E2 | FrozenFlask | ref | 8400 | 8389 | 0 | 11 | 138/2055/50000 | 1.0/14.0/426.0 |
| C6 x2 E2 | FrozenColor | depth | 1800 | 1800 | 0 | 0 | 65/92/134 | 0.0/1.0/1.0 |
| C6 x2 E2 | FrozenColor | flat | 1800 | 1800 | 0 | 0 | 57/80/134 | 0.0/1.0/1.0 |
| C6 x2 E2 | FrozenColor | ref | 1800 | 1800 | 0 | 0 | 65/92/134 | 0.0/1.0/1.0 |
| C6 x2 E2 | FrozenFlask | depth | 4200 | 4200 | 0 | 0 | 65/92/106 | 0.0/1.0/1.0 |
| C6 x2 E2 | FrozenFlask | flat | 4200 | 4200 | 0 | 0 | 57/80/103 | 0.0/1.0/1.0 |
| C6 x2 E2 | FrozenFlask | ref | 4200 | 4200 | 0 | 0 | 65/92/106 | 0.0/1.0/1.0 |
| C7 x2 E2 | FrozenColor | depth | 2100 | 2100 | 0 | 0 | 80/118/255 | 0.0/1.0/3.0 |
| C7 x2 E2 | FrozenColor | flat | 2100 | 2100 | 0 | 0 | 72/113/315 | 0.0/1.0/3.0 |
| C7 x2 E2 | FrozenColor | ref | 2100 | 2100 | 0 | 0 | 80/118/255 | 0.0/1.0/3.0 |
| C7 x2 E2 | FrozenFlask | depth | 4800 | 4800 | 0 | 0 | 80/118/902 | 0.0/1.0/10.0 |
| C7 x2 E2 | FrozenFlask | flat | 4800 | 4800 | 0 | 0 | 72/113/1856 | 0.0/1.0/23.0 |
| C7 x2 E2 | FrozenFlask | ref | 4800 | 4800 | 0 | 0 | 80/118/902 | 0.0/1.0/11.0 |
| C8 x1 E2 | FrozenColor | depth | 3600 | 3600 | 0 | 0 | 47/102/478 | 0.0/1.0/3.0 |
| C8 x1 E2 | FrozenColor | flat | 3600 | 3599 | 1 | 0 | 40/83/849 | 0.0/1.0/5.0 |
| C8 x1 E2 | FrozenColor | ref | 3600 | 3600 | 0 | 0 | 49/79/191 | 0.0/1.0/2.0 |
| C8 x1 E2 | FrozenFlask | depth | 4500 | 4498 | 2 | 0 | 46/100/545 | 0.0/1.0/2.0 |
| C8 x1 E2 | FrozenFlask | flat | 4500 | 4492 | 8 | 0 | 40/82/549 | 0.0/1.0/3.0 |
| C8 x1 E2 | FrozenFlask | ref | 4500 | 4500 | 0 | 0 | 49/79/152 | 0.0/1.0/2.0 |

## False rejects vs ref (ref solvable, variant not)

| config | Obstacle | variant | false rejects / calls | ref cap hit, variant solved |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 0 / 3000 | 0 |
| C10 x1 E2 | FrozenColor | flat | 0 / 3000 | 0 |
| C10 x1 E2 | FrozenFlask | depth | 3 / 3600 | 0 |
| C10 x1 E2 | FrozenFlask | flat | 4 / 3600 | 0 |
| C11 x1 E2 | FrozenColor | depth | 0 / 3300 | 0 |
| C11 x1 E2 | FrozenColor | flat | 1 / 3300 | 0 |
| C11 x1 E2 | FrozenFlask | depth | 2 / 3900 | 0 |
| C11 x1 E2 | FrozenFlask | flat | 3 / 3900 | 0 |
| C12 x1 E2 | FrozenColor | depth | 1 / 7200 | 0 |
| C12 x1 E2 | FrozenColor | flat | 11 / 7200 | 0 |
| C12 x1 E2 | FrozenFlask | depth | 5 / 8400 | 11 |
| C12 x1 E2 | FrozenFlask | flat | 20 / 8400 | 11 |
| C6 x2 E2 | FrozenColor | depth | 0 / 1800 | 0 |
| C6 x2 E2 | FrozenColor | flat | 0 / 1800 | 0 |
| C6 x2 E2 | FrozenFlask | depth | 0 / 4200 | 0 |
| C6 x2 E2 | FrozenFlask | flat | 0 / 4200 | 0 |
| C7 x2 E2 | FrozenColor | depth | 0 / 2100 | 0 |
| C7 x2 E2 | FrozenColor | flat | 0 / 2100 | 0 |
| C7 x2 E2 | FrozenFlask | depth | 0 / 4800 | 0 |
| C7 x2 E2 | FrozenFlask | flat | 0 / 4800 | 0 |
| C8 x1 E2 | FrozenColor | depth | 0 / 3600 | 0 |
| C8 x1 E2 | FrozenColor | flat | 1 / 3600 | 0 |
| C8 x1 E2 | FrozenFlask | depth | 2 / 4500 | 0 |
| C8 x1 E2 | FrozenFlask | flat | 8 / 4500 | 0 |

## ref solvable rate by k and D

| config | Obstacle | k | D | solvable / calls |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | k12 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D6 | 240 / 240 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D6 | 260 / 260 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k24 | D2 | 557 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k24 | D4 | 556 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k24 | D6 | 556 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k3 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D6 | 560 / 560 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D6 | 280 / 280 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D6 | 320 / 320 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D6 | 300 / 300 (100%) |

## Simulated Obstacle pass per Level (ref; random draws from the grid until one verifies)

| config | Obstacle | Levels | tries p50/p95/max | ms p50/p95/max | Levels with no solvable draw |
|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | 20 | 1/1/1 | 1.0/3.0/5.0 | 0 |
| C10 x1 E2 | FrozenFlask | 20 | 1/1/1 | 0.0/2.0/9.0 | 0 |
| C11 x1 E2 | FrozenColor | 20 | 1/1/1 | 1.0/1.0/3.0 | 0 |
| C11 x1 E2 | FrozenFlask | 20 | 1/1/1 | 1.0/1.0/3.0 | 0 |
| C12 x1 E2 | FrozenColor | 40 | 1/1/1 | 1.0/5.0/42.0 | 0 |
| C12 x1 E2 | FrozenFlask | 40 | 1/1/1 | 1.0/13.0/19.0 | 0 |
| C6 x2 E2 | FrozenColor | 20 | 1/1/1 | 0.0/1.0/1.0 | 0 |
| C6 x2 E2 | FrozenFlask | 20 | 1/1/1 | 0.0/1.0/1.0 | 0 |
| C7 x2 E2 | FrozenColor | 20 | 1/1/1 | 0.0/1.0/1.0 | 0 |
| C7 x2 E2 | FrozenFlask | 20 | 1/1/1 | 0.0/1.0/1.0 | 0 |
| C8 x1 E2 | FrozenColor | 30 | 1/1/1 | 0.0/1.0/1.0 | 0 |
| C8 x1 E2 | FrozenFlask | 30 | 1/1/1 | 0.0/1.0/1.0 | 0 |

## Raw: aot150


Levels 250..399, nodeCap 50000, k in [1, 3, 6, 12, 24], D in [2, 4, 6], every target. Total 27870 ms. verdictHash 72291432

## Baseline (no Obstacle), same deals

| config | Levels | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|
| C8 x1 E2 | 30 | 38/63/86 | 0.0/0.1/0.1 |
| C12 x1 E2 | 40 | 135/752/2034 | 0.1/0.8/2.2 |
| C10 x1 E2 | 20 | 78/236/742 | 0.1/0.2/0.7 |
| C7 x2 E2 | 20 | 72/105/113 | 0.1/0.1/0.1 |
| C11 x1 E2 | 20 | 92/176/483 | 0.1/0.2/0.5 |
| C6 x2 E2 | 20 | 58/72/80 | 0.1/0.1/0.1 |

## Per verify call, by variant

| config | Obstacle | variant | calls | solvable | unsolvable | cap hit | nodes p50/p95/max | ms p50/p95/max |
|---|---|---|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 3000 | 3000 | 0 | 0 | 86/742/6996 | 0.0/0.6/5.5 |
| C10 x1 E2 | FrozenColor | flat | 3000 | 3000 | 0 | 0 | 78/336/958 | 0.0/0.3/0.9 |
| C10 x1 E2 | FrozenColor | ref | 3000 | 3000 | 0 | 0 | 86/748/3751 | 0.0/0.6/6.7 |
| C10 x1 E2 | FrozenFlask | depth | 3600 | 3597 | 3 | 0 | 87/742/11966 | 0.0/0.6/8.9 |
| C10 x1 E2 | FrozenFlask | flat | 3600 | 3596 | 4 | 0 | 78/358/957 | 0.0/0.3/0.9 |
| C10 x1 E2 | FrozenFlask | ref | 3600 | 3600 | 0 | 0 | 86/747/7999 | 0.0/0.5/5.4 |
| C11 x1 E2 | FrozenColor | depth | 3300 | 3300 | 0 | 0 | 103/485/1464 | 0.1/0.4/1.2 |
| C11 x1 E2 | FrozenColor | flat | 3300 | 3299 | 1 | 0 | 92/440/898 | 0.1/0.3/0.7 |
| C11 x1 E2 | FrozenColor | ref | 3300 | 3300 | 0 | 0 | 97/235/515 | 0.1/0.2/0.5 |
| C11 x1 E2 | FrozenFlask | depth | 3900 | 3898 | 2 | 0 | 102/485/1508 | 0.1/0.4/1.4 |
| C11 x1 E2 | FrozenFlask | flat | 3900 | 3897 | 3 | 0 | 92/443/3567 | 0.1/0.3/3.9 |
| C11 x1 E2 | FrozenFlask | ref | 3900 | 3900 | 0 | 0 | 98/247/515 | 0.1/0.2/1.9 |
| C12 x1 E2 | FrozenColor | depth | 7200 | 7199 | 1 | 0 | 136/2146/27360 | 0.1/2.2/29.2 |
| C12 x1 E2 | FrozenColor | flat | 7200 | 7189 | 11 | 0 | 133/1409/6419 | 0.1/1.4/6.8 |
| C12 x1 E2 | FrozenColor | ref | 7200 | 7200 | 0 | 0 | 138/2051/30892 | 0.1/2.1/34.4 |
| C12 x1 E2 | FrozenFlask | depth | 8400 | 8395 | 5 | 0 | 135/2121/39746 | 0.1/2.2/53.8 |
| C12 x1 E2 | FrozenFlask | flat | 8400 | 8380 | 20 | 0 | 132/1238/6414 | 0.1/1.3/6.6 |
| C12 x1 E2 | FrozenFlask | ref | 8400 | 8389 | 0 | 11 | 138/2055/50000 | 0.1/2.1/55.3 |
| C6 x2 E2 | FrozenColor | depth | 1800 | 1800 | 0 | 0 | 65/92/134 | 0.0/0.1/0.1 |
| C6 x2 E2 | FrozenColor | flat | 1800 | 1800 | 0 | 0 | 57/80/134 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenColor | ref | 1800 | 1800 | 0 | 0 | 65/92/134 | 0.0/0.1/0.2 |
| C6 x2 E2 | FrozenFlask | depth | 4200 | 4200 | 0 | 0 | 65/92/106 | 0.0/0.1/0.1 |
| C6 x2 E2 | FrozenFlask | flat | 4200 | 4200 | 0 | 0 | 57/80/103 | 0.0/0.1/0.1 |
| C6 x2 E2 | FrozenFlask | ref | 4200 | 4200 | 0 | 0 | 65/92/106 | 0.0/0.1/0.1 |
| C7 x2 E2 | FrozenColor | depth | 2100 | 2100 | 0 | 0 | 80/118/255 | 0.1/0.1/0.3 |
| C7 x2 E2 | FrozenColor | flat | 2100 | 2100 | 0 | 0 | 72/113/315 | 0.1/0.1/0.4 |
| C7 x2 E2 | FrozenColor | ref | 2100 | 2100 | 0 | 0 | 80/118/255 | 0.1/0.1/0.3 |
| C7 x2 E2 | FrozenFlask | depth | 4800 | 4800 | 0 | 0 | 80/118/902 | 0.1/0.1/1.3 |
| C7 x2 E2 | FrozenFlask | flat | 4800 | 4800 | 0 | 0 | 72/113/1856 | 0.1/0.1/2.7 |
| C7 x2 E2 | FrozenFlask | ref | 4800 | 4800 | 0 | 0 | 80/118/902 | 0.1/0.1/1.2 |
| C8 x1 E2 | FrozenColor | depth | 3600 | 3600 | 0 | 0 | 47/102/478 | 0.0/0.1/0.3 |
| C8 x1 E2 | FrozenColor | flat | 3600 | 3599 | 1 | 0 | 40/83/849 | 0.0/0.0/0.7 |
| C8 x1 E2 | FrozenColor | ref | 3600 | 3600 | 0 | 0 | 49/79/191 | 0.0/0.0/0.1 |
| C8 x1 E2 | FrozenFlask | depth | 4500 | 4498 | 2 | 0 | 46/100/545 | 0.0/0.0/0.4 |
| C8 x1 E2 | FrozenFlask | flat | 4500 | 4492 | 8 | 0 | 40/82/549 | 0.0/0.0/0.4 |
| C8 x1 E2 | FrozenFlask | ref | 4500 | 4500 | 0 | 0 | 49/79/152 | 0.0/0.0/0.1 |

## False rejects vs ref (ref solvable, variant not)

| config | Obstacle | variant | false rejects / calls | ref cap hit, variant solved |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | depth | 0 / 3000 | 0 |
| C10 x1 E2 | FrozenColor | flat | 0 / 3000 | 0 |
| C10 x1 E2 | FrozenFlask | depth | 3 / 3600 | 0 |
| C10 x1 E2 | FrozenFlask | flat | 4 / 3600 | 0 |
| C11 x1 E2 | FrozenColor | depth | 0 / 3300 | 0 |
| C11 x1 E2 | FrozenColor | flat | 1 / 3300 | 0 |
| C11 x1 E2 | FrozenFlask | depth | 2 / 3900 | 0 |
| C11 x1 E2 | FrozenFlask | flat | 3 / 3900 | 0 |
| C12 x1 E2 | FrozenColor | depth | 1 / 7200 | 0 |
| C12 x1 E2 | FrozenColor | flat | 11 / 7200 | 0 |
| C12 x1 E2 | FrozenFlask | depth | 5 / 8400 | 11 |
| C12 x1 E2 | FrozenFlask | flat | 20 / 8400 | 11 |
| C6 x2 E2 | FrozenColor | depth | 0 / 1800 | 0 |
| C6 x2 E2 | FrozenColor | flat | 0 / 1800 | 0 |
| C6 x2 E2 | FrozenFlask | depth | 0 / 4200 | 0 |
| C6 x2 E2 | FrozenFlask | flat | 0 / 4200 | 0 |
| C7 x2 E2 | FrozenColor | depth | 0 / 2100 | 0 |
| C7 x2 E2 | FrozenColor | flat | 0 / 2100 | 0 |
| C7 x2 E2 | FrozenFlask | depth | 0 / 4800 | 0 |
| C7 x2 E2 | FrozenFlask | flat | 0 / 4800 | 0 |
| C8 x1 E2 | FrozenColor | depth | 0 / 3600 | 0 |
| C8 x1 E2 | FrozenColor | flat | 1 / 3600 | 0 |
| C8 x1 E2 | FrozenFlask | depth | 2 / 4500 | 0 |
| C8 x1 E2 | FrozenFlask | flat | 8 / 4500 | 0 |

## ref solvable rate by k and D

| config | Obstacle | k | D | solvable / calls |
|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | k12 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k12 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k1 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k24 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k3 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D2 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D4 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenColor | k6 | D6 | 200 / 200 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k12 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k1 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k24 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k3 | D6 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D2 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D4 | 240 / 240 (100%) |
| C10 x1 E2 | FrozenFlask | k6 | D6 | 240 / 240 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k12 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k1 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k24 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k3 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D2 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D4 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenColor | k6 | D6 | 220 / 220 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k12 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k1 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k24 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k3 | D6 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D2 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D4 | 260 / 260 (100%) |
| C11 x1 E2 | FrozenFlask | k6 | D6 | 260 / 260 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k12 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k1 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k24 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k3 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D2 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D4 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenColor | k6 | D6 | 480 / 480 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k12 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k1 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k24 | D2 | 557 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k24 | D4 | 556 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k24 | D6 | 556 / 560 (99%) |
| C12 x1 E2 | FrozenFlask | k3 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k3 | D6 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D2 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D4 | 560 / 560 (100%) |
| C12 x1 E2 | FrozenFlask | k6 | D6 | 560 / 560 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k12 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k1 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k24 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k3 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D2 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D4 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenColor | k6 | D6 | 120 / 120 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k12 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k1 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k24 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k3 | D6 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D2 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D4 | 280 / 280 (100%) |
| C6 x2 E2 | FrozenFlask | k6 | D6 | 280 / 280 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k12 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k1 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k24 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k3 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D2 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D4 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenColor | k6 | D6 | 140 / 140 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k12 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k1 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k24 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k3 | D6 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D2 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D4 | 320 / 320 (100%) |
| C7 x2 E2 | FrozenFlask | k6 | D6 | 320 / 320 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k12 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k1 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k24 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k3 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D2 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D4 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenColor | k6 | D6 | 240 / 240 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k12 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k1 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k24 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k3 | D6 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D2 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D4 | 300 / 300 (100%) |
| C8 x1 E2 | FrozenFlask | k6 | D6 | 300 / 300 (100%) |

## Simulated Obstacle pass per Level (ref; random draws from the grid until one verifies)

| config | Obstacle | Levels | tries p50/p95/max | ms p50/p95/max | Levels with no solvable draw |
|---|---|---|---|---|---|
| C10 x1 E2 | FrozenColor | 20 | 1/1/1 | 0.0/0.4/0.6 | 0 |
| C10 x1 E2 | FrozenFlask | 20 | 1/1/1 | 0.1/0.2/0.6 | 0 |
| C11 x1 E2 | FrozenColor | 20 | 1/1/1 | 0.1/0.2/0.4 | 0 |
| C11 x1 E2 | FrozenFlask | 20 | 1/1/1 | 0.1/0.2/1.2 | 0 |
| C12 x1 E2 | FrozenColor | 40 | 1/1/1 | 0.1/0.6/6.2 | 0 |
| C12 x1 E2 | FrozenFlask | 40 | 1/1/1 | 0.1/2.0/2.2 | 0 |
| C6 x2 E2 | FrozenColor | 20 | 1/1/1 | 0.1/0.1/0.1 | 0 |
| C6 x2 E2 | FrozenFlask | 20 | 1/1/1 | 0.0/0.1/0.1 | 0 |
| C7 x2 E2 | FrozenColor | 20 | 1/1/1 | 0.1/0.1/0.1 | 0 |
| C7 x2 E2 | FrozenFlask | 20 | 1/1/1 | 0.1/0.1/0.1 | 0 |
| C8 x1 E2 | FrozenColor | 30 | 1/1/1 | 0.0/0.0/0.0 | 0 |
| C8 x1 E2 | FrozenFlask | 30 | 1/1/1 | 0.0/0.0/0.1 | 0 |
