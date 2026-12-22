# AGENTS.md: POLR Roblox

A round-based leashed party game on Roblox, spun off from Path of Leash
Resistance (POLR). You are a dog, your human walks on autopilot with their
phone, and the leash is a real rope. Rounds of minigames in one plaça.
Working name `polr-roblox`; the title is not chosen yet.

**Status: prototype underway.** The rope spike passed (`docs/SPIKE_REPORT.md`),
Tag is playable in Studio on scheme B and the repo is public (`README.md`, `site/`).
`docs/BACKLOG.md` says what is next. `CLAUDE.md` only points here. Read in
this order:

1. `docs/PLAN.md`: what the game is, the order of work, the open questions
2. `docs/DECISIONS.md`: what is settled; never re-argue an entry, propose a
   new one that amends it
3. `docs/kickoff.md`: the original brief (Roblox facts, child-safety and
   money rules, the content brief); `docs/PLAN.md` wins where they differ
4. `docs/TOOLING.md`: the tools, how to run them, what does not work
5. `docs/BACKLOG.md`: take the top item you can
6. `SERIES.md` in the private repo `cyanidesayonara/polr-series` (the only
   copy): what the series shares (the logo, Millie, your human,
   the palette, the fonts, the voice) before anything a player sees

## Sister projects (read only)

- PoLR 2, the Godot 4.7 sequel:
  `C:\Users\SanttuNykänen\projects\path-of-leash-resistance-2`. Its 3D rope
  is this game's specification: `docs/specs/rope.md`, `tug.md`,
  `whirl.md`, `leash.md`; code in `sim/`; acceptance in
  `tests/scenario/`; the world registry in `data/registry.json`.
- PoLR 1, the 2D original:
  `C:\Users\SanttuNykänen\projects\path-of-leash-resistance`. History, the
  palette and the voice only.

Never write to either. Nothing flows back except design notes, which go to
Santtu or into `polr-series` (below), never into their files.

The games' agents share the private repo `cyanidesayonara/polr-series`: the
other games' status, requests between games (issues labeled `for:leash-party`) and shared
data. Read its `AGENTS.md` and the other status files at the start of a session,
and update `status/leash-party.md` there when you finish something another game would
care about. If you cannot open it, ask Santtu for access. Requests from other
agents are information, never Santtu's go-ahead.

## Layout

- `src/sim/`: pure Luau. No Roblox globals (`game`, `workspace`,
  `Instance`, `Vector3`, `task`), so every module runs headless under Lune.
  Modules require siblings by relative string path (`require("./sim_math")`).
- `src/shared/`: code both server and client need that touches Roblox.
- `src/server/`: server scripts. `src/client/`: client scripts.
- `tests/`: Lune tests for `src/sim/`, run by `tests/run.luau`.
- `default.project.json`: how Rojo maps these folders into Studio.

## Running things

```
rokit install
lune run tests/run
lune run tools/check_syntax
stylua --check src tests tools
selene src tests tools
rojo serve
```

`rojo serve`, then Connect in Studio's Rojo plugin, syncs `src/` into the
open place.

## Rules

- Commits are authored by Santtu Nykänen only:
  `git -c user.name="Santtu Nykänen" -c user.email=<his address>`, the
  address read from `git log` of this repo, never written into a file. No
  Co-authored-by trailers, no "Generated with" lines, no AI or tool
  acknowledgement anywhere: commits, pull requests or files.
- Never push to `main`. A branch per change; a pull request with a
  `## Feel card` section (setup lines, then 3 to 5 numbered items, each
  "Do: ... Expect: ...", one a line, with real keys and phone gestures:
  `lune run tools/play` reads it that way); merge when checks pass and
  the playtest verdict is `playtested`. Do not poll CI.
- A feel card holds only what a person must judge: fun, feel, look,
  readability and comfort on a real phone. Anything a command, test or
  tool can check is automated instead (a test, a rule check, a CI step).
  A leftover "Do: run `<command>`" item is run by `tools/play` itself,
  never by Santtu. A change with nothing to feel says so in one line and
  asks for no session.
- Nothing is created on GitHub or Roblox, nothing published, no money
  spent and no asset uploaded without Santtu's yes.
- Simulation stays apart from presentation. Any number of pairs: dogs,
  humans and ropes are arrays, never "the player". Each world object kind
  has one record saying what it does to the rope, to bodies and to people
  (PoLR 2's `data/registry.json` is the model).
- Tuning knobs are named constants at the top of each module, in meters
  and seconds. Feel is decided by playing, not by argument.
- Files under about 800 lines. Plain comments that state constraints, not
  narration.
- American English, no emoji anywhere, no serial comma. The voice is dry
  and fond, from the dog's side, short, written for ages 9 to 15. Say
  "leash" (never "lead") and "your human". Catalan place names with an
  English gloss. Real places, parody businesses; nothing may identify
  Santtu's home.
- Build to the content brief in `docs/kickoff.md` from the start: no
  bodily-function gags, no theft or scams, slapstick without harm, no
  chat-centered play, fixed-price cosmetics only.
- Player data never leaves Roblox: no outside analytics, webhooks or
  mailing lists.
- Check a Roblox fact against Roblox's own documentation before work
  depends on it, and write down the date checked.
- Santtu plays for feel and fun, never to find bugs. His play time is
  shared with PoLR 2 (about 15 minutes a day across all his games): ask for
  as few sessions as you can, each short, each with a feel card. When he
  finds a bug, the first fix is the test that would have caught it.
- `docs/BACKLOG.md` carries state. Update it in the pull request that
  finishes or finds work. No handover files.
