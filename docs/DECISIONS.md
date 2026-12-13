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
8. **Working title: Leash Party.** Santtu, 2026-12-12. Subtitle "a Path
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
