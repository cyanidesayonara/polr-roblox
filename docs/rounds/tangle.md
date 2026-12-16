# Embolic (Tangle)

*Two leashes, one knot, three humans who never looked up.*

## The round

- **Players:** 3 to 8 pairs, every pair for itself. Poor at two.
- **Time:** 3 minutes.
- **Score:**
  - 1 point a second for each other leash that crosses yours, while it
    stays crossed.
  - 10 points for flinging a human (yours or anyone's) into the fountain
    splash zone, a 1.5 m ring round the fountain. He gets a cartoon
    splash and a "Whoa!".
- **The end:** "Knot!", and a count of every crossing still on the plaça
  shown over the fountain. The pair at the heart of the biggest knot gets
  a bonus.

## Why the leash makes it

- It's the round the leash was made for: **wrap and weave**, now between
  pairs. Weave your leash through two others and you score twice.
- Every crossing slows both humans (leash on leash rubs), so the knot
  grows in the middle of the plaça on its own.
- **Untangling is a move too:** reverse your lap and the crossing slips
  off. You lose the points and get your human back.
- **The whirl** flings humans into the splash zone. It's the comeback
  play for a pair stuck at the edge.

## Controls

- Stick: move. Plant (hold): plant. Planting in a knot holds it tight.
- **Bark:** "Knot!", which shows your crossings over your head for 2
  seconds so you can see what you're scoring.

## The plaça

- As it is, with a splash ring drawn round the fountain.
- Human loops tighter round the fountain than in the other rounds, so the
  pairs meet in the middle.

## Joining and the first 20 seconds

- A late joiner gets a seat and a nudge toward the knot ("The knot is
  that way"). Crossing anyone's leash scores at once, so the first point
  comes quickly.

## What it needs built

All built by BACKLOG item 35 (2026-12-16), except the tighter human
loop round the fountain and bots that aim for the splash ring. The list
as it was:

- **Leash on leash** (BACKLOG 6b): ropes that touch, cross and rub. It
  waits for PoLR 2 to commit `rope_cross`, then a port. Large, and not in
  our hands yet.
- Crossing count between two ropes: small once 6b exists.
- Splash zone and fling-into-fountain detection: small.
- Network: leash on leash is exactly the contact scheme B's server must
  settle, and the hardest one. Under scheme A it comes for free.

## Risks

- Blocked on 6b, so it can't be the first round proven.
- Knots that never come undone. PLAN's "generous rope" rule applies: a
  crossing with no tension slips off after a few seconds.
- Hard to read at a glance for young players. The crossing count over
  each head is the fix to try first.

## Feel test (three players at least)

1. Does a knot form in the middle without anyone planning it?
2. Can a player untangle on purpose?
3. Is the "Knot!" count at the end funny?
