# Kickoff: POLR Roblox, a leashed party game

This is the kickoff for a new project: a small Roblox spin-off of Path of
Leash Resistance (POLR). It was written December 11, 2026 from the POLR 1
project, which you cannot see, so everything you need is here, with
sources. Facts about Roblox were checked on December 11, 2026; earnings
figures and effort judgments are estimates and say so.

## What this project is

- **A separate, smaller spin-off.** A 3D round-based leashed party game in
  a park on Roblox. It is not a port of POLR 1, not a social hangout, and
  not a testbed for POLR 2. POLR 2 is a separate Godot game that Santtu
  intends to finish; this project does not feed it and it does not move
  here.
- **It reuses POLR's design and tuning, never its code.** Roblox runs Luau
  in Roblox Studio; nothing in POLR 1's GDScript carries over. The rope
  algorithm, the tug of war, the human on autopilot and the tuning numbers
  carry over as specifications.
- **POLR 1 comes first.** POLR 1 version 1.83 launches on CrazyGames
  before anything here is published or any ad money is spent. Planning and
  the rope spike can start now.
- **Money matters at small scale.** About $1,500 a year would matter (it
  would pay for Steam Direct, for example). Plan for the prototype to earn
  nothing and count any money as a bonus.
- **All ages is the target; 16+ is only the starting gate.** The game
  launches 16+ because that is what a new game gets without verification,
  then takes a planned step to Roblox Select (9 to 15) and Roblox Kids (5
  to 8). Santtu is happy to make it kid-friendly, so build to the content
  brief below from the first prototype, not as a later rework.
- **Keep the identity:** the Trencadis look and the dry dog's-eye voice,
  translated to low-poly 3D, framed as a spin-off in POLR's world.
- **Follow Roblox's child-safety and monetization rules** from the first
  build (below).

## The design to take from POLR 1

POLR 1 (repository `cyanidesayonara/path-of-leash-resistance`, Godot 4.7)
is a top-down physics comedy: you are a dog leashed to a phone-distracted
human who walks on autopilot. Pillars (`PROJECT.md`): the comedy is the
mechanic; **the human is a payload, not an AI** (dumb, heavy, predictable,
telegraphed, never unfair); soft failure (the phone breaks, nobody dies);
**the leash is an honest rope, exaggerated**.

- **The rope is the constraint** (`entities/leash.gd`): the visible verlet
  rope is the gameplay physics. Segment-against-circle contacts (point-only
  checks tunnel when stretched), stick-slip friction that grips at low
  stretch and slides free when overstretched, and **no separate wrap
  bookkeeping** (three generations of it drifted out of sync in POLR 1).
  `tests/test_wrap.gd` is the acceptance list for wrapping.
- **Tug of war** (`main.gd`, `_apply_leash`): tension eases in over
  stretch ratio 1.00 to 1.05; `LEASH_K = 32`; the human is four times the
  dog's mass, so the human wins raw tugs; the dog wins by planting
  (`PLANT_GRIP = 14`), by moving and by winding poles. The human's motor
  is never weakened.
- **The leash conversation** (`entities/human.gd`): a steady pull leads
  the human; hard hauling drains patience, an easy leash for 1.2 s refills
  it; empty patience gives a telegraphed "Hey!" and a correction yank.
- **The whirl:** a wound human who keeps being pulled orbits the pole and
  is flung off on the tangent (0.6 to 4.0 turns).
- **Every human event is telegraphed 0.8 s ahead.** Never an untelegraphed
  hazard.
- **Lessons from a 3D port of the rope** (`cyanidesayonara/portfolio-site`,
  `src/scripts/walk/leash.ts`): it works at 120 Hz in metres (68 px = 1 m,
  a 5 m leash). Sprints pulled it through thin poles until each segment
  remembered which side of a pole it was on, relaxing above 1.35x stretch
  and during a whirl. It had no height and lay in loops after teleports:
  give the rope height from the start.

Tuning numbers are starting points; 3D scale and latency will need them
retuned.

## Roblox facts that shape the plan

**Evidence for the idea.** 138 million daily users in Q3 2026. "Dog Walk
[2 Player Obby]", one player the dog and one the walker, has 448 million
visits and holds 500 to 1,400 concurrent players with sessions around 8
minutes. It lacks a rope that wraps, tangles and tugs, and an autopilot
human: that is POLR's edge, and it only counts if it survives latency.
Physics sandbox was the fastest-growing sub-genre from May to November
2026; party games grew too.

**The leash.** `RopeConstraint` only limits distance between two points;
it does not collide or wrap. The rope must be custom Luau verlet, drawn
with Beams or thin parts. Constraint properties do not replicate client to
server, and physics replication sends only positions and velocities. A
workable split: the server runs the authoritative rope for every pair
(needed for ropes of different players to tangle) and the autopilot
humans; each client also runs its own pair's rope so the tug feels
immediate, and blends to the server's. **The risk that decides
everything:** at 100 to 200 ms the dig-in and the whirl may feel late or
rubbery.

**Camera and rigs.** A scripted high three-quarter camera keeps the rope
readable and still looks like Roblox. Avatars are humanoid, so the dog is
a custom rig and the human an NPC.

**Discovery.** Most players come from Home's "Recommended for You", which
since June 2026 ranks by play-through rate and first-play bounce, then
play days, playtime, co-play with friends, sessions and spend over day 1,
days 2 to 7 and days 8 to 28. Ads get a game considered; the ranking only
counts players from Recommended. Ads Manager "Maximize Plays" costs about
$0.007 to $0.008 a play and about $0.019 per new user: **$100 buys roughly
5,000 to 13,000 plays.**

**Money.** A creator keeps roughly 30 cents of each dollar spent: 70
percent of a game pass or developer product, then DevEx at $0.0038 per
earned Robux ($0.0054 since June 8, 2026 on purchases by age-verified US
adults, only if no player can spawn as an R6 avatar). Cash-out minimum
30,000 earned Robux ($114); DevEx needs age 13+, a verified email, a DevEx
account and a W-8 form for non-US creators. Premium Payouts ended July 24,
2025; Creator Rewards replaced them and are small for a small game.
Rewarded video needs an ID-verified creator and 2,000 monthly unique
visitors and adds 5 to 10 percent by Roblox's own estimate. Median DevEx
creator earnings to June 2026: about $1,500 a year. Estimate: 1,000 visits
a day at 0.8 Robux per visit is about $3 a day, which is roughly that
median.

**Audience.** Age-checked daily users, late September 2026: 34 percent
under 13, 37 percent 13 to 17, 29 percent 18+, so most players are under
18 and about a third under 13; most Roblox spending still comes from
under-18s. A game held at 16+ reaches only a slice of the platform, which
is why the Select and Kids step is planned.

**Tooling.** Rojo or Studio's Script Sync keeps `.luau` files in git;
Luau Language Server checks them; Studio has a built-in MCP server for
agents. Headless tests and CI are much harder than in Godot; most testing
happens in Studio play sessions, so Santtu plays more by hand. His
playtesting time is the scarce resource.

## Rules you must follow

- **Content rating.** Fill Roblox's questionnaire or the game is
  restricted for everyone. **Launch at 16+** ("Content May Vary", from the
  first question alone), then take the planned step to Select and Kids
  (next section). Chat requires an age check.
- **No hangouts.** Since May 19, 2026 a game whose main activity is
  chatting or interacting with others, or that says so, is 16+ only and
  kept out of Kids and Select. The park is rounds and goals, and never
  calls itself a hangout.
- **Player data stays inside Roblox.** No player identifiers or chat sent
  to outside analytics, Discord bots or mailing lists (that would put
  Santtu in COPPA and GDPR scope; a reading, not legal advice).
- **Monetization.** Fixed cosmetics only (breeds, collars, coats, leash
  colours) as passes and products; no paid random items (if ever used they
  need exact odds, no worthless outcome and a `PolicyService` block where
  banned); no pressure promotions such as "LAST CHANCE"; nothing that buys
  a win. The kid-safe version of these rules is in the content brief.
- **IP.** Roblox gets a perpetual, sublicensable licence to anything
  uploaded, including for AI training: upload only what Santtu accepts
  licensing that way. No "Roblox" or "Blox" in the title. Real Barcelona
  place names are fine; real brands are not. Trademark-search the title
  (POLR 1 was retitled from "Touch Grass" after a collision).

## The step to Roblox Select (9 to 15) and Kids (5 to 8)

16+ is the starting gate, not the target. The step to under-16s is
planned work, started as soon as the 16+ build is live. What Roblox
requires ([Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select),
[Publishing](https://create.roblox.com/docs/production/publishing/publish-games-and-places)):

1. **Government-ID verification** of the creator account (Santtu).
2. **Two-step verification (2FA)** on that account.
3. **A refundable 1,000 Robux fee, or two months of Roblox Plus.**
4. **The full content questionnaire**, every question answered, giving a
   Minimal, Mild or Moderate rating. Aim for Minimal, Mild at most (the
   brief below), and check on the Kids and Select page which ratings each
   band admits before submitting.
5. **100 unique plays from "highly engaged" age-checked 16+ players within
   60 days.** The 16+ launch and its ad test produce these, so start the
   evaluation while that traffic is arriving rather than after it.
6. **A safety review** by Roblox.

Santtu can do steps 1 to 3 before the 16+ launch; they cost no build
work. The game is never described as a hangout (that keeps it out of
Kids and Select for good), and nothing in it depends on chat.

### Content brief: aim for a Minimal or Mild rating

Build the prototype to this from the start, so the step needs no rework.

- **Marking, softened.** POLR 1's dogs pee and poop. Here, marking is a
  cartoon sniff-and-mark: the dog sniffs, a small puff of colour (a
  Trencadis-tile burst in her collar colour) marks the spot and a flag or
  paw stamp stays there. No liquid, no squat pose, no droppings and no
  bagging. Better still, lead with swaps that are just as doggy: **dig**
  (up comes a bone or a lost ball), **fetch** (bring the ball to your
  human), **sniff** (find the hidden thing), **stick** (carry the biggest
  stick home). Goal examples: "Sniff out 3 treasures", "Dig up the lost
  ball", "Tag 5 lampposts". Check how the questionnaire's current wording
  rates bodily-function humour before keeping any marking at all.
- **No phone-scam or pickpocket themes.** POLR 1 has a pickpocket who goes
  for your human's phone; leave him out, along with scams, theft, bars,
  drinking and anything a parent would flag. The phone stays as the joke
  it is (your human never looks up), not as a target for crime.
- **Slapstick, not harm.** The whirl, the fling and humans bumping into
  each other stay, as soft cartoon tumbles: nobody is hurt, no blood, no
  crying, everyone gets up with a "Whoa!". Soft failure is already a POLR
  pillar.
- **No chat-centred play.** Every goal is met by playing, never by talking.
  Use Roblox's own chat with its filters and age rules; add no custom text
  entry, no player-written signs or names shown to others beyond Roblox's
  display names, and quick emotes (a bark, a tail wag) instead of typed
  messages for play signals.
- **Kid-safe monetization.** Fixed-price cosmetics only, each shown in full
  before purchase; no random items at all; nothing that buys a win, an
  advantage or a skip; no timers or "LAST CHANCE" pressure; no prompt that
  interrupts play to sell; prices clear in Robux. A purchase never gates a
  friend's fun.
- **Kid-safe promotion.** Ads, thumbnails and the game page suit all ages
  ([Promoting Items to Younger Audiences](https://en.help.roblox.com/hc/en-us/articles/47965190783892-Promoting-Items-to-Younger-Audiences));
  no fake buttons, no "free Robux", no claims the game cannot keep; brand
  deals only through Ads Manager.
- **Data.** Nothing about players leaves Roblox (already a rule above);
  this matters most for under-13s.

### Does POLR's dry voice still fit 9 to 15?

Mostly yes, if it is carried by what happens rather than by wordplay.
POLR's humour comes from the situation (a human who never looks up from
the phone, a dog who knows better), and that reads at any age: every kid
knows a grown-up glued to a phone. What changes:

- **Shorter and plainer.** One idea per line, everyday words, no irony
  that needs adult context. "He hasn't looked up since Tuesday." works;
  references to work, money or dating do not.
- **Fond, never mean.** The dog teases her human; the joke is never on a
  player.
- **The physics does the loud part.** Dry captions over big slapstick is
  the right mix for 9 to 15, who enjoy louder humour than POLR 1 aims at.
- **For Kids (5 to 8), lean on pictures.** Many cannot read fast: goals as
  icons with two or three words, sounds and animation over text.

## Look and voice

- **Palette** (POLR 1 `hud/ui_kit.gd`): navy `#14203d` (deep `#0b1430`,
  raised `#1d2c52`), saffron `#ffb020`, turquoise `#1fc9b7`, magenta
  `#e5487a`, leaf `#8bcb3c`, ink `#f4f1ea`, cream `#fff1d6`. Low-poly parts
  in these colours, with panot pavement tiles and broken-tile mosaic on
  benches and fountains. No glowing neon borders, gradient-text headings
  or walls of pill badges.
- **Fonts:** Bricolage Grotesque (headings) and Inter (body) if Roblox's
  font library has them, otherwise the nearest built-in face.
- **Voice:** dry, fond, from the dog's side; American English; short.
  Goals are sentence-case instructions to the dog ("Dig up the lost
  ball"); shouts are short capitals; speech starts with a capital; scores
  read "found! +3". Written for 9 to 15 as described above. Say "leash",
  never "lead", and "your human". Catalan place names
  with an English gloss. No emoji, no serial comma.
- **Audio:** POLR 1's synthesized music can be rendered to files with its
  `tools/bake_music.gd` and uploaded, subject to Roblox's audio moderation.

## Scope, time-boxed

The aim is a number, not a launch. Proposed boxes, for Santtu to confirm:

1. **Rope spike (gate).** At most about two weeks. Go or no-go before any
   other work.
2. **Prototype.** At most about four weeks after a go:
   - one small low-poly park (Ciutadella or a plaça): grass, paths, a
     fountain, lampposts and benches as rope snags;
   - one dog rig and one human NPC walking a loop with a phone, with the
     leash conversation reduced to: pull leads, hauling drains patience, a
     telegraphed "Hey!" and a yank;
   - up to about 12 players, each a dog with their own human; one round
     type of three to five minutes with three rotating goals and a
     scoreboard; ropes of different pairs tangle, catch on lampposts and
     whip humans into each other;
   - one fixed cosmetic pass, only to see purchase intent;
   - everything built to the content brief above.
3. **Ad test.** Publish at 16+ after POLR 1 1.83 is on CrazyGames and
   Santtu says go, spend about $100 on "Maximize Plays", and read the
   numbers for 28 days after the first ad players arrive.
4. **Select and Kids.** Submit for Select (9 to 15) and Kids (5 to 8) as
   soon as the requirements above are met, so the 100 engaged 16+ plays
   fall inside the ad test's traffic. If the test fails its thresholds,
   decide with Santtu whether to stop or to try once more with the younger
   audience.

Out of scope until the test passes: more maps, the asymmetric duo mode
(one player the dog, one the human on a phone minigame), rewarded ads, a
monetization catalogue.

## Pass thresholds (set before the test, signed off by Santtu)

Proposed, from the POLR 1 research:

- Day 1 retention of players from Recommended for You: 15 to 20 percent or
  better.
- 28-day retention: no number proposed yet. Propose one with Santtu before
  the test; day 7 can serve as the early read.
- First-play bounce: under about a third.
- Average session: over 8 minutes (the Dog Walk benchmark).
- Like ratio: above 70 percent (secondary).

Any one well below its threshold means stop. Also a stop: the networked
tug feels mushy even with client prediction, or the round only works as a
hangout. Write the final numbers into the repository before publishing,
so the result cannot be argued with afterwards.

## What Santtu wants from you first

1. **The Luau rope spike.** A custom 3D verlet leash in Roblox Studio
   that wraps and slips off poles with segment-against-cylinder contacts
   and stick-slip friction (no separate wrap bookkeeping), with height, two
   or more ropes tangling, server authoritative with client prediction for
   your own pair. Run it under Studio's network simulation at about 100 and
   200 ms and report: does the dig-in feel immediate, does a wrap hold and
   release honestly, does a whirl survive, and what the solver costs per
   server frame with 12 pairs. Use POLR 1's `entities/leash.gd` as the
   specification and `tests/test_wrap.gd` as the acceptance list. Deliver
   a short write-up with a clear go or no-go and a feel card of 3 to 5
   things Santtu can try in a Studio play session.
2. **A prototype plan:** the order of work, code layout (simulation apart
   from presentation, any number of pairs, one record per world object
   saying what it does to the rope), how it is tested without Godot-style
   CI, what Santtu must set up himself (account with an age check, ID
   verification, 2FA, the fee or Plus, creator settings, Ads Manager
   credit), the thresholds above made final, and a draft of the full
   questionnaire answers against the content brief.

## Questions left for this project to decide

- The final time boxes and thresholds, including a 28-day number.
- Rope networking: prediction and reconciliation, tick rate, and how much
  rope state crosses the network.
- The camera: height, follow, behaviour round a pole.
- Round design: player count, length, goals, whether pairs compete,
  cooperate or both, and how points carry over.
- The title (with a trademark search) and how it names its link to POLR.
- How the low-poly look is built (Studio parts, scripted Blender meshes,
  or both) and which fonts exist.
- Whether Select and Kids are submitted together or Select first, and
  whether marking stays at all or dig, fetch and sniff replace it.
- Whether the pass thresholds should be read separately for the 16+ and
  the under-16 audiences.

## Sources

POLR 1 repository (`cyanidesayonara/path-of-leash-resistance`):
`AGENTS.md`, `PROJECT.md`, `docs/polr2.md`, `entities/leash.gd`,
`entities/human.gd`, `main.gd`, `hud/ui_kit.gd`, `tests/test_wrap.gd`.
Portfolio site: `cyanidesayonara/portfolio-site`, `src/scripts/walk/`.

Roblox official: [DevEx](https://create.roblox.com/docs/production/monetization/developer-exchange),
[DevEx help](https://en.help.roblox.com/hc/en-us/articles/13061189551124-Developer-Exchange-Help-and-Information-Page),
[monetization overview](https://create.roblox.com/docs/get-started/monetization),
[Creator Rewards](https://create.roblox.com/docs/creator-rewards),
[engagement payouts deprecation](https://create.roblox.com/docs/production/monetization/engagement-based-payouts),
[rewarded video](https://create.roblox.com/docs/production/promotion/rewarded-video-ads),
[ads revenue expectation](https://devforum.roblox.com/t/more-creators-can-now-use-rewarded-video-ads/3838678),
[Discovery](https://create.roblox.com/docs/discovery),
[algorithm update](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575),
[Ads Manager benchmarks](https://devforum.roblox.com/t/ads-manager-updates-home-search-combined-new-benchmarks-and-sunsetting-the-classic-flow/4084863),
[content ratings](https://create.roblox.com/docs/production/promotion/content-ratings),
[Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select),
[age-restricted content](https://en.help.roblox.com/hc/en-us/articles/15869919570708-Age-Restricted-Content-on-Roblox),
[paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items),
[promoting to younger audiences](https://en.help.roblox.com/hc/en-us/articles/47965190783892-Promoting-Items-to-Younger-Audiences),
[Terms of Use](https://en.help.roblox.com/hc/en-us/articles/115004647846-Roblox-Terms-of-Use),
[name and logo guidelines](https://en.help.roblox.com/hc/en-us/articles/115001708126-Roblox-Name-and-Logo-Guidelines),
[RopeConstraint](https://create.roblox.com/docs/physics/constraints/rope),
[rope replication](https://devforum.roblox.com/t/rope-owned-by-player-does-not-replicate-length-changes-to-the-server/394601),
[network ownership](https://create.roblox.com/docs/physics/network-ownership),
[Script Sync](https://create.roblox.com/docs/scripting/sync),
[creator economics 2026](https://about.roblox.com/newsroom/2026/09/global-impact-of-creation-on-roblox),
[Q3 2026 shareholder letter](https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm).

Third party: [RoVitals: Dog Walk](https://rovitals.com/game/99758842280353),
[SpawnRadar: Dog Walk](https://www.spawnradar.com/games/7073604286/dog-walk-2-player-obby),
[TweakTown](https://www.tweaktown.com/news/113585/robloxs-top-10-creators-averaged-dollars65-7-million-each-while-the-median-made-dollars1500-and-roblox-everywhere-is-the-fix/index.html),
[Studio Insights](https://www.studioinsights.net/numbers),
[Huntlox](https://huntlox.com/blog/how-much-do-roblox-games-make),
[ROLearn genre shifts](https://rolearn.dev/trend-reports/genre-shift-2026-predictions/),
[Rojo guide](https://www.rocode.app/guides/cursor-roblox-studio).
