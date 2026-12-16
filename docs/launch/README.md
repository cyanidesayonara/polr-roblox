# Launch kit (BACKLOG item 29)

Everything here is a draft for Santtu. Nothing has been uploaded or
published: each step below that touches Roblox needs his yes, and he does
it in the Creator Hub himself.

## Metadata

Search is semantic and a mismatch between the page and the game causes
bounces (docs/research/roblox-party-game-lessons.md, lesson 13), so this
describes only what is in the game today: Tag and Fetch frenzy, bots, coat
colors and the Friend coat. Square football, Tangle and The loop are not
mentioned until they ship.

**Title (working):** Leash Party. The title is still an open question in
docs/PLAN.md (a trademark search and how it names its link to POLR), so
settle it before publishing.

**Short description (first lines, which show on the game page):**

> You are a dog on a leash, and your human is on the other end. Run, plant
> your paws and whirl round lampposts in a sunny Barcelona plaça, and tangle
> the other dogs' leashes in quick party rounds.

**Full description:**

> You are a dog on a leash, and your human is on the other end. Every pair
> in the plaça is tied together by a real rope: pull and your human
> stumbles after you, plant your paws and they swing round you, circle a
> lamppost and the leash wraps it.
>
> Rounds rotate every few minutes:
>
> - Tag: one dog is it. Touch another dog, or wrap your leash round their
>   human, to pass it on. While you are it, bark to stop the humans near
>   you in their tracks.
> - Fetch frenzy: dig up bones and balls round the plaça and bring them
>   back to your human before the others do.
>
> Whirl round a lamppost and let go to fling your human across the square.
> Bot dogs fill the plaça when it is quiet, and they get better as you do.
>
> Controls: WASD or the stick to run, Space or Plant to plant and dig, E
> or Bark to bark. Works on phones, tablets, computers and controllers.
>
> Pick a coat color with C or the Coat button. Invite a friend and you both
> get the Friend coat.

**Genre:** Party and casual, with minigames as the subgenre if the
Creator Hub list offers it. Check the current list when publishing, as the
names change.

**Device support:** phone, tablet, computer and console. A controller
works (left stick, R2 or B to plant, A or X to bark), but nobody has tried
it on a console yet, so leave console off until someone does.

**Maturity questionnaire (draft answers, for Santtu to confirm):** no
violence beyond cartoon tag (dogs touch each other), no blood, no crude
humor, no romance, no gambling or paid random items, no free-form user
content beyond Roblox chat, and one fixed-price cosmetic pass hook that is
off (`Coats.PASS_ID = 0`). Expect the Minimal rating.

## Thumbnails

Three captures from bots-only play in Studio, 1920x1080, with the HUD
hidden and a camera that follows the pairs closest to each other. They
show the game as it is; nothing is painted over or staged.

| File | Shows | Verdict |
|---|---|---|
| `thumb-1-crossed-leashes.jpg` | Two leashes crossed between four dogs by the fountain | Strong: what the game is about |
| `thumb-2-fountain-tug.jpg` | A dog tugging her human past the fountain, others close by | Fair: one leash reads well, little tangling |
| `thumb-3-placa.jpg` | The plaça from above: tree, lampposts, two pairs mid-round | Fair: shows the place more than the play |

Bots rarely tangle for long, so thumbnails 2 and 3 are stand-ins. The best
material will come from a session with people (Santtu and friends, or a
two-client Studio test) wrapping leashes round each other and the
lampposts. Replace 2 and 3 from that, and leave each thumbnail live at
least 7 days before judging it, as the personalization needs that long.

They are upscaled from Studio's 1536x992 window (cropped to 16:9), so they
are a little soft at full size. A capture from a 1920x1080 window would be
sharper.

## Gameplay video

`out/launch/gameplay-draft.mp4` (30 s, 1920x1080, no sound, not in git):
two takes of bots-only play with the same follow camera. It is a draft.
Studio's recorder drops frames (418 of about 1,000 in one take), the camera
is a stand-in for a director, and bots do not show off whirls and wraps the
way players do. For the real one, record a session with people at full
frame rate, for example with the Roblox client's own recorder, and keep it
to what a player sees.

## How these were made

1. `rojo build` a place, Play solo in Studio (three bots join).
2. Hide the HUD and Roblox's core UI from the client.
3. Bind a render step after the camera rig that frames the two pairs
   nearest each other (preferring pairs whose leashes cross) from a low
   three-quarter view, 7 to 16 m back.
4. Record 30 s takes with the Studio MCP server's `video_capture`; the
   files land in `%LOCALAPPDATA%\Roblox\tmp-capture-storage\mcp`.
5. Pull stills and cut the video with ffmpeg:
   `crop=1536:864:0:64,scale=1920:1080:flags=lanczos`.

The recorder stopped answering after four takes (request timeouts) until
Studio was restarted.

## Waits on Santtu's yes

- Settle the title.
- Publish the place, upload the thumbnails and the video, and fill in the
  description, genre, devices and maturity questionnaire.
- Nominate the game for Standout Games once it is live.
- After a day live: the Referral Rewards banner and an invite notification
  string (item 28), the Configs keys (items 27 and 34) and the real-phone
  soak (item 26).
