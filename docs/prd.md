# Flaszki PRD

Status: **accepted**, reviewed in [Assemble the PRD](https://github.com/mx102/flaszki/issues/18). Covers v1.1 (Hidden Layers, [PRD: v1.1 Hidden Layers](https://github.com/mx102/flaszki/issues/47)) and v1.2 (Obstacles, [PRD: v1.2 Obstacles (Levels ≥ 250)](https://github.com/mx102/flaszki/issues/80)), marked "v1.1" / "v1.2" where they extend v1.0.
Vocabulary: [`GLOSSARY.md`](../GLOSSARY.md). Decisions: [`docs/adr/`](adr/), maps [Map: Flaszki game spec](https://github.com/mx102/flaszki/issues/1) [Map: v1.1 Hidden Layers](https://github.com/mx102/flaszki/issues/36) and [Map: v1.2 Obstacles (Levels ≥ 250)](https://github.com/mx102/flaszki/issues/64).

## 1. Summary

Flaszki is a free, open-source fluid-sorting puzzle game. The player Pours Layers of Color between Flasks to build Completed Flasks, in the order set by a **Goal Queue**. Levels are endless, numbered, generated on-device and always solvable in queue order. From Level 100 (v1.1), some Layers start as **Hidden Layers** shown as "?". From Level 251 (v1.2), every non-Breather Level has an **Obstacle** (Frozen Flask, Frozen Color or Shuffle) that strikes mid-Level after a Pour fixed by the Level, announced by a **Countdown**.

Targets: Android, iOS, macOS, Windows, Linux (native, offline) and web (secondary, online-only). Launch on Google Play only (ADR 0007).

### Goals

- A calm, juicy puzzle with one twist over the genre: the Goal Queue.
- Every Level solvable; no lose screen; unlimited Undo.
- Fully free: no ads, no IAP, no accounts, no data collection.
- Codebase easy for AI agents and one maintainer: pure-Dart logic, headless tests.
- v1.1: fresh challenge past Level 99 (Hidden Layers) without touching Levels 1–99. Every Level stays solvable with full knowledge; guessing is allowed.
- v1.2: fresh challenge past Level 249 (Obstacles) without touching Levels 1–249. Same promise: solvable with full knowledge, no lose screen, Undo/Restart as the safety net. Obstacles are fully deterministic: same Level, same behaviour on every device and replay.

### Non-goals

See [§13 Out of scope](#13-out-of-scope).

## 2. Game rules

- A Level is a set of Flasks (uniform capacity 4) and a Goal Queue. At most 12 Colors.
- **Pour**: player picks a source and a target Flask. Moves all contiguous same-Color top Layers of the source that fit into the target. Legal only if the target is empty, or its top Layer has the same Color and it has free space.
- **Completed Flask**: full Flask of one Color.
  - If its Color is the Goal Queue head: it is **sealed and removed**, the queue advances. The board shrinks; no replacement Flask.
  - Otherwise it **waits** on the board. It can still be poured out of.
  - After every advance, if the new head's Color already has a waiting Completed Flask, that one seals too (cascade).
- Colors may repeat in the Goal Queue (one entry per Flask of that Color).
- **Solved**: Goal Queue empty.
- **Dead End**: no way to Solve from the current state. Not a loss.
- **Undo**: unlimited, back to the Level start. Reverts the last Pour including any seals it caused (sealed Flasks return to the board, Goal Queue steps back).
- **Restart**: back to the Level's initial state; Undo history is cleared.

### 2.1 Hidden Layers (v1.1)

- A **Hidden Layer**'s Color is unknown to the player; it shows as "?". It never starts as the top Layer of its Flask.
- **Revealed** once it (a) becomes the top Layer, (b) moves in a Pour, or (c) its Flask becomes a Completed Flask. A Completed Flask reveals all its Hidden Layers, then seals or waits as usual.
- All rules (Pour legality, contiguous run, Completed, sealing) and the solver use the **real** Colors.
- **Undo** never hides a revealed Layer again (peeking via Undo is allowed). **Restart** hides every Hidden Layer again.
- A "?" can sit under a same-Color top run (e.g. `[A,B,B?,B]`); the Pour moves it and reveals it.

### 2.2 Obstacles (v1.2)

Kinds:

- **Frozen Flask**: one Flask takes no Pours in or out for D Pours.
- **Frozen Color**: no Layer of one Color can be poured for D Pours.
- **Shuffle**: some Flasks swap board slots, keeping their contents.

Shared rules:

1. **Strike**: right after the scheduled Pour #k fully lands (incl. any seal and Goal Queue advance). Pour #k+1 is the first affected. A Level Solved before Pour #k never sees it.
2. **Counting**: Pour count = length of the current Pour log (Undo lowers it). Every Pour counts the same, sealing Pours included; a seal itself adds nothing. Active during Pours k+1 … k+D; released right after Pour #k+D lands.
3. **Target**: a Flask (by starting position = identity) or a Color, fixed by the Level; Shuffle has none. Nothing is picked from the board at strike time.
4. **Countdown**: visible from Level start on the target; shows kind + target and counts Pours to the strike, then (active) Pours to the release. n = 1 is the warning.
5. **Cancel** (**Cancelled Obstacle**): as soon as its target leaves the board for good, before or during its active span; the Countdown disappears.
6. **Undo/Restart**: Obstacle state is a pure function of the Level and the Pour log. Undo across Pour #k un-strikes (Countdown back to 1); across the release re-activates with the right Pours left; across a cancel restores it. Restart → initial Countdown.
7. **Stuck while active**: no "pass", no auto-release; a state with no legal Pour is a Dead End. Pours are the only clock.
8. **One at a time**: one kind per Level, ≤ 2 Obstacles, ≤ 1 active. The second Countdown appears only once the first is released or Cancelled (Shuffle counts as released at its strike), counting Pours to k₂.
9. **Hidden Layers**: Obstacles never reveal or hide a Layer.
10. **Rejected taps**: a Pour blocked by an Obstacle is rejected like any illegal Pour (no penalty, not logged, selection cleared), with its own feedback (§4.9).

**Frozen Flask**:

- Blocks Pours out of and into the Flask while active. Target: any starting Flask, empty ones included.
- A seal is not a Pour: a frozen Completed Flask still seals at the Goal Queue head, which cancels the Obstacle (before or while active). A Flask that becomes empty is not gone; it stays frozen.

**Frozen Color**:

- While active, no Pour may move a Layer of that Color. With the Pour rule, this also blocks pouring onto a frozen top. A buried frozen Layer restricts nothing; its Flask stays usable for other Colors.
- A Completed Flask of the Color still seals at the head.
- Cancelled only when no Layer of the Color is left on the board, Hidden Layers included; a repeated Color isn't cancelled by one seal.
- Target: any Color of the Level, incl. the Goal Queue head and a Color entirely Hidden at start (a Layer only moves once on top, which reveals it).

**Shuffle**:

- Permutes board slots only; each Flask keeps identity and Layers. Pour log, save, solver and generator work on identity, so solvability never changes.
- Instant and permanent: no active span or release; the Countdown runs only to the strike.
- **Cycle**: the Level stores an ordered cycle of m starting Flasks. At the strike each surviving Flask of the cycle takes the slot of the next survivor (no fixed points, no play-time randomness). A Flask that sealed before the strike is skipped; empty, Completed and Hidden-Layer Flasks all move. Fewer than 2 survivors → Cancelled.
- No Flask is selected at the strike (a Pour clears the selection). Undo of Pour #k un-shuffles (Countdown back to 1); Restart restores the starting order.

## 3. Levels

### 3.1 Generator (ADR 0002)

- `generate(N)` is a pure, synchronous, deterministic function in the logic package.
- `curve(N)` → `LevelParams { colorCount ≤ 12, flasksPerColor, emptyFlasks, capacity = 4 }`.
- Up to 10 attempts; seed = SplitMix(`generatorVersion`, N, attempt) → xoshiro128**. Lemire bounded ints, 32-bit integer ops only, no floats.
  - Deal: Fisher–Yates over all Layers into full Flasks, plus empty Flasks.
  - Goal Queue: Fisher–Yates over the Color multiset, same stream.
  - Reject any deal starting with a Completed Flask.
  - Verify with the queue-order solver, `nodeCap = 50 000` nodes; cap hit = reject.
- All attempts fail → deterministic fallback with one extra empty Flask, also verified.
- Solver: DFS with move ordering and pruning; visited set = order-independent 52-bit hash in `Set<int>`.
- Returns Level + metrics (B − C, nodes, solution length) for offline tuning only.
- `generatorVersion` bumps on any change to generator, curve, PRNG, caps. Independent of app version.
- v1.1: `Level.hidden` comes from a separate hidden pass, see [§3.3](#33-hidden-layers-v11-adr-0002-amendment).
- v1.2: `Level.obstacles` comes from a separate Obstacle pass, see [§3.5](#35-obstacles-v12-adr-0002-and-0004-amendments).
- Level N+1 is pre-generated as soon as Level N starts: isolate on native, main thread on web (no web worker). Web build is `--wasm`; browsers without the required Wasm features run the bundled dart2js fallback.

### 3.2 Difficulty curve (ADR 0004)

- Always 2 empty Flasks (3 only via fallback). Board ≤ 16 Flasks (17 only via fallback: 7×2 + 3 empty).
- Levels 1–40, ×1: 3 Colors L1–3, +1 Color every 4 Levels, 12 Colors L36–40.
- Breather when `N % 5 == 0`: `ramp(max(1, N − 8))` up to L40, then 8×1.
- From L41: `[12×1, 10×1, 7×2, 11×1, 12×1, 6×2][(N − 41) mod 6]`; Breathers take priority.
- No tutorial; Level 1 (3×1) teaches by play.
- Dev script reports metrics for Levels 1–500. Not run in CI.

### 3.3 Hidden Layers (v1.1, ADR 0002 amendment)

**Count** (`hiddenLayers(n)`, beside `curve(n)`; a pure function of N, not derived from `curve(n)`):

```
hiddenLayers(n) = 0                          if n < 100
base            = min(12, 1 + ⌊(n−100)/10⌋)
hiddenLayers(n) = n % 5 == 0 ? ⌈base/2⌉ : base
```

- Cap 12 from L210. Breathers (always 8×1) get half, rounded up: L100 = 1, L150 = 3, L200+ = 6. ×2 configs get the same count.

**Placement**:

- Eligible: any non-top Layer of a full Flask, bottom included. Empty Flasks never.
- Per-Flask hidden counts differ by at most 1; which Flasks get the extra is random. Positions within a Flask are uniform among its non-top Layers.
- Colour-blind: never looks at real Colors; no guess-softening bias. Always satisfiable, so no retry path (a placement that can't fit is a bug, `StateError`).

**Generator**:

- Deal and verify unchanged. After a deal is accepted, a **separate hidden pass** picks positions with its own PRNG, seeded `[hiddenTag, hiddenLayerVersion, n]`; it never draws from the deal stream. No re-verify.
- **No `generatorVersion` bump**: Levels 1–99 stay byte-identical. `hiddenLayerVersion` (currently 1) versions `hiddenLayers(n)` and the hidden pass; bumping it changes only Levels ≥ 100.
- `Level.hidden`: sorted (Flask index, Layer index) pairs in the initial snapshot, in `==`/`hashCode`. `toJson`/`fromJson` write it only when non-empty, so JSON for Levels 1–99 is unchanged. `LevelParams`, fallback and curve untouched.

### 3.4 Guessing metrics (v1.1, ADR 0004)

- `tool/metrics.dart --guessing` (opt-in; default run unchanged), Levels ≥ 100 up to maxLevel. Own minimal reveal logic in `tool/guessing.dart`, independent of `Game`.
- Replays the solver's solution. At each state with a "?", samples K = 16 Hidden Layer arrangements consistent with what the player sees (the true one plus random shuffles of the Colors of the Hidden Layers still hidden, solvable only, up to 64 tries); seed derived from N.
- A Pour is **safe** if no sample makes it a Dead End (exact solver, nodeCap 50 000; cap hit = safe, counted separately). A state with no safe Pour is a **Forced Guess**.
- Output: grouped by Hidden Layer count (Levels, Forced Guesses avg/max, share of path states, cap hits), then the 10 worst Levels by share. `--levels` adds per-Level count + share.
- Report-only: no threshold, no CI, never a filter. Measured: L100–500 in ~40 s as a compiled exe on M4 (budget ~1 h).
- v1.2: at Levels ≥ 250 the Dead End judgement simulates the Level's Obstacles with the exact solver (§4.4). Measured: L100–500 in 52 s.

### 3.5 Obstacles (v1.2, ADR 0002 and 0004 amendments)

**Ramp** (`obstacles(N)` in `curve.dart`, beside `hiddenLayers(N)`; a pure function of N). Per Obstacle: kind, D (Shuffle: m) and a strike window as fractions `lo..hi` of the deal's `B − C`:

```
none   if N < 250 or N % 5 == 0 (Breather)
kind  = [FrozenFlask, FrozenColor, Shuffle][((N − 250) ~/ 10) % 3]
t     = (N − 250) ~/ 30
D     = min(6, 2 + t)                  (Frozen kinds)
m     = min(Flask count, 3 + 2t)       (Shuffle)
count = (t ≥ 2 && N % 10 ∈ 6..9) ? 2 : 1
window: count 1 → 0.2..0.6
        count 2 → 0.1..0.35, then 0.55..0.85 (k₂ > k₁ + D); a second Shuffle uses a fresh cycle
```

- Levels 250, 260, 270 are Breathers, so each kind first appears alone at 251 (Frozen Flask), 261 (Frozen Color), 271 (Shuffle). First Level with 2 Obstacles: 316.
- D runs 2 (251–279) → 3 → 4 → 5 → 6 (from 371).
- A 10-Level block spans the whole 6-Level endless cycle, so every kind meets every config.
- Hidden Layers keep their own ramp; Obstacles stack on top.

**Obstacle pass**:

- Runs after the deal and the hidden pass; never redraws the deal, never reads hidden positions.
- Own PRNG stream `[obstacleTag ("OBST"), obstacleVersion, N, draw]`. **No `generatorVersion` or `hiddenLayerVersion` bump**: Levels 1–249 stay byte-identical. `obstacleVersion` (currently 1) versions `obstacles(N)` and the pass; bumping it changes only Levels ≥ 250.
- Strike Pour k uniform in `[max(1, ⌈lo·(B−C)⌉), max(1, ⌊hi·(B−C)⌋ − 1)]` (window as integer percent, exact on every platform). `B − C` is a lower bound on Pours, so every winning play meets the strike with ≥ 1 Pour after it.
- Targets uniform among eligible: any starting Flask (Frozen Flask), any Color of the Level (Frozen Color), a seeded cycle of m starting Flasks (Shuffle).
- **Verify**: Frozen draws with the existing solver, visited key and prunes unchanged ("flat"); the Obstacle only removes moves while active and not Cancelled; the solver tracks Pour count and Cancel state, restored on backtrack. Shuffle not verified.
- **Reject** (or node-cap hit): redraw target and k with the next `draw`, up to `obstacleMaxDraws = 10`. All fail → Level ships with **no Obstacle** (never throws); metrics reports it.
- `Level.obstacles: List<Obstacle>`, sealed: `FrozenFlask(k, d, flask)`, `FrozenColor(k, d, color)`, `Shuffle(k, cycle)`; in `==`/`hashCode`. `toJson` writes `obstacles` only when non-empty, so JSON of Levels without Obstacles is byte-identical to v1.1.
- Measured (prototype `prototype/obstacle-solver`, L250–849, M4): worst config C12 ×1, per verify max 7.6 ms AOT, 7.7 ms wasm, 50 ms dart2js, 0 cap hits; ~0.1% false rejects (1 redraw each); 1 draw at p95 and max.

### 3.6 Obstacle metrics (v1.2, `tool/metrics.dart`)

- **Default run** (maxLevel 500): replays the solution through `Game` with Obstacles live (frozen rejects, Shuffle slots); exits 1 if any Level fails. New columns: Obstacle draws, no-Obstacle fallbacks, Obstacle pass ms; blank below 250, so output for 1–249 is otherwise unchanged.
- **`--obstacles`** (opt-in): Frozen kinds' solution length and nodes with and without the Obstacle (same deal); Cancelled along the solver's path (before strike / while active); Shuffle survivors at the strike; exact Dead End check time at the warning, right after the strike and at the last active Pour (worst of 3). Output: rows by kind × config, then the 10 worst Levels by length Δ; `--levels` adds per-Level rows (kind, target, k, D/m, Δ, Cancelled, survivors).
- Report-only: no threshold, no CI, never a filter.
- Measured (compiled exe, Apple M4, Dart 3.14.0): default run L1–500 0.5 s; `--obstacles` 0.55 s total (Obstacle section 0.42 s, L251–499); `--guessing` 52 s. 0 no-Obstacle fallbacks. Worst Dead End check 107.5 ms (Frozen Color, C12 ×1), p95 0.64 ms: over the ~65 ms AOT estimate of §4.4, because while a Frozen Obstacle is live the pour-out-of-a-Completed-Flask prune is off too (the estimate assumed only the other two prunes off). Accepted: native runs it in the isolate, off the main thread.

## 4. Screen and interaction

### 4.0 Launch

- The app opens straight into the current Level (resumed from the save). No title screen or menu.

### 4.1 Layout (ADR 0006)

- Portrait only on every target. Phones/tablets locked to portrait; desktop/web show a centred portrait column with background at the sides.
- Top: Goal Queue strip (~64 px). Middle: board. Bottom bar (~60 px), see [§4.6](#46-bottom-bar-and-settings).
- **Auto grid**: for the Level's starting Flask count, pick the column count giving the largest Layer height (ties → fewer rows). Rows fill top to bottom; short last row centred. Flask size fixed for the whole Level.
- Min Layer height 15 logical px. Tap target = whole grid cell.

### 4.2 Pour input

- Tap-tap only, no drag. Tap a Flask → it lifts (selected). Tap a target → Pour.
- Tap the selected Flask again or empty board → deselect.
- Invalid target → it shakes; selection moves to it (if not empty).
- Input is **never** blocked by animations: they finish early or play alongside. Only exception: the v1.2 Shuffle arcs (§4.9).
- **Undo** across a seal: quick reverse reflow (sealed Flask reappears in its cell, Goal Queue steps back) + Undo swish. No reverse fly-in.
- **Back / Esc**: closes the Restart popup, else the Settings sheet, else deselects a selected Flask; otherwise Android Back leaves the app (system default) and Esc does nothing.

### 4.3 Goal Queue

- Head shown as a large NEXT orb; next 3 as small orbs; `+N` for the rest.
- Seal: cork drops in, Flask flies on an arc into the NEXT orb (shrinks, fades), orb pops, queue advances; remaining Flasks reflow (animated) into a tighter grid at the same Flask size.
- Waiting Completed Flask: hovering cork + badge with its queue position (`#2`..`#4`, `…` if further).

### 4.4 Dead End hint

- After every Pour, run the queue-order solver on the current state. Show only on a **proven** Dead End; cap hit = unknown = no hint. Uses an exact visited key (or verifies hash hits), so no false positives.
- Native: isolate. Web: main thread, after 1 s without input. Stale results (state changed) are dropped. Shown after the Pour/seal animation ends.
- Non-modal banner "No way to finish from here" with inline Undo + Restart (this Restart needs no confirm). Board stays playable. Disappears when the state is no longer a Dead End.
- Always on; silent; no penalty or stats.
- v1.1: judged by real Colors, Hidden Layers included; fires on a proven Dead End even if the player couldn't have known. Same copy. Never reveals Hidden Layers.
- v1.2: the check simulates the Level's full Obstacle schedule (kind, target, k, D, Shuffle cycle, second Obstacle) with the real Pour count, Cancel and release. A Dead End is any state with no solving path from (board, Pour count), incl. stuck while frozen; the `afterPour` shortcut still holds. While a Frozen Obstacle is pending or active, the exact visited key adds the phase (Pour count; collapsed once all are released or Cancelled) and each live Frozen Flask target's identity, and the prunes are off (uniform Flask → empty, more than one empty target, pour out of a Completed Flask): a wasted Pour runs the clock. Estimated ~65 ms AOT; measured worst 107.5 ms AOT (§3.6, Frozen Color C12 ×1), over the estimate since the Completed-Flask prune is off as well. Native: in the isolate, off the main thread, so no hitch. dart2js on the main thread after 1 s idle may hitch rarely (web only, accepted). Cap hit = no hint. Banner unchanged (same copy, Undo + unconfirmed Restart, silent); Countdown pill left as is.

### 4.5 Solved

- Solved chime (~1.5 s); Solved overlay with "Solved" in serif italic. Level Number++ and save immediately.
- Overlay advances to Level N+1 on a tap anywhere, or by itself after ~2 s. N+1 is pre-generated, so the swap is instant.

### 4.6 Bottom bar and Settings

- Bottom bar: **Undo**, **Restart**, "Level N" label (serif italic), **gear**.
- **Restart** asks first ([#61](https://github.com/mx102/flaszki/issues/61); replaces the v1 two-tap arm, which was too easy to tap through): a modal popup "Restart this level?" with **Cancel** and **Restart** (Restart in the armed tint), in the app's look (dark glass, serif italic title, like the Settings sheet). Tap outside, Back or Esc = Cancel; no key confirms. Disabled while the Game is at its initial state (no Pours, no revealed Hidden Layers). The Dead End banner's Restart stays unconfirmed (§4.4).
- Gear opens a Settings sheet:
  - Colorblind patterns (default off)
  - Sound (default on)
  - Credits and licenses (`CREDITS.md` + Flutter license page)
  - Privacy (link to `PRIVACY.md` on the Pages site)
  - App version

### 4.7 Localization

- English + Polish at launch, via Flutter `intl`, following the system locale (fallback English). More languages later via community PRs.

### 4.8 Hidden Layers explanation (v1.1)

- Non-modal banner in the Dead End banner's look and slot; doesn't block play.
- Shown on the first Level the player opens that has Hidden Layers (not hard-coded `N == 100`).
- Dismissed by "OK" or by the player's first Pour. No timer. Not shown while a Dead End banner shows (a Dead End needs ≥ 1 Pour, which already dismissed it).
- `hiddenIntroSeen` flag in `settings`, set on dismiss. Never shown again; no replay in Settings. If the app is killed before dismiss, it shows again.
- Copy: EN "? hides a Color. It shows once it reaches the top." / PL "? skrywa kolor. Odsłoni się, gdy znajdzie się na wierzchu."

### 4.9 Obstacles (v1.2)

**Countdown pill** `[glyph n]`, badge style (light fill, dark number):

- Frozen Flask: above the Flask mouth. Frozen Color: on a chip at the right end of the Goal Queue strip, holding an orb of that Color (with its pattern when on), pill under it. Shuffle: centred between the Goal Queue strip and the board; doesn't mark which Flasks move.
- Before the strike: ❄ (⇄ for Shuffle), n = Pours to strike. Active: icy blue, drop glyph, n = Pours to release. Glyphs stay distinct at the smallest pill size.
- Release: pill disappears. Cancel: fades out in ~0.3 s, silent; a frozen target thaws with the release animation but no drip sound. A second Obstacle's pill appears once the first is released or Cancelled.
- **Warning** (n = 1, before strike or release): pill pulses (scale + icy glow, ~1.6 Hz). Reduce Motion: steady icy glow + thicker outline, no scaling.

**Input**:

- Rejected tap on something frozen (frozen Flask as source or target; source whose top is the frozen Color): frost flash on that Flask + short ice clink, no shake (reads differently from an ordinary invalid tap); selection cleared.
- Shuffle: moving Flasks lift and fly in arcs to their new slots, all at once (~0.8 s); taps are blocked while they move (the one exception to "never blocked"). Undo flies them back; Restart snaps to the starting order.
- Undo/Restart across a Frozen strike or release: frost appears/disappears instantly with the board; no Obstacle sounds.
- Reduce Motion: ambient loops stop (only the n = 1 pulse changes, as above); one-shots stay (rime growth, strike flash, thaw drips, tap frost flash, Shuffle arcs, which show where each Flask went).

**First-time explanation**:

- Reuses the §4.8 banner, generalized to take its text (non-modal, same slot and look, only OK takes taps; the Dead End banner wins the slot).
- One `settings` flag per kind: `frozenFlaskIntroSeen`, `frozenColorIntroSeen`, `shuffleIntroSeen`. Shown on any Level carrying that kind while its flag is unset (first at 251 / 261 / 271), at Level start.
- Unlike v1.1, Pours before the strike don't dismiss it. Dismissed by OK, by the first Pour after the strike lands, or by the Obstacle being Cancelled; flag set on any dismissal. Restart or leaving the Level before that → shown again next time.
- Copy (EN / PL):
  - Frozen Flask: "At 0, the Flask marked ❄ freezes: nothing pours in or out for a few Pours." / "Gdy ❄ dojdzie do 0, oznaczona flaszka zamarznie: przez kilka ruchów nic nie wleje się ani nie wyleje."
  - Frozen Color: "At 0, the Color marked ❄ freezes: it can't be poured for a few Pours." / "Gdy ❄ dojdzie do 0, oznaczony kolor zamarznie: przez kilka ruchów nie da się go przelać."
  - Shuffle: "At 0 on ⇄, some Flasks swap places. What's inside stays." / "Gdy ⇄ dojdzie do 0, część flaszek zamieni się miejscami. Zawartość zostaje."

## 5. Visual style (Prototype visual style and pour feel)

- **Style A, apothecary glass**. Night-blue vertical gradient `#1a2f4d` → `#0a1220`, radial vignette, faint shelf line under each board row.
- **Flask**: tall glass tube (~3:1), flared lip, round bottom, thin pale-blue outline, faint glass fill, two vertical specular streaks over the fluid.
- **Fluid**: per-Layer horizontal gradient (darker edges), meniscus highlight on top, same-Color neighbours merge into one band, surface stays level when tilted.
- **Goal Queue**: glass orbs with radial gradient + highlight; small-caps serif "NEXT".
- **Pour juice** (always on, no setting): source lifts, moves beside target, tilts (more as it empties); curved stream with light core; splash droplets; target surface wobble (decaying sine); bubbles. Timing ≈ 0.26 s move + (0.14 + 0.11 × Layers) s pour + 0.24 s return.
- **Type**: serif italic for Level label and "Solved".
- **Icon**: one tilted glass tube with 3–4 Layers on the night-blue gradient, rounded square; readable at 40 px.
- Must not copy any specific title's tube art, background or UI chrome.
- Canvas drawing, gradients, simple particles; fragment shaders optional.

### 5.1 Palette and colorblind patterns (Prototype 12-color palette with colorblind symbols)

Color ids are stable across versions (ADR 0005).

| id | Color | hex | pattern |
|---|---|---|---|
| 0 | red | `#e6194b` | none |
| 1 | green | `#3cb44b` | horizontal stripes |
| 2 | yellow | `#ffe119` | vertical stripes |
| 3 | blue | `#4363d8` | diagonal |
| 4 | orange | `#f58231` | dots |
| 5 | purple | `#911eb4` | checks |
| 6 | cyan | `#42d4f4` | zigzag |
| 7 | magenta | `#f032e6` | grid |
| 8 | lime | `#9ad61e` | crosshatch |
| 9 | pink | `#fabed4` | rings |
| 10 | brown | `#9a6324` | back-diagonal |
| 11 | white | `#f4f4f4` | big dot |

- Pattern drawn in black or white, whichever contrasts. Applied to every Layer and the Goal Queue orbs when the colorblind option is on.
- Hue alone fails for color-vision deficiency, so the option is required, not cosmetic.

### 5.2 Hidden Layers (v1.1)

- **Smoke**: each Hidden Layer is a murky, colourless band (dark blue-grey horizontal gradient, soft drifting smoke) with an italic EB Garamond "?" in the label colour, centred on its slot; in the bottom slot it fills into the round bottom. Drift runs only while Hidden Layers remain and stops when the platform asks to reduce animations.
- **Never merged** with a neighbour (hidden or revealed, even same Color): own band, thin seam. No colorblind pattern on a Hidden Layer.
- A Hidden Layer stays smoke for the whole Pour that moves it.
- **Reveal swirl**: just after the Pour lands, the real Color (with its pattern, if on) grows as a circle from the "?" over the smoke, with a fading white ring; 0.6 s. Several at once (Completed Flask) are staggered 0.12 s, bottom → top. Never blocks input; a new Pour on that Flask ends its swirl.
- **Undo**: revealed Layers stay revealed, no extra animation; running swirls are dropped. **Restart**: smoke snaps back instantly, silent, no reverse animation.
- Reference: prototype branch `prototype/hidden-layers` ([Look: drawing "?" and the reveal](https://github.com/mx102/flaszki/issues/40)).

### 5.3 Obstacles (v1.2)

Variant **A (Rime + badge)** from prototype branch `prototype/obstacles-look` ([Look: frozen visuals, warning, Shuffle animation](https://github.com/mx102/flaszki/issues/73)).

- **Frozen Flask**: strike = white flash; ice crystals grow from the bottom, light frost on the glass, thick white outline, icicles at the lip. Release thaws with falling drips. Must read by shape alone (outline, icicles), not colour.
- **Frozen Color**: every Layer of the Color, in every Flask, gets a light frost wash, white crystal streaks and a bright top edge; the chip orb frosts too. Keep it light (a heavy tint pushes red toward pink). Colorblind pattern drawn **over** the frost. Streaks irregular and jagged, no repeating tile, short enough not to read as a pattern (matters most for red, which has none). A Hidden Layer of the Color stays plain smoke; its frost appears as part of the reveal swirl.
- **Shuffle**: arcs as in §4.9.

## 6. Audio (Decide audio)

| event | sound |
|---|---|
| Select | soft glass clink |
| Pour | liquid glug + splash; length scales with Layers; pitch rises as target fills |
| Invalid tap | dull muted tap |
| Seal | cork pop |
| Goal Queue advance | orb chime |
| Waiting Completed Flask appears | quiet cork squeak |
| Solved | chime arpeggio ~1.5 s |
| Undo | soft reverse swish |
| Hidden Layer revealed (v1.1) | soft glass shimmer (`Sfx.reveal`), quiet; one per revealed Layer |
| Obstacle warning (pill reaches n = 1) (v1.2) | ice double tick |
| Frozen strike (v1.2) | ice crack + high shimmer |
| Obstacle release (v1.2) | three falling drips |
| Shuffle strike (v1.2) | whoosh |
| Tap on something frozen (v1.2) | short ice clink |
| Dead End hint, Restart; Obstacle Cancel, Undo/Restart across a strike or release | silent |

- ±5% pitch/volume jitter; 2–3 variants for clink, glug, cork, reveal and the Obstacle sounds.
- No music at launch. No haptics.
- Single Sound toggle, default on; system volume.
- Mix with other apps, never duck (iOS `ambient`, respects silent switch). Web unlocks on first tap. Mute when backgrounded.
- OGG on every target via `flutter_soloud`, behind a small audio interface.
- Assets CC0 first, else own recordings CC BY 4.0; no NC licenses; all credited in `CREDITS.md`. The v1.1 reveal shimmer and the v1.2 Obstacle sounds are original (synthesized by `tool/gen_sounds.py`), CC BY 4.0.

## 7. Save (ADR 0005)

- `shared_preferences` on all targets (web: localStorage). Three JSON keys, each stored as `{"schemaVersion":…,"checksum":"<8 hex>","data":{…}}` (`level` 3 since v1.2, `progress` and `settings` 2):
  - `progress` {levelNumber}
  - `level` {levelNumber, snapshot (initial Flasks + Goal Queue, incl. `hidden` and `obstacles`), pours, revealed?}; discarded if levelNumber ≠ `progress`.
  - `settings` {colorblindPatterns, sound, music (reserved), haptics (reserved), hiddenIntroSeen, frozenFlaskIntroSeen, frozenColorIntroSeen, shuffleIntroSeen}
- **Checksum** (v1.1): hand-written CRC-32 (no new dependency) over the UTF-8 of `"<key>|<schemaVersion>|<jsonEncode(data)>"`, 8 lowercase hex. Detects corruption and discourages casual editing; not security (no HMAC/secret, the code is public). Mismatch = corrupt.
- **`revealed`** (v1.1): sorted revealed (Flask, Layer) positions in the initial snapshot, a subset of `Level.hidden`, kept outside the Undo replay; written only when non-empty. Load: revealed = stored ∪ what the replay reveals. An entry not in `Level.hidden` → `level` corrupt → Level N fresh.
- **Migration v1 → v2**: only wraps the fields into `data`; v1 is accepted without a checksum. After a downgrade, v1.0 treats v2 as newer → corrupt → per-key fallback.
- **Obstacles** (v1.2): `snapshot.obstacles` (written only when non-empty) holds the schedule as tagged objects: `{"kind":"frozenFlask","k":12,"d":3,"flask":4}`, `{"kind":"frozenColor","k":30,"d":2,"color":7}`, `{"kind":"shuffle","k":20,"cycle":[1,5,3]}`. No runtime Obstacle state is saved (Countdown, active, Cancelled, Shuffle positions); the replay rebuilds it. Pours stay logged by Flask index (identity across a Shuffle). Shape-only validation; `level` is corrupt (Level N fresh) on an unknown `kind`, k < 1 or d < 1, a Flask index out of range, a Color not in the Level, a cycle with < 2 entries / duplicates / bad indices, more than one kind, overlapping active spans, or a logged Pour illegal under the Obstacles. Never checked against the ramp, so it survives an `obstacleVersion` bump.
- **Migration v2 → v3** (v1.2, `level` only): fields unchanged. Missing intro flags default to off. After a downgrade, v1.1 treats `level` v3 as newer → Level N fresh (never a silently Obstacle-free board).
- Written after every Pour, Undo, Restart and on Solved. Not reliant on pause/close events. Pre-generated N+1 not saved.
- Resume: rebuild by replaying pours over the snapshot; exact board, queue position and Undo history.
- After a `generatorVersion` bump: keep Level Number; in-progress Level finishes from its snapshot; next Level from the new generator. Same for a `hiddenLayerVersion` bump, and for updating from v1.0 mid-Level at L100+ (that Level finishes with no Hidden Layers; the next gets them). Likewise for an `obstacleVersion` bump and for updating from v1.1 mid-Level at L250+ (finishes with no Obstacles).
- Missing → new player. Corrupt (or newer `schemaVersion`) → per-key fallback, logged only, no crash or modal. If `progress` is bad or missing but `level` passes, the Level Number comes from `level.levelNumber`; otherwise Level 1. Forward-only migrations.
- Web storage wipes accepted silently.

## 8. Architecture (ADR 0001)

- Flutter + Flame; fragment shaders optional.
- **Logic package** (pure Dart, no Flutter/Flame imports): rules, Pour, Goal Queue, generator, curve, solver, Dead End check, save model/serialisation.
- **App**: rendering, input, animation, audio, persistence I/O, threading.
- Web: `flutter build web --wasm` (wasm + bundled dart2js fallback), cross-origin isolated via COOP/COEP. `wasmAllowList: { gecko: true, webkit: true }` so Firefox and Safari use wasm when supported; otherwise dart2js.

## 9. Platforms and distribution (ADR 0007)

- App ID `com.mx102.flaszki` on every store.
- Minimum OS versions: Flutter defaults (stricter only where a dependency requires it).

- Launch: Google Play only (personal account; closed test 12 testers × 14 days first).
- Then, one at a time: web announce → iOS + Mac App Store → Microsoft Store → Flathub → F-Droid.
- Web on Cloudflare Pages (`flaszki.pages.dev`), deployed on every push to `main` from day 1.
- No Snap, no direct Windows/macOS downloads.

## 10. Privacy and licensing (ADR 0003, 0007)

- Nothing collected: no analytics, no crash SDK. `PRIVACY.md` served on the Pages site.
- Code MIT (`Copyright (c) 2026 Michał Dratkowski`). Original assets CC BY 4.0. Third-party assets CC0 / CC BY / OFL, credited in `CREDITS.md`.
- Name "Flaszki" and the icon reserved (README trademark note).
- Dependencies permissive only (MIT, BSD, Apache-2.0, zlib, ISC); CI enforces.
- Contributions inbound=outbound; no CLA/DCO.

## 11. CI and release (ADR 0007)

- **PR checks** (Linux): `dart format --set-exit-if-changed`, `flutter analyze`, logic unit tests, generator golden tests (VM, wasm and dart2js; AOT nightly or at release), license check (`very_good packages check licenses`), smoke builds web (wasm) + Android APK.
- **Weekly**: unsigned build matrix for all 6 targets.
- **Release**: `vX.Y.Z` tag matching `pubspec.yaml` (v1.1: 1.1.0, v1.2: 1.2.0, same flow); build number = run number; `release` environment with manual approval holds signing secrets; uploads to Play internal track + signed APK on GitHub Release. Production promotion manual.

## 12. Acceptance criteria

- Golden tests pin Levels 1–100 identical on VM, AOT, wasm, dart2js.
- Every generated Level is solvable in queue order (solver-verified).
- Generation for any Level < ~200 ms on a low-end phone; hidden by pre-generation.
- 16 Flasks fit on 320×568 with Layers ≥ 15 px.
- Kill app mid-Level → relaunch restores exact board and Undo history.
- Corrupt any save key → app starts, falls back per key.
- No input blocked by animation (except the v1.2 Shuffle arcs).
- Dead End banner never shown on a solvable state.

v1.1:

- Golden `levelHash` table for Levels 1–100 unchanged; `hidden` empty for Levels 1–99.
- A golden table pins hidden positions (one fingerprint per Level) + `hiddenLayerVersion` for Levels 100–200 on VM, AOT, wasm and dart2js.
- `hiddenLayers(n)` matches §3.3 (incl. L99, L100, L109, L110, L150, L200, L210, L211); placement respects §3.3 for every Level 100–500.
- §2.1 rules covered by `Game` tests: reveal on top / Pour / Completed; Undo keeps reveals; Restart hides again.
- A v1.0 save loads under v1.1 without loss (all three keys); a tampered v2 key falls back per key.
- Kill app mid-Level at L100+ → relaunch restores board, Undo history and revealed set exactly.
- No "?" Layer shows its Color or pattern before reveal; no merge across a Hidden Layer.
- Hidden Layers explanation shows exactly once across relaunches after dismissal.
- `metrics.dart --guessing` runs L100–500 within budget; default run unchanged.

v1.2:

- Golden deal (1–100) and hidden (100–200) tables unchanged; `obstacles` empty for every Level < 250 and every Breather.
- A golden table pins Obstacle fingerprints + `obstacleVersion` for Levels 250–350 on VM, AOT, wasm and dart2js; Level 250 (Breather, empty) and Level 251's `obstacles` are pinned literally.
- `obstacles(N)` matches §3.5 (incl. L249, 250, 255, 259, 260, 270, 279, 280, 310, 315, 316, 319, 320, 370, 371). Every Level 250–500: k in its window, `k₂ > k₁ + D` with 2 Obstacles, valid target or cycle, single kind.
- §2.2 rules covered by `Game` tests: strike/release, Undo across strike, release and cancel, Restart; Frozen Flask in/out, seal cancels, empty stays frozen; Frozen Color buried free, head stalls, cancel when gone, repeated Color not cancelled by one seal; Shuffle survivors cycle, sealed skipped, < 2 survivors Cancelled, Undo un-shuffles; stuck-while-active is a Dead End; second Countdown only after the first ends.
- Metrics default run replays L1–500 with Obstacles live and exits 0; 0 no-Obstacle fallbacks; `--obstacles` and `--guessing` within budget (§3.6).
- `dead_end_trace_test` covers Levels 250–350 (all kinds, 2-Obstacle Levels): exact check vs brute-force replay, real Dead Ends flagged, solvable never flagged.
- A v1.1 save loads under v1.2 without loss (mid-Level at L250+ finishes Obstacle-free); kill mid-Level at L250+ → relaunch restores board, Shuffle positions, Obstacle state and Undo history; each corrupt-shape case starts Level N fresh.
- Every Obstacle state (pending, warning, active, Frozen Flask, Frozen Color, after Shuffle, rejected tap) tells apart in greyscale, sound off, Reduce Motion on. No frost on an unrevealed Hidden Layer.
- Each Obstacle intro shows exactly once across relaunches after dismissal; Pours before the strike don't dismiss it.

## 13. Out of scope

- Ads, IAP, accounts/cloud sync, leaderboards, extra-Flask helper, level editor, multiplayer, daily challenge, level select/replay.
- Snap, direct Windows/macOS downloads.
- Offline web (PWA / service worker).
- Haptics, music.
- Accessibility beyond colorblind patterns (screen reader etc.).
- Telemetry/analytics.
- v1.1: any change to Levels 1–99; raising the 16-Flask cap / a new endless-play cycle; guess-softening placement bias (revisit only if Forced Guess metrics show a problem); a knowledge-based Dead End check over all consistent arrangements; replaying the Hidden Layers explanation from Settings.
- v1.2: any change to Levels 1–249; raising the 16-Flask cap; shuffling Layers between Flasks; haptics and screen-reader announcements for Obstacles; mixing Obstacle kinds in a Level or > 2 Obstacles; phase-aware (exact) verification in the generator (~0.1% false rejects only cost a redraw); Obstacle-specific Dead End wording.
