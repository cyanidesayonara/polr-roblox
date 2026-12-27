# Decisions

What is settled. Never re-argue an entry; propose a new one that amends it.
Each says who decided and when.

1. **The plan is `docs/PLAN.md`.** Santtu, 2026-12-12. It merges the PoLR 1
   and PoLR 2 agents' handovers with the kickoff and wins where they
   differ.
2. **Build from PoLR 2's 3D rope.** PoLR 2 decision 24, 2026-12-11; its M2
   fun check passed 2026-12-12, so the spike may start. Port its sim to
   pure Luau, keep its named constants and port its scenario tests as the
   acceptance list. PoLR 1's 2D leash is history only.
3. **Repository.** Santtu, 2026-12-12: this folder, private GitHub repo
   `cyanidesayonara/polr-roblox`. `polr-roblox` is a working name; the
   title comes later, after a trademark search, and the repo can be
   renamed.
4. **Rojo syncs files into Studio.** Santtu, 2026-12-12. Tools are pinned
   in `rokit.toml` and installed with Rokit (`docs/TOOLING.md`).
5. **Headless tests with Lune.** 2026-12-12. `src/sim/` stays free of
   Roblox globals so Lune runs it; CI runs the tests, StyLua and selene.
   Only feel and networking need Studio.
6. **No special or commissioned art.** PoLR 2 decision 24. Studio parts,
   free-to-use assets Santtu approves, and the PoLR 1 palette. None of
   PoLR 2's character designs.
7. **Publishing waits for POLR 1.** Kickoff: nothing is published and no ad
   money spent before POLR 1 1.83 is on CrazyGames and Santtu says go. It
   does not block the spike.
8. **Working title: Leash Party (replaced by 18).** Santtu, 2026-12-12. Subtitle "a Path
   of Leash Resistance game". Short and easy for kids to search and spell;
   "Fiesta" was set aside as Spanish in a Catalan plaça. Pending a
   trademark search and a check for Roblox games already using the name;
   the repo keeps its working name until then.
9. **The sim uses Luau's native vector.** 2026-12-12. Points are `vector`
   values (Roblox's Vector3 is the same type), single precision like PoLR
   2's; scalars are doubles. 2D footprints are vectors whose y is world z.
   Arrays and obstacle ids are 1-based; 0 means none.
10. **Port from PoLR 2's committed state.** 2026-12-12. PoLR 2 had
    leash-on-leash work uncommitted when the pair was ported; the port
    takes `git show HEAD:` only, so it never copies a moving target.
    Leash on leash is its own backlog item. Pigeons and the crowd RNG were
    left out: nothing here uses them yet.
11. **Test layouts carry no real place names.** 2026-12-12. PoLR 2's plaza
    layout is copied into `tests/data/grey_plaza.json` with its geometry
    unchanged and every street name and label taken out.
12. **Tag is the first round to prove.** Santtu, 2026-12-13. It works with
    two players, needs only small and medium pieces, and its wrap tag
    tests whether the leash is the fun. Square football stays the
    headliner for full servers. The pages are in `docs/rounds/`.
13. **Repository is public (amends 3).** Santtu, 2026-12-13.
    `cyanidesayonara/polr-roblox` is now public and linked from Santtu's
    portfolio, with a public `README.md` and starter website in `site/`.
    The repo still keeps its working name `polr-roblox` pending the
    trademark search for "Leash Party".
14. **The server owns the physics: scheme A, our own code, not
    Roblox's Server Authority.** Santtu, 2026-12-15, for BACKLOG item 25.
    It settles the spike report's choice of scheme B, which was never
    signed off; the build already ran scheme A (`Scheme` on Net).
    - *The fork.* Client-owned physics is how Roblox players fling each
      other, and scheme B is client-owned: each client steps its own pair
      and the server can only drop poses no pair could have. Scheme A is
      already server authority: the server steps every body from inputs it
      makes safe, and each client predicts and replays, which is what
      Roblox's Server Authority does for engine physics.
    - *Roblox's Server Authority* (guide checked 2026-12-15, updated
      2026-12-14) runs custom gameplay through `RunService:BindToSimulation`
      and rolls back only engine state and attributes: at most 64
      replicated attributes an instance, strings of at most 50 characters.
      Our sim keeps its state in Luau tables (24 leash points a pair, their
      previous positions, tug, whirl, leash on leash), about 1 KB a pair, so
      it would have to be copied into attributes every frame to roll back.
      It also turns on streaming, the Input Action System, deferred signals
      and fixed simulation for the whole place. It buys nothing scheme A
      lacks, at the cost of a rewrite onto a moving platform.
    - *What scheme B cannot do.* A cheater still picks any believable pose:
      since item 25 the server drops a speed hack within 2 s, bodies in
      solids or off the plaça and leashes that are no leash (honest soak
      play is never dropped), but a client can still dodge or steer within
      those limits, and can ignore a Tag bark, which in scheme B only the
      stopped player's own client enforces. Leash on leash (`rope_cross`, PR 27)
      needs both leashes in one world, and bot pairs (item 23) need a server
      that steps pairs: both exist only in scheme A.
    - *What scheme A costs*, measured in Studio's server 2026-12-15 (one
      120 Hz tick of `PartyHost`): 0.30 ms at 2 pairs, 0.41 ms at 4, 0.95 ms
      at 8 (1.9 ms a 60 Hz frame, 11%). Down per player at 20 snapshots a
      second, after this PR's leash-on-leash fix: 40 KB/s at 2 pairs, 81 at
      4, 164 at 8; scheme B sends 6.8 KB/s up and about 56 KB/s down at 8.
      The spike's 50 KB/s budget is not a documented Roblox limit (no
      figure found in the docs, 2026-12-15), but phones on poor networks
      need A's snapshot made smaller: rope points as 16-bit offsets from
      their dog, no internal state for pairs the client does not predict,
      and fewer snapshots for far pairs. That would be its own backlog item.
    - *So:* scheme A is the game's scheme; scheme B stays in the
      repo as long as its tests pass, with its pose checks, until a round
      needs it or it is removed; the next networking item shrinks scheme
      A's snapshot to 50 KB/s at 4 pairs.
15. **One identity across the series; the dog is Millie (amends 6).**
    Santtu, 2026-12-16. Leash Party shares what `docs/SERIES.md` says with
    PoLR 1 and PoLR 2: PoLR 1's box-art wordmark (LEASH PARTY set the same
    way, LEASH in its red, with "A Path of Leash Resistance game"), the
    Trencadis palette, the fonts and the voice. The dog is Millie, built
    from Studio parts: black, ears set high and folded over, grey muzzle and
    grizzled crown, white blaze and toes, her red collar with its yellow
    tag. Decision 6 still holds for art: no commissioned art and no meshes
    or designs taken from PoLR 2; the character is shared, not the assets.
    The file is a copy; PoLR 1's repo holds the master.
16. **Other dogs can be earned (amends 15).** Santtu, 2026-12-22. Everyone
    starts as Millie, and the bots walk the other four dogs of PoLR 2's
    lineup (corgi, galgo, bichon, podenco). Finished goals earn PoLR 1's
    six other dogs, with their names and coats, and Pep the corgi and
    Lola the bichon of PoLR 2, names both games share. Cosmetic: never bought, no gameplay edge.
17. **Early access before Christmas (7 is met; ads amended by 19).** Santtu, 2026-12-22. POLR 1
    is on CrazyGames and Santtu said go: Leash Party is published privately
    on 23 December and publicly on 24 December if the phone test passes. No
    ads, nothing for sale and nothing paid to Roblox: 16 and over needs no
    fee. The step to under 16, with its refundable fee, is decided later.
18. **The name is Leash Fiesta (replaces 8).** Santtu, 2026-12-23. Roblox
    refused to save "Leash Party" as a game's name; it gives no reason. It
    accepted "Leash Fiesta: A Path of Leash Resistance Game", which is the
    title on the page. The logo says LEASH FIESTA. Names inside the game
    stay Catalan. The repo, and this game's file name and label in
    polr-series, keep their names.
19. **Up to $75 of ads (amends 17).** Santtu, 2026-12-27. The plan in
    `docs/launch/FIRST_PLAYERS.md` is approved: $25 to learn whether strangers
    stay, then at most $50 towards the 100 players Roblox wants before under
    16s can play. More needs a new yes. Santtu starts every ad himself. The
    refundable 1,000 Robux fee is still his to decide when step 5 gets there.
