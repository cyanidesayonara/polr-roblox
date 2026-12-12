# POLR Roblox: the merged plan

Draft 1, 2026-12-12. Merges the PoLR 2 agent's handover, the PoLR 1
agent's handover and the kickoff (`docs/kickoff.md` once the repo exists).
Where this page and the kickoff disagree, this page wins. Nothing here is
final; Santtu changes anything.

## What kind of game this is

Roblox players are mostly young: about a third are under 13 and most are
under 18. Most of them play on phones. They pick a game from a grid of
thumbnails and leave within a minute if nothing fun happens. The genres
that hold them are short rounds with friends: obbies (obstacle courses),
minigame rotations, tag and hide-and-seek, sports and physics chaos.
"Co-op" on Roblox usually means a shared server of 6 to 20 strangers and
friends, competing loosely, with quick rounds and an instant rematch.

So the shape is **a party game in one plaça**: a lobby, then rounds of
three to five minutes, each a different minigame played with the leash,
then a scoreboard and the next round. Football, tag and races fit that
format, and every one of them gets funnier with a heavy human on a rope
who never looks up from the phone.

The leash is the whole game. Each minigame exists to show off a leash move
(tug, plant, wrap, weave, whirl and fling, from PoLR 2's `leash.md`). Our
edge over "Dog Walk [2 Player Obby]" is a rope that wraps, tangles and
flings, which no game there has.

## Decisions taken from the two handovers

| Question | PoLR 2 agent | PoLR 1 agent | This plan |
|---|---|---|---|
| Rope source | PoLR 2's 3D rope, specs and sim | PoLR 1's 2D `leash.gd` | **PoLR 2's 3D rope.** It has height, the M2 check passed on 2026-12-12 and its units (m, s, 120 Hz) carry over directly. PoLR 1 is history only. |
| Port code or rewrite from specs | Port the sim to Luau | Write specs, build anew | **Port PoLR 2's sim file by file** into pure Luau, keeping every named constant. Its specs and scenario tests are the acceptance list. |
| The risk | Latency | Latency and the fun loop | **Both.** The spike answers latency; paper round designs and a two-player test answer the fun loop. |
| Networking | Server rope, client predicts own pair | Try two schemes | **Try both** (below). Roblox already lets each client own its own character's physics, so the second scheme is the platform's own grain. |
| Pairs per server | 12 | Start with 4 to 6 | **Design for 6 to 8, measure 12.** |
| Tests | Lune if it works | Lune and CI | **Lune headless tests for `src/sim/`, in CI.** Only feel and networking need Studio. |
| Workflow | Commits as Santtu | Branches, PRs with a feel card | **Both:** a branch per change, a PR with a `## Feel card` section, commits as Santtu, merge when checks pass. |
| Roblox facts | Trust the kickoff | Re-check before relying | **Re-check each fact before work depends on it** and note the date checked. |
| Money | Not addressed | The $1,500 median is among cashing creators, not games | **Plan to earn nothing.** The real test is retention, bounce and session length. |
| Art | Studio parts, approved free assets, PoLR 1 palette, no character designs | Trencadis palette | Same. |

## New in this plan (neither handover had it)

1. **Phones first.** Most Roblox play is on phones, so every move must work
   with a thumbstick and at most two buttons: Plant (hold) and Bark (the
   emote, which also does round-specific things). Wrap, weave and whirl
   come from movement alone, as they do in PoLR 2. Keyboard and gamepad
   get the same two buttons.
2. **The first minute decides.** Discovery ranks on first-play bounce. A
   new player must be in a round, tugging their human, within 20 seconds
   of joining, with no tutorial screen. A round in progress lets late
   joiners in at once.
3. **The rope must feel generous.** For kids on phones, the leash should
   forgive more than PoLR 2's: coils slip off sooner when you stop caring
   about them, and nobody stays stuck. Each forgiveness is a named
   constant, tuned by playing.
4. **The 120 Hz step.** Roblox's `Heartbeat` runs at 60 Hz, so the sim takes
   two fixed steps per frame (an accumulator, like PoLR 2's `sim_clock`).
   Luau's native code generation (`--!native`) is turned on for the sim.

## Can 12 leashes run smoothly?

Probably yes, and the spike measures it before anything is built on top.

- **Cost.** PoLR 2's rope has 24 points, 11 iterations and a 120 Hz step.
  Twelve of them are about 380,000 point updates a second plus contacts. My
  estimate for native Luau: 5 to 15 percent of one server core. If it is
  more, the levers are fewer points (16), fewer iterations, a 60 Hz step
  for ropes far from anyone, and a spatial grid for contacts (PoLR 2 has
  `solid_grid`).
- **Bandwidth.** Sending 12 ropes of 24 points to every player 20 times a
  second is too much. Instead, each client simulates every rope itself
  from the dogs' and humans' positions, which the network already sends,
  and the server sends a compact correction only when a client's rope
  drifts. Ropes are deterministic given the same ends and obstacles, so
  they stay close.
- **Looks.** A cartoon look is cheap: Studio parts, flat colors, one Beam
  per rope segment (or a few thin parts). Nothing here strains a phone.

## The two networking schemes the spike compares

- **A. Server authoritative.** The server runs every rope and every
  autopilot human. Each client predicts its own dog, human and rope and
  blends to the server's. Risk: your own human lives 100 to 200 ms in the
  past on the server, so the tug can feel rubbery.
- **B. Own pair owned by its client.** Each client runs its own dog, human
  and rope and sends the results (the Roblox default for characters). The
  server runs only the contacts between pairs: ropes snagging other ropes,
  humans bumping humans, flings hitting others. Risk: two clients disagree
  about a tangle. Cheating costs nothing here (no money, no leaderboard
  prizes), so trusting clients with sanity checks is acceptable.

Both run under Studio's network simulation at about 100 and 200 ms. The
report says which held the plant and the whirl.

## Round designs (on paper first, one proven with two players)

Each is a three-to-five-minute round in the same plaça.

1. **Futbol a la plaça (Square football).** Two teams, one big ball, two
   goals. Dogs push the ball; the leash sweeps it; your human is a heavy,
   moving wall you can steer into the goalmouth; a fling knocks the ball
   (and the other team's humans) across the square. Teams give the co-op
   Roblox players like. Shows: tug, plant, whirl and fling.
2. **Embolic (Tangle).** Every pair for themselves. Points for each other
   human whose leash is crossed with yours, and for flinging a human into
   the fountain splash zone. Ends with a "Knot!" count. Shows: wrap,
   weave, tangling between pairs, the whirl.
3. **La volta (The loop).** A race: walk your human round the plaça's loop
   first, through three checkpoints, while others snag you on lampposts.
   Shows: tug, weave, snub.
4. **Tag** (Santtu's idea). One pair is "it" and tags by touching another
   dog or wrapping its human; being tagged makes you it. Simple to read
   for the youngest players.
5. **Fetch frenzy.** Dig up bones and balls around the plaça and bring them
   to your human. The content brief's dig, fetch and sniff, as a round.

The prototype's first week builds the one Santtu picks and plays it with
two players before anything is built for a full server. My pick is
**Square football**: every child already knows the rules, teams make it
co-op, and it puts the whirl and fling in front of the ball.

## The order of work

### 0. Setup (Santtu, about an hour, needs nothing from the agent)

- Install Roblox Studio, create or sign in to a Roblox account, and turn on
  two-step verification.
- Say yes to the repo: `C:\Users\SanttuNykänen\projects\polr-roblox`, a
  private GitHub repo `polr-roblox`.

### 1. Repo and toolchain (agent, one or two days)

- `AGENTS.md` (the rules below), `CLAUDE.md` pointing to it,
  `docs/kickoff.md` copied unchanged, this plan, `docs/DECISIONS.md`,
  `docs/BACKLOG.md` (one ordered list, each item with what done looks like).
- Folders: `src/sim/` (pure Luau, no Roblox instances), `src/server/`,
  `src/client/`, `src/shared/`, `tests/`.
- Tools through Rokit (a toolchain manager): Rojo to sync files into
  Studio, luau-lsp, StyLua, selene and Lune for headless tests. Each one is
  checked to really work on Windows before anything relies on it; what
  does not work is written down.
- GitHub Actions running the formatter, linter and Lune tests.

### 2. The rope spike (agent, about two weeks, the gate)

- Port PoLR 2's `rope_sim` and its helpers, `tug_sim`, `whirl_sim`,
  `dog_sim`, `human_sim` and `sim_world` (the step order) to `src/sim/`.
- Port the scenario tests (`test_leash_matrix`, `test_tug_and_yank`,
  `test_whirl_and_fling`, `test_rope_pair`) to Lune and make them pass.
- One record per world object saying what it does to the rope, bodies and
  people, modeled on PoLR 2's `data/registry/kinds.json`.
- A grey-box plaça in Studio: poles, two benches, a lamp, a fountain.
  Block dogs and block humans, ropes drawn with Beams, a scripted high
  three-quarter camera, phone and keyboard controls.
- Both networking schemes under network simulation at 100 and 200 ms.
- Server cost per frame at 4, 6, 8 and 12 pairs (autopilot dogs fill the
  empty pairs).
- The five round designs above, written up, one picked with Santtu.
- **One Studio session for Santtu** with a feel card, then a go or no-go.

### 3. Prototype (agent, about four weeks after a go)

- Week 1: the chosen round with two players (Santtu plus a second Studio
  client or a friend). Is it fun for two? If not, try the next design.
- Weeks 2 to 4: lobby, round flow, scoreboard, a second round, the
  plaça built in the palette, a dog and human made of Studio parts,
  sounds, the content questionnaire drafted, one fixed cosmetic pass.
- One Studio session per milestone, each with a feel card.

### 4. Ad test and the step to Select and Kids

As the kickoff says: after POLR 1 1.83 is on CrazyGames and Santtu says go.
Thresholds signed off before the test.

## Rules for the agent (go into AGENTS.md)

- Commits authored by Santtu Nykänen only, his address read from git
  config or PoLR 2's log, never written into a file. No Co-authored-by,
  no AI or tool acknowledgement anywhere.
- Branch per change, PR with a `## Feel card` (3 to 5 items, each "Do:
  ... Expect: ...", real keys and phone gestures), merge when checks pass.
  Never push to `main`.
- PoLR 1 and PoLR 2 are read-only. Design notes for them go to Santtu.
- Simulation apart from presentation; any number of pairs as arrays,
  never "the player". Tuning knobs are named constants at the top of each
  module. Files under about 800 lines.
- American English, no emoji, no serial comma. Dry and fond voice from the
  dog's side. "Leash", never "lead"; "your human". Catalan place names
  with an English gloss.
- Player data never leaves Roblox: no outside analytics, webhooks or
  mailing lists.
- Santtu's play time comes from the same 15 minutes a day as PoLR 2's. Ask
  for as few sessions as possible, each short. When he finds a bug, the
  first fix is the test that would have caught it.
- `docs/BACKLOG.md` carries state. No handover files.
- Nothing created on GitHub or Roblox, nothing published and no money
  spent without Santtu's yes.

## Open questions

- The title (trademark search) and how it names its link to POLR.
- Final time boxes and pass thresholds, including a 28-day number.
- Team rounds or free-for-all as the default.
- Whether dogs can jump (height makes ropes over benches richer, and jumping
  is what Roblox players expect, but it complicates the rope).
- Select and Kids together or Select first.
