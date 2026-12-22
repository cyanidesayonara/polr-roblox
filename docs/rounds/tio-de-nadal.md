# Tió de Nadal (the Christmas log)

*He has a face, a red cap and a blanket. Sing to him and he brings presents.*

The Catalan Christmas log: a little log with a painted face, a red
barretina (the Catalan cap) and a blanket, who is sung to at Christmas
and brings sweets for it. Here the dogs do the singing. Built 2026-12-21
(BACKLOG item 43); this page is the round as built.

## The round

- **Players:** 2 to 8 pairs. Works at two.
- **Time:** 3 minutes.
- **The tió** sits in the plaça's north-east corner, 5 m off the humans'
  loop, so a dog must tow her human over to sing to him.
- **The song:** a verse lasts 8 seconds, its four lines in a bubble over
  his head ("Tió, tió...", "bring torró...", "nuts and mató...",
  "TIÓ!"), with the presents the verse has earned so far under it.
- **Singing:** a bark within 2.2 m of him counts, at most 4 a dog a verse
  and half a second apart. No rhythm to keep: a round trip to the server
  would make one unfair.
- **Presents:** at the verse's end he drops 1 present, and 1 more for
  every 3 barks counted, up to 6, 1.6 to 4.5 m round him, never more than
  12 lying about. A silent verse drops nothing. Three in ten are gift
  boxes, the rest bars of torró (nougat).
- **Giving:** a dog picks up the present she stands on (one at a time)
  and gives it when she reaches her own human's feet (within 1.5 m).
  Torró 1 point, a gift box 3. Singing earns nothing on its own.

## Why the leash makes it

- **Your human is on his loop,** and the tió is not. Sing from close by
  and your human is dragged off his way; run a present back and the
  leash decides how far you have to go.
- **Everyone's singing helps everyone,** and then it is a scramble. Sing
  hard to make a big drop, or wait at the edge to steal the first box.

## Controls

- Stick: move. Bark: sing (near him). Plant (hold): brace, as always.

## The plaça

- He is not solid and changes nothing in the layout. Presents that would
  land in a lamppost or a bench are pushed clear of it.

## Networking

- Presents, who carries what, the verse's time and its count come ten
  times a second with the round's message ("N"). The client carries the
  song on between messages and draws a carried present on its dog.
- Barks are counted by the server where it has the dog, as every round's
  bark is.

## Bots

Bots tow their human to the tió and sing, chase any present within 7 m,
and carry it home. Four bots score about 140 points a round from about 90
presents.

## Feel test (two players)

1. Do you sing together on purpose, or only grab?
2. Is carrying a present back to your human satisfying, and does the box
   stamp land?
3. Does your human being dragged off his loop feel like part of it?
