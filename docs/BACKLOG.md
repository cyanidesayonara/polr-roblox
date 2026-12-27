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
6b. **Leash on leash.** Done (2026-12-13): ported PoLR 2's committed
    `rope_cross` (`src/sim/rope_cross.luau`), wired into `RopeSim` (`crossing`
    field drops free chord mode) and `SimWorld` (stepped after ropes and
    packed into `SimWorld.state`/`load`), with all 8 unit tests in
    `tests/sim/rope_cross_test.luau` passing.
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
8. **Networking, scheme A.** Done (2026-12-13, Santtu's Studio session,
   every feel card item passed: "0.2 lag feels totally fine"). Server authoritative, client predicts its own pair. Done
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
     in its last 50 ms. Display names now float over every pair.
9. **Networking, scheme B.** Done (2026-12-13, Santtu's Studio session,
   every feel card item passed). Each client owns its own pair; the server
   resolves contacts between pairs. Done as 8.
   - `src/sim/net_b_client.luau` steps only this player's pair. Other pairs
     are drawn from their owners' poses (`src/sim/pair_pose.luau`, 347
     bytes) 150 ms behind the newest, sliding between two. Their bodies
     are guests in this world (`SimWorld.guests`), so this leash keeps
     clear of them.
   - `src/sim/net_b_server.luau` seats players, steps no world, and passes
     the latest believable pose of each pair to everyone 20 times a
     second. It drops poses that move faster than 12 m/s, claim more time
     than has passed, or put the dog off her leash.
   - Both schemes run from one build: set the `Scheme` attribute on
     ReplicatedStorage.Net to `A` or `B` before pressing Start.
   - `tests/scenario/net_b_test.luau` runs whole sessions over a fake
     network. Findings, against scheme A:
     - Your own dog is never corrected by construction, whatever the lag.
     - Another player's dog is drawn up to 1.6 m behind where she is, at
       100 or 200 ms (scheme A: corrections of up to 1.2 m, but ahead of
       time rather than behind). The draw delay had to be three poses:
       two let a pose that waited at the server run out under jitter.
     - Bandwidth is a third of scheme A's: 6.7 KB/s up a player, 14 KB/s
       down for two pairs.
     - There is nothing between pairs for the server to settle yet: pairs
       touch only through leash-on-body clearance, which each owner works
       out alone, so two players can see a contact differently.
       Leash on leash (6b) is the first contact the server must settle.
     - Trust: the owner decides her whole pair, so the server can only
       bound what she claims. Anything within the bounds (a tug she
       always wins, a whirl she never takes) is invisible to it.
   - Other players' barks cross the wire in the pose flags byte (zero
     extra bytes), and Roblox display names float over every pair.
10. **Round designs.** Done (2026-12-13): Santtu picked **Tag** as the
    first round to prove (DECISIONS 12). `docs/rounds/`, one page
    each, with what each needs built and a two-player feel test. The index
    recommends proving **Tag** first (works at two, needs only small and
    medium pieces) and keeping Square football as the headliner for full
    servers. Found while checking numbers: pulling your human ahead barely
    speeds him up (a lap at heel 20.7 s, the best steady pull 19.3 s,
    pulling harder 21.4 s with two yanks), so the race round needs the
    tug retuned.
11. **Spike report.** Written 2026-12-13 (`docs/SPIKE_REPORT.md`): go
    verdict with the numbers from items 6, 8, 9, 12 and 14, scheme B
    picked for the prototype (scheme A kept in the repo for shared-object
    rounds), one feel card covering the spike gate and PR 12's unplayed
    whirl-cap checks, and the four-week prototype plan. Pending Santtu's
    sign-off and Studio session.
12. **Tag, the sim side.** Started 2026-12-13 ahead of the spike report,
    at Santtu's word; stacked on scheme B. `src/sim/tag_round.luau` runs
    the round from a view of where everything is, so either scheme's
    server can run it:
    - a touch between collars, or a leash wound 0.9 turns round another
      human, tags;
    - a wrap scores 5 more, and every second not it scores one;
    - no tag-back for 3 s, and late joiners are safe as long;
    - the round ends at 3 minutes.
    Every second seat walks the loop the other way (`alternate`), so
    pairs meet. `tests/scenario/tag_test.luau` plays it with scripted
    pairs.
    In Studio (accepted in Santtu's session, 2026-12-13):
    - `src/sim/tag_host.luau` runs rounds by player id over either scheme.
      A round waits for a second player and starts clean when one comes.
      A scoreboard shows for 8 s between rounds. The state goes to every
      client 10 times a second on the `Round` remote.
    - The client shows a banner (who is it, "You're it!"), the time, your
      points and the scoreboard. The dog who is it wears a magenta
      bandana, a safe pair glows, and tags pop up over the dogs ("Tagged!",
      "Got you!", "Wrapped! +5").
    - Bark when it stops every other human within 3 m for 1 s on a 5 s
      cooldown (`TagRound.bark`, `TagHost.bark`, `HumanSim.stop`); stopped
      humans say "Huh?" and other players' barks show in scheme B too.
13. **Playtest walker.** Built 2026-12-13 after PoLR 2's `play.py`:
    `lune run tools/play` walks a pull request's feel card while Santtu
    plays in Studio and posts the result with a label (docs/TOOLING.md).
    Rule checks (`lune run tools/check_rules`, in CI), test tiers
    (`lune run tests/run --fast`, `--tier=scenario`, `--tier=soak`,
    `--only=<name>`), golden moments (`lune run tools/golden`,
    `tests/goldens/`) and replay regression cases (`tests/replays/`,
    checked in `tests/scenario/goldens_test.luau`) are all in. PoLR 2's
    screenshot proof sheets can't carry over, because Studio can't render
    in CI.
14. **The soak and the leash lab.** Built 2026-12-13 after PoLR 2's
    (docs/TOOLING.md). `lune run tools/leash_lab` measures every scripted
    leash scenario and compares runs; `lune run tools/soak` plays seeded
    random dogs on every layout with the sim's promises checked every tick.
    The short soak runs with the tests. The first long soak (20 seeds of
    120 s for each layout and pair count, 140 runs) found:
    - **Fixed: a replay could step differently from the run it recorded.**
      A stick a hair left of center made an input of -0, which the three
      input bytes carry as 0, and atan2 (the whirl and the coil use it)
      reads them half a turn apart. So a server or a replay stepping the
      decoded input could leave the client's prediction. 8 of the first 44
      runs on the street showed it.
      `InputFrame.make` now gives 0; the test that caught it is in
      `tests/sim/input_frame_test.luau`.
    - **Fixed: the leash overstretched in a whirl.** 63 of 140 runs, on
      every layout: whirled round a post, the human couldn't take the
      stretch of a dog running off, and the cap held her as the anchor, so
      the leash ran 6.0 to 7.1 m on its 5 m reel and the human shook
      between orbit and cap. The port predated PoLR 2's fix: while
      whirling, the dog now takes what the human can't. Only a flung
      human or a leash riding over a box keeps her the anchor.
    - **Fixed: the dog ran on past her leash with her human pinned.** The
      next soak found 2 of 140: flung (street, seed 10) or with the leash
      over a box (plaza, seed 6), the dog is the anchor, and a solid
      stopped the human, so neither end took the stretch. A human a solid
      stops now leaves the rest to the dog. This one may be in PoLR 2 too.
    - The whirl changes cost a dog running off mid-whirl up to 0.11 m of
      pull back (the leash lab: whirl_ccw, whirl_twice), inside the
      leash's 0.15 m promise. The other scenarios didn't move.
    - Tests: `tests/scenario/soak_test.luau` plays all three seeds.
    - **Fixed: a human flung into a solid.** 1 of 140 runs (plaza, 2 pairs,
      seed 7, tick 7325): bouncing sideways off a solid from tick to tick
      kept the human's cap move above `CAP_HOLD_KEPT`, so `anchor` stayed
      true while overstretch piled past `reach` and the leash ran to 6.4 m
      for 0.15 s. A flung human still takes the cap first (`share = 0`),
      but only a lifted rope keeps the dog as an anchor now: a free fling
      meets the cap on the human alone (0 numbers moved in the leash lab)
      while a human bouncing off a solid leaves the leftover stretch to the
      dog. `tests/scenario/soak_test.luau` plays seed 7 alongside the other
      regression seeds.
15. **Public repo, README and website.** Done (2026-12-13): repo made public
    (DECISIONS 13), GitHub description and topics updated, `README.md`
    written and starter static website added in `site/` (with
    `.github/workflows/pages.yml` ready whenever GitHub Pages is turned on).
16. **Plaça in the trencadís palette.** Done (2026-12-13; its builder,
    `src/client/placa_view.luau`, was replaced by item 39's city):
    dressed in the POLR trencadís palette (warm stone paving, mosaic-rimmed
    fountain with spout, terracotta wall coping, glowing navy lampposts,
    trencadís-accented benches, layered trees, golden-afternoon lighting and
    festive Festa Major garland pennants strung high between the four corner
    lampposts).
17. **Animated dog and human rigs.** Done (2026-12-13): `src/client/pair_view.luau`
    now animates four-leg dog trot gait, bouncing ears, wagging tail, human
    two-leg stride, swinging left arm and phone tilt when bark-stopped or
    flung — pure CFrame math on Studio parts, zero sim changes.
18. **Tactile particle VFX.** Done (2026-12-13): `src/client/pair_view.luau`
    adds lightweight `ParticleEmitter` dust puffs while sprinting, brake
    puffs on Plant, turquoise trail while flung and trencadís color bursts
    on barks, tags, +5 wrap tags and Fetch frenzy deliveries.
19. **Controls legend and next-round scoreboard.** Done (2026-12-13):
    `src/client/tag_view.luau` adds a compact bottom-left controls strip
    (auto-hidden on touch devices, toggled with `H` on desktop) that
    updates per round, plus winner callouts and next-round countdowns on
    the scoreboard.
20. **Embolic (Tangle), the sim side.** Started 2026-12-13 (unblocked by
    6b, `docs/rounds/tangle.md`): `src/sim/tangle_round.luau` scores 1 pt/s
    per other crossed leash (`RopeCross.crossed_with`), 10 pts for flinging
    a human into the fountain splash zone, Bark to show your crossing count
    and a round-end bonus for the biggest active knot. Covered by
    `tests/scenario/tangle_test.luau`. Playable since item 35.
21. **Dog coat picker and cosmetic pass hook.** Done (2026-12-13):
    `src/client/coats.luau` lets players cycle five free Barcelona coats
    (`C` key or top-right Coat button) with live recoloring via
    `PairView.set_coat`, plus a kid-safe fixed-price cosmetic pass hook
    (`PASS_ID = 0` until a Roblox Game Pass is created).
32. **Camera zoom and dynamic framing.** Done (2026-12-13; numbered 32
    when it merged after items 22 to 31 were written):
    `src/client/camera_rig.luau` adds smooth scroll-wheel zoom (0.72x to
    1.55x) and gentle automatic pullback when the pair stretches past 4.5 m
    (e.g. during a fling), keeping up = north.

## Prototype (after the spike go)

15. **Fetch frenzy, the sim side.** Started 2026-12-13 (`docs/rounds/fetch-frenzy.md`):
    `src/sim/fetch_round.luau` runs the second round (1 to 8 pairs, 3
    minutes) from a `View` so either networking scheme can host it: 20
    buried bones and balls (1 pt, hold Plant 1 s to dig), 3 big sticks in
    the open (3 pts), Bark to sniff the nearest hidden treasure (2 s glint,
    6 s cooldown), whirl-to-steal dropping carried items when a flung human
    passes within 1.2 m, and automatic respawn so the plaça never empties.
    `tests/scenario/fetch_test.luau` covers all of it.
    In Studio (2026-12-13): `src/sim/fetch_host.luau` (`tests/sim/fetch_host_test.luau`),
    `src/client/fetch_view.luau` (dig mounds, sniff glint, bones, balls,
    1.5 m big sticks, dig progress bar) and automatic Tag <-> Fetch frenzy
    rotation (solo starts in Fetch frenzy right away; set `Round` on
    `ReplicatedStorage.Net` to `"Tag"` or `"Fetch"` to lock one). Not built
    yet: stick snagging on solids.


## From the research (2026-12-14)

Lessons from `docs/research/roblox-party-game-lessons.md`, top first. Each
one is checked by a test or a tool where it can be, so Santtu's play time
goes to feel.

22. **Agent-run Studio checks.** Done (2026-12-14): the routine and
    `tools/studio/layout_check.luau` are in `docs/TOOLING.md`; its first
    run found and fixed the clipped round banner and the doubled controls
    hint. Not built yet: a check for the world's look, as screenshots in
    Play often render it white. Studio's built-in MCP server is on
    (Santtu, 2026-12-14); Claude Code connects to it with
    `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat`. Done when an agent can
    start a playtest, run Luau on client and server, read the output and
    take a screenshot, and a tool checks every client `GuiObject` against
    `GuiService.TopbarInset` and the touch buttons (the PR 29 Coat button
    bug), so layout never reaches a feel card again. Results go in
    `docs/TOOLING.md`.
23. **Bot pairs.** Servers will often hold 2 or 3 people, and party games
    that needed a full server died in 2025. Done when the server tops a
    round up to at least 4 pairs with bot dogs that play Tag and Fetch
    frenzy to win (built from the soak's monkeys), give their place up to
    a joining player, and a Lune scenario plays a whole bots-only round of
    each with the sim's promises checked. The same bots are the automated
    multiplayer test.
    Built 2026-12-15 (scheme A only):
    - `src/sim/party_host.luau` is the server's game without the
      transport (seating, round rotation, bots); `main.server.luau` only
      carries its messages, so `tests/scenario/bots_test.luau` plays the
      server's own loop. Four bots play a whole Tag round (8 to 10 tags
      over seeds 4242, 7 and 99) and a whole Fetch frenzy round (every
      bot scores) with the soak's promises checked every tick, and give
      their seats up to joiners one by one.
    - `src/sim/bot_brain.luau`: no sprint, a decision every 0.2 to 0.4 s
      a little off aim; it chases where its quarry is headed, flees within
      5 m and digs what is nearest its human. `src/sim/bot_roster.luau`:
      negative ids, dog names with "(bot)" on the scoreboard. Net's `Bots`
      attribute set to false turns them off.
    - Found by the bots: a leave moved the pairs after it up one, and
      clients rebuilt routes from the new index while the server kept the
      old, so a player's own human walked two routes. Pairs now keep a
      seat (`SimWorld` `seats`, sent in the snapshot); test in
      `net_a_test.luau`.
    - Found by the bots: the live plaça never set `alternate` (item 12),
      so every human walked the loop the same way and bots managed 2 to 5
      tags a round. Server and client now share `PartyHost.OPTIONS` with
      it on.
    Not built: bots in scheme B, whose server steps no pair (it would need
    a server-side world for them; item 25 may settle the scheme first).
    Studio check (2026-12-15, PR 37 comment): bots seat, score and are
    named on desktop and the A06 phone simulator; layout clean on the phone.
    Retuned in Fetch frenzy 2026-12-15 over two playtests: 26 points to
    the top bot's 75 (PR 37, too hard), then 49 to 25 (PR 41's first
    try, too easy). A bot now trots at heel 0.5 to 1.5 s after scoring
    and takes either of the two best treasures. Against a sharp player
    (the bots' play without those handicaps) over four seeds: 40 to 34,
    33 to 27, 42 to 41 and 53 to 32. `bots_test.luau` asks that she wins
    on two seeds and the best bot reaches 75% of her points; it fails on
    both earlier tunings.
    Bots also got stuck straining at a taut leash for treasures their
    human walked away from (Santtu's note on PR 41). They now judge reach
    from where their human will be in 2 s, make far treasures cost three
    times the walk, plant from 0.9 m (the dig reaches 1.0 m) and give up a
    treasure after 1.5 s without getting 0.5 m closer. Time spent stuck
    (barely moving for 6 s while fetching) fell by about two thirds over
    four seeds.
24. **Playing within 10 seconds.** First-play bounce under 60 s and at 61
    to 180 s counts against discovery (June 2026). Done when a joiner
    controls a dog on a leash within 10 s, never waits out a round (light
    plaça goals until the next one), and a host test measures join to
    control.
    Built 2026-12-15 (stacked on item 23):
    - `tests/scenario/joining_test.luau` joins people through the
      server's own loop at seven moments (early, mid and in the last
      second of Fetch frenzy and of Tag, and during each scoreboard). Each
      has a dog on a leash at the next snapshot (0.05 s), is in a running
      round within 6 s (only a scoreboard waits) and scores within 10 s.
      Bounds: 10 s to a running round, 60 s to a first point.
    - A late joiner in Fetch frenzy sees the nearest buried treasure
      glint for 6 s, free of the sniff cooldown
      (`FetchRound.WELCOME_GLINT`), as `docs/rounds/fetch-frenzy.md` asks.
    - The client sets the player's `JoinToControl` attribute (seconds from
      the client starting to its own pair on screen). Studio, 2026-12-15:
      0.4 s. Not measured on a real phone.
    - No light plaça goals: joiners drop straight into the running round,
      and the longest wait is the 8 s scoreboard, where the dog already
      roams on her leash.
25. **Who owns the physics.** Client-owned physics is Roblox's named fling
    exploit, and scheme B is client-owned. Done when the server clamps
    fling and body speeds and rejects impossible positions (tests in
    `tests/`), and a proposed DECISIONS entry weighs scheme B against
    Roblox's Server Authority (generally available 2026-07-09) for the
    rope, with numbers from Studio. Needs Santtu's decision.
    Built 2026-12-15:
    - Scheme B's server (`net_b_server.luau`) now also drops a pose that
      outruns its last 1 s or 2 s (`WINDOWS`), stands a body inside a
      solid or off the layout, or carries a leash that is no leash
      (`PairPose.plausible`: clipped to collar and hand, links and length
      within what the sim makes). Limits sit above the soak's honest
      extremes, measured without sprint: over 1 s a dog 5.3 m/s and a
      human 5.9, over 2 s 5.0 and 3.9. `tests/scenario/
      physics_authority_test.luau`: honest soak play on every layout is
      never dropped, a dog at 1.5 times her walk is caught within 2 s,
      and each kind of impossible pose is dropped; scheme A's server keeps
      a hostile client's dog (every button bit, a stick past full) no
      faster than anyone's.
    - Found while measuring: the leash-on-leash table went into every
      scheme A snapshot dense, 529 bytes for every two pairs (23 KB at 8
      pairs). Now sparse; test in `world_state_test.luau`.
    - Decision 14 (Santtu, 2026-12-15): scheme A is the game's scheme,
      not Roblox's Server Authority. Done.
26. **A low-end phone budget.** Crashes on cheap phones now cost ranking.
    Done when a baseline device is chosen (Santtu), part, Beam and draw
    budgets are written down and checked by a tool, and an agent-run
    15-minute Studio soak (item 22) reports memory and frame time per
    pull request.
    Baseline (Santtu, 2026-12-15): budgets are set for a 3 GB Android
    phone, the Samsung Galaxy A06 class the layout check simulates, as
    about 60% of Roblox's Android players have 2 to 4 GB. The real phone
    is Santtu's OnePlus 7T Pro (HD1913, Snapdragon 855+, 8 GB): old
    enough to show heat and frame rate over 15 minutes, though its memory
    is twice the baseline's. Budgets in `tools/studio/perf_soak.luau`,
    the soak's routine in `docs/TOOLING.md`.
    Built 2026-12-15, the first soak (15 min, four bot pairs on the
    plaza): each pair draws 20 parts, 23 leash beams and 3 particle
    emitters, the rest of the map 122 parts; 110 to 139 draw calls and up
    to 9,200 triangles, far under 1,000 and 1,000,000 (eight pairs, the
    whole scene scaled, about 280). Memory 2,927 MB in the first minute,
    2,953 MB in the last (+26 MB, the budget 50; Studio's client and
    server together), the Lua heap flat at 940 MB. Studio held 15 frames
    a second in front and in the background on this laptop, so frame
    time is reported, not judged. Not done: the 15 minutes on the real
    phone, which needs the game published (Santtu's yes, with item 29).
27. **Funnels inside Roblox.** Done when `AnalyticsService` logs an
    onboarding funnel (join, first tug, first score, first round end), a
    per-round funnel by round and platform and a wait-time event, and
    tuning knobs read from Configs. Nothing leaves Roblox. Before any
    public launch.
    Built 2026-12-15. `src/sim/funnel.luau` works out the events from
    what PartyHost shows each tick (tested under Lune, a whole party in
    `funnel_party_test.luau`); `src/server/analytics.luau` hands them to
    AnalyticsService, guarded, and prints them in Studio, which drops the
    calls. Onboarding: 1 Joined, 2 FirstTug (the dog pulls until the
    human stops), 3 FirstScore, 4 FirstRoundEnd, 5 SecondRoundEnd.
    RoundFlow, a session a player a round: 1 RoundStarted, 2 RoundEnded,
    3 NextRound, fields on step 1 "Round - Tag/Fetch" and "Device -
    Touch/Keyboard/Gamepad/Unknown" (the client's PreferredInput, over
    Net.Device). Scoring is no RoundFlow step, as a round without points
    would never end: RoundPoints carries each ended round's points with
    the same fields. FirstRoundWait: seconds from joining to playing.
    Steps go out in order, a milestone reached early waiting for the one
    before it, as Roblox marks skipped steps done. Budget: 2 funnels of
    10, 2 custom events of 100, 2 fields of 3 with 8 value pairs. A
    player's rounds wait up to 10 s for their client's device (the
    server seats them before it loads). Configs keys, read in the
    background and applied as the next round begins, held to range:
    FetchRoundSeconds and TagRoundSeconds (30 to 600), ScoreboardSeconds
    (3 to 30), Bots (true or false); unset keys keep the game's values.
    Studio, 2026-12-15: the events print and fire; Configs cannot load in
    an unpublished place, so the game plays as written there. Not done
    until published (Santtu's yes): seeing the events in the Creator
    Dashboard and creating the Configs keys.
28. **Co-play.** Friends playing together is a ranking signal. Done when
    a calm invite prompt shows after a round and a one-time cosmetic
    Friend Referral reward exists, with nothing repeatable.
    Built 2026-12-16: `src/sim/co_play.luau` holds the rules,
    `src/client/invite_card.luau` the card and `src/server/co_play.luau`
    the reward. The card shows on the scoreboard once a session, after a
    player's second round, and leaves when the next round starts. Invite
    opens Roblox's own invite prompt, Not now closes the card for the
    session, and the card shows only where `CanSendGameInviteAsync`
    allows. It sits under the scoreboard on tall screens and left of it
    on short phones in landscape. The layout check is clean on desktop,
    a Galaxy A06 and an iPhone 14. Those checks also found the scoreboard
    covering the touch Bark button on both phones. It now hides while the
    scoreboard is up, since a bark does nothing between rounds. The board's
    text now wraps, so item 34's "Bots next round" line fits (checked at a
    real scoreboard on the A06, 2026-12-16). The reward is the Friend
    coat (sky blue): a player who joins from an invite gets it (from
    `GetJoinData().ReferredByPlayerId`), and so does whoever invited
    them, once each, however many friends join. It is kept in the
    `CoPlay1` data store under `user_<id>`; in Studio without API access
    it lasts the session. Checked in Studio with a fake invite: one grant
    each, and a second invite grants nothing. Waits on publishing
    (Santtu's yes):
    - a real invite, since Studio joins carry no referrer;
    - the Referral Rewards banner in the Creator Hub, which needs the
      game live for a day;
    - a notification string for `InviteMessageId`.
29. **Launch kit.** Done when there is a gameplay video, three honest
    thumbnails of dogs tangling (each live 7 days or more) and accurate
    metadata. Needs Santtu's yes before anything is uploaded.
    Drafted 2026-12-16 in `docs/launch/`: the metadata (description,
    genre, devices, maturity answers), three 1920x1080 thumbnails from
    bots-only play in Studio and a 30 s draft video in
    `out/launch/` (not in git). One thumbnail is strong (two leashes
    crossed by the fountain); bots rarely tangle for long, so the other
    two and the video are stand-ins until a session with people is
    recorded. A new description and promo text were drafted 2026-12-26
    (`docs/launch/README.md`), and the description is on the page. A new 14 s
    video, filmed in Studio, is uploaded since 2026-12-26. Still open: uploading
    the new thumbnails (item 59).
30. **Whirl push-out jumps.** Found 2026-12-15 while measuring item 25:
    during a whirl with the leash on a solid, a body can jump up to
    0.43 m in one tick (50 m/s) when it is pushed out, a visible pop. Done
    when the soak checks a per-tick flat speed limit and the jumps are
    eased or explained. Over 50 ms they stay under scheme B's checks.
    Built 2026-12-15. Over 40 soak runs (36 of 30 s on the 3 layouts,
    and the 4 long ones of `soak_test.luau`) bodies moved more than
    0.25 m in a tick 61 times, up to 0.81 m, and not only in whirls: on a
    leash wound on a solid the stretch cap asked for up to 0.8 m a tick,
    the solid pushed the body back, and it shook (a dog 0.4 to 0.5 m a
    tick for 7 ticks in a yank, 0.58 m while her human waited). The cap
    now moves a body at most `SimWorld.CAP_STEP` (0.2 m) a tick while
    the leash touches a solid, and a whirling dog the same, one budget
    for both of the dog's moves; the rest waits for the next tick. At
    0.12 m, or limited everywhere, the leash ran past its cap longer than
    the soak allows and dogs were pulled back after whirls (the leash
    matrix). Now no body moves past 0.23 m a tick outside a whirl or a
    fling. A whirling human still reaches 0.51 m and a flung one 0.35 m:
    the orbit or the fling carries her while the cap pulls her toward
    the dog, and limiting her breaks the leash's promises. The soak
    promises "no pops": `Soak.TICK_MOVE` (0.25 m) for every body, and
    `Soak.WHIRL_TICK_MOVE` (0.55 m) for a whirling or flung human. The
    terrace_snag golden moved (its dog yanked 1.501 m, now 1.499 m) and is
    blessed.
    The Fetch race stays as Santtu approved it (8 seeds: the player wins
    6, the bots at 84% of her points); the race test now sums six seeds
    (at least 4 wins, the best bots at 76% of her points: 80% now, 67% at
    PR 41's too-easy tuning), as one round goes either way when the
    physics changes.
    Eased 2026-12-16: Tag seed 8793 still popped a whirling human 0.697 m
    in a tick. Her leash was wound on a bench and the cap, unlimited while
    she whirls, swung her round it. While a whirl's leash is held by a
    solid or another leash, the cap now moves her at most
    `SimWorld.WHIRL_HELD_STEP` (0.35 m) a tick. Over 104 runs (84 soak
    runs of 60 s and 20 bots-only Tag rounds) a whirling human now moves
    at most 0.45 m a tick, so `Soak.WHIRL_TICK_MOVE` drops from 0.55 to
    0.5, and no new breach appeared (Tag 0 of 20 runs, was 1; Tangle 0
    of 20). The soak's one other breach, street seed 8 (a leash past its
    cap while a whirl cools down), is on main too.
    Fixed 2026-12-16: after that whirl the leash was wound about four
    times round a 10 cm bollard. The dog ran off at about 0.2 m a tick
    and the cap, limited to 0.2 m a tick while the leash is held, pulled
    her back no faster, so the leash stayed a metre past its cap. Now when
    the step limit cuts the cap's pull on a dog short, she also loses the
    part of her speed that runs against the leash, as a pinned dog already
    stopped. All 84 soak runs of 60 s and 20 bots-only rounds each of Tag,
    Tangle and Fetch are clean, and the goldens did not move. The Fetch
    race shuffled (4 wins of its six seeds to 3, 7 of twelve both before
    and after, the bots at 93% of her points), so its test now sums
    twelve seeds and asks for at least 6 wins.
31. **Scheme A's snapshot within 50 KB/s at four pairs.** From decision 14.
    Built 2026-12-15: snapshots send the world in a network form
    (`SimWorld.state(w, true)`, `src/sim/rope_wire.luau`): each leash
    point as a 16-bit offset from its dog and a 16-bit step, touch and
    grounded only where set, doubles as single floats. Dogs, humans and
    rounds stay exact. 1194, 2401 and 4894 bytes at 2, 4 and 8 pairs:
    23.3, 46.9 and 95.6 KB/s, down from 40, 81 and 164. A client's own
    dog is corrected by at most 0.06 mm when its guesses come true. Tests:
    the bots' rounds keep every snapshot under 2560 bytes, the network
    form is at most 600 bytes a pair and rounds only the leash. Studio
    (2026-12-15, three bots and a player): 20 snapshots a second of 2401
    bytes, 46.9 KB/s, no errors. Eight pairs still need 96 KB/s; not
    planned until rounds hold more than four.
33. **Bots use the poles.** Santtu's note on PR 41: players whirl round
    the lampposts to fling themselves across the plaça, and bots never do.
    Done when a bot sometimes whirls round a pole on its way to a far
    treasure or away from whoever is it, and a scenario shows bots
    whirling and flinging in a round without breaking the sim's promises.
    Whirling will make bots quicker, so the Fetch tuning of item 23 (a
    close race Santtu came second in on PR 41, "good and fair") must be
    redone with it: `bots_test.luau`'s close-race test will show which way.
    Built 2026-12-15 for Fetch frenzy (`src/sim/bot_whirl.luau`). A
    scripted whirl moves a human 5.5 to 7.9 m in about 2 s, against 0.62
    m/s walking, after 4 to 5.5 s of lapping and arming, and only with a
    pole near. So a bot weighs a whirl when its treasure lies 8 m or more
    from where its human is headed and a pole is within 5 m: half the time
    it laps the pole 1.5 turns, strains away from it until the whirl arms,
    and gives up after 7 s; then it waits 6 s before weighing another. The
    bots know the plaça's poles (`PartyHost.poles`) and see whether a human
    whirls (`FetchHost.Where.whirling`). In a bots-only round they fling
    24 times (6 by accident without whirling); `bots_test.luau` asks for
    15 with the sim's promises kept. The sharp player whirls too: over six
    seeds she averaged 44.5 points with whirls against 38.3 without. The
    item 23 tuning still makes a close race (she wins all six, the best
    bot within 80 to 89% on five), so it stands; the test now sums four
    seeds. Tag built 2026-12-16: a bot that is not it, with it within
    8 m but beyond the 5 m where it runs, may whirl round a pole within
    5 m on the same terms as in Fetch (half the time, then 6 s before
    weighing another). The whirl ends when it closes inside 5 m, the bot
    becomes it, or the round ends. Over four bots-only rounds (seeds
    4242, 7, 99 and 1) it gave 38 flings and 33 tags, against 5 and 36
    without; 12 m gave 47 and 29, too few tags. `bots_test.luau` asks
    for 6 flings in its Tag round (13 now), and `bot_whirl_test.luau`
    covers starting and stopping a whirl.
34. **Bot difficulty levels.** Santtu, PR 41: "there could be different
    levels of difficulty". Item 23's tuning is the middle level. Done when
    a server can run easier and harder bots (the handicaps of item 23 as
    the knob), each level is measured against the sharp player the way
    item 23 was, and how a level is chosen is decided with Santtu.
    Built 2026-12-15. `BotBrain.LEVELS`: Easy (PR 41's too-easy Fetch
    tuning, 1.5 to 3.5 s at heel and the best of 3 treasures, and slower
    and wider of the mark: decisions every 0.3 to 0.6 s, aim off up to
    0.5 rad), Normal (the module's own values, as approved on PR 41) and
    Hard (0.2 to 0.8 s at heel, always the best treasure, decisions every
    0.15 to 0.3 s, aim off up to 0.25 rad). Against the sharp player over
    8 Fetch rounds: Easy, she wins 7 and the best bots reach 67% of her
    points; Normal 6 and 84%; Hard 4 and 109%. Chosen (Santtu,
    2026-12-15): the level adapts. After each round people and bots
    played, the bots step up a level if a person scored most, down if a
    bot did, and stay on a tie; a server starts at Normal. Configs'
    `BotLevel` ("easy", "normal", "hard") pins it, "auto" frees it. The
    server prints "bots: <level> from the next round" on each change.
    The level is one for the server and carries across Tag and Fetch.
    First playtest (2026-12-16, fun 5, Hard fair) failed the step
    checks: the round after a Fetch win is Tag, and nothing on screen
    said the level had moved. The scoreboard now ends with "Bots next
    round: Hard, a step up" (or down, or just the level) whenever bots
    played.
    Tag is not measured per level: the levels change its bots' thinking
    and aim only.
35. **Tangle in the rotation.** Item 20's round, playable. Done when a
    server rotates Fetch frenzy, Tag and Tangle, bots knot their leashes,
    the plaça shows the splash ring and the crossing count, and three
    people (or one and bots) find a knot forming without planning it.
    Built 2026-12-16. `src/sim/tangle_host.luau` runs it by player id;
    `PartyHost` plays Fetch frenzy, then Tag and Tangle once two pairs
    play, then Fetch frenzy again. Only scheme A's server sees whose
    leashes cross, so scheme B skips Tangle. Net's `Round` attribute
    takes "Tangle"; Configs' `TangleRoundSeconds` sets its length; Net's
    `NextRound` names the next round on every scoreboard. A bot runs its
    dog 1.5 m past the middle of the nearest leash it has not crossed,
    tries another after 6 s, and plants once it has crossed 1 (Easy), 2
    (Normal) or 3 (Hard). Four bots over three seeds held about 1.8
    crossings on the plaça on average, against 0.08 when nobody aims for
    them. Crossings score both leashes, so the levels hardly change a
    bot's points (Easy 2252, Hard 2300 over eight mixed rounds); bots do
    not aim for the splash ring yet. The knots showed a rope bug Tag had
    too (a rope point pushed by another leash into the fountain or a
    bench, 1 bots-only round in 10): crossed leashes are now pushed back
    out of solids after leash on leash runs (`RopeSim.settle`). And a
    planted dog's knot that let go at once snapped her human 0.33 m in a
    tick: the stretch cap now moves a crossed leash's ends at most
    `CAP_STEP` a tick, as it did only for a leash on a solid. Humans
    still walk the usual loop, not a tighter one round the fountain.
36. **Millie and your human (decision 15).** The follow-up PR 53 named.
    Done when every dog reads as Millie and every human as the series'
    default him (`docs/SERIES.md`), and pairs are told apart by collar
    and leash. Built 2026-12-16 in `src/client/pair_view.luau`: Millie is
    black with a darker belly, ears set high with the tips folded forward,
    a grey-brown face, light grey muzzle and beard, a silver grizzled
    crown, round eyes with catchlights, a white blaze, long legs with
    white toes and her collar, wider than her body so it shows from above,
    with a yellow tag. The human has short brown hair, a blue shirt, slate
    trousers, off-white sneakers and a navy reel in the leash hand. The
    coat picker now picks the collar ("Collar: Red", C to cycle): Red
    (hers, the default), Saffron, Turquoise, Leaf and Cream free, Magenta
    and Midnight on the pass, and the Friend collar for referrals; the
    leash takes the collar's color. Everyone else's pair gets a seat color
    from the free ones this player has not picked. A pick is still seen by
    its player only, as coats were. Bots are Millie too; PoLR 1's other
    dogs for bots wait on Santtu. The code keeps the "coat" names
    (`Coats`, the `FriendCoat` attribute) so saved rewards stay valid.
37. **Sound.** The game had none. Done when every bark, point, tag, knot,
    splash, round start and scoreboard is heard, from Roblox's licensed
    library only (Santtu, 2026-12-16: "go with licensed library for now").
    Built 2026-12-16 in `src/client/sounds.luau` on the audio API: a
    sound with a place plays from there and is heard from the camera, so a
    bark across the plaça is quieter than your own; whistle and scoreboard
    sting play flat. Barks are a pitched-up Pro Sound Effects coyote bark
    standing in for Millie's own, which Santtu may record; every sound is
    one row of `Sounds.LIBRARY`, so the swap is one line (and an upload,
    which needs Santtu's yes). Checked in Studio: all nine clips load, each
    fires in play and none is cut short.
38. **Square football's ball.** The round's biggest piece
    (`docs/rounds/square-football.md`): one big soft ball in the sim.
    Done when dogs push it, a leash sweeps it, a standing human stops it,
    a flung human knocks it across the square, it rolls, stops and bounces
    off walls and props, a bark near it kicks it, and it keeps the soak's
    sanity through bots' play. Built 2026-12-16 in `src/sim/ball_sim.luau`:
    1.2 m across, 0.6 of a dog's weight, rolling about 4 m from 5 m/s and
    capped at 9 m/s. It moves only itself: bodies and leashes are far
    heavier or held, so nothing feels it push back, and it steps after
    the world with solids last, so it never ends a tick inside one. A
    running dog sends it off at about 4.5 m/s, a hard fling at 9; a bark
    within 0.8 m of its edge adds 3 m/s along her facing, once a second.
    Its state is 21 bytes for the snapshot. Nothing in the game uses it
    yet: the round (teams, goals, kick-off, score, rotation, bots, the
    view) is the next PR.
39. **The neighborhood, the title, the menu and goals.** Santtu,
    2026-12-20: "really start building and polishing the visuals ... the
    menus, cutscenes, animations, goals". Built 2026-12-20:
    - **The city** (`src/client/city/`, pure Luau, held to the sim's
      purity rule): the plaça's solids dressed again (panot paving with
      grout lines, darker border and diagonal paths, a mosaic ring round
      the fountain, a fountain with water, coping, a column and a jet,
      modernista three-lantern lampposts, pilona bollards, plane trees in
      iron grates, wooden benches with mosaic ends, a paperera, geraniums
      on the wall's pilasters), the Eixample round it (one-way streets
      with parking strips, chamfered blocks and sidewalks with granite
      kerbs, zebra crossings, manholes, parked toy cars and scooters,
      street trees and lamps, a newspaper kiosk and a flower stall),
      buildings with shops, striped awnings, painted signs, fruit crates,
      green persianes, iron balconies, laundry and roof terraces, plain
      massing out to about 130 m, and a hazy ridge to the north. 3,653
      parts, 2,547 casting shadows. Shop signs, all made up: FORN
      (bakery), FRUITES (fruit), GELATS (ice cream), LLIBRES (books),
      FERRETERIA (hardware), PERRUQUERIA CANINA (dog groomer), FLORS
      (flowers), ORXATA (tiger nut milk), PAPERERIA (stationery),
      BICICLETES (bikes), DIARIS (newspapers).
    - **Checked by tests, not by eye** (`tests/client/city_test.luau`):
      inside the wall nothing below 2.3 m stands where the sim has no
      solid, or more than 0.4 m above one, so the leash never seems to
      pass through a thing; from every camera position and zoom the
      camera can take, no building or street thing hides any point a pair
      can stand on (it moved the block south of the plaça down to one
      floor of shops); the city is seeded and the same every run; every
      color is in the palette; at most 4,200 parts and 3,200 shadow
      casters. Each check has a planted case it must catch. Found on the
      way: `tests/run.luau` counted a test file that failed to load as
      passing; it now fails.
    - **A headless renderer** (`lune run tools/render`, docs/TOOLING.md)
      draws the city through the game's camera to a PNG with shadows, so
      an agent can see the look without Studio. It showed that Roblox's
      Ball parts are always round: the city's ellipsoids (canopies, the
      ridge) are blocks with a sphere SpecialMesh.
    - **Life** (`src/client/ambient.luau`): nine pigeons peck and walk on
      open paving and fly off when a dog comes within 2.6 m
      (`src/client/city/pigeons.luau`, tested: never under a dog, never
      in a solid or outside the wall); laundry and pennants sway, the
      fountain's jet bobs, and a tree canopy fades while it hides this
      player's pair. Afternoon light: clock 14.5, navy-tinted ambient,
      haze, a warm grade, light bloom and clouds.
    - **The title** (`src/client/intro.luau`): the LEASH FIESTA wordmark
      (docs/SERIES.md: LEASH in its red, PARTY in the ink, cream rims,
      brown drop, a slight upward tilt) and "Your human is on the phone.
      The leash is yours." over a 6.5 s flyover from the rooftops that
      lands on the play camera exactly. The dog answers the stick from the
      first frame and any press skips home in 0.7 s, so item 24's join to
      control is unchanged. Tested: the flyover lands exactly and never
      enters or looks through a building.
    - **Between rounds**: the camera turns round the winner for 3.2 s with
      confetti and "Good dog!" (tested to stay clear of every building
      wherever the winner stands), then a new scoreboard pops in with
      medals for the top three and this player's row picked out. In its
      last 3 s a countdown under the next round's name, then a card with
      the round's name, its goal and three two-word chips, stamped GO.
    - **The menu** (top bar, or M, or Select): Play, How to play, Goals,
      Settings (sound on, quiet or off; camera normal, close or far; the
      controls hint; watch the title again) and About.
    - **Goals** (`src/sim/goals.luau`): ten for a session, from "Sniff
      out a treasure" to "Send the pigeons flying" and "Win a round", a
      chip with the count and a toast when one is done. Not saved between
      sessions yet.
    Not checked: anything in Studio. Roblox's documentation could not be
    reached from the session that built this, so these API facts wait for
    Santtu's Studio session: a sphere SpecialMesh fills a block's size as
    an ellipsoid; `Clouds` can be made under Terrain at run time;
    `BulkMoveTo` with `FireCFrameChanged`; `LocalTransparencyModifier` on
    plain parts. The perf soak (item 26) must run again: the scene grew
    from 122 parts to about 3,700, and its budget is draw calls.
40. **Square football, the round.** Item 38's next PR. Built 2026-12-21
    while Santtu playtested item 39 (`docs/rounds/square-football.md` has
    the rules as built). `src/sim/football_round.luau` keeps teams, goals,
    the cheer and kick-off, points and the end (four minutes or five
    goals); `src/sim/football_host.luau` runs it by player id and owns the
    ball, stepped after the world, and sends it in the Round message ("B")
    ten times a second. Only scheme A's server steps the plaça, so scheme
    B skips it, as it skips Tangle. `PartyHost` plays it after Tangle;
    Net's `Round` attribute takes "Football" and Configs'
    `FootballRoundSeconds` sets its length. A bark beside the ball kicks
    it.
    - **Humans walk a weaving loop** in this round (`FootballRound.PITCH`,
      `SimWorld.walk`): the usual loop with a detour across each goal
      mouth and along each side wall. The server and each client switch
      on their own when the round is Square football, so the route never
      travels; a test plays a client over a fake network and shows its
      human predicted to the millimeter, and caught when a client does
      not switch. That test found a crash: a snapshot from the longer
      loop reaching a client still on the short one pointed its human
      past the route's end. `HumanSim.step` now wraps the index.
    - **Bots** (`BotBrain.football`): the dog of a team nearest the ball
      comes round behind it and drives it at the other goal, barking to
      kick when lined up; the rest guard the way from their own goal.
      Over four seeds, four bots scored 1 to 6 goals in a four-minute
      round, and the ball rolled about 350 m. Keeping the leash slack so
      a human walks on stopped play dead: a taut leash is how a dog drags
      her human to the ball. A ball left still 8 s drops back at
      kick-off (5 to 8 times a round with bots), usually from beside a
      wall no leash reached.
    - **On screen** (`src/client/football_view.luau`): the ball with two
      painted bands that roll, carried on between messages the way the
      sim slows it and eased onto each one; team bandanas and shirts;
      "SOL 2 - 1 MAR" in the banner; GOL! and a burst on a goal; the
      goals painted on the north and south walls in their team's color,
      with the goal boxes, halfway line and kick-off spot on the paving
      (tested against the round's numbers). Two goals join the list:
      "Score a goal in Square football" and "Win a Square football match".
    Not checked: anything in Studio, and how the ball feels at 200 ms (the
    round doc's networking risk). The ball's message rate is the Round
    message's; if it feels late, it gets its own.
41. **The loop, the round.** Item 40's next PR, built 2026-12-21
    (`docs/rounds/the-loop.md` has the rules as built). Every human walks
    the plaça's loop the same way round (`LoopRound.COURSE`, by
    `SimWorld.walk` as in item 40); each pair races three laps from where
    it stands, measured along the loop. `src/sim/loop_round.luau` keeps
    the meters, places, points and the end (four minutes, or 30 s after
    the winner); `src/sim/loop_host.luau` runs it by player id and sends
    it in the Round message ("L"). Scheme A only, like Square football.
    `PartyHost` plays it after Square football; Net's `Round` attribute
    takes "Loop" and Configs' `LoopRoundSeconds` sets its length.
    - **A human who answers a pull** (`SimWorld.eager`, `SimWorld.pace`):
      while the race runs, last tick's leash tension along the way he
      walks hurries him, up to 75% faster at half the tension that tries
      his patience. Off (0) everywhere else, so every other round and the
      goldens are untouched; a test checks pace stays 1. Tension is in
      every snapshot, so a client sets eager from the round's phase as
      the server does, and a test shows its human predicted to the
      millimeter, and caught when a client does not. A lap: 27.7 s at
      heel, 21.6 s with a steady pull, 34.8 s pulling hard.
    - **Bots** (`BotBrain.loop`): steer every tick to a point down the
      course 5.9 m (easy), 6.15 m or 6.4 m (hard) ahead of their human,
      and come back while he stops to talk about the pulling. Four
      bots finish in about 68 s, 23 s a lap.
    - **On screen** (`src/client/loop_view.luau`): white chevrons on the
      paving round the course; "Lap 2/3   1st of 4" in the banner; a
      "1ST!" stamp for your finish and "<NAME> IS IN" for the winner's;
      the place over a finishing dog. The round card ("THE LOOP", coral)
      and How to play list it, and a goal joins the list: "Win a race in
      The loop".
    Not built: the bark ("Come on!"), which needs the bark in each
    client's sim; snagging rivals, which waits on leash-on-leash (6b).
    Not checked: anything in Studio.
42. **Pica paret, a sixth round.** Item 41's next PR, built 2026-12-21:
    Santtu picked a sixth round over finishing The loop or release work.
    Un, dos, tres, pica paret (One, two, three, touch the wall), the
    Catalan red light, green light; `docs/rounds/pica-paret.md` has the
    rules as built. `src/sim/wall_round.luau` keeps la iaia's count and
    look, catches, touches, points and the end (three minutes);
    `src/sim/wall_host.luau` watches each pair in the world, turns a
    caught human back and sends the round as the Round message ("P").
    Scheme A only. `PartyHost` plays it after The loop; Net's `Round`
    attribute takes "Wall" and Configs' `WallRoundSeconds` sets its
    length. In this round a bark stands your own human for 3.2 s.
    - **A lane each** (`SimWorld.lanes`): like `SimWorld.walk`, applied on
      server and client alike, but pair i walks lane i. Eight lanes,
      tested a meter clear of every solid.
    - **Bots** (`src/sim/bot_walks.luau`, The loop's bot moved there too:
      `bot_brain.luau` was near 800 lines): walk in, bark just before
      she turns by level, stand still, walk back out on the wall side.
      The first bot game found two rules worth having: a human who turns
      at the start line, or whose time turned back ends, while she looks
      is not judged until her next look (he was caught the instant he set
      off); and a bark cooldown long enough to matter left bots unable to
      bark, so it is 1 s, and barking early is its own penalty.
    - **On screen** (`src/client/wall_view.luau`): la iaia (cardigan,
      shawl, silver bun, glasses, cane) turning round as she calls; her
      words in a bubble, carried on between messages; dashed start and
      wall lines on every lane; "CAUGHT! BACK YOU GO" and "PICA!"; the
      banner says "SHE'S LOOKING! Freeze!". A round card, How to play
      (rows made shorter again to fit six) and a goal, "Touch the wall in
      Pica paret".
    Not checked: anything in Studio, la iaia's figure included (the
    renderer draws the city only).
43. **Tió de Nadal, a seventh round.** Built 2026-12-21, after Santtu
    merged items 39 to 42 to main to playtest there. The Catalan
    Christmas log; `docs/rounds/tio-de-nadal.md` has the rules as built.
    `src/sim/tio_round.luau` keeps the verse, the barks that count, the
    presents he drops, who carries what and the points (three minutes);
    `src/sim/tio_host.luau` reads each pair from the world, pushes
    presents clear of solids and sends the round as the Round message
    ("N"). Scheme A only. `PartyHost` plays it after Pica paret; Net's
    `Round` attribute takes "Tio" and Configs' `TioRoundSeconds` sets its
    length.
    - **Family-friendly:** dogs sing to him and he brings presents. The
      song's lines are our own; no stick, nothing scatological.
    - **Bots** (`BotWalks.tio`): carry home, else chase a present within
      7 m, else sing at him. Four bots: about 90 presents, 140 points.
    - **On screen** (`src/client/tio_view.luau`): the tió (log, painted
      face, red barretina, blanket, stick legs); his song a line at a
      time with the presents due; gift boxes and torró on the ground and
      on a carrying dog's back; "A PRESENT! +3" and "TORRÓ! +1" stamps.
      A round card, How to play (rows shorter again to fit seven) and a
      goal, "Give your human a tió present".
    Not checked: anything in Studio, the tió's figure included.
44. **Christmas in the plaça.** Built 2026-12-21 while Santtu was away:
    `src/client/city/festive.luau` puts the lights up from 1 December to
    Reis (6 January), by the client's date; Net's `Festive` attribute
    (true or false), when set, overrides it. Strings of warm bulbs from
    the plaça's four lamps up to a gold star 6.8 m over the fountain (a
    PointLight in its core), a wreath with a red bow on each lamp above
    head height, a decorated tree on the plaça's north sidewalk in line
    with the fountain (the camera looks straight at it), a gold star
    under every street lamp's head and bulbs strung between the street
    lamps along each road. 251 pieces, most of them Neon, which casts no
    shadow; the city stays under its 4,200-piece budget. The city tests
    now run with the lights up: everything over the plaça's paving hangs
    above 2.3 m, and the camera still sees the pair everywhere.
    `lune run tools/render --festive` draws it.
    Not checked: anything in Studio, the PointLight's glow at the
    afternoon clock included.
45. **Goals kept between visits, and collars for them.** Built 2026-12-21
    while Santtu was away. A goal finished stays finished: the client
    tells the server over Net's new `GoalDone` remote, and
    `src/server/goal_store.luau` keeps the ids in the `Goals1` data store
    under `user_<id>` (inside Roblox, like the Friend coat's `CoPlay1`),
    then shows them as the player's `Goals` attribute, which the client
    restores quietly on joining. Goals only earn cosmetics, so the
    client's word is taken, but only known ids, once each, at most 64.
    Finished goals earn collars (`Goals.REWARDS`): Terracotta at 4, Sea at
    8, Gold at 12, added to the C picker the moment they are earned, with
    a "NEW COLLAR" toast. The menu's Goals page counts every visit, says
    how many more the next collar needs, and its cells are shorter so
    more goals fit. Studio without API access keeps a record for the
    session only.
    Not checked: anything in Studio; a real save across two visits needs
    the game published (Santtu's yes) or Studio's API access turned on.
46. **A vote for the next round.** Built 2026-12-21 while Santtu was
    away. On every scoreboard with two pairs or more, two buttons under
    the board: the round the rotation plays next, and one other the plaça
    can play now (not the one just played), picked at random. Each person
    has one vote and may change it (tap, or 1 and 2 on a keyboard, the
    D-pad on a gamepad); bots do not vote; the rotation's round wins a
    tie, so a scoreboard nobody votes on goes on exactly as before. The
    rules are `src/sim/round_vote.luau`; the server takes votes over Net's
    new `Vote` remote and shows the vote as Net's `Vote` attribute
    ("Tag,Tio,1,0"), next to `NextRound`, which now names the vote's pick.
    A locked round holds no vote. That left `party_host.luau` at the
    800-line limit, so the two networking schemes moved out to
    `src/sim/party_schemes.luau` (634 and 191 lines), nothing else changed.
    Not checked: anything in Studio, the buttons' fit on a phone included.
47. **The loop's "Come on!".** Built 2026-12-21 while Santtu was away;
    item 41 left it unbuilt. A bark in The loop hurries your human (40%
    faster for 1.6 s, once every 5 s, while you race). `HumanSim` keeps a
    hurry timer beside its stop timer and sends it in the state (one byte,
    in hundredths, as eight pairs sat a byte under the wire budget), so a
    client's prediction keeps step; the goldens were re-blessed for the
    new byte alone (with it left out every pin held); `LoopRound.hurry`
    keeps the cooldown and `LoopHost.bark` applies it, and the message
    names whose bark worked, which shows "Come on!" over that dog. The
    legend says "E: Come on!" and the round card's third chip is now
    "BARK come on!" (it was the whirl). Bots bark it whenever it would
    work.
    Not checked: anything in Studio.
48. **The player list's leaderboard.** Built 2026-12-21 while Santtu was
    away. Roblox's player list shows two columns for each player: Wins,
    rounds won outright (the one top score among two or more, as the
    scoreboard's "wins!" reads it), kept between visits in the `Stats1`
    data store under `user_<id>` (inside Roblox), and Points, every whole
    point scored this visit. `src/sim/stats.luau` holds the rules,
    `src/server/stats_store.luau` the leaderstats and the record; the
    party keeps the last round's players and scores (`last_result`) for
    it. Bots are not players, so they never show; a bot that wins a round
    takes nobody's win. Studio without API access starts Wins at 0.
    Not checked: anything in Studio.
49. **Dressed for Christmas.** Built 2026-12-21 while Santtu was away, on
    the same days as item 44's lights: Millie wears a red hat with a white
    trim, leaning back to a pompom between her ears, and every human a red
    beanie with a cream cuff and pompom and a green scarf, one end down
    his chest on the side away from the phone. `src/client/winter_wear.luau`
    holds the pieces as plain data (ten parts a pair);
    `tests/client/winter_wear_test.luau` keeps them off her eyes, out of
    her bubble, between her ears, off his face and out of his phone hand.
    Drawn by the headless renderer on stand-in figures built from
    `pair_view`'s numbers to check the look. Bandanas and team shirts
    still show over them. Not checked: anything in Studio.
50. **The launch-day switch and the publishing checklist.** Santtu,
    2026-12-21: "build the launch-day round switch and the publishing
    checklist", for a quiet early access at Christmas. A round that fails
    the playtest goes off instead of holding the launch up: Net's
    `RoundsOff` attribute ("Wall, Tio", any case, commas or spaces) sets
    it for the place, and the `RoundsOff` Configs key changes it live,
    at once (it only changes which round comes next; "" turns all back
    on). A round that is off never comes up in the rotation or the vote;
    Fetch frenzy cannot go off, as it is a lone player's round; a locked
    round plays even if it is off. `PartyHost.ORDER` is the rotation as
    a list now. The server prints the rounds off at start and on every
    Configs change. `tests/scenario/rounds_off_test.luau`. The How to play
    page still lists every round.
    `docs/launch/CHECKLIST.md` is the three days to an early access,
    step by step: decision 7 and the title first, the playtest, the
    merge, a private publish and the phone soak, Configs, the
    questionnaire, the page and going public, then launch week (pulling a
    round, rolling back a version). The launch kit's description now
    lists all seven rounds. Not done: an icon (none drafted).
51. **The game icon.** Santtu, 2026-12-21: "yes draft the icon". Two
    512 by 512 drafts in `docs/launch/`: `icon.png` and, until Reis,
    `icon-christmas.png`. `tools/icon.luau` draws the scene with the
    headless renderer from the game's own figures (redrawn 2026-12-22):
    Millie with the sun on her face, her leash up to your human, Tofu on
    the fountain's rim and the plaça behind. `tools/icon_wordmark.py` sets LEASH FIESTA over
    it in Bricolage Grotesque (OFL, fetched, not in the repo). Checked by
    eye at 512, 150, 100 and 50 px. Open: the series line is left off at
    icon size (docs/SERIES.md asks for it near the title). Both were taken
    again in Studio on 2026-12-27, closer to Millie, to match the
    thumbnails.
52. **How to play and Goals follow the rounds that are on.** Item 50's
    gap, closed 2026-12-21: the server publishes the rounds it plays as
    Net's `RoundsOn` ("Fetch,Tag,..."; a locked round alone; Tangle and
    after only in scheme A), from `PartyHost.on_list`, ten times a second
    with the round message, so a Configs change shows within a round.
    How to play lists only those. On the Goals page a goal only a round
    that is off can finish (`Goals.ROUND`: Tag's two, Tangle's, Square
    football's two, The loop's, Pica paret's and the tió's) shows dimmed
    with "(round off)"; done goals stay lit. The collars' thresholds are
    unchanged, so with more than three of those goals off the Gold collar
    is out of reach until the rounds come back.
53. **The away autopilot.** Built 2026-12-21 while Santtu was away, for
    launch: Roblox servers fill with players who walk off, and an idle
    dog leaves a Square football team or a Tag round a dog short. Off
    unless the `AwaySeconds` Configs key, or Net's attribute of the same
    name for a place or a Studio test, sets it (20 to 900 s; 0 off,
    applied at once): a person whose own inputs have been idle or missing
    that long has their dog walked by an easy bot brain until their first
    stick or button, which hands the leash straight back. Scheme A only.
    The server steps their pair with its own input (`NetServer.steer`)
    while still taking and acknowledging theirs, so their seat, numbering
    and prediction carry on; the client shows "A bot is walking your dog.
    Move to take the leash back." from the player's `Away` attribute. The
    pilot's brains live apart from the bots' (`PartyHost.pilots`), so bot
    levels never count an away person as a bot, and a round anyone spent
    away is named in `last_result.away`: they get no Points or Win for it,
    and if they had the top score nobody wins it (`Stats.awards`).
    `tests/scenario/away_test.luau`. Not checked: anything in Studio,
    including how the away player's own screen looks while the server
    steers (their client predicts idle and is corrected every snapshot).
    `party_host.luau` is at 775 lines: split it before it grows again.
54. **The whole game, headless.** Built 2026-12-21 while Santtu was
    away: until now nothing ran the client or server scripts outside
    Studio (`check_syntax` only compiles them), so every client feature
    since item 39 was untested in play. `tests/lib/fake_roblox.luau` (with
    `fake_roblox_types.luau`) is a fake Roblox for Lune: Roblox's value
    types with real math where the client leans on it (CFrame, lookAt,
    Euler angles, colors), Instances that keep their properties, children,
    attributes and signals, the services the scripts use (in-memory data
    stores, an optional Configs snapshot, tweens that land at once), and a
    loader that runs `src/` files as shipped, `require(Sim:WaitForChild(..))`
    included. A method the fake lacks fails loudly. `Fake.game` runs
    `main.server.luau` and `main.client.luau` in one place, wired through
    the remotes, on a fixed summer day so every run plays the same;
    `Fake.run` steps frames, `Fake.key` presses keys.
    `tests/scenario/client_game_test.luau` (18 tests, about 2.5 minutes):
    a first visit (title, four pairs, the banner, the leaderboard, no
    warnings); W runs this player's dog; each of the seven rounds plays on
    the client with bots; a round ends with a vote and a key's vote
    reaches the server and turns the next round; Configs' RoundsOff leaves
    How to play; the hats and scarves only when festive; the away
    autopilot and its line; a bark in Fetch frenzy finishing a goal that
    is sent and saved; a goal restored next visit; the
    phone's touch buttons; and a whole rotation of seven rounds with one
    round's set in the plaça at a time. Checked that it catches bugs: a
    broken `TioView.update` and a menu that ignored RoundsOff each failed
    it. Nothing renders, nothing lays out and Roblox's physics does not
    run, so looks, layout and feel still need Studio.
55. **The screens, seen and checked without Studio.** Built 2026-12-21
    while Santtu was away, on `claude/screens-checked`. The headless game
    (item 54) now holds the scripts to Roblox's real API
    (`tests/lib/roblox_api.luau`, written by `tools/roblox_api.py` from
    the public typings): a misspelled property, a wrong type, a missing
    enum item or a NaN fails a test. `src/` had none of these.
    `tests/lib/fake_gui.luau` lays the interface out on five screens (a
    computer, a Galaxy A06, two iPhones, a tablet),
    `tests/scenario/client_screens_test.luau` looks it over
    (`tests/lib/gui_check.luau`) and `lune run tools/photo` draws what the
    client shows (docs/TOOLING.md). Found and fixed:
    - The title's tagline faded but its outline did not: a navy smear
      stayed over every round, the scoreboard and the round cards.
    - The title lay over the round's banner, with speech bubbles on the
      wordmark. The round's signs, name tags and touch buttons now wait
      for it.
    - On phones the menu shrank to about half: buttons 23 px tall, goals
      in 7 px words. Held sideways, every page now lays out wide at full
      size, and so does the scoreboard with its vote (it hides the banner,
      the goals chip and the touch buttons, and skips the countdown strip:
      the board says "Next: Tag in 3" itself). The invite is a strip along
      the bottom there.
    - On a notched phone the parked goal toast showed a sliver at the
      right edge. It now slides in on the left, under the goals chip,
      where Roblox's leaderboard on computers does not cover it.
    - The menu's dim stopped in a hard line under the top bar.
    - Speech bubbles and name tags kept their computer size on phones, and
      "Hm?" filled its bubble at 40 px. Speech stops at 26 px and both
      shrink with the screen.
    - A player's first round never showed its card. It does now, as the
      flyover lands.
    Text widths are Montserrat's, near Roblox's Gotham but not checked
    against it; the top bar and notch margins are as published or as
    measured on the A06. Looks, tween timing and particles still need
    Studio, and the phone check (item 26) still needs a phone.
    `lune run tests/run --jobs=4` runs the suite on four processes; CI
    does.
56. **Real people together, and Millie herself.** Built 2026-12-21, on
    `claude/people-and-millie`. `tests/lib/fake_party.luau` runs the
    server as shipped and a machine for every guest, each with a screen,
    frame rate, ping and jitter; until now every headless test had one
    person and bots. `tests/scenario/people_test.luau` (6 tests): two
    unlike machines agree on where everyone is; joining mid-round and
    leaving; a full plaça of eight; a ninth person; a two-second stall;
    one scoreboard and one vote on both screens. Found and fixed:
    - A ninth person got no dog and no word why, and never got a seat even
      after someone left. They now wait in line (`PartyHost.leave` seats
      whoever waited longest) and read "The square is full. You play when
      someone leaves."
    - Eight people cost each of them 97 to 100 KB/s. Past four pairs
      snapshots go out less often (`NetServer.snapshot_every`; 10 a second
      at eight), so it stays at about 49. A player's own dog moves as
      before; other dogs' sharpest turns catch up faster (13.6 m/s at most
      in place of 8.8, for a dog on a 250 ms ping).
    - The fountain's water lay level with the block under it and
      flickered. `lune run tools/film` showed it: the same camera as
      tools/photo, as a video, with two screens side by side if asked.
    Millie (`src/client/millie.luau`) is redrawn in blocks after Path of
    Leash Resistance 2's character sheet (Santtu, 2026-12-22): lean and
    long-legged, her neck up and the collar showing, a grey face down a
    long muzzle to a sandy beard, amber eyes, one ear tip forward and one
    out, a tail carried high. She looks about when she stands, and turns
    round when she doubles back, where she used to flip in one frame. A rounded
    version with tufts of fur was tried and dropped: Santtu prefers
    blocks, and the tufts read as anything but fur. The human is unchanged.
    She is 39 parts, up from 28, still no uploaded assets.
    Tofu the cat (`src/client/city/tofu.luau`) has got out again, as in
    the first game: she watches from a wall, darts perch to perch when a dog
    comes near and, pressed along, gets home to her basket on the north wall
    and naps 40 s. Each client has its own Tofu; the sim never sees her.
    A 16th goal, "Herd Tofu the cat home", goes to the dog that sent her
    on the last leg.
    Bots give way at a taut leash (`src/sim/bot_free.luau`): a bot who pulls
    0.9 s and gets nowhere steps back along it for 0.7 s, so her human walks
    on. Stuck time over 3 seeds of 90 s fell from 3.1% to 0.3% in Square
    football, 0.9% to 0.0% in Tag and 0.3% to 0.0% in Tangle; tags over 4
    seeds of 75 s rose from 13 to 21, so bots play Tag a little harder.
    The play camera starts 20% closer on a phone (Santtu picked it from
    pictures, 2026-12-22; `lune run tools/photo --zoom=` makes them): Millie
    was about 25 px tall. Two fingers put down together pinch to zoom; a
    thumb on the stick and one on a button never do. The menu's Camera
    setting still offers Normal, Close and Far, from the phone's own normal.
    A phone's round now sits in the top bar (`src/client/phone_bar.luau`):
    the time, what to do and your points between Menu and the collar, which
    is its color alone. The big banner comes up for 2.2 s when its color
    changes (a new round, your turn at being it, la iaia looking), and the
    goals chip is gone from phones; the menu has the count.
    Untried on a real phone.
    The video of 2026-12-26 shows her as she is now (item 29). Still open:
    the thumbnails (item 59), and the parts' cost on a phone, which needs
    the soak (item 26).
57. **Nine dogs.** Built 2026-12-22, at Santtu's ask (decision 16):
    `src/client/breeds.luau` has Pipa, Mochi, Bruna, Tito, Perla and Duna
    from PoLR 1 and Pep the corgi and Lola the bichon from PoLR 2's sheet, 31 to 43 parts
    each and no uploaded assets. Looks alone: the sim knows one dog. Goals earn
    them (`Goals.REWARDS`: something for every goal from the 2nd to the
    12th, collars included). The menu's Dogs page (`dogs_page.luau`,
    `dog_portrait.luau`) shows each in a ViewportFrame. The client asks over
    Net's `PickDog`; the server checks the goals, sets the player's `Dog`
    attribute for everyone to see, and saves the pick beside the goals when
    they leave. Net's `EveryDog` attribute opens all of them in Studio only.
    The leash is now drawn to each dog's own collar; the sim's clip has not
    moved. The
    four bots walk the other dogs of PoLR 2's lineup (`bot_roster.luau`):
    Pep the corgi, Pipa, Lola the bichon and Duna.
    `lune run tools/photo --goals=6 --dog=Bruna` photographs them.
    Santtu kept all nine; PoLR 2 has taken the names Pep and Lola too.
    Each has a character (`src/client/dog_character.luau`): the shared bark
    at a pitch of its own, a word of its own in the bubble, and a habit
    after 2.5 s of standing still, PoLR 1's for its seven (Millie sniffs,
    Pipa stretches, Mochi sits, Bruna lies down, Tito trembles, Perla
    scrabbles, Duna listens); Pep wiggles and Lola tilts her head. On each
    screen alone: the sim never knows.
    Still open: recorded barks, and a look in Studio at the portraits' light.
58. **The first minute.** Built 2026-12-22: `src/client/first_steps.luau`
    shows a new player one line at a time under the round's signs: run,
    plant, bark, then that goals earn dogs. Each goes once it is done, and
    what they do unasked is never asked. In the words of the device in
    hand; a phone also shows a stick working by itself, then a pulsing rim
    round PLANT or BARK (`Controls.point`). It waits for the round card,
    the scores and the menu. Someone with a saved goal sees none of it.
    Watch the onboarding funnel's step 2 (FirstTug) after launch.
    Untried on a real phone.
59. **Launch thumbnails.** Built 2026-12-22: `lune run tools/thumbnails`
    draws three posed scenes from the game's own figures and city (the
    whirl, crossed leashes, all nine dogs), each plain and for Christmas,
    into `docs/launch/`. `tools/lib/staging.luau` poses pairs and leashes
    for them and for the icon. The three old Studio
    captures are gone, at Santtu's word. Since 2026-12-26 the six pictures in
    `docs/launch/` are photographs of the real game in Studio, with your
    human on the ground as he always is.
60. **Lighter pairs.** Built 2026-12-22: a dog and her human (60 to 72
    parts in winter clothes) move in one `BulkMoveTo` a frame, as the city
    already did, not one engine call a part; Tofu too. Parts under 14 cm
    cast no shadow: about 37 of 65 a pair still do. Places are unchanged
    to 0.01 mm over 15 s of play. `tests/client/bulk_move_test.luau` keeps
    it so. What it saves on a phone is unmeasured until the soak (item 26).
61. **Safe saves, and no flicker.** Built 2026-12-22, from a look at what a
    hostile or unlucky client can do to the server before strangers join.
    Inputs, votes and broken messages were already made safe. Changed:
    `src/server/store.luau` holds every data store call, tries a failed one
    twice more (after 1 and 3 s) and has a closing server wait for writes
    under way. A goal the store never took goes with the next goal, on
    leaving or on closing. A dog changes at most once a second
    (`PICK_GAP` in `goal_store.luau`), to the last one asked
    for: each change makes every client build her afresh. Tested in
    `tests/scenario/saves_test.luau`. Goals stay the client's word, as they
    earn looks alone.
62. **The shared rules.** Taken on 2026-12-22 (`RULES.md` and `PLAN.md` in
    `polr-series`, issue 8 there): `AGENTS.md` keeps only what is this
    game's own, and CI refuses a commit that credits a tool.
    Still open, small: Tofu's harness is `#d6408f` and the series' pink is
    `#ed3385`; Millie's collar is `#c8291f` and the series' red `#b82924`.
    Compare them in the game's light before changing either, then redraw the
    icon and thumbnails with them.
63. **No flashing roofs, walls or paving in the flyover.** Reported
    2026-12-25 after the first publish (place 128697640891383): textures
    flashed as the intro camera zoomed in. A coplanar face overlap check
    added to `tests/client/city_test.luau` (with a planted case) caught
    over 1,000 exposed z-fighting pairs across the city: intersecting
    corner and side building bodies and terraces at identical heights (up
    to 60 m2), flush perimeter wall tops and copings (51 m2), sidewalk
    kerbs flush with slabs and overlapping at corners, paving inlays all on
    one plane, adjacent building cornices, lamppost arms, football goal
    joints and festive star bars. Fixed across `src/client/city/`
    (`buildings.luau`, `city.luau`, `placa.luau`, `streets.luau`,
    `street_props.luau` and `festive.luau`) and verified with `tools/render`
    on the intro keyframes. Also stepped chevron arm tips in
    `src/client/loop_view.luau`, separated the crossed football bands in
    `src/client/football_view.luau`, stopped human back hair cleanly under
    the crown in `src/client/pair_view.luau`, and cleared coplanar block
    faces across all nine dogs (`src/client/breeds.luau`, guarded in
    `tests/client/breeds_test.luau`).
64. **Plain-English prompts for kids everywhere.** Santtu, 2026-12-25:
    renamed "Pica paret" / "la iaia" to "Red light, green light" /
    "Grandma" (with "One... two... three... FREEZE!" and "SAFE!" in
    `wall_view.luau`) and "Tió de Nadal" / "torró" / "mató" to "Christmas
    log" / "Treat" across `round_card.luau`, `tag_view.luau`,
    `tio_view.luau`, `main.client.luau`, `goals.luau`, `docs/launch/README.md`
    and `README.md`; updated "GOL!" to "GOAL!" in `football_view.luau` and
    "plaça" to "square" in `invite_card.luau`. Goal ids (`paret`, `tio`)
    are unchanged so saved progress stays valid.
65. **Grandma and Christmas log part shapes.** Found 2026-12-25 while
    auditing client rigs before publishing the next build: Roblox's
    `PartType.Cylinder` uses local X as its length and `PartType.Ball`
    always draws a sphere of `min(X, Y, Z)`. Grandma's cane
    (`wall_view.luau`, `0.05 x 0.86 x 0.05`) and the Christmas log's stick
    legs (`tio_view.luau`, `0.07 x 0.42 x 0.07`) had X and Y swapped, and
    Grandma's hair cap and the log's eyes, cheeks and cap used non-uniform
    Balls. Switched the ellipsoids to blocks with a sphere `SpecialMesh`,
    fixed the Cylinder axes, and added a shape-size check across every
    round's workspace model in `tests/scenario/client_game_test.luau`.
66. **Solid leashes.** Found 2026-12-26 while filming the game in Studio:
    every leash was half see-through and all but vanished against the
    paving. `leash_view.luau` never set a Beam's `Transparency`, which
    Roblox starts at 0.5 (its API dump, 2026-12-26), while the fake Roblox
    and the picture renderer took it for solid, so no test or picture
    showed it. All three fixed, and `tests/client/breeds_test.luau` checks
    that a leash is solid.
67. **Modern lighting in the published game.** Found 2026-12-26 while
    filming: the published build had glaring colors, cream turned yellow
    and no tone mapping. Studio's template places ask for modern lighting,
    a place built by Rojo did not, so it fell back to `Compatibility`,
    Roblox's stand-in for its removed legacy look (its API dump and
    documentation, 2026-12-26). `default.project.json` now asks for it, and
    `tests/client/city_test.luau` checks that it does. In Studio
    it held 60 frames a second at every graphics quality (2026-12-26).
    Still open: sun shadows do not show, and the frame rate on a phone.
68. **What a dog carries stays in her mouth, and treasures look like
    treasures.** Santtu, 2026-12-26: carried things floated a couple of
    feet behind a running dog, and neither the stick nor "the disk" looked
    worth picking up. The Fetch frenzy message said only that a thing was
    carried and where the dog was when it was sent; the view drew it
    there, 0.59 m from her nose at the median even without a network
    delay. The message now names the carrier (in the same byte), and
    `fetch_view.luau` puts the thing in that dog's mouth as drawn, every
    frame. The disk was the mark of a buried treasure: it is now a mound
    with a bone or a ball sticking out that wriggles now and then. Sticks
    have bark, a bend and a twig in leaf, and anything lying in the open
    bobs over a bright disc (`treasures.luau`). Checked by
    `tests/scenario/client_game_test.luau`,
    `tests/client/treasures_test.luau` and `tests/sim/fetch_host_test.luau`.
    Seen in Studio 2026-12-26: at most 0.22 m from a nose over 564 frames
    of carrying, at 58 frames a second. Still open: a look on a phone.
69. **Soft shadows under dogs and humans.** Built 2026-12-26: Roblox draws
    the sun's shadows, but at this scale they are faint smudges (Studio,
    2026-12-26; softer or harder ones and darker ambient light hardly
    helped), so figures seemed to float. `src/client/soft_shadow.luau`
    puts two see-through navy ovals under each, the darker inside the
    wider, sized to each dog's stance. They lie over the rounds' paint and
    stay flat when she squats or her human flies. Four parts more a pair,
    casting no shadow and moved in the pair's one `BulkMoveTo`; no uploaded
    assets. Checked by `tests/client/soft_shadow_test.luau` and looked at
    in `tools/photo`, on a computer's screen and a phone's. Seen in Studio
    2026-12-26, on a computer's screen and a simulated Galaxy A06: the first
    mix (0.7 and 0.55 see-through) showed its rims, so both ovals are
    lighter now, in two even steps. No flicker over the paint, no shine.
    Still open: the frame rate, then a look on a phone.
70. **Soft shadows for the rest.** Built 2026-12-26, so nothing floats next
    to the dogs: the football, Grandma, the Christmas log and Tofu stand on
    item 69's ovals too, two parts each. Tofu's stays on the paving when
    she is up on a perch, as most perches are narrower than it. Checked by
    `tests/client/soft_shadow_test.luau` and looked at close up with the
    headless renderer. Seen in Studio 2026-12-26: under the ball as it
    rolls, under Grandma and the log, and on the paving under Tofu on her
    perch, in her jump and in her dart. Still open: a look on a phone.
71. **A switch for the figures' sun shadows.** Built 2026-12-26: up to 40
    parts of every pair cast a shadow of the sun that hardly shows (item
    67), and with item 69's ovals they may not be needed. The
    `FigureShadows` Configs key, or Net's attribute in Studio, turns them
    off live, pair by pair; unset, nothing changes.
    `tools/studio/shadow_cost.luau` measures both kinds of shadow in Studio
    (docs/TOOLING.md). Checked by `tests/tools/shadow_cost_test.luau` and
    `tests/scenario/client_game_test.luau`. Measured in Studio 2026-12-26
    (Tag, four pairs, a laptop): in the half of the
    run where the graphics quality held still, 60 frames a second as built,
    60 without the figures' sun shadows and 58 without the ovals. The sun
    shadows added about 2 of 109 shadow draw calls; what either costs is
    lost in the noise. The switch works live. Settled 2026-12-26 (Santtu):
    both shadows stay on, so there is no key in Configs. The switch stays,
    for a phone that runs slow or hot. Still open: a look on a phone.
72. **A hand on the leash, clean hats.** Built 2026-12-26, after Santtu saw
    both in the Studio thumbnails. The sim holds the leash at a point 45 cm
    round your human (`HumanSim.hand`), where his arm never went: in bot
    rounds the ball hung a median 54 cm from his arm as he walked and 75 cm
    as he was thrown. Now his left arm reaches round to the leash's side
    and the leash's last points ease up to that hand
    (`src/client/leash_arm.luau`); the sim is untouched and he has no more
    parts. Checked by `tests/client/leash_arm_test.luau`. The pairs' hats
    and scarves and the log's hat are plain now: Roblox's Fabric drew the
    white trims dark gray. Still open: a look on a phone.
73. **A leash drawn as a cord.** Built 2026-12-26, after Santtu saw it stick
    to the lamppost and look serrated in a Studio clip. Roblox turns every
    Beam to the camera by itself, which notched each bend and frayed the
    coils; the leash is now a smooth curve laid with up to 66 round links
    of one size (`src/client/leash_view.luau`), about 0.2 ms a frame for eight
    pairs on a laptop. The lamppost's foot was as wide as a wound leash and
    swallowed it, so it is slimmer. And when a slack leash came off a pole
    the sim reeled it in by up to 0.9 m in one frame: the drawing now takes
    about a quarter of a second. The sim is untouched. Grandma's clothes and
    the log's blanket are plain now too (item 72). Checked by
    `tests/client/leash_view_test.luau`. Still open: a look, and the frame
    rate, on a phone.
74. **A calmer city.** Built 2026-12-26, after Santtu found the pictures too
    busy and the figures hard to tell from the background. Studio showed
    why: Roblox's Pavement drew big brown stones with dark joints over our
    pale paving, Grass speckled every tree, Fabric muddied the awnings, and
    three hundred windows were near black. Paving, trees, flowers, awnings
    and laundry are plain now, the paving a tone darker so white paws show,
    and the glass is a soft blue. Stone walls, wood and iron keep their
    textures. Checked by `tests/client/city_test.luau`, which no longer
    lets those three materials in. Still open: a look on a phone.
75. **Livelier figures.** Built 2026-12-26, after Santtu asked for better
    animations. A thrown human held one fixed tilt and slid; now he tips
    after his own feet, runs to keep up, waves an arm, juggles his phone and
    rocks back upright. She snapped into a plant in one frame; now she digs
    in past it, settles, and throws up dust while she still slides. Her four
    legs swung alike at any speed; now a trot opens into a gallop, and both
    lean into turns. Strides match the ground, shoes stay level, her tail no
    longer jumps as she sets off, and every pose is on screen only: the sim
    is untouched. `src/client/dog_motion.luau`, `human_motion.luau` and
    `spring.luau`, checked by `tests/client/motion_test.luau`. A pair costs
    what it did, about 0.14 ms a frame in Studio. Still open: a look in
    Studio in play and on a phone.
76. **No glare on low graphics quality.** Found 2026-12-26 while checking
    the build with items 73 to 75: on the lower qualities the paving went a
    glaring yellow and the white dogs nearly vanished on it. The final color
    grade pushed the pale colors past full brightness, and nothing there
    softens them. The grade is milder now and the sun a little lower
    (`CityView.light`). In Studio the share of the picture at full
    brightness fell from about 60% to 1% at levels 1, 5 and 10, and from 21% to
    1% at 21. Still open: a look on a phone.
77. **Digging and sniffing you can see.** Built 2026-12-26, after Santtu found
    it hard to tell what a button did. By a mound, a sign over it says which
    button digs and fills as she does; she turns to the mound and digs with
    both front paws, soil flies out behind her, the mound shakes and sinks
    and the treasure rises out of it. A bark puts her nose down at once and
    draws a gold trail to what she smells, under a column of light; too soon
    after the last, she says how many seconds are left. With a treasure in
    her mouth the banner and her human both say where it goes. Every dog's
    dig and sniff shows; the sign and the trail are the player's own. On
    screen only: `src/client/fetch_view.luau`, `dig_view.luau` and
    `scent.luau`, checked by `tests/client/feedback_test.luau`. Still open: a
    look on a phone.
78. **Pigeons that look like pigeons.** Built 2026-12-26: Santtu took them for
    paper money, two flat grey slabs with a ball. They have a neck, a head
    that pecks, a beak, a tail, legs and wings that fold along the body on
    the ground and open to fly, in grey, white and brown
    (`src/client/pigeon_view.luau`). The flock moves in one engine call and
    costs no measurable time in Studio.
79. **Who leads, while you play.** Built 2026-12-26: a list on the left in
    every round, best first, with everyone's points (laps in The loop), yours
    the light row, a gold disc by whoever leads alone and gold on their name
    tag. A phone shows four, always with yours
    (`src/client/standings.luau`).
80. **Sounds that sound like the thing.** Santtu, 2026-12-27: many sounded
    like placeholders and some were annoying. They were: tags, wraps,
    pickups, digs, knots, kicks and menu buttons were one "suction pop" at
    different speeds. Now each event has its own clip: a slap, a zipping
    strap, jaws, paws in soil, a rope, a beach ball, a real splash; points,
    wins and buttons are soft tones; digging scratches; barks take turns
    between four clips. All from Roblox's licensed library.
    Measured in Studio, because an ear was not at hand: the old whistle put
    99% of its energy at 3 to 4 kHz, where ears are most sensitive, and the
    old splash and bark were 20 and 4 times quieter than the rest. Volumes
    now even the clips out as a phone speaker plays them, above 400 Hz.
    In a round, 91 scratches and 20 points in 50 s were nearly all the
    bots': what another pair digs, takes and scores is a third as loud.
    `src/client/sounds.luau`, checked by `tests/client/sounds_test.luau`.
    Santtu listened and passed it, and it is live, 2026-12-27. Still open:
    how it sounds on a phone, and Millie's own bark, which the library cannot
    stand in for well.
81. **Livelier up close, clearer from above.** Built 2026-12-27, on Santtu's
    "keep polishing the graphics and animations". Seen in Studio first: the
    Christmas lights and the pennants hung across the middle of the view,
    and up close your human walked on two stiff pegs. Now whatever is strung
    over the plaça thins out over your pair, and the bulbs there are smaller
    and fewer; his knees bend, he breathes, minds his phone and looks round
    at his dog when she stops him; her ears and tail swing on when she
    stops; the fountain splashes, with rings on the water; dust is puffs,
    not sparkles; pennants hang from a string that sags with them.
    `human_motion.luau`, `dog_motion.luau`, `ambient.luau`, checked by
    `motion_test`, `ambient_test` and `city_test` in `tests/client`. The
    speech bubbles moved to `speech.luau`, unchanged. Drawn only: the sim is
    the same. In Studio it runs as fast as the live build (39, 40 and 35
    frames a second against 40, 40 and 36, on a hot laptop). Santtu
    playtested and passed it, and it is live, 2026-12-27. Still open: a look
    on a phone.
82. **Everyone their own, and a winner who shows it.** Built 2026-12-27, after
    a look at every round in Studio. All the humans were the same man in the
    same blue shirt, so yours was hard to find. Yours is still him; the
    others have seven looks of their own (`src/client/human_look.luau`), and
    every hat takes the color of its leash. The winner's camera circled a
    pair that stood still: now they jump, his arm goes up and confetti falls
    in three waves (`src/client/confetti.luau`), and those who tie jump too.
    The round's card sits over your dog instead of on her, the plaça's trees
    are nine clumps instead of four balls, and sparkles keep their color.
    Checked by `tests/client/cheer_test.luau`. Drawn only. Santtu playtested
    and passed it, and it is live, 2026-12-27. Still open: a look on a phone.
83. **Faces, hands and flowers in the paving.** Built 2026-12-27. The humans
    had blank heads and no hands, which the winner's close-up showed. Now they
    have eyes on the phone, up and wide when thrown and a grin at a win, round
    hair, hands on the leash and on a lit phone (`src/client/face.luau`). Dogs
    and humans blink, and a dog's tongue hangs out after a run unless she
    carries something. A few slabs bear Barcelona's flower tile, barely darker
    than the paving. Ten more small parts a pair, none with a shadow: up to 77,
    or 89 in winter clothes, so the soak's cap went from 80 to 90. The parts
    figures are made of moved to `src/client/figure.luau`. Beanies and
    scarves are round too. Checked by `tests/client/face_test.luau`. Drawn
    only. Santtu playtested and passed it, and it is live, 2026-12-27. Still
    open: a look on a phone, and its speed there.
