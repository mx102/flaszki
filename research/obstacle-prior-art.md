# Prior art: obstacles in sort puzzles

Research for [#69](https://github.com/mx102/flaszki/issues/69), map [#64](https://github.com/mx102/flaszki/issues/64). Vocabulary per `GLOSSARY.md`.

**Question.** How do water-sort / ball-sort / similar sort puzzles (and close match-puzzle analogues where sort games lack data) implement freeze/lock, color-lock and shuffle-style obstacles: rules, durations, telegraphing, visuals, introduction, player reception?

**Source caveat.** Sort games are mostly small studios with no developer docs; primary sources are store listings, official/official-looking game pages and one developer post. Fandom wikis (Candy Crush, Two Dots) blocked direct fetch (HTTP 402); their claims below come via search snippets of those pages and are marked *(wiki)*. Treat as community-documented, not first-party.

## 1. Freeze / lock in sort games

| Game | Obstacle | Rule | Ends when | Intro | Source |
|---|---|---|---|---|---|
| Magic Bottles / SortWorks (shared 300 levels) | Frozen bottle | Nothing in or out | An **adjacent** bottle is completed | Level 110, short tutorial | [aisensia.com/game/sorthaven](https://aisensia.com/game/sorthaven/) |
| same | Locked bottle | Accepts liquid, gives none back | Bottle full of one color | Level 60 | same |
| same | Cloth-covered bottle | Hidden + unusable | The color painted on the cloth is finished | Level 20 | same |
| Magic Sort (com.blu.wsp) | Ice crystal cluster (links several tubes) | Can't pour **out**; valid pour **in** allowed | One clustered tube filled → whole cluster bursts | n/a | [aimagicsortsolver.com guide](https://aimagicsortsolver.com/guides/magic-sort-special-objects-guide) (third-party) |
| same | Box lock + key | Tubes behind colored lock | Matching-color key reaches a tube's top | n/a | same |
| same | Stone fog base | Can't pour out | Tube completed cleanly | n/a | same |
| Liquid Color Puzzle | Frozen tube | — | After **N completed colors** | n/a | [dev.to developer post](https://dev.to/mincho_milev_c7753077d5af/guaranteeing-10000-solvable-water-sort-puzzles-on-mobile-reverse-scrambling-symmetry-pruning-4h51) |
| same | Capped tube | One-way seal | Emptied or unlocked | n/a | same |
| same | Webbed tube | Strands | One strand snaps per finished color | n/a | same |
| same | Liquid Geyser | Hidden reservoir surges | — (recurs **every 3–5 moves**) | n/a | same |
| CPSCount Water Sort (browser) | Locked flask | — | Key = a finished color | Level 12; 2nd lock later | [cpscount.com/water-sort](https://cpscount.com/water-sort/) |
| same | Ice | — | "Enough colors" complete | Level 15 | same |
| Ball Sort Puzzle: Sorting Ball (TTWoftStudio) | Locked tube | — | Complete a tube of required color | n/a | [Play listing](https://play.google.com/store/apps/details?id=com.colorsortmagic.ballsortpuzzle&hl=en) (via search snippet) |
| Ball Sort: Color Match | Lock Mode: locked balls | Can't move | "specific conditions" (unspecified) | separate mode | [App Store](https://apps.apple.com/us/app/ball-sort-color-match/id6503182334) |
| Unlock Tubes: Ball Sort Puzzle | Locked tubes | Hidden/locked | "Complete color patterns" | n/a | [App Store](https://apps.apple.com/us/app/unlock-tubes-ball-sort-puzzle/id1545798801) |
| Nuts Match: Sort Puzzle | Frozen bolt | — | Clear nearby matching nuts | n/a | [updatestar listing](https://nuts-match-sort-puzzle.updatestar.com/) |
| Fluid Sort Puzzle, Color Water Sort Wooden Puzzle | "Frozen tubes" (marketing only; Wooden: seasonal winter event) | unspecified | unspecified | — | [Fluid Sort](https://apps.apple.com/au/app/fluid-sort-puzzle/id6761420628), [Wooden](https://apps.apple.com/us/app/color-water-sort-wooden-puzzle/id6444769217) |

**Findings**
- **Every documented sort-game freeze is condition-based (event-driven), not a move-count timer.** Unlock triggers: adjacent completion, N completed colors, a specific color completed, or a key. No sort game found with "frozen for N moves". Only move-periodic hazard found: Liquid Color Puzzle's Geyser (every 3–5 moves).
- **Freezes are present from level start** (visible ice/lock), not striking mid-level. No sort game found where an obstacle appears mid-level at a scheduled move.
- **Partial freeze is common**: in-only (Magic Sort ice, Magic Bottles locked bottle) vs fully blocked (Magic Bottles frozen).
- **Visuals**: ice overlay on the container, colored padlock, cloth cover with a small colored bottle icon telling which color unlocks it (Magic Bottles, Magic Sort). Magic Bottles added a **vibrate on tap** for frozen/covered bottles (July 2026) — feedback for an illegal tap.
- **Rescue items**: Magic Bottles' hammer shatters all ice at once, offered only when ice is the sole blocker; extra bottle via out-of-moves window.
- **Introduction**: staged by level number, one mechanic per step (CPSCount: small bottle L4, hidden L6, tag L7, lock L12, ice L15; Magic Bottles: hidden L7, cloth L20, lock L60, ice L110). Magic Bottles: "short tutorial" on first frozen level.
- **Solvability**: the Liquid Color Puzzle developer notes "adding hazards after scrambling can silently break the witness path" (frozen tube can trap the color needed to unlock it); they re-verify each candidate board with a forward solver under the lock/unlock rules.

## 2. Color-lock

- **No sort game found with a temporary color-wide freeze** (a Color unusable for N moves). Color appears only as an *unlock key* (cloth label, key color, required-color lock).
- **Closest analogue — Puzzle & Dragons "Unmatchable"**: enemy skill makes given orb colors unmatchable for a fixed number of **turns**, e.g. "Heart are unmatchable for 1 turn", "Poison & Lethal Poison are unmatchable for 3 turns" ([PuzzleDragonX dungeon](http://www.puzzledragonx.com/en/mission.asp?m=4552)). Player counters reduce it by turns (e.g. "Rising of the Orbs" reduces unmatchable status by 5 turns, [PuzzleDragonX skill](http://www.puzzledragonx.com/en/skill.asp?s=5037)). Players noted no counter existed for ~a year after introduction ([GameFAQs](https://gamefaqs.gamespot.com/boards/690362-puzzle-and-dragons/80915871)).
- **Candy Crush Chameleon Candy** *(wiki)*: alternated between two colors after every move; loading tip "changes candy color with each turn"; introduced L306; **removed from all levels by April 2021** ([wiki](https://candycrush.fandom.com/wiki/Chameleon_Candy), [TV Tropes](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/CandyCrushSaga)).

## 3. Shuffle / position changes

- **No sort game found that shuffles container positions.** All shuffle data is from match-3.
- **Candy Crush auto-shuffle** *(wiki)*: triggers when no valid moves remain; animated; reportedly costs no move. 2016 player comments complained a shuffle could be followed by "no more moves" and a lost life ([Glitch/Shuffle](https://candycrush.fandom.com/wiki/Glitch/Shuffle), [level blog comments](https://candycrushsagaallhelp.blogspot.com/2016/01/candy-crush-saga-level-1469.html?m=1)).
- **Candy Crush Conveyor Belt** *(wiki)* — deterministic, telegraphed position change: after every move (after cascades), pieces on the belt move one space in the direction of printed arrows. First L531 (2014), now ~L313 after redesigns ([wiki](https://candycrush.fandom.com/wiki/Conveyor_Belt), [Level 313](https://candycrush.fandom.com/wiki/Level_313)).
- **Two Dots** *(wiki)*: on board shuffle, Fire and Ice stay in place (obstacles tied to cells, not pieces) ([Game mechanics](https://twodots.fandom.com/wiki/Game_mechanics)).

## 4. Move-counted timers and telegraphing (match-3 analogues)

- **Candy Crush Candy Bomb** *(wiki)*: number on the bomb = moves left; −1 per move; at 0 → level failed. **Warning**: blinks at 2 moves left (Flash: red outline; HTML5: blinks like the move counter at 5). Keeps counting even inside a Liquorice Lock / Sugar Chest ([wiki](https://candycrush.fandom.com/wiki/Candy_Bomb), [TV Tropes "Critical Annoyance"](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/CandyCrushSaga)). Countdown Crystal variant: at 0 spawns candies instead of failing.
- **Candy Crush Liquorice Lock**: locks a candy in place (can't drop or be switched); cleared by matching the captive candy (King help page "Which Blockers can I find in the game?", [candycrush.zendesk.com](https://candycrush.zendesk.com/hc/en-us/articles/360000754717-Which-Blockers-can-I-find-in-the-game), 403 to direct fetch; via search snippet). Locked chocolate/fountains/mixers don't act while locked.
- **Two Dots Fire** *(wiki)*: spreads one dot per player move unless that move removed a fire dot; burning dots unusable; introduced L61 ([Game mechanics](https://twodots.fandom.com/wiki/Game_mechanics)).
- **Puzzle & Dragons enemy countdown**: each enemy shows turns until its next action (e.g. "Will use every 4 turns", [PuzzleDragonX](http://puzzledragonx.com/en/mission.asp?m=2251)); actions include locking all orbs and making locked orbs fall for 3 turns. Canonical "visible countdown → strike" telegraph.

## 5. Player reception (sort games)

- Complaints cluster on **obstacles that never release** or are unclear: Magic Sort L228 "locked bottle … will not open" though all else sorted; L439 "frozen beakers won't unfreeze even when everything else is sorted … either bugged or extremely unclear" (paying user) ([Play reviews via search](https://play.google.com/store/apps/details?id=com.blu.wsp&hl=en_US)).
- Ball sort "Match Ball" review: Level 31 "impossible" because a ball needed to unlock the key tube was inside the locked tube ([Play listing](https://play.google.com/store/apps/details?id=sort.ball.color.puzzle.sorting.tube.game&hl=en_GB), via search snippet) — the same trap the Liquid Color dev describes.
- Broader genre complaints: levels perceived unsolvable without an ad-paid extra tube; hidden-color levels requiring guessing ([justuseapp IEC reviews](https://justuseapp.com/en/app/1514542157/water-sort-puzzle/reviews), [justuseapp 1593801388](https://justuseapp.com/en/app/1593801388/water-sort-puzzle-sorting-game/reviews)).
- Match-3: Chameleon Candy removed entirely (2021); Candy Bomb flashing cited as "Critical Annoyance" (TV Tropes).

## Implications for flaszki (not recommendations-proper; for grilling)

- flaszki's model (mid-Level strike at a scheduled Pour, Pour-counted duration, one-Pour warning) has **no direct sort-genre precedent**; closest precedents are match-3/P&D countdowns. Telegraphing conventions there: visible numeric counter on the affected object, blink/flash at low count.
- Sort-game freezes are released by completions; flaszki's Pour-counted release avoids the top complaint ("never unfreezes") but needs a clear countdown on the frozen Flask/Color.
- Frozen Color ≈ P&D "Unmatchable N turns": per-color indicator + turns left.
- Shuffle: precedent prefers deterministic, legible movement (Conveyor arrows) or animated shuffle; Two Dots keeps cell-bound obstacles fixed on shuffle — relevant to whether a Frozen Flask's freeze follows the Flask when shuffled (moot: one Obstacle kind per Level).
- Illegal-tap feedback (vibrate on tap, Magic Bottles) is a cheap convention for frozen targets.
- Verification with Obstacles simulated matches the one dev-documented practice (Liquid Color Puzzle) and directly addresses the "key inside the lock" complaints.
- Staged one-mechanic-per-step introduction with a first-level tutorial is the universal pattern.
