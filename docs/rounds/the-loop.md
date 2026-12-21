# La volta (The loop)

*First human round the square wins. Your human is not aware it's a race.*

## The round (as built, 2026-12-21)

- **Players:** 2 to 8 pairs. Works at two.
- **Time:** 3 laps, or 4 minutes. Once the winner is in, the rest have
  30 seconds.
- **The course:** the plaça's usual loop round the fountain, 36 m a lap,
  walked the same way round by every human (clockwise seen from above:
  east along the north side first). White chevrons on the paving point
  the way.
- **Staggered start:** each pair races three laps from wherever its
  human stands when the round starts, as on a running track, so nobody
  is moved. The banner keeps your lap and your place.
- **Score:** 10, 7, 5, 3, 2 and 1 for finishing 1st to 6th, plus a point
  for each quarter lap (9 m) walked, so a pair not in by the time still
  scores. Progress is measured along the loop; a human flung across its
  middle gets at most half a meter for the jump.

## Why the leash makes it

- **Your dog is the engine:** pulling ahead on a taut leash tows him
  faster, and a tug that goes on too long starts the conversation ("Hm?",
  "Hey!", "Heel!"); the yank costs time.
- **The skill is a steady pull,** not a hard one: just under the human's
  patience, which runs out after about 4 seconds of hard pulling.
- **Snagging others** is the dirty trick: weave past a lamppost on a
  rival's inside and their leash snubs on it. Their human stops; yours
  walks on.
- **The whirl** is the shortcut: a lamppost whirl flings your human
  ahead at up to 7 m/s, if you aim it down the course. Aim it wrong and
  he lands behind.

## Controls

- Stick: move. Plant (hold): plant, to hold your human back while you
  untangle.
- **Bark:** "Come on!": your human walks 40% faster for 1.6 seconds, once
  every 5 seconds while you race (BACKLOG item 47). The server hurries
  him and the hurry rides in every snapshot with the rest of his state,
  as a bark's stop does in Tag, so each client's prediction keeps step.
  "Come on!" shows over a dog whose bark worked. Bots bark it whenever it
  would work: four bots now finish in about 61 s, 20.4 s a lap.

## The plaça

- The loop as it is: the four corner lampposts are the corners of the
  course. No arches yet; the chevrons show the way.

## Joining and the first 20 seconds

- A late joiner starts at the last checkpoint anyone passed, a lap down.
  Watching the leader go by is the tutorial.

## What it needs built

- Checkpoints and lap counting on the human: small.
- **A human who answers a pull.** Measured before (on a shorter loop):
  a lap took 20.7 s at heel and 19.3 s with the best steady pull, only
  7% faster. Built: in this round a human steps out for a leash pulling
  him the way he walks (`SimWorld.pace`): up to 75% faster at half the
  tension that tries his patience, and no faster past it, while a pull
  past it still wears his patience down to the yank. Measured on the
  36 m course (`tests/scenario/loop_test.luau`): a lap takes 27.7 s at
  heel, 21.6 s with a steady pull (22% faster), and 34.8 s pulling hard
  (six yanks). Without the eager human the same steady pull takes
  25.2 s.
- Start line and finish order: small.
- Network: nothing between pairs except snagging on rivals' leashes,
  which needs leash on leash (6b). Without 6b, the race works but the
  dirty trick doesn't.

## Risks

- The pull is tuned in the sim, not by hand: whether 22% feels like
  towing your human or like holding the stick forward is the feel
  test's first question.
- Without 6b the race is a solo time trial with company.
- Pulling may just be "hold the stick forward". The patience limit
  stops that in the sim (a hard pull loses 13 s a lap); whether a
  player can find the steady pull without being told is for the feel
  test.

## Feel test (two players)

1. Is a steady pull faster than a hard one?
2. Does anyone aim a whirl down the course on purpose?
3. Does losing to a whirl feel funny or unfair?
