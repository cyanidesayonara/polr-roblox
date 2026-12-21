# Un, dos, tres, pica paret (One, two, three, touch the wall)

*Your human is walking to the wall. He has no idea la iaia is watching.*

The Catalan playground game (red light, green light elsewhere), with
your human as the piece you move. Built 2026-12-21 (BACKLOG item 42);
this page is the round as built.

## The round

- **Players:** 2 to 8 pairs. Works at two.
- **Time:** 3 minutes.
- **La iaia** (grandma) stands at the middle of the west wall with her
  back to the plaça and counts "Un... dos... tres... PICA PARET!" in a
  bubble over her head, at a pace of her own: a count lasts 2.4 to 5.2
  seconds, its four words spread evenly over it. On "PICA PARET!" she
  turns round and looks for 2.2 seconds, then turns back and counts again.
- **The lanes:** every human walks a lane of his own, from a dashed start
  line west of the east tree to a dashed line by the west wall (21.4 m),
  touches the wall and walks back to the start for another go, eyes on his
  phone the whole way.
- **Caught:** while she looks (after the first 0.35 s, as she turns), a
  pair on its way in whose human walks faster than 0.3 m/s, or whose dog
  runs faster than 0.9 m/s, for a tenth of a second is caught: "CAUGHT!
  BACK YOU GO", and the human turns back toward the start for 4 seconds.
  A dog that only sways, a human walking back out, and a human who set off
  for the wall while she was already looking are let be.
- **Score:** 5 points a touch, 2 more for a clean trip (not caught since
  the last touch).

## Why the leash makes it

- **Your human never stops on his own.** A bark makes him look up from
  his phone and stand for 3.2 seconds: bark just before she turns. Bark
  too early and he walks on while she is still looking. Plant (hold) to
  brace, and the leash conversation stops him too, if it comes to that.
- **Your dog must freeze as well,** at the end of a leash that may still
  be swinging.
- **Your human is slow:** 1.35 m/s, 16 seconds a lane. Every count you
  let him walk is ground; every catch costs about 8 seconds.

## Controls

- Stick: move. Plant (hold): brace. Bark: your human stands (1 s
  between barks, only to stop a burst).

## The plaça

- Eight lanes across the plaça, east to west, a meter clear of the
  fountain, benches, lampposts, bollards and trees (tested). Past eight
  pairs, lanes are shared.
- The start line sits west of the east tree: a dog that wound her leash
  round its trunk held her human there for a whole round in the first
  bot game.

## Networking

- The lanes are applied on the server and every client alike
  (`SimWorld.lanes`), so the route never travels; a test shows a client's
  human predicted to the millimeter. A catch turns the human back on the
  server, and the next snapshot carries it. A bark's stop is carried the
  same way, as Tag's is.
- La iaia's count comes ten times a second with the round's message; the
  client carries it on between messages so her words land on time.

## Bots

Bots walk their human in a step ahead, bark him still just before she
turns (easy bots sometimes after, and get caught), stand still while she
looks, and walk him back out on the wall side, clear of the start line's
tree. Four bots touch the wall about 12 times a round.

## Feel test (two players)

1. Can you tell when she is about to turn, and does barking just before
   it feel like a skill?
2. Is being caught funny or annoying?
3. Does anyone plant instead of barking, and does it work?
