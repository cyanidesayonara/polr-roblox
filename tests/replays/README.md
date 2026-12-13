# Replay cases

Failed playtest items kept as regression tests (BACKLOG item 13). Each case
is a JSON file in this folder with:

- `moment`: what went wrong and which PR or session found it;
- `layout`, `players` and `frames_hex`: the recorded 3-byte `InputFrame`
  stream (or a named `scenario`);
- `expect`: leash-probe expectations (`metric op number` or
  `metric/pair op number`).

Unlike a golden (`tests/goldens/`), a replay case has no `pin`: it checks
every soak invariant and every expectation without pinning state hashes, so
a fix can change the sim while keeping the regression closed.
`tests/scenario/goldens_test.luau` runs every case here.
