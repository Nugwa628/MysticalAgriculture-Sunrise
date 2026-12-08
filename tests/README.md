# Tests

The in-game suites drive one real singleplayer Sunrise (Dev 2026-12-02, `814d486`, game 26.3) through the pinned
`sunrise-ctl`. Every suite sources the shared harness `tests/lib/ingame-common.sh`. The same file is used, unchanged,
in Mystical Agriculture and Mystical Agradditions: it reads the mod id from `sunrise-mod.toml`.

```
cargo sunrise-mod build                 # optional: a suite builds through `cargo sunrise-mod run` anyway
tests/ingame.sh                         # exit 0 clean, 1 on any FAIL
INGAME_SHOW_WINDOW=1 tests/ingame.sh    # show the window (default: --offscreen, no window, no focus)
SELFTEST=1 tests/ingame.sh              # a fail-capable run: it MUST exit non-zero (see below)
```

A suite launches its own game (twice when it checks a save and reload) as:

```
cargo sunrise-mod run --resources <pinned 26.3> [--with <dep>]... -- --control --offscreen \
  --control-socket <own socket> --game-dir <own dir> --world <fresh world> --creative --test-terrain --render-distance 4
```

It needs its socket and game dir to itself. It refuses to start (exit 2, no log written) if something already answers
on its socket. It drives one singleplayer client only: no dedicated server and no second client. The game runs in its
own process group. `shutdown` asks it to quit, then stops that group, so an interrupted suite leaves nothing running.

## Environment

| Variable | Default |
|---|---|
| `CTL` | the pinned SDK's `sunrise-ctl` (`~/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64/sunrise-ctl`) |
| `RESOURCES` | the pinned SDK's prepared 26.3 resources (`…/.local/sunrise-client/26.3`) |
| `SOCK` | `$XDG_RUNTIME_DIR/<mod id>-<suite>-<checksum of the checkout path>.sock`: each worktree gets its own |
| `GAME_DIR` | `target/ingame/<suite>` in this checkout (the game's output goes to `target/ingame/<suite>.log`) |
| `WORLD` | `<mod id>-<suite>`, deleted and made afresh on every run |
| `SUITE` | the suite file's name without `.sh` (`ingame`, `ingame-s2`, …) |
| `MA_WITH` | Mystical Agradditions only: the Mystical Agriculture folder or `.smod` passed as `--with`. The default is `~/code/mysticalagriculture-sunrise/repos/MysticalAgriculture-Sunrise`. An empty `MA_WITH=` passes none, for when the dependency comes from the registry. The folder's `sunrise-mod.toml` must have `id = "mysticalagriculture"`. |
| `LAUNCH_TIMEOUT` | `600` seconds for the build and start-up, before `wait-ready` |
| `INGAME_SHOW_WINDOW` | unset; `1` drops `--offscreen` |
| `SELFTEST`, `NEGATIVE`, `DROPS_SELFTEST` | `0`; `1` turns on that fail-capable mode |

`MA_WITH` is read only when `sunrise-mod.toml`'s `[dependencies]` names `mysticalagriculture`. A suite can add more
mods with `ingame_init SECTION --with PATH`. The header line records every `--with` mod as `id@commit[-dirty]`.

## Logs

A run writes `tests/results/<suite>-<commit>[-dirty].log`. `-dirty` means `src`, `data`, `assets`, `tests`,
`Cargo.toml`, `Cargo.lock` or `sunrise-mod.toml` has uncommitted changes. A fail-capable run adds its modes, for example
`ingame-1a2b3c4-selftest.log` or `ingame-1a2b3c4-negative-drops-selftest.log`, so it never overwrites the evidence log
of a normal run.

**Everything a suite prints passes through one filter that writes `$HOME` as `~`** (the header, `SETUP` lines, the
socket, error text). A committed log never holds a home path. The game's own output stays in `target/` and is not
committed.

## Lines

Each check prints `PASS`, `FAIL` or `SKIP`, then its **PARITY row id**, then what it checked: `PASS C3 seeds plant on
farmland`. Lines that start with two spaces are measurements. `SETUP` is not a row. It reports a harness problem: a
block that did not take, a game that did not start, a mode with no injection point.

The run ends with:

```
== rows (## MA-1:)
ROW C1     ok       pass=3 fail=0 skip=0
ROW C2     no check pass=0 fail=0 skip=0
ROW D1     skipped (not in section) pass=0 fail=0 skip=1
INJECT SELFTEST=1 armed=1 failed=1            (only in a fail-capable run)
RESULT pass=N fail=N skip=N
```

There is one `ROW` line for each row of the suite's `PARITY.md` section, in table order. The status is `ok`, `FAIL`,
`skipped` or `no check`. A row id that a check names but the section does not list is reported too, marked `(not in
section)`, so a mistyped id cannot pass unseen. **A row is Same only when its ROW line says `ok` and the log is cited
in PARITY.md.** A `SKIP` is never a pass.

The section is the heading passed to `ingame_init`, matched as a prefix (`"## MA-1:"` matches `## MA-1: the inferium
loop`). It runs to the next heading of any level. Its rows are the table lines whose first cell is a row id: one or
more capitals, digits, `.` or `-`, starting with a capital (after optional leading digits) and ending in a digit, such
as `C1`, `2S3` or `MA-C4`. A missing `PARITY.md` or an empty section is a `FAIL SETUP`.

Exit status: `0` no FAIL; `1` at least one FAIL; `2` refused to start; `3` a fail-capable mode was on but its injected
check did not fail.

## Fail-capable modes

`SELFTEST=1`, `NEGATIVE=1` and `DROPS_SELFTEST=1` come from the Horizon e2e legs. Each one flips one assertion to a
wrong expectation, so the run **must** fail. This proves that the assertion can fail. A suite marks the check it flips
with `inject`:

```bash
if inject SELFTEST; then want=7; else want=0; fi   # SELFTEST: assert that the crop with no crux grew
same "C5 a crop with no crux holds its age" "$age" "$want"
```

`inject MODE` is true only when `MODE=1`. It arms the **next** check (`SETUP` lines excepted), which is tagged
`[MODE=1]` in the log. In `ingame_finish`, each mode that is on prints `INJECT MODE=1 armed=N failed=N`:

- the injected check failed: the run exits `1`, as it must;
- it passed, or the suite never called `inject MODE`: a `FAIL SETUP`, and exit `3`, which means the assertion is
  vacuous or the suite has no injection point for that mode.

Their meanings, carried from the Horizon e2e: `SELFTEST` asserts that a crop with no crux beneath it grew (the
growth gate); `NEGATIVE` asserts that a young crop dropped essence (the harvest rule); `DROPS_SELFTEST` asserts that
withers left no soul (the mob drop). A suite with no such check never calls that `inject`, and the mode then exits `3`.

## The shared harness: `tests/lib/ingame-common.sh`

A suite is:

```bash
#!/bin/bash
# shellcheck source=tests/lib/ingame-common.sh
source "$(dirname "$0")/lib/ingame-common.sh"
ingame_init "## MA-1:"                        # refusals, log, header, fresh world
launch fresh
ingame_platform -2 -2 40 40 20 44             # dirt at y=99, air above, the player parked at 20 44
put mysticalagriculture:inferium_crop 4 8     # ... checks tagged with their row ids
save_and_relaunch                             # optional phase 2 on the same world
ingame_finish                                 # quit, ROW lines, INJECT lines, RESULT, exit status
```

Sourcing it `cd`s to the repo root and sets `set -u`, `Y=100` (the level blocks stand on) and the counters.

| Group | Function | What it does |
|---|---|---|
| run | `ingame_init SECTION [--with PATH]...` | checks the pin, the SDK, the modes and the `--with` mods; refuses on a busy socket; sets `MOD_ID`, `SUITE`, `CTL`, `SOCK`, `GAME_DIR`, `GAMELOG`, `RESOURCES`, `WORLD`, `COMMIT`, `LOG`; opens the `~`-filtered log; prints the header; deletes the world; traps exit |
| | `launch fresh\|again` | starts the game in its own process group and waits until it answers and is ready; `fresh` also sets day, no daylight cycle, clear weather, peaceful and tile drops |
| | `shutdown` | `quit`, then TERM and KILL the game's process group if it does not leave within 60 s |
| | `save_and_relaunch` | `save`, `shutdown`, prints `== phase 2`, `launch again` |
| | `ingame_platform X0 Z0 X1 Z1 PX PZ` | forceloads the area, parks the player, lays dirt at `Y-1`, clears air to `Y+8`, kills dropped items |
| | `ingame_rows` / `ingame_finish` | the row ids of `SECTION` / the report and the exit status |
| checks | `ok L`, `no L [DETAIL]`, `skip L [WHY]` | count a result against the row id that is `L`'s first word |
| | `check L TEXT RE`, `nocheck L TEXT RE` | TEXT matches / does not match the grep pattern |
| | `same L GOT WANT`, `between L V LO HI`, `isnum V` | exact value, inclusive integer range, integer test |
| | `inject MODE` | true when `MODE=1`; arms the next check as the injected one |
| control | `c ARGS` | `sunrise-ctl --socket $SOCK --timeout 90 ARGS` |
| | `cmd LINE`, `say LINE` | a console command, quiet / with its JSON answer |
| | `w TICKS`, `long_wait TICKS` | wait game ticks (`long_wait` in pieces inside the 90 s reply timeout) |
| world | `put BLOCK X Z` | `setblock` at `Y`; a `FAIL SETUP` only when it did not take |
| | `block_state X Y Z` | the block state string |
| | `hand ITEM [N]` | ITEM in the main hand, selected |
| | `inv_count ITEM`, `dropped ITEM [RADIUS]` | how many the player holds / lie on the ground near the player |
| | `test_count CONDITION`, `entity_count SELECTOR` | the count `execute if` reports, 0 when it fails |
| | `data_value ARGS` | the value of a `data get`, without its type suffix; `absent` when there is none |
| | `chat_lines N`, `shot FILE` | the newest chat lines; a rendered frame saved as `tests/results/FILE` |

A helper that only one suite needs stays in that suite.
