# Publishing checklist: early access for Christmas

A quiet early access, not a 1.0: no ads, no paid items, no announcement
beyond friends. (Since 2026-12-27 a few small ads are allowed:
`FIRST_PLAYERS.md`.) Every step that touches Roblox is Santtu's, in Studio or
the Creator Hub; the agent prepares and fixes. Roblox's screens get
renamed often, so where a step names a menu, look for its nearest match.

Roblox has no review queue before a game goes public. What it does have:
the content questionnaire (needed before the public can play), moderation
of uploaded images and video (usually minutes, after upload) and account
checks for creators (two-step verification, and sometimes an ID or age
check). Check the Creator Hub's dashboard on day 1 in case it asks for
something that takes a day.

**Who can play, from Roblox's own pages** (read 2026-12-22:
[Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select),
[Publishing](https://create.roblox.com/docs/production/publishing/publish-games-and-places)):

- **Before release:** up to 10 invited friends can preview it (Studio, File,
  Invite early testers), with a watermark.
- **At release:** age-checked players of 16 and over, and trusted friends.
  Needs an account at least two days old, an age check and one question of
  the questionnaire. Manage Audience has a Friends switch: on, only friends
  can play. Advanced Settings can keep the game out of recommendations.
- **Under 16:** needs a government ID check, two-step verification, the
  whole questionnaire, a refundable one-time fee of 1,000 Robux (or two
  months of Plus or Premium), a safety review and 100 different plays by
  highly engaged players of 16 and over within 60 days. Such a player has,
  among other things, bought something on Roblox in the last 60 days, so
  friends new to Roblox will not count.

## Day 1 (Dec 22): decide and playtest

1. **Decision 7.** Done: Santtu said go on 2026-12-22 (decision 17).
2. **The title (decision 18).** Done: "Leash Fiesta: A Path of Leash
   Resistance Game", saved on Roblox 2026-12-23. Searched the day before:
   - USPTO (all marks, live and dead): none with both "leash" and "fiesta";
   - EUIPO: none for "leash fiesta";
   - Roblox's game search: none.
   These are searches for the words, not a lawyer's opinion, and national
   registers outside the US were not searched. The series' name has a near
   match: THE PATH OF LEASHED RESISTANCE, US serial 90257607, live, class
   41, for physical fitness instruction, not games.
3. **Playtest.** Done (Santtu, 2026-12-22: fun). Section by section it is
   still in `docs/playtest-2026-12-21.md`, for `main`.
4. **Rounds that fail** do not hold up the launch: they go off with the
   launch-day switch (below). Fetch frenzy can never go off; it is the
   round a lone player plays.

## Day 2 (Dec 23): merge, publish privately, phone

5. **Merge.** Done 2026-12-22, pull request 66.
6. **Build the place** from `main`: `rojo build -o leash-fiesta.rbxl`,
   then open it in Studio.
7. **Set Net's attributes** (ReplicatedStorage, Net, Properties,
   Attributes):
   - `Scheme`: unset or "A".
   - `Bots`: unset or true.
   - `Round`: unset. A value here locks one round for every server.
   - `Festive`: unset, so the lights follow the date (December to 6
     January).
   - `RoundsOff`: the rounds the playtest turned off, for example
     "Wall, Tio"; unset for none. The Configs key below overrides it
     live, so this is only the starting point.
8. **Game settings** in Studio (File, Game Settings):
   - Security: Enable Studio Access to API Services, so Wins, goals,
     collars and dogs save while testing in Studio.
   - Leave everything that sells off: no game passes, no developer
     products (`Coats.PASS_ID` stays 0).
9. **Publish privately.** File, Publish to Roblox, a new experience,
   named after the title from step 2. Leave it Private.
   Created 2026-12-22 (place 128697640891383), private, with its page text.
   Server size set to 8 on 2026-12-23. Left: the build with the new name.
   Then in the Creator Hub, the place's settings: server size 8 (the
   plaça seats eight pairs; bots fill to four).
10. **Phone check** (BACKLOG item 26), on the OnePlus 7T Pro through the
    Roblox app (a private game plays for its owner):
    - the 15-minute soak in `docs/TOOLING.md`: frame rate steady, no
      heat throttling, no crash, memory flat;
    - the title, a round of each round still on, the menu and the
      scoreboard on a phone screen;
    - leave and rejoin: Wins, goals, collars and dogs are still there.
    A crash or a frame rate under 30 is the one finding that should move
    the date.

## Day 3 (Dec 24): go public

11. **Configs** (Creator Hub, the experience, Configs). Create the keys
    the server reads (`src/server/analytics.luau`); unset keys keep the
    game's own values, so only these two are needed now:
    - `RoundsOff` (string): same as step 7. Changing it takes effect at
      the next round on every server, without republishing, so it is
      the way to pull a round that breaks after launch. "" turns all
      rounds back on.
    - `BotLevel` (string): "auto".
    Later, to try on a phone: `FigureShadows` (boolean), false to spare the
    dogs and humans their sun shadows if frames drop (BACKLOG item 71).
12. **The content questionnaire** (Creator Hub, the experience,
    Audience or Maturity): answers in `README.md`, "Maturity
    questionnaire". Tió de Nadal is the family version: dogs sing and he
    gives presents; nothing scatological, no stick. Expect the Minimal
    rating.
13. **The page** (Creator Hub, the experience, Overview or Places):
    - description: the "Description" in `README.md`;
    - genre: Party and casual;
    - devices: phone, tablet, computer. Console stays off until someone
      plays it on one;
    - icon: 512 by 512, needed before going public:
      `icon-christmas.png` (hat, scarf and lights) until Reis, then
      `icon.png`. Upload one and set a reminder for 7 January to swap;
    - thumbnails: `thumb-cross-christmas.jpg`, `thumb-whirl-christmas.jpg`
      and `thumb-dogs-christmas.jpg`, in that order; the same three without
      `-christmas` from 7 January. Each upload is moderated, usually
      within minutes.
14. **Go public.** Creator Hub, the experience, Settings or the
    privacy toggle: Public. Then play it once from a phone that is not
    logged in to Studio.
15. **Tell a few friends.** Invite works from the scoreboard's card, and
    both of you get the Friend coat (item 28).

## Launch week

- **Idle players** leave teams a dog short: set the `AwaySeconds`
  Configs key (a number, say 45) and a bot walks an idle player's dog
  until they move. 0 turns it off. It is off at launch until Santtu has
  tried it (playtest section O).
- **A round breaks:** add it to the `RoundsOff` Configs key. Servers pick
  it up at their next round; the agent fixes it on a branch.
- **The game breaks:** Creator Hub, the experience, Places, Version
  History, restore the last good version, then shut down servers so they
  restart on it.
- **Watch** the Creator Dashboard: the onboarding funnel (Joined to
  SecondRoundEnd), RoundFlow by round and device, FirstRoundWait, and the
  error report. Send the agent anything that looks wrong; nothing leaves
  Roblox.
- **After a day live** (BACKLOG items 28 and 29): the Referral Rewards
  banner, the invite notification string, Standout Games nomination.
- **On 7 January** the lights, hats and scarves come down by themselves;
  Tió de Nadal stays in the rotation unless `RoundsOff` takes it out
  ("Tio").
