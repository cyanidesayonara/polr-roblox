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
| Format | `stylua src tests` (CI runs `--check`) |
| Lint | `selene src tests` |
| Type check the sim | `luau-lsp analyze --platform=standard src/sim` (CI only, see below) |
| Sync into Studio | `rojo serve`, then Connect in Studio's Rojo plugin |
| Rope cost | `lune run tools/bench_rope` |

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

## What does not work, or is not checked yet

- **luau-lsp's command line on this machine.** `luau-lsp analyze` cannot
  open any path under `C:\Users\SanttuNykänen` (the "ä" comes out garbled:
  "path does not exist"). CI runs it on Linux instead. To check before
  pushing, copy `src/sim`, `.luaurc` and `rokit.toml` to a folder under
  `C:\Users\Public` and run it there. Whether the VS Code extension has the
  same trouble is not checked yet.
- **The `rokit` shim in Git Bash** refused `rokit add` with "has not been
  marked as trusted" until `rokit trust` was run first; run trust, then add.
- **Require by string inside Studio** is not checked yet (BACKLOG item 3).
  If Studio rejects `require("./x")` in ModuleScripts, the sim modules need
  a small loader instead.
- **Rojo against Studio** is not checked yet: Studio is not installed.
