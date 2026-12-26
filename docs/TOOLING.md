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
| Tests | `lune run tests/run` (`--fast`, `--tier=scenario`, `--tier=soak`, `--only=<name>`, `--jobs=4` for four processes) |
| Rule checks | `lune run tools/check_rules` (also runs in CI) |
| Golden moments | `lune run tools/golden [list|check|bless]` (`tests/goldens/`, `tests/replays/`) |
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

- Rokit 1.2.0 from winget; Rojo 7.8.0, StyLua 2.6.0, selene 0.33.0, Lune
  0.11.2 and luau-lsp 1.70.1 through it. Rojo 7.8.0 (2026-12-16) fixed the
  "ContentId: rbxassetid://203785492 failed" warning in Studio's output and
  a crash while serving; after a bump, `rojo plugin install` keeps Studio's
  plugin on the same version.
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

- `lune run tools/render` draws the city (item 39) through the game's
  camera to a PNG under `out/render/`, with sun shadows, so the look can
  be checked without Studio. `--sheet` draws a contact sheet of six
  views, `--demo` the hero view; `--focus=x,z --zoom=z` places the play
  camera, `--eye= --look= --fov=` a free one; `--ss` supersamples,
  `--no-shadows` and `--width= --height= --out=` do what they say. It
  draws pieces, not Roblox parts: what it shows is the city's data, and
  lighting is only roughly Roblox's.

## What does not work, or is not checked yet

- **selene in a cloud session.** `selene generate-roblox-std` fails with
  "UnknownIssuer": its TLS stack ignores the session's proxy certificate.
  CI lints instead.
- **Roblox facts item 39 relies on, unchecked** because the cloud session
  that built it could not reach Roblox's documentation (2026-12-20): a
  sphere SpecialMesh on a Block fills the block's size as an ellipsoid; a
  WedgePart is full height at +z and slopes down to -z;
  `CFrame.fromEulerAnglesYXZ` applies Y, then X, then Z; `Clouds` can be
  made under Terrain at run time; `workspace:BulkMoveTo`;
  `LocalTransparencyModifier` on plain parts; that clock 14.5 at latitude
  41.4 puts the sun south-southwest, as the renderer assumes. Check each in Studio and write the date here.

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
- It saves the result to `out/playtest/` and, when you press Enter or
  answer `y` (`Y/n`), posts it on the pull request as a comment with a
  label: `playtested` when every item passed or was skipped, `needs-work`
  when one failed. The first post creates the two labels.
- At the end, or if anything goes wrong, it stops its Rojo and switches
  back to the branch you were on.
- `--dry` after a number walks the card and posts nothing.

- An item of the form "Do: run `<command>`" (with `lune`, `stylua`,
  `selene` or `rojo`) is not asked about: the walker runs the command and
  its exit code passes or fails the item. A card made only of such items
  needs no Studio at all.

The card is the pull request's `## Feel card` section: setup lines first,
then one item a line, `1. Do: <what to try>. Expect: <what should
happen>.` The reader is `tools/lib/feel_card.luau`, tested in
`tests/tools/feel_card_test.luau`.

## Agent-run Studio checks

Checked 2026-12-14. Studio's built-in MCP server lets an agent (Claude
Code) open a place, play it, run Luau on the client and server, read the
output, take screenshots and switch the device simulator. Santtu's play
time goes to feel; layout and the like are checked here first.

Setup, once (Santtu): in Studio, Assistant, "...", Manage MCP Servers,
turn on "Enable Studio as MCP server"; then, in this repo,
`claude mcp add Roblox_Studio -s local -- cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"`
and restart Claude Code.

The agent's routine for a pull request that touches the HUD:

1. `rojo build -o <scratch>/<name>.rbxl` from the pull request's branch
   (a `git worktree` keeps Santtu's checkout where it is). The MCP tools
   cannot click Rojo's Connect button, so a built file stands in for
   `rojo serve`. Build each run to a new file name: saving the open place
   on close writes the old copy back over the file.
2. Open it with `open_place`, start Play, and run
   `tools/studio/layout_check.luau` whole through `execute_luau` with
   `datamodel_type` "Client". It prints "layout clean" or one line a
   problem: text that does not fit, overlap between guis, offscreen,
   buttons under Roblox's top bar buttons or name badge panel, touch
   targets under 44 px. Its rules are tested under Lune in
   `tests/tools/layout_check_test.luau`.
3. Repeat on phones: stop Play, `StudioDeviceSimulatorService:SetDeviceAsync`
   in Edit (at least `samsung_galaxy_a06`, 800x360, and an iPhone), Play,
   check again. `StopSimulationAsync` at the end.
4. A screenshot (`screen_capture`) of each, then the result goes on the
   pull request as a comment, and the feel card drops what it covered.

Limits found so far: screenshots taken during Play often show the 3D
world white while the HUD renders; the simulator sizes the screen and
turns on touch, but it is not a real phone, so feel and comfort stay on
the feel card.

### Analytics in Studio

Studio drops every AnalyticsService call, so there the server prints each
event it would log as `analytics: <funnel> <step> <name> <value> <fields>`
(BACKLOG item 27): read them with `get_console_output` after a minute of
Play. Configs cannot load in an unpublished place; the game then plays
with its own values.

### The performance soak

Every pull request that changes what the client draws gets a 15-minute
soak (BACKLOG item 26), run the same way:

1. Build and open the place as above, start Play. Bots fill the round,
   so four pairs run without anyone at the keys.
2. Run `tools/studio/perf_soak.luau` through `execute_luau` (Client) with
   `return Perf.start(15)` appended in place of its last line. It samples
   every 5 s in the background: draw calls and triangles (scene, shadows
   and UI), the slowest frame since the last sample, total memory and the
   Lua heap, the parts, leash links and particle emitters for each pair drawn,
   and the map's other parts. In the background Studio draws almost
   nothing, so the soak takes the highest draw calls and triangles of any
   sample: keep Studio's game view in front for a minute or two of it.
   Frame time is reported, not judged, as Studio held 15 frames a second
   either way.
3. After 15 minutes run it again with `return Perf.report()` appended,
   and put the three summary lines and the verdict on the pull request.

The budget is in `Perf.BUDGET`, its rules tested under Lune in
`tests/tools/perf_soak_test.luau`: under 1,000 draw calls and 1,000,000
triangles (Roblox's example budget for a baseline device), eight pairs
at the cost per pair measured must stay under the draw calls too, memory
may grow at most 50 MB from the first minute to the last, and per pair
the parts, leash links and emitters stay under their caps (at most 77, 66 and 3,
capped at 80, 70 and 4). `tests/client/pair_parts_test.luau` counts every
dog's parts in winter clothes against the cap.

Studio is not the phone. Its memory holds client and server together, it
does not throttle when hot, and its GPU is a laptop's; so the soak judges
counts and growth, which carry over, and the baseline phone's 15 minutes
(Santtu) stays the check for heat and real frame rate.

### What the shadows cost

`tools/studio/shadow_cost.luau` compares the game as built, without the
dogs' and humans' sun shadows and without the soft ovals under them
(BACKLOG items 69 to 71). Run it like the soak, on a cool laptop with the
game view in front: `return Cost.start()` appended, then after a minute
`return Cost.report()`. Let Play run about 40 s first: Studio's automatic
graphics quality climbs that long, and the report refuses a run it moved
in, or one a hot laptop slowed down. The three take turns four times, so a laptop that
warms up weighs on all alike. Tested in
`tests/tools/shadow_cost_test.luau`.

On a phone, the published game's `FigureShadows` Configs key (a boolean)
turns the figures' sun shadows off and on live; in Studio, Net's attribute
of the same name does.

## The leash lab

Every scripted leash scenario (`tests/lib/leash_scenario.luau`: heel,
circling the human, lamp passes, whirls, the bollard weave and the rest)
measured by the leash probe (`tests/lib/leash_probe.luau`), in about two
seconds:

```powershell
lune run tools/leash_lab
```

It prints one line a pair and writes to `out/leash/`: `report.md` (a row a
pair, a column a measure), `summary.json` and a CSV of every tick of each
pair. `--only=whirl_cw` runs one scenario.

To see what a tuning change does: copy `out/leash` to `out/leash-before`,
make the change, then

```powershell
lune run tools/leash_lab --against=out/leash-before/summary.json
```

Every number that moved shows what it was, "1.240 (was 0.981)", and the
report ends with how many moved.

## The soak

Seeded random dogs on every layout (the test street, the test plaza and
the grey-box plaça), with the sim's promises checked after every tick. It
finds what fooling around would find, before anyone fools around. After
PoLR 2's soak.

Each dog is a monkey that switches every 0.3 to 3 s between wandering
(sprinting now and then), circling the nearest pole either way, pulling
straight away from her human and planting, and sitting.

| Check | Holds when |
|---|---|
| finite | every body, velocity, rope point, rope length, stretch and tension is a number |
| rope above its floor | no rope point more than 0.05 m under its floor for two ticks in a row (the rope finds its floors once a step) |
| rope outside solids | no rope point more than 0.05 m inside a solid, between its bottom and top |
| bodies outside solids | pushing a dog or human out of the solids moves them at most 0.02 m |
| the leash holds | the leash is at most 1.15 + 0.05 times its reel (the full reel during a yank), or over it for at most 12 ticks |
| whirls end | no whirl lasts past its timeout and two ticks |
| determinism | the run's recorded inputs, replayed into a fresh world, match it at every checkpoint |

A breach is reported once per check per run, with its tick and the command
that plays that run again: the same seed gives the same run.

- **Short soak**, in every test run (`tests/scenario/soak_test.luau`): six
  15 s runs over the three layouts with one, two and four pairs. It fails
  on any breach, or if the runs never touched a solid, wrapped one, whirled,
  flung or yanked: a soak that does none of them proves nothing. A second
  test plants one fault for each check and expects each caught.
- **Long soak**, by hand: `lune run tools/soak` plays 50 seeds of 120 s
  for each layout and pair count (about 30 minutes; `--seeds=20` for
  about 11), prints every breach and writes `out/soak/report.md`. It exits
  1 on any breach. `--layout=placa --players=4 --seed=17` plays one run.

Not carried over from PoLR 2's soak: its camera check (the camera here is
Roblox's, outside the sim).


## The whole game, headless (BACKLOG item 54)

`tests/lib/fake_roblox.luau` runs the shipped client and server scripts
under Lune in a fake Roblox place. In a test:

```luau
local Fake = require("../lib/fake_roblox")
local place = Fake.game({ net_attributes = { Round = "Tio" }, configs = { RoundsOff = "Wall" } })
Fake.key(place, "W", true) -- hold W
Fake.run(place, 5) -- five seconds at 60 frames a second
assert(Fake.shows(place.player_gui, "Presents!"))
```

`place.workspace`, `place.player_gui`, `place.net` and `place.player` are
the fake Instances to read; `place.stores` the data stores (hand them to
the next `Fake.game` for a second visit); `place.warnings` what the
scripts warned. When a script calls something the fake lacks, the test
fails with "attempt to call missing method": add it to `METHODS` in
`fake_roblox.luau`, as plainly as the test needs.

### Photographs and screen checks (BACKLOG item 55)

`lune run tools/photo` plays the headless game for a while and draws what
the client shows, as an HTML page (open it in any browser) over a picture
of the world:

```bash
lune run tools/photo --round=Tio --at=14 --festive
```

```bash
lune run tools/photo --device=a06 --keys=M --press=Goals
```

`--scores` stops on the scoreboard, `--device=` takes a name from
`Gui.DEVICES` in `tests/lib/fake_gui.luau`, and `--chrome=<path>` writes a
PNG too. The dark discs stand for Roblox's own top bar buttons. The world is
drawn by `tools/lib/raster.luau`, not Roblox: trust the layout, not the
light. Particles are not drawn and tweens land at once.

`tests/scenario/client_screens_test.luau` looks the same screens over on
every device: words that do not fit or are under 10 px, buttons under 40 px
on a touch screen, boxes off the edge, controls lying over each other,
outlines left behind by faded words.

A script that uses a class or enum the fake does not know fails with
"not in roblox_api.luau": run `tools/roblox_api.py` (its header says how).

### Films, and several people at once (BACKLOG item 56)

`lune run tools/film` makes an MP4 the same way, every dog walked by the
game's bots; it needs ffmpeg and node with Playwright:

```bash
lune run tools/film --round=Tag --friend=a06 --seconds=5
```

`--friend=` films a second person's screen beside the first, in the same
game. These are for us to look at: our renderer is not Roblox, so never
publish one as footage of the game.

`tests/lib/fake_party.luau` is the way to test several people:
`Party.new`, `Party.join` with a name, device, `ping`, `jitter` and `fps`,
`Party.leave` and `Party.run`.
