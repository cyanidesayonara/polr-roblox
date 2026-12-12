# Tooling

Checked on Windows 11, 2026-12-12. Versions are pinned in `rokit.toml`.

## Install

1. Rokit, the toolchain manager: `winget install Rojo.Rokit`, then
   `rokit self-install` and open a new terminal so `~/.rokit/bin` is on
   PATH.
2. In this repo: `rokit trust rojo-rbx/rojo JohnnyMorganz/StyLua
   Kampfkarren/selene lune-org/lune JohnnyMorganz/luau-lsp`, then
   `rokit install`.
3. Studio side (Santtu): install Roblox Studio, then `rojo plugin install`.
4. Editor: the extensions in `.vscode/extensions.json`.

## Day to day

| What | Command |
|---|---|
| Tests | `lune run tests/run` |
| Format | `stylua src tests tools` (CI runs `--check`) |
| Lint | `selene src tests tools` |
| Type check the sim | `luau-lsp analyze --platform=standard src/sim` (CI only, see below) |
| Sync into Studio | `rojo serve`, then Connect in Studio's Rojo plugin |
| Rope cost | `lune run tools/bench_rope` |
| Whole-pair cost | `lune run tools/bench_world` |
| Client and server scripts compile | `lune run tools/check_syntax` |

CI (`.github/workflows/checks.yml`) runs format, lint, the type check and
the tests on every pull request.

## What works

- Rokit 1.2.0 from winget; Rojo 7.7.1, StyLua 2.6.0, selene 0.33.0, Lune
  0.11.2 and luau-lsp 1.70.1 through it.
- Lune runs `src/sim/` headless, with relative string requires
  (`require("./sim_clock")`), resolved against the requiring file.
- selene with `std = "roblox"` lints the repo with no setup.
- `tests/sim/sim_is_pure_test.luau` fails the build if `src/sim/` names a
  Roblox global, so the sim stays runnable under Lune.
- Rojo against Studio (2026-12-12): `rojo serve`, Connect in the
  plugin, and `src/` appears in the open place.
- Require by string inside Studio (2026-12-12): the sim's
  `require("./x")` resolves to sibling ModuleScripts, as under Lune.
- Studio's server matches Lune's speed for the rope: 0.050 to 0.063 ms a
  step in Studio, 0.0625 under Lune on the same laptop. After a warm-up it
  holds the 120 Hz step rate: 610 steps in 5 s (2026-12-12).

- Checking a port against PoLR 2 itself: `git archive HEAD` of PoLR 2
  into a scratch folder, then its Godot (`godot/` in PoLR 2) with
  `--headless --path <scratch> -s <script>` prints a trace to diff with the
  same session under Lune. PoLR 2 stays untouched; Godot writes its import
  cache only in the scratch copy. This found the layout's rounding bug:
  Godot builds solids from single-precision Vector2s, so the port builds
  them with vector math too.
- Benchmarks on the laptop vary with its load (the same run read twice as
  slow later in a day): take the fastest of several runs.

- `rojo build -o <file>.rbxl` builds a place from the project, a quick
  check that `default.project.json` is valid.

## What does not work, or is not checked yet

- **Studio's startup warning** "ContentId: rbxassetid://203785492 failed"
  comes from the Baseplate template, not from this project.
- **luau-lsp's command line on this machine.** `luau-lsp analyze` cannot
  open any path under `C:\Users\SanttuNykänen` (the "ä" comes out garbled:
  "path does not exist"). CI runs it on Linux instead. To check before
  pushing, copy `src/sim`, `.luaurc` and `rokit.toml` to a folder under
  `C:\Users\Public` and run it there. Whether the VS Code extension has the
  same trouble is not checked yet.
- **Client code is only compiled, not type-checked or run, outside
  Studio.** `tools/check_syntax` catches syntax errors; anything using
  Roblox's API is checked by playing it.
- **The `rokit` shim in Git Bash** refused `rokit add` with "has not been
  marked as trusted" until `rokit trust` was run first; run trust, then add.

## Playtesting a pull request

One command plays a pull request in Studio and records what you found:

```powershell
lune run tools/play
```

- With no number it lists the open pull requests, unplayed first; a
  stacked one says which it sits on. Pick one, and when it's done the
  list comes back, so one sitting clears the queue. `lune run tools/play
  9` plays pull request 9; `--list` only lists.
- It switches this checkout to the pull request's branch (the checkout
  must have no uncommitted changes), starts `rojo serve` unless one is
  already serving, and prints the feel card's setup. Connect Rojo in
  Studio and press Enter.
- It walks the card one item at a time: Enter passes, `f` fails (then
  asks what happened), `s` skips, `q` stops, and anything else is a note
  (then it asks pass, fail or skip). Then "Fun 1-5, and why".
- It saves the result to `out/playtest/` and, only when you answer `y`,
  posts it on the pull request as a comment with a label: `playtested`
  when every item passed or was skipped, `needs-work` when one failed.
  The first post creates the two labels.
- At the end, or if anything goes wrong, it stops its Rojo and switches
  back to the branch you were on.
- `--dry` after a number walks the card and posts nothing.

The card is the pull request's `## Feel card` section: setup lines first,
then one item a line, `1. Do: <what to try>. Expect: <what should
happen>.` The reader is `tools/lib/feel_card.luau`, tested in
`tests/tools/feel_card_test.luau`.
