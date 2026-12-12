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
3. **Require by string in Studio.** Needs 2. Check that `src/sim/`'s
   relative `require("./x")` works in Studio as it does under Lune. Done
   when a server script requires `sim_clock` and prints a tick count, or
   `docs/TOOLING.md` says what to do instead.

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
   touching an obstacle. Done when a Studio server measurement confirms or
   corrects it, with the pairs from item 5 in place of the scripted ones.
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
