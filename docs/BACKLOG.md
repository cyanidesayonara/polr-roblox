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
5. **Port the pair.** `dog_sim`, `human_sim`, `tug_sim`, `whirl_sim`,
   `collide`, `solid_grid` and `sim_world` (the step order), with the
   registry's kinds as `src/sim/kinds.luau`. Done when `test_rope_pair`,
   `test_tug_and_yank`, `test_whirl_and_fling` and `test_leash_matrix`'s four
   promises pass.
6. **Server cost.** Half done: `lune run tools/bench_rope` gives 0.46 ms a
   60 Hz frame for 4 pairs, 0.72 for 6, 1.18 for 8 and 1.50 for 12 (9
   percent of a frame) on Santtu's laptop, with about half the rope steps
   touching an obstacle. Studio's server ran one rope at 0.063 ms a step
   (2026-12-12), the same as Lune's 0.0625, so the Lune benchmark stands in
   for Studio. That first run stepped 330 times in 5 s instead of 600; the
   server script now reports the steady rate after a warm-up and the time
   the clock drops on hitches, to tell Play's startup stalls from a slow
   step rate. Done when that report shows about 600 steps in 5 s, and the
   pairs from item 5 replace the scripted ones in the benchmark.
7. **Grey-box plaça.** Needs 2. Poles, two benches, a lamp, a fountain;
   block dogs and humans; ropes drawn with Beams; a scripted high
   three-quarter camera; keyboard, gamepad and phone controls (stick,
   Plant, Bark). Done when one pair plays offline in Studio.
8. **Networking, scheme A.** Server authoritative, client predicts its own
   pair. Done when it runs at 100 and 200 ms under network simulation.
9. **Networking, scheme B.** Each client owns its own pair; the server
   resolves contacts between pairs. Done as 8.
10. **Round designs.** The five in `docs/PLAN.md` written out, one page
    each. Done when Santtu picks the first to prove.
11. **Spike report.** Go or no-go with the numbers, which scheme won, and
    a feel card for one Studio session. Then, on a go, the prototype plan.
