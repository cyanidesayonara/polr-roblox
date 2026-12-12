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
6. **Server cost.** Half done: `lune run tools/bench_world` steps whole
   pairs (dog, human, leash, tug, whirl, cap) in the grey-box plaça: 0.50
   ms a 60 Hz frame for 4 pairs, 0.73 for 6, 0.96 for 8 and 1.48 for 12 (9
   percent of a frame) on Santtu's laptop (2026-12-12; the rope alone,
   `tools/bench_rope`, 1.21 for 12 in the same session). Runs later the
   same day read up to twice that as the laptop's load changed: take the
   fastest of several runs. Studio's server ran one rope at 0.063 ms a step,
   the same as Lune's 0.0625, so Lune stands in for Studio. That first
   Studio run stepped 330 times in 5 s instead of 600; the server script
   now reports the steady rate after a warm-up and the time the clock drops
   on hitches. Done when that report shows about 600 steps in 5 s.
6b. **Leash on leash.** Needs PoLR 2 to commit `rope_cross` (in progress
   there on 2026-12-12, not yet committed). Port it and its tests
   (`test_rope_cross`, `test_leash_on_leash`) the same way. Done when they
   pass.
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
