# Futbol a la plaça (Square football)

*Your human is the best defender on the team. He doesn't know there's a match.*

## The round

- **Players:** 2 teams, 2 to 4 pairs each. Thin at 1 against 1.
- **Time:** 4 minutes, or the first team to 5 goals.
- **The ball:** one big soft ball, 1.2 m across, much lighter than a human.
- **Goals:** two goal mouths, 4 m wide, against the north and south
  walls, painted on the wall like street goals, with a goal line 2 m out.
- **Score:** a goal is the whole ball past the line. After a goal, the
  ball drops back at the kick-off spot (on the halfway line, east of the
  fountain) after a 3-second cheer. A ball nobody has moved half a meter
  in 8 seconds (most often by a wall, past every leash) drops back there
  too.
- **Teams:** SOL (sun, saffron) keeps the north goal and MAR (sea,
  turquoise) the south one. Dogs wear team bandanas; the humans' shirts
  match. A joiner goes to the smaller team.
- **Points** (for the scoreboard and the bots' level): 3 to the scorer, 1
  to each of the scoring team, 2 more to each of the winners at the end.
  An own goal pays the toucher nothing.

## Why the leash makes it

- **Dogs push the ball** with their bodies, at up to 4.85 m/s.
- **The leash sweeps it:** a taut leash between a dog and her human
  is a 5 m bar that moves the ball sideways.
- **Your human is a heavy, moving wall.** Four times a dog's weight
  against a light ball, he stops shots dead. You steer him into the goal mouth with
  the tug, and **plant** to hold him there. Planting too long starts the
  tug conversation, and the yank pulls you off the ball.
- **The whirl is the power shot:** wrap a lamppost a lap and a quarter,
  pull hard for 0.6 s and your human spins and is flung out at 2.5 to
  7 m/s. A flung human hits the ball (and the other team's humans) across
  the square.

## Controls

- Stick: move. Plant (hold): plant.
- **Bark:** within 0.8 m of the ball, a short kick (3 m/s along your
  facing, 1-second cooldown). Anywhere else, "Woof!".

## The plaça

- Goal mouths need clear ground, so the north-wall bin and the hydrant
  move to the east and west walls. The fountain stays as a midfield rock.
- The humans' loops change. Built (2026-12-21): every human walks one
  weaving loop, the usual one round the fountain with a detour across
  each goal mouth and along each side wall, so over a lap a dog reaches
  all of the plaça and a human strolls across a goal mouth like a keeper
  who does not know there is a match. Team halves were the first idea;
  with them nobody could reach the far goal without dragging a human
  for its whole length, and the bots scored about once a round.
- The bin and hydrant stay: the goal mouths were clear already.

## Joining and the first 20 seconds

- A late joiner goes to the smaller team. Seats are not by team yet.

## What it needs built

- **The ball** (built 2026-12-16, `src/sim/ball_sim.luau`, BACKLOG item
  38): a new body in the sim, pushed by dogs, swept by ropes,
  hit by flung humans, bouncing off walls and props. The biggest piece of
  any round here. Large.
- Goals, teams, kick-off, score: medium.
- Human routes per team half: small.
- Network: the ball touches everyone, so it needs one owner. Under
  scheme A the server owns it for free. Under scheme B the server must
  run the ball and settle every push from every client, which is the
  hardest part of scheme B.

## Risks

- One ball among 8 dogs is a scrum. Knobs: ball size, ball weight and a
  second ball for 4 against 4.
- At 200 ms, a ball the server owns arrives late at your dog. Scheme A
  predicts your dog but not the ball; that may feel like kicking mud.
  It is the networking test this round needs most.

## Feel test (two players, 1 against 1)

1. Does steering your human into your own goal mouth feel like defending?
2. Does a whirl-and-fling ever move the ball on purpose?
3. Does the ball feel late at 0.2 lag?
