# Leash Fiesta

*A Path of Leash Resistance game — in development for Roblox.*

You are a dog. Your human is walking a Barcelona plaça (square) on autopilot
with their eyes glued to their phone, and the leash between you is a real 3D
rope. Short three-to-five-minute party rounds for 2 to 8 pairs, played with a
thumbstick and two buttons: **Plant** and **Bark**.

A spin-off of [Path of Leash Resistance](https://github.com/cyanidesayonara/path-of-leash-resistance)
(and built from the 3D rope specification of [Path of Leash Resistance 2](https://github.com/cyanidesayonara/path-of-leash-resistance-2)).
Early access on [Roblox](https://www.roblox.com/games/128697640891383).

## What you do

Your human outweighs you four to one and wins every straight tug. You win the
way a dog does:

- **Plant and tug.** Dig in to hold your human back, steer them off their loop
  with steady tension and watch their patience ("Hm?", "Hey!", "Heel!") before
  they yank you back to heel.
- **Wrap and whirl.** Circle a lamppost to wind the leash round it, then pull
  hard to whirl your human round the post and fling them across the plaça
  (square) with a cartoon "Whoa!".
- **Bark.** Make noise, look cute and trigger round moves: in Tag, barking when
  you are it stops nearby humans for a second so you can wrap them.

## The rounds

Seven three-to-five-minute minigames in the same plaça (see
[`docs/rounds/`](docs/rounds/README.md)), all playable in Studio, with bots to
fill the places:

- **Fetch frenzy:** dig up buried bones and lost balls (hold Plant), haul big
  sticks past lampposts and bring them back to your human's feet.
- **Tag:** one pair is it. Tag another dog by touch or wind your leash all the
  way round their human for a 5-point wrap bonus.
- **Embolic (Tangle):** cross leashes with other pairs and fling humans into
  the fountain's splash zone.
- **Futbol a la plaça (Square football):** two teams, one big ball, two goals.
- **La volta (The loop):** a race round the plaça while other dogs snag you on
  lampposts.
- **Red light, green light (Pica paret):** walk your human to the wall and bark
  him still before Grandma turns round.
- **Christmas log (Tió de Nadal):** bark by the log so it drops gifts, then
  carry them to your human.

## How it is built

- **`src/sim/`** — Pure Luau, zero Roblox globals (`--!strict`, `--!native`).
  120 Hz fixed-step 3D verlet rope with segment-against-cylinder contacts,
  stick-slip friction, height, tug, whirl and stretch cap. 12 whole pairs step
  in 1.48 ms per 60 Hz frame (9% of a frame; see [`docs/SPIKE_REPORT.md`](docs/SPIKE_REPORT.md)).
- **`src/server/` and `src/client/`** — Rojo-synced Roblox Studio scripts:
  high three-quarter camera, Beam rope rendering, keyboard, gamepad and touch
  controls, and both networking schemes (client-owned pairs in scheme B,
  server-authoritative with client prediction in scheme A).
- **`tests/` and `tools/`** — Headless Lune test suite (unit tests, scenario
  tests, short and long soaks, leash lab, static rule checks and a Studio
  playtest walker). CI runs StyLua, selene, `luau-lsp analyze`, syntax checks,
  rule checks and Lune tests on every pull request.
- **`site/`** — Static landing page in the game's trencadís (broken-tile
  mosaic) palette.

## Running locally

Toolchain versions are pinned in [`rokit.toml`](rokit.toml) (Rojo, StyLua,
selene, Lune and luau-lsp):

```powershell
rokit install
lune run tests/run           # full headless test suite (--fast for unit tests)
lune run tools/check_syntax  # compile-check Roblox client and server scripts
lune run tools/check_rules   # static rule checks
stylua --check src tests tools
selene src tests tools
rojo serve                   # then Connect in Roblox Studio's Rojo plugin
```

More details on the tools, soak and leash lab are in [`docs/TOOLING.md`](docs/TOOLING.md).
Design plan, settled decisions and current state live in
[`docs/PLAN.md`](docs/PLAN.md), [`docs/DECISIONS.md`](docs/DECISIONS.md) and
[`docs/BACKLOG.md`](docs/BACKLOG.md).

## Related games

- [Path of Leash Resistance](https://cyanidesayonara.github.io/path-of-leash-resistance/) — the 2D original
- [Path of Leash Resistance 2](https://github.com/cyanidesayonara/path-of-leash-resistance-2) — the 3D Godot sequel

## Support

If you like the project, you can [leave a tip on Ko-fi](https://ko-fi.com/santtunykanen).

## License

Copyright (c) 2026 Santtu Nykänen. All rights reserved. See [`LICENSE`](LICENSE).
