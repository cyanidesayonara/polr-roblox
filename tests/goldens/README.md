# Golden moments

Key leash moments pinned so tuning and refactors cannot quietly drift them
(BACKLOG item 13). Each golden is a JSON file in this folder with:

- `moment`: what happens and why it is worth keeping;
- `expect`: leash-probe expectations (`metric op number` or `metric/pair op number`);
- `pin`: deterministic FNV-1a state hashes every 600 ticks and at the final
  tick, plus each pair's `LeashProbe.summary`;
- `blessings`: each time the pin was intentionally updated, with its reason.

## Commands

- List goldens: `lune run tools/golden`
- Check goldens: `lune run tools/golden check` (also runs in `tests/scenario/goldens_test.luau`)
- Re-bless after an intentional sim change:
  `lune run tools/golden bless <name|--all> --reason "why it moved"`
