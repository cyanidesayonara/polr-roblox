# Launch kit (BACKLOG item 29)

Drafts for Santtu. The game is live (early access, 16+); what here is not
on its page yet is listed at the end. Each step below that touches
Roblox needs Santtu's yes, and happens in the Creator Hub.

## Metadata

Search is semantic and a mismatch between the page and the game causes
bounces (docs/research/roblox-party-game-lessons.md, lesson 13), so this
describes only what is in the game. Updated 2026-12-21 for the Christmas
early access (`CHECKLIST.md`): the round list must match the rounds left
on, so drop the line of any round in `RoundsOff` and mind the "seven".

**Title:** Leash Fiesta: A Path of Leash Resistance Game (decision 18;
Roblox accepted it on 2026-12-23).

**Description** (drafted 2026-12-26 for Santtu to edit; the page was given
the text before this one on 2026-12-22). 908 characters, as the page is said
to take about 1,000. Only the first lines show at first, so the opening
paragraph has to say what the game is by itself:

> You are a dog. Your human is on the phone. The leash between you is a
> real rope.
>
> Run, plant your paws and whirl your human round a lamppost in a sunny
> Barcelona plaça (square). Your leash wraps, tangles and pulls, and so does
> everyone else's.
>
> Seven quick rounds, and you vote for the next one:
>
> - Fetch frenzy: dig up bones and carry them home
> - Tag: touch a dog, or wrap your leash round their human
> - Tangle: more knots, more points
> - Square football: two teams, one big ball
> - The loop: three laps, human in tow
> - Red light, green light: freeze when Grandma looks
> - Christmas log: bark by the log, then grab the presents
>
> You start as Millie. Goals earn you eight more dogs. There is nothing to
> buy.
>
> Up to 8 players, and bots fill the square when it is quiet. Phone, tablet
> and computer.
>
> WASD or stick to run, Space or PLANT to plant, E or BARK to bark.
>
> Early access. A Path of Leash Resistance game.

Changed from the text on the page: it opens on the joke instead of the
rules, says "up to 8 players", counts the dogs and says there is nothing to
buy. That last line has to go if a pass is ever sold (`Coats.PASS_ID`).

**Genre:** Party and casual, with minigames as the subgenre if the
Creator Hub list offers it. Check the current list when publishing, as the
names change.

**Device support:** phone, tablet and computer. A controller
works (left stick, R2 or B to plant, A or X to bark), but nobody has tried
it on a console yet, so leave console off until someone does.

**Maturity questionnaire (draft answers, for Santtu to confirm):** no
violence beyond cartoon tag (dogs touch each other), no blood, no crude
humor, no romance, no gambling or paid random items, no free-form user
content beyond Roblox chat, and one fixed-price cosmetic pass hook that is
off (`Coats.PASS_ID = 0`). Expect the Minimal rating.

## Promo text

Drafts for Santtu, 2026-12-26. Nothing is posted.

**One line** (a link, a bio, the caption of the new video):

> You are a dog. Your human is on the phone. Whirl them round a lamppost.

**A post, for friends:**

> I made a Roblox game. You are a dog, your human is on the phone and the
> leash between you is a real rope that wraps round lampposts, benches and
> other people. Seven quick party rounds in a sunny Barcelona square, on
> phone or computer. It is early access, free and 16+ for now.

**What is new** (for the build with the soft shadows; the first four lines
are live since 2026-12-26):

> - Leashes are solid and easy to follow
> - What your dog picks up stays in her mouth
> - Bones, balls and big sticks look worth digging for
> - Warmer, calmer light over the square
> - Dogs and humans stand on soft shadows

Leave out a line whose build is not published yet.

## Icon

Two 512 by 512 drafts, from the headless renderer with the wordmark set
over it (`lune run tools/icon`, then `tools/icon_wordmark.py`, which
says where to get the font):

| File | Shows | When |
|---|---|---|
| `icon.png` | Millie planted on the plaça's paving, her red leash up to your human on the phone; LEASH FIESTA above | All year |
| `icon-christmas.png` | The same with her hat, his beanie and scarf and the plaça's lights | Until Reis (6 January) |

Both read at 100 px. The figures are stand-ins built from
`src/client/pair_view.luau`'s numbers, and the renderer is not Roblox's
lighting, so a capture of the same pose from Studio would be truer; the
lettering follows docs/SERIES.md (Bricolage Grotesque, the leash red and
the ink, cream rim, brown drop, a slight upward tilt) but leaves off the
series line, which cannot be read at icon size. Santtu's call whether
that is allowed.

## Thumbnails

Three scenes, 1920x1080, posed with the game's own dogs, humans and plaça
and drawn by the headless renderer (`lune run tools/thumbnails
--scene=whirl`, with `--festive` for the Christmas one):

| File | Shows | Order |
|---|---|---|
| `thumb-whirl.jpg` | Millie stands, her leash round the lamppost, your human in the air; Lola tilts her head at it | 1: what no other game has |
| `thumb-cross.jpg` | Millie and Pipa run at you, their leashes crossed, Pep behind | 2: the party |
| `thumb-dogs.jpg` | All nine dogs on one human's leashes | 3: what there is to earn |

Each has a `-christmas` twin (hats, scarves and lights) to use until Reis (6
January).

They are posed, and the renderer is not Roblox's lighting: they show what is
in the game, in moments that happen in it (the ninefold dog walk is a group
picture). A capture of people playing, from a 1920x1080 Studio or client
window, is still worth adding. Leave each thumbnail live at least 7 days
before judging it, as the personalization needs that long.

## Gameplay video

`out/launch/gameplay-draft.mp4` (30 s, 1920x1080, no sound, not in git):
two takes of bots-only play with the same follow camera. It is a draft.
Studio's recorder drops frames (418 of about 1,000 in one take), the camera
is a stand-in for a director, and bots do not show off whirls and wraps the
way players do. For the real one, record a session with people at full
frame rate, for example with the Roblox client's own recorder, and keep it
to what a player sees.

## How the old captures and the video were made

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

- Put the new description on the page, upload the thumbnails and film and
  upload a new video.
- Nominate the game for Standout Games once it is live.
- After a day live: the Referral Rewards banner and an invite notification
  string (item 28), the Configs keys (items 27 and 34) and the real-phone
  soak (item 26).
