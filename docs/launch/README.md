# Launch kit (BACKLOG item 29)

Drafts for Santtu. The game is live (early access, 16+); what here is not
on its page yet is listed at the end. Each step below that touches
Roblox needs Santtu's yes, and happens in the Creator Hub. The published
game is `main` as of 2026-12-27, with BACKLOG items 73 to 82 in it.

## Metadata

Search is semantic and a mismatch between the page and the game causes
bounces (docs/research/roblox-party-game-lessons.md, lesson 13), so this
describes only what is in the game. Updated 2026-12-21 for the Christmas
early access (`CHECKLIST.md`): the round list must match the rounds left
on, so drop the line of any round in `RoundsOff` and mind the "seven".

**Title:** Leash Fiesta: A Path of Leash Resistance Game (decision 18;
Roblox accepted it on 2026-12-23).

**Description** (on the page since 2026-12-26, compared with Roblox's public
game info that day). 909 characters, as the page is said to take about
1,000. Only the first lines show at first, and Roblox asks for the genre and
what the game is in the first sentence:

> A party game where you are the dog. Your human is on the phone, and the
> leash between you is a real rope.
>
> Run, plant your paws and whirl your human round a lamppost in a sunny
> Barcelona plaça (square). Your leash wraps, tangles and pulls, and so does
> everyone else's.
>
> Seven quick minigames, and you vote for the next one:
>
> - Fetch frenzy: dig up bones and carry them home
> - Tag: touch a dog, or wrap your leash round their human
> - Tangle: more knots, more points
> - Square football: two teams, one big ball
> - The loop: three laps, human in tow
> - Red light, green light: freeze when Grandma looks
> - Christmas log: bark by the log, then grab the presents
>
> You start as Millie. Finish goals to earn eight more dogs. There is
> nothing to buy.
>
> Play with friends, up to 8 players. Bots fill the square when it is quiet.
> Phone, tablet and computer.
>
> WASD or stick to run, Space or PLANT to plant, E or BARK to bark.

Changed from the text before it: it opens on the genre and the
joke instead of the rules, has the words people search for (party game,
minigames, friends), says "up to 8 players", counts the dogs and says there
is nothing to buy. That last line has to go if a pass is ever sold (`Coats.PASS_ID`).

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

Read on 2026-12-27: Roblox lists the game as "Content May Vary, 16+", the
rating a game gets when only the questionnaire's first question is answered.
The whole questionnaire has to be filled in for a rating by content. The
rest of the way to under 16 is in `CHECKLIST.md`.

## Promo text

Drafts for Santtu, 2026-12-26. Nothing is posted.

**One line** (a link, a bio, the caption of the new video):

> You are a dog. Your human is on the phone. Whirl them round a lamppost.

**A post, for friends:**

> I made a Roblox game. You are a dog, your human is on the phone and the
> leash between you is a real rope that wraps round lampposts, benches and
> other people. Seven quick party rounds in a sunny Barcelona square, on
> phone or computer. It is early access, free and 16+ for now.

**What is new** (all of it live since 2026-12-26):

> - Leashes are solid and easy to follow
> - What your dog picks up stays in her mouth
> - Bones, balls and big sticks look worth digging for
> - Warmer, calmer light over the square
> - Dogs and humans stand on soft shadows

## Icon

Two, 512 by 512, photographed in Studio on 2026-12-27 with the game's own
figures, plaça and light, with the wordmark set over them
(`tools/icon_wordmark.py`, which says where to get the font):

| File | Shows | When |
|---|---|---|
| `icon.png` | Millie planted on the plaça's paving, her red leash up to your human on the phone; LEASH FIESTA above | All year |
| `icon-christmas.png` | The same with her hat, his beanie and scarf and the plaça's lights | Until Reis (6 January) |

The Christmas one is on the page (seen in Roblox's public data,
2026-12-27).

Both read at 100 px. In the plain one a sliver of the fountain that showed
behind her ear is painted over with the wall beside it. The lettering
follows docs/SERIES.md (Bricolage Grotesque, the leash red and the ink,
cream rim, brown drop, a slight upward tilt) but leaves off the series line,
which cannot be read at icon size. `lune run tools/icon` still draws a
version of the scene without Studio, as the first icons were.

## Thumbnails

Three scenes, 1920x1080, photographed in Studio on 2026-12-26 with the
game's own dogs, humans, leashes, plaça and light:

| File | Shows | Order |
|---|---|---|
| `thumb-cross.jpg` | Millie and Pipa run at you, their leashes crossed, Pep behind | 1: the game at a glance |
| `thumb-whirl.jpg` | Millie looks back as your human, thrown, is yanked by the leash she wound round the lamppost | 2: what no other game has |
| `thumb-dogs.jpg` | All nine dogs on one human's leashes | 3: what there is to earn |

Each has a `-christmas` twin (hats, scarves and lights) to use until Reis (6
January). They show the round leash and the calmer city (BACKLOG items 73
and 74), which are in the published game.

The three Christmas ones are live since 2026-12-27, in this order on the
game's page (seen in Roblox's public list) and all three active on Home, so
Roblox's personalization is trying them out. The older one, drawn by the
headless renderer, is deleted.

When they are swapped, uploading is not enough: the Creator Hub's Thumbnails
page has two tabs (Roblox's guide, read 2026-12-27).

- Home Page: a thumbnail shows only once its Active box is ticked and the
  change saved. With one active everyone sees that one; two or more start
  the personalization.
- Experience Detail Page: its own list and order, uploaded separately. A new
  upload lands on top.

They are posed, in moments that happen in the game (the ninefold dog walk is
a group picture). A capture of people playing is still worth adding. Leave
each thumbnail live at least 7 days before judging it, as the
personalization needs that long.

The kit is in `out/photo/` on Santtu's laptop, not in git: it builds a place
from `src/`, poses a scene in Studio and photographs the window.
`lune run tools/thumbnails` still draws the same three without Studio, for a
rough look only.

## Gameplay video

`out/launch/gameplay-2.mp4` (14 s, 1920x1080, 60 frames a second, no sound,
not in git), uploaded by Santtu on 2026-12-26. Five shots of bots playing:
a whirl round a lamppost (Tag), a bone dug up and carried home (Fetch
frenzy), four leashes in a knot (Tangle), a goal (Square football) and
"FREEZE!" (Red light, green light). It replaces the first one of the same
day, which had the see-through leashes.

Roblox takes 3 video uploads a month and a rejected one counts: 1 is left
until 2027-01-25.

## How the video was made

The kit is in `out/film2/` on Santtu's laptop, not in git. It copies the
game, plays bots-only rounds from fixed seeds one film frame at a time, puts
the camera on rails and hides the interface.

1. Find moments in the rounds without Studio, then look at each shot with
   the headless renderer until the framing is right.
2. Play one shot at a time in Studio, each film frame drawn twice, while
   ffmpeg records the window. A strip under the picture carries the frame's
   number, so a missing frame shows. A shot takes about 15 s of play.
3. Keep one picture for each film frame, crop to 16:9 and join the shots.

The renderer does not draw the words over people's heads, so check in the
first take that "FREEZE!" and the like are in the picture.

## Waits on Santtu's yes

- Upload the new thumbnails, once items 73 and 74 are published, and take
  the old whirl down.
- Nominate the game for Standout Games.
- After a day live: the Referral Rewards banner and an invite notification
  string (item 28), the Configs keys (items 27 and 34) and the real-phone
  soak (item 26).
