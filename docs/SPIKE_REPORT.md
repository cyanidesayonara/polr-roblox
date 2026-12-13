# Spike report and prototype plan

2026-12-13. Closes BACKLOG item 11.

## Verdict: Go

The Luau rope spike cleared every gate in `docs/PLAN.md` and `docs/kickoff.md`:

- **Rope fidelity.** PoLR 2's 3D rope, pair, tug, whirl and layouts run in pure Luau (`src/sim/`), passing 115 headless Lune tests. Traced against PoLR 2's Godot sim, a 12 s whirl session stays within 0.05 mm with every whirl state change on the same tick.
- **Server cost.** Stepping 12 whole pairs (dog, human, leash, tug, whirl and stretch cap) at 120 Hz in the grey-box plaça (square) takes **1.48 ms per 60 Hz frame** (9% of a 16.67 ms frame), well inside the 5 to 15% estimate. Studio's server matched Lune's speed (0.050 to 0.063 ms a rope step vs 0.0625 ms) and held 120 Hz after warm-up (610 steps in 5 s against 600 expected).
- **Networked feel.** Both networking schemes passed every feel-card item in Studio at 200 ms simulated lag ("0.2 lag feels totally fine").
- **First round.** Tag (touch and wrap tags, scores, 3 s no-tag-back, banner, bandana and scoreboard) runs in Studio on scheme B and passed its first play session.
- **Headless testing.** Lune tests, StyLua, selene and `luau-lsp analyze` run in CI on every pull request. The playtest walker (`tools/play`), leash lab (`tools/leash_lab`) and soak (`tools/soak`) are live. The first long soak (140 runs of 120 s) found four real bugs; three are fixed and one remains (a human flung into a solid, 1 of 140 runs, next up).

## Numbers

### Server cost (item 6)

Measured with `lune run tools/bench_world` on the grey-box plaça (fastest of runs on Santtu's laptop):

| Pairs | Whole pairs (ms / 60 Hz frame) | Share of 16.67 ms frame |
|---|---|---|
| 4 | 0.50 | 3.0% |
| 6 | 0.73 | 4.4% |
| 8 | 0.96 | 5.8% |
| 12 | 1.48 | 8.9% |

The rope solver alone (`tools/bench_rope`) took 1.21 ms for 12 pairs in the same session.

### Networking: scheme A vs scheme B (items 8 and 9)

Both schemes run from one build (`Scheme` attribute on `ReplicatedStorage.Net`) and both felt good in Studio at 200 ms simulated lag.

| Measure | Scheme A (server authoritative) | Scheme B (client owns own pair) |
|---|---|---|
| Own-dog correction | 0 m solo at 100 ms each way (with 50 ms jitter); replays ~24 ticks of the whole world at 200 ms RTT | 0 m by construction, at any lag |
| Other-dog error / lag | Up to 0.67 m (100 ms RTT) or 1.21 m (200 ms RTT), predicted ahead and smoothed over ~0.1 s | Drawn 150 ms behind newest pose (3 poses buffered): up to 1.55 m behind (100 ms) or 1.62 m (200 ms) |
| Bandwidth (2 pairs, 20 Hz) | 39.6 KB/s down (~1 KB/pair); 4 pairs passes Roblox's 50 KB/s guide without compression | 6.7 KB/s up per player, 13.7 KB/s down (~347 B/pair, a third of A) |
| Server sim cost | Steps every pair at 120 Hz | Steps no world; validates poses (max 12 m/s, time and leash reach) |
| Cross-pair contacts | Authoritative in one world | Guest bodies only; clients can disagree on contacts |
| Trust | Server decides everything | Server bounds movement; subtle tug or whirl cheats stay invisible |
| Studio feel at 200 ms | Passed every feel-card item | Passed every feel-card item; runs Tag today |

### Which scheme won: scheme B for the prototype

**Go with scheme B** for the prototype:

- Your own dog, your human and your leash never snap or rubber-band at any lag.
- Bandwidth is a third of scheme A's without writing delta compression first, leaving room for 6 to 8 pairs in the prototype.
- Tag already runs on scheme B and passed Studio playtesting; Fetch frenzy and The loop fit the same model.
- Casual party rounds with no leaderboard prizes can live with bounded client trust.

**Keep scheme A in the repo** until leash-on-leash tangles (item 6b) or Square football's shared ball is built. When two pairs share a physical object (a ball or a two-rope knot), we will either let the server own that shared object on top of scheme B or switch to compressed scheme A (deltas and 16-bit rope points) if B's disagreements hurt feel.

## Feel card

This card covers the spike gate and PR 12's unplayed whirl-cap checks in one short Studio session.

In Studio, connect Rojo, set `Scheme` to `B` on `ReplicatedStorage.Net`, start a local server with 2 players (or Play solo for items 1 to 3) and leave lag at 0 or 0.2 s.

1. Do: run three laps round a corner lamp, then keep running straight out as your human starts to whirl (WASD or thumbstick). Expect: the leash stops you at its length and your human spins smoothly with no shaking.
2. Do: whirl your human, then run the other way the moment he is flung. Expect: he flies free and you are not dragged back toward the lamp.
3. Do: an ordinary whirl, staying put. Expect: it feels the same as before.
4. Do: with two players in Tag, chase the other pair and try a wrap tag round their human. Expect: wrapping their human tags them with a "+5" pop-up, the bandana swaps and neither pair can tag back for 3 seconds.

## Prototype plan (four weeks after a go)

Time-boxed to four weeks, following `docs/PLAN.md` and `docs/kickoff.md`. Every milestone ends with one short Studio feel-card session via `lune run tools/play`.

### Order of work

- **Week 1: Solid sim and Tag proven at two players.**
  - Fix item 14's last soak breach (a human flung into a solid, seed 7 on plaza) test-first.
  - Add Tag's missing piece: Bark (when it) stops nearby humans within 3 m for 1 s on a 5 s cooldown.
  - Show other players' barks and Roblox display names over pairs.
  - Two-player Studio fun check on Tag: can "it" catch a fleeing pair within 30 s, do wrap tags happen on purpose and does hiding behind a lamp feel clever? If Tag falls flat at two, try Fetch frenzy before building the rest.
- **Week 2: Second round, lobby and 20-second first minute.**
  - Build **Fetch frenzy** (dig up bones and balls, bring them to your human; works at 1 to 8 players, nails the first-minute rule and uses the content brief's dig/fetch/sniff verbs).
  - Round rotation: lobby/intermission, 3-minute rounds, scoreboard, automatic rematch and instant mid-round join (in a round tugging your human within 20 s of joining, no tutorial screen).
  - Port the remaining PoLR 2 testing pieces (item 13): replays of failed playtest items as tests, goldens, test tiers and rule checks.
  - If PoLR 2 commits `rope_cross`, port leash-on-leash (item 6b) and evaluate scheme B hybrid vs compressed scheme A.
- **Week 3: Look, rigs and sound.**
  - Dress the plaça (square) in the POLR 1 trencadís (broken-tile mosaic) palette (`docs/kickoff.md`: navy `#14203d`, saffron `#ffb020`, turquoise `#1fc9b7`, magenta `#e5487a`, leaf `#8bcb3c`, ink `#f4f1ea`, cream `#fff1d6`), panot (Barcelona sidewalk tile) paving and mosaic fountain and benches.
  - Build one dog rig and one human NPC rig from Studio parts (no commissioned art, none of PoLR 2's character designs).
  - Add sound effects (barks, tug cues, whirl whoosh, tag stinger) and optionally render POLR 1's music for Roblox audio upload.
- **Week 4: Kid-safe polish, cosmetic pass and launch prep.**
  - One fixed-price cosmetic pass (collar and bandana colors, shown in full before purchase, no timers, no pressure copy, no gameplay advantage) to measure purchase intent.
  - Audit every string and mechanic against the content brief (Minimal rating target, no chat-centered play, no outside data).
  - Lock final pass thresholds and submit the content questionnaire draft.
  - Full-server soak and Studio playtest with 6 to 8 pairs (autopilot dogs filling empty seats if needed).

### Code layout

Already in place and kept through the prototype:

- `src/sim/`: pure Luau with no Roblox globals, tested under Lune. Any number of pairs as arrays, never "the player". One record per world object kind in `src/sim/kinds.luau`. Tuning knobs are named constants in meters and seconds at the top of each module.
- `src/shared/`: networking codecs, round state and shared Roblox helpers.
- `src/server/`: authoritative round host, pose relay and sanity checks (scheme B) and server-side pass checks.
- `src/client/`: 120 Hz fixed-step sim loop, Beam rope renderer, high three-quarter camera, touch/keyboard/gamepad controls and HUD.
- `tests/` and `tools/`: Lune unit tests, scenario tests, short and long soak, leash lab and playtest walker.

### Testing without Godot-style CI

- **Every pull request (CI):** `stylua --check src tests tools`, `selene src tests tools`, `luau-lsp analyze --platform=standard src/sim`, `lune run tools/check_syntax` and `lune run tests/run` (unit tests, scenario tests and the short soak).
- **After any sim change (local):** `lune run tools/leash_lab --against=...` to see which leash numbers moved, and `lune run tools/soak` in the background.
- **Bug fixes:** every bug Santtu finds in Studio gets a failing Lune test first.
- **Studio sessions:** one short session per milestone using `lune run tools/play`, which walks the PR's feel card and posts the verdict.

### What Santtu must set up himself

Nothing is published and no money is spent until POLR 1 1.83 is on CrazyGames and Santtu says go (DECISIONS 7). Before the 16+ ad test and the step to Select and Kids, Santtu handles:

1. Creator account age check and **government-ID verification**.
2. **Two-step verification (2FA)** (done in setup if already enabled).
3. **Refundable 1,000 Robux fee** or two months of Roblox Plus (for the Select/Kids evaluation).
4. **Creator settings:** place creation, fixed-price pass setup, audio moderation uploads and content questionnaire submission.
5. **Ads Manager credit:** about $100 for the "Maximize Plays" test.
6. **Title check:** trademark search and Roblox search for "Leash Party" (DECISIONS 8).

### Proposed pass thresholds (for Santtu's sign-off before publishing)

Read over 28 days after the first ad players arrive, on players from Recommended for You:

| Metric | Proposed threshold | Notes |
|---|---|---|
| Day 1 retention | 15% to 20% or better | From `docs/kickoff.md` |
| Day 7 retention | 6% or better | Early read before day 28 |
| Day 28 retention | 2.5% or better | Proposed here; confirm before publishing |
| First-play bounce | Under 33% | First minute must hook players |
| Average session | Over 8 minutes | Matches Dog Walk benchmark |
| Like ratio | Above 70% | Secondary signal |

Any primary metric well below its threshold means stop (or decide explicitly whether to retry after Select and Kids opens the under-16 audience).

### Draft content questionnaire answers (Minimal target)

Built to the content brief in `docs/kickoff.md` so the step from 16+ to Select (9 to 15) and Kids (5 to 8) needs no rework:

- **Violence:** None. Cartoon whirl and fling tumbles end with "Whoa!" and immediate recovery; no harm, no blood, no weapons, no fighting.
- **Fear / horror:** None. Bright daytime Barcelona plaça.
- **Crude humor:** None. No bodily-function gags (dig, fetch and sniff replace POLR 1's marking).
- **Gambling / paid random items:** None. Fixed-price cosmetics only, shown in full before purchase.
- **Alcohol, tobacco, drugs or crime:** None. No pickpocket, no scams, no bars.
- **Social / hangout:** No. Round-based party games with clear goals and timers; never described as a hangout; no custom text entry; uses Roblox's built-in filtered chat only.
- **External data:** None. No player data leaves Roblox.

### Open questions for Santtu

1. **Go / no-go and scheme B:** confirm the go verdict and building Weeks 1 to 4 on scheme B.
2. **Pass thresholds:** confirm the proposed 28-day (2.5%) and 7-day (6%) retention numbers, and whether 16+ and under-16 traffic are read separately.
3. **Jumping:** keep dogs on the ground (simpler rope, matches PoLR 2) or add a jump button (expected by Roblox players, complicates rope height)? Recommendation: keep dogs grounded for the prototype and revisit only if playtesters ask for jump.
4. **Select and Kids:** submit for Select (9 to 15) and Kids (5 to 8) together once the 100 engaged 16+ plays arrive, or Select first?
5. **Title:** keep "Leash Party, a Path of Leash Resistance game" pending the trademark and Roblox search.
