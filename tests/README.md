# Tests

These run the mod in the free headless Factorio server, so no copy of the full game is needed.

- `tests/run.sh <factorio folder>` checks coverage, placing, removing, splitting, cloning and power.
- `DLC=1 tests/run.sh <factorio folder>` does the same with Space Age.
- Add mod folders at the end to test with other mods, for example `tests/run.sh <factorio folder> path/to/Powered_Concrete`.
- `TEST_MOD=aconcrete-perf TICKS=11000 tests/run.sh <factorio folder>` measures floors of 102,400 tiles. It takes about a minute.
