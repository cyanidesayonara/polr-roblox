# Tag

*You're it. Your human hasn't noticed.*

## The round

- **Players:** 2 to 8 pairs, every pair for itself. Works at two.
- **Time:** 3 minutes.
- **Start:** one random pair is "it". Their dog wears a saffron bandana
  and their leash glows.
- **Tagging:** the dog who is it tags another pair in one of two ways:
  - **Touch:** her body touches the other dog's.
  - **Wrap:** her leash goes all the way round the other human, so he
    stands inside a coil of it.
  The tagged pair becomes it. The pair that just tagged can't be tagged
  back for 3 seconds.
- **Score:** every second you are *not* it scores a point. A wrap tag
  also scores a 5-point bonus. Most points at the end wins.
- **The end:** a 3-second count; whoever is it when time runs out gets a
  cartoon "Whoa!" tumble and nothing worse.

## Why the leash makes it

- Running away means towing a human four times her weight who walks at
  1.35 m/s and won't look up. A dog alone runs at 4.85 m/s. Within the
  5 m leash she is fast; at the end of it she is towing him, and towing
  is slow.
- So the chase is about **your human's route**, not your dog's legs.
  You flee by staying on the far side of him and using lampposts as
  shields.
- **The wrap tag** is the skill move: circle another human once (about
  15 m of running) and he's yours. A whirl round a
  lamppost flings your human across the square, a getaway that costs
  you control for a moment.
- **Plant** holds your human still, so the one who is it can't count on
  where you'll be. It also starts the tug conversation ("Hm?", "Hey!",
  "Heel!"): plant too long and the yank pulls you to his heel, which
  is exactly where the hunter is aiming.

## Controls

- Stick: move. Plant (hold): plant.
- **Bark:** if you are it, every human within 3 m looks up from the phone
  and stops for 1 second (5-second cooldown). A stopped human is easier to
  wrap. If you're not it, Bark is just a "Woof!".

## The plaça

- The grey-box plaça as it is. The four corner lampposts and the
  fountain are the shields and the whirl posts.
- Humans walk the loop one to a corner, and every second one walks it the
  other way, so the pairs meet twice a lap without anyone steering them
  together. (Walking the same way, two humans 10 m apart would stay 10 m
  apart forever, out of a 5 m leash's reach.)

## Joining and the first 20 seconds

- A late joiner takes a free seat at once, not it, with a 3-second
  "can't be tagged" glow. No tutorial: the bandana, the glow and the
  "You're it!" banner say everything.

## What it needs built

- Dog-to-dog touch: a distance check between collars (0.6 m). Small.
- Wrap detection round another human: the rope's winding round a body.
  `rope_wrap` already measures coils round poles; it needs to count
  round a guest body. Medium.
- The round itself: timer, it-state, scores, banner, bandana. Small.
- Network: the server must decide each tag. Under scheme A it sees every
  rope; under scheme B the tagger's client reports the wrap and the
  server checks the two positions. Either works.

## Risks

- Touch tags may dominate and wrap tags go unused. Remedy: a bigger
  bonus, or only wrap tags in a "Knot tag" variant.
- With two players, "it" swaps too fast. A 3-second no-tag-back is the
  first knob; 5 seconds is the next.

## Feel test (two players)

1. Can the one who is it catch a fleeing pair within 30 seconds?
2. Does anyone land a wrap tag on purpose in the first three rounds?
3. Does hiding behind a lamppost feel clever, or just slow?
