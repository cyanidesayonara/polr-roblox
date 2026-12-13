# Backlog

One ordered list. Take the top item you can (respect "needs") and update
this file in the pull request that finishes or finds work. Each item says
what done looks like.

## Setup

1. **Toolchain.** Done when Rokit pins Rojo, StyLua, selene, Lune and
   luau-lsp, `lune run tests/run` passes, CI runs format, lint and tests,
   and `docs/TOOLING.md` says what works.
2. **Studio (Santtu).** Install Roblox Studio, sign in, turn on two-step
   verification, install the Rojo plugin (`rojo plugin install`). Done when
   `rojo serve` connects and `src/` shows up in an empty place.
3. **Require by string in Studio.** Done (2026-12-12, Santtu's Studio
   session): `src/sim/`'s relative `require("./x")` works in Studio as under
   Lune; no loader needed.

## The rope spike (about two weeks, the gate)

4. **Port the rope.** Done (2026-12-12): PoLR 2's `rope_sim` and its
   helpers (`rope_wrap`, `rope_near`, `rope_ends`, `rope_lift`,
   `rope_obstacles`, `rope_points`), `sim_math`, kinds and solids are in
   `src/sim/`, and PoLR 2's rope unit tests (`test_rope`,
   `test_rope_height`, `test_rope_bars`, `test_rope_lift`) pass under Lune:
   44 cases. Not carried over: the Godot state-hash pins.
5. **Port the pair.** Done (2026-12-12): `dog_sim`, `human_sim`,
   `tug_sim`, `whirl_sim`, `collide`, `solid_grid`, `input_frame`, a
   TownMapV2 `layout` builder and `sim_world` (PoLR 2's step order, without
   pigeons) are in `src/sim/`, with the registry's kinds as `kinds.luau`.
   PoLR 2's `test_rope_pair` (less its timing test, which the bench
   replaces), `test_tug_and_yank`, `test_whirl_and_fling` and
   `test_leash_matrix` pass under Lune on its test street and plaza (the
   plaza with every real name taken out): 76 cases in all. Traced against
   Godot on a copy of PoLR 2's tree, a whirl session stays within 0.05 mm
   for 12 s, with every whirl state change on the same tick.
6. **Server cost.** Done (2026-12-12). `lune run tools/bench_world` steps
   whole pairs (dog, human, leash, tug, whirl, cap) in the grey-box plaça:
   0.50 ms a 60 Hz frame for 4 pairs, 0.73 for 6, 0.96 for 8 and 1.48 for
   12 (9 percent of a frame) on Santtu's laptop; the rope alone
   (`tools/bench_rope`) 1.21 for 12 in the same session. Runs later the
   same day read up to twice that as the laptop's load changed: take the
   fastest of several runs. Studio's server, after a warm-up, stepped 610
   times in 5 s against 600 expected, at 0.050 ms a rope step (Lune 0.0625),
   so Lune stands in for Studio. Play's startup hitches dropped 1.41 s
   during the warm-up and one 237 ms frame dropped 0.14 s after it: the
   clock's cap of 12 steps a frame works as meant.
6b. **Leash on leash.** Needs PoLR 2 to commit `rope_cross` (in progress
   there on 2026-12-12, not yet committed). Port it and its tests
   (`test_rope_cross`, `test_leash_on_leash`) the same way. Done when they
   pass.
7. **Grey-box plaça.** Done (2026-12-12, Santtu's Studio session: "works
   pretty nicely"). `src/sim/layouts/grey_placa.luau`: a walled square, a
   fountain, a lamppost at each corner of the human's loop, bollards, two
   benches, two trees, a bin and a hydrant; the human walks the loop for
   good. `src/client/` runs the sim offline on the client at 120 Hz and
   draws it with parts and Beams under a fixed high three-quarter camera;
   keyboard, gamepad and touch controls (a stick, Plant held, Bark). Bark
   shows "Woof!" and does nothing else yet; the human says "Hm?", "Hey!"
   and "Heel!" through the leash conversation and "Whoa!" when flung.
   `tests/scenario/placa_test.luau` checks the loop, a lap at heel and a
   whirl at a corner lamp in the sim. Watch in play: a dog held into the
   wall while her human walks away is jostled back along it (0.6 m over a
   few seconds in a scripted test); the leash's promises do not cover walls
   yet.
8. **Networking, scheme A.** Built, waiting on Santtu's Studio check
   (2026-12-12). Server authoritative, client predicts its own pair. Done
   when it runs at 100 and 200 ms under network simulation.
   - `src/sim/net_server.luau` steps the one true world at 120 Hz, taking
     one numbered input a tick from each player's queue (repeating the
     last when it runs dry, dropping the oldest past 100 ms) and sends the
     whole world 20 times a second with each player's last input taken.
   - `src/sim/net_client.luau` loads each snapshot, plays its own untaken
     inputs again on top and guesses everyone else from their last input.
     Corrections are drawn away over about 0.1 s, not jumped.
   - `SimWorld.load` restores a world exactly from `SimWorld.state`.
     Vectors go as 4-byte floats, which is exact for single precision.
   - On the looping plaça pairs sit one to a corner. Players join and leave
     without resetting anyone else.
   - `tests/scenario/net_a_test.luau` runs whole sessions over a fake
     network. Findings:
     - A lone player's guesses come true exactly at 100 ms each way, with
       or without 50 ms of jitter (ordered delivery), so her own dog is
       never corrected.
     - Another player's dog is guessed from a stale input, so it is
       corrected by up to 0.7 m (100 ms round trip) or 1.2 m (200 ms),
       drawn away over a moment.
     - Snapshots are about 1 KB a pair: 40 KB/s down for two pairs at
       20 Hz. Four pairs would pass Roblox's suggested 50 KB/s, so the
       format needs to shrink (deltas, 16-bit rope points) before rounds
       of more players.
     - Each snapshot replays every untaken tick of the whole world: about
       24 ticks at a 200 ms round trip.
   - Not yet: the other players' barks show only when the server saw them
     in its last 50 ms, and nobody's name floats over their pair.
9. **Networking, scheme B.** Each client owns its own pair; the server
   resolves contacts between pairs. Done as 8.
10. **Round designs.** Done (2026-12-13): Santtu picked **Tag** as the
    first round to prove (DECISIONS 12). `docs/rounds/`, one page
    each, with what each needs built and a two-player feel test. The index
    recommends proving **Tag** first (works at two, needs only small and
    medium pieces) and keeping Square football as the headliner for full
    servers. Found while checking numbers: pulling your human ahead barely
    speeds him up (a lap at heel 20.7 s, the best steady pull 19.3 s,
    pulling harder 21.4 s with two yanks), so the race round needs the
    tug retuned.
11. **Spike report.** Go or no-go with the numbers, which scheme won, and
    a feel card for one Studio session. Then, on a go, the prototype plan.
13. **Playtest walker.** Built 2026-12-13 after PoLR 2's `play.py`:
    `lune run tools/play` walks a pull request's feel card while Santtu
    plays in Studio and posts the result with a label (docs/TOOLING.md).
    Not carried over yet: replays of failed items as tests, the soak, the
    leash lab, goldens, test tiers and rule checks. PoLR 2's screenshot
    proof sheets can't carry over, because Studio can't render in CI.
