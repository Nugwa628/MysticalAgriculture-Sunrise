# shellcheck shell=bash
set -u
# Shared singleplayer in-game harness for this repo's suites; sourced, never run. API and environment: tests/README.md.
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 2

SDK_COMMIT=814d486a73389a36d02a4e5b1e04e43edd13a439
SDK=$HOME/.local/share/sunrise-dev/${SDK_COMMIT:0:7}/sunrise-linux-x86_64
MA_REPO_DEFAULT=$HOME/code/mysticalagriculture-sunrise/repos/MysticalAgriculture-Sunrise
MODES=(SELFTEST NEGATIVE DROPS_SELFTEST)
Y=100
GAME_PID=
LOG_PID=
FINISHED=
INJECT_ARMED=
NOTE=
pass=0; fail=0; skips=0
ACTIVE_MODES=()
WITH_ARGS=()
declare -A ROW_PASS=() ROW_FAIL=() ROW_SKIP=() INJECT_ARMS=() INJECT_FIRED=()

# ---- Start-up. Everything before the log opens refuses on stderr with exit 2, so it never overwrites a log.
refuse(){ echo "FAIL SETUP $*" >&2; exit 2; }
manifest_id(){ sed -nE 's/^id *= *"([^"]+)".*/\1/p' "$1/sunrise-mod.toml" 2>/dev/null | head -1; } # DIR
needs_ma(){ awk '/^\[/{dep = ($0 == "[dependencies]")} dep && /^mysticalagriculture *=/{found = 1} END{exit !found}' sunrise-mod.toml; }
git_rev(){ # DIR: short commit, -dirty when anything the build or a suite reads has uncommitted changes
  local rev
  rev=$(git -C "$1" rev-parse --short HEAD 2>/dev/null) || { echo unknown; return; }
  [ -z "$(git -C "$1" status --porcelain -- src data assets Cargo.toml Cargo.lock sunrise-mod.toml tests ':(exclude)tests/results')" ] || rev="$rev-dirty"
  echo "$rev"
}
add_with(){ # PATH [WANT_ID]: one `--with` for cargo sunrise-mod run, a mod folder or a .smod
  local p=$1 id
  case $p in
    *.smod) [ -f "$p" ] || refuse "--with $p: no such .smod"; WITH_INFO+=" $(basename "$p")" ;;
    *) id=$(manifest_id "$p")
       [ -n "$id" ] || refuse "--with $p: no sunrise-mod.toml with an id there"
       [ -z "${2:-}" ] || [ "$id" = "$2" ] || refuse "--with $p: its id is '$id', want '$2'"
       WITH_INFO+=" $id@$(git_rev "$p")" ;;
  esac
  WITH_ARGS+=(--with "$p")
}

ingame_init(){ # SECTION [--with PATH]...: SECTION is the PARITY.md heading this suite reports on, e.g. "## MA-1:"
  [ -n "${1:-}" ] || refuse "ingame_init needs the PARITY.md section heading"
  SECTION=$1; shift
  local m v extra=() suffix=
  while [ $# -gt 0 ]; do
    case $1 in
      --with) [ $# -ge 2 ] || refuse "--with needs a path"; extra+=("$2"); shift 2 ;;
      *) refuse "ingame_init: unknown argument $1" ;;
    esac
  done
  MOD_ID=$(manifest_id .)
  [ -n "$MOD_ID" ] || refuse "no id in sunrise-mod.toml"
  grep -qE "^sunrise *= *\"$SDK_COMMIT\"" sunrise-mod.toml || refuse "sunrise-mod.toml is not pinned to Sunrise $SDK_COMMIT"
  SUITE=${SUITE:-$(basename "$0" .sh)}
  for m in "${MODES[@]}"; do
    v=${!m:-0}
    case $v in
      0|'') ;;
      1) ACTIVE_MODES+=("$m"); suffix+=-$(echo "$m" | tr '[:upper:]_' '[:lower:]-') ;;
      *) refuse "$m must be 0 or 1, not '$v'" ;;
    esac
  done
  CTL=${CTL:-$SDK/sunrise-ctl}
  RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
  SOCK=${SOCK:-${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/$MOD_ID-$SUITE-$(printf '%s' "$PWD" | cksum | cut -d' ' -f1).sock}
  GAME_DIR=${GAME_DIR:-$PWD/target/ingame/$SUITE}
  GAMELOG=$GAME_DIR.log
  WORLD=${WORLD:-$MOD_ID-$SUITE}
  WINDOW_ARGS=(--offscreen)
  [ "${INGAME_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
  [ -x "$CTL" ] || refuse "no sunrise-ctl at $CTL"
  [ -d "$RESOURCES/assets" ] || refuse "no prepared 26.3 resources at $RESOURCES"
  command -v cargo-sunrise-mod >/dev/null || refuse "cargo sunrise-mod is not installed"
  WITH_INFO=
  if needs_ma; then
    MA_WITH=${MA_WITH-$MA_REPO_DEFAULT}
    [ -z "$MA_WITH" ] || add_with "$MA_WITH" mysticalagriculture
  fi
  for m in "${extra[@]}"; do add_with "$m"; done
  c --timeout 5 hello >/dev/null 2>&1 && refuse "something already answers on $SOCK"
  COMMIT=$(git_rev .)
  LOG=tests/results/$SUITE-$COMMIT$suffix.log
  mkdir -p tests/results "$GAME_DIR" || refuse "cannot create tests/results or $GAME_DIR"
  : > "$GAMELOG"
  local home_re
  home_re=$(printf '%s' "$HOME" | sed 's/[]\/$*.^[|]/\\&/g')
  if [ "${#HOME}" -gt 1 ]; then exec > >(sed -u "s|$home_re|~|g" | tee "$LOG") 2>&1; else exec > >(tee "$LOG") 2>&1; fi
  LOG_PID=$!
  trap ingame_exit EXIT
  trap 'exit 130' INT TERM HUP
  echo "== $MOD_ID in game: suite $SUITE, commit $COMMIT, Sunrise ${SDK_COMMIT:0:7}, $(date -u +%Y-%m-%dT%H:%MZ)"
  echo "== world $WORLD in $GAME_DIR, socket $SOCK, with:${WITH_INFO:- nothing}, modes: ${ACTIVE_MODES[*]:-none}"
  rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
}

# ---- Checks. The first word of every label is its PARITY row id (`PASS C3 ...`); `SETUP` marks a harness problem, not a row.
tally(){ # KIND LABEL: count it against its row; the check after `inject` is the injected one
  local row=${2%% *}
  NOTE=
  case $1 in
    PASS) pass=$((pass + 1)); ROW_PASS[$row]=$(( ${ROW_PASS[$row]:-0} + 1 )) ;;
    FAIL) fail=$((fail + 1)); ROW_FAIL[$row]=$(( ${ROW_FAIL[$row]:-0} + 1 )) ;;
    SKIP) skips=$((skips + 1)); ROW_SKIP[$row]=$(( ${ROW_SKIP[$row]:-0} + 1 )) ;;
  esac
  if [ -z "$INJECT_ARMED" ] || [ "$row" = SETUP ]; then return 0; fi
  NOTE=" [$INJECT_ARMED=1]"
  [ "$1" = FAIL ] && INJECT_FIRED[$INJECT_ARMED]=$(( ${INJECT_FIRED[$INJECT_ARMED]:-0} + 1 ))
  INJECT_ARMED=
}
ok(){ tally PASS "$1"; echo "PASS $1$NOTE"; }
no(){ local d; d=$(printf '%s' "${2:-}" | head -c 400); tally FAIL "$1"; echo "FAIL $1$NOTE${d:+: $d}"; }
skip(){ tally SKIP "$1"; echo "SKIP $1$NOTE${2:+: $2}"; }
check(){ if printf '%s' "$2" | grep -q -- "$3"; then ok "$1"; else no "$1" "$2"; fi; }
nocheck(){ if printf '%s' "$2" | grep -q -- "$3"; then no "$1" "$2"; else ok "$1"; fi; }
same(){ if [ "$2" = "$3" ]; then ok "$1 (=$2)"; else no "$1" "got [$2], want [$3]"; fi; }
isnum(){ case ${1:-} in ''|-|*[!0-9-]*|?*-*) return 1;; *) return 0;; esac; }
between(){ # LABEL VALUE LO HI
  if ! isnum "$2"; then no "$1" "not a number: [$2]"; return; fi
  if [ "$2" -ge "$3" ] && [ "$2" -le "$4" ]; then ok "$1 (=$2, want $3..$4)"; else no "$1" "got $2, want $3..$4"; fi
}
mode_on(){ local m; for m in "${ACTIVE_MODES[@]}"; do [ "$m" = "$1" ] && return 0; done; return 1; } # MODE
inject(){ # MODE: true when MODE=1, and then the next check is the injected one that must FAIL
  case " ${MODES[*]} " in *" $1 "*) ;; *) no "SETUP inject: unknown mode $1"; return 1 ;; esac
  mode_on "$1" || return 1
  INJECT_ARMED=$1
  INJECT_ARMS[$1]=$(( ${INJECT_ARMS[$1]:-0} + 1 ))
}

# ---- The control socket.
c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
cmd(){ c command "$*" >/dev/null; }
say(){ c command "$*"; }
w(){ c wait "$1" >/dev/null; }
long_wait(){ local left=$1; while [ "$left" -gt 1000 ]; do w 1000; left=$((left - 1000)); done; w "$left"; } # TICKS, in pieces inside the 90 s reply timeout

# ---- The game: one singleplayer client, started by this suite, in its own process group.
launch(){ # fresh|again [vanilla]: fresh also sets day, no daylight cycle, clear weather, peaceful and block drops; vanilla swaps the test terrain for seeded worldgen
  [ -z "$GAME_PID" ] || { no "SETUP launch while this suite's game still runs"; exit 1; }
  local terrain=(--test-terrain)
  case ${2:-} in
    '') ;;
    vanilla) terrain=(--seed "${SEED:-1}") ;;
    *) no "SETUP launch: unknown option ${2}"; exit 1 ;;
  esac
  echo "== launch ${1:-again}${2:+ $2}: $(date -u +%H:%M:%SZ)" >> "$GAMELOG"
  setsid cargo sunrise-mod run --resources "$RESOURCES" "${WITH_ARGS[@]}" -- --control "${WINDOW_ARGS[@]}" \
    --control-socket "$SOCK" --game-dir "$GAME_DIR" --world "$WORLD" --creative "${terrain[@]}" --render-distance 4 \
    >> "$GAMELOG" 2>&1 &
  GAME_PID=$!
  local deadline=$((SECONDS + ${LAUNCH_TIMEOUT:-600})) pgid
  pgid=$(ps -o pgid= -p "$GAME_PID" | tr -d ' ')
  [ -z "$pgid" ] || [ "$pgid" = "$GAME_PID" ] || { no "SETUP the game is not its own process group"; exit 1; }
  until c --timeout 5 hello >/dev/null 2>&1; do
    kill -0 "$GAME_PID" 2>/dev/null || { no "SETUP the game exited before it answered; see $GAMELOG"; exit 1; }
    [ "$SECONDS" -lt "$deadline" ] || { no "SETUP the game did not answer within ${LAUNCH_TIMEOUT:-600} s; see $GAMELOG"; exit 1; }
    sleep 2
  done
  c --timeout 180 wait-ready >/dev/null || { no "SETUP the world did not become ready; see $GAMELOG"; exit 1; }
  if [ "${1:-}" = fresh ]; then
    for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule block_drops true"; do cmd "$k"; done
  fi
}
shutdown(){ # quit the game this suite started; TERM then KILL its process group if it does not leave
  [ -n "$GAME_PID" ] || return 0
  c --timeout 20 quit >/dev/null 2>&1
  if ! timeout 60 tail --pid="$GAME_PID" -f /dev/null; then
    kill -TERM -- "-$GAME_PID" 2>/dev/null
    timeout 10 tail --pid="$GAME_PID" -f /dev/null || kill -KILL -- "-$GAME_PID" 2>/dev/null
  fi
  wait "$GAME_PID" 2>/dev/null
  kill -TERM -- "-$GAME_PID" 2>/dev/null
  GAME_PID=
}
save_and_relaunch(){ # phase 2: save, quit and reopen the same world
  c save >/dev/null; w 20
  shutdown
  echo "== phase 2: the same world relaunched"
  launch again
}
ingame_platform(){ # X0 Z0 X1 Z1 PX PZ: forceload, the player at PX PZ, dirt at Y-1, air to Y+8, no dropped items
  local z0
  cmd "forceload add $1 $2 $3 $4"; c tp "$5" $((Y + 1)) "$6" >/dev/null; w 40
  cmd "fill $1 $((Y - 1)) $2 $3 $((Y - 1)) $4 minecraft:dirt"
  for ((z0 = $2; z0 <= $4; z0 += 38)); do cmd "fill $1 $Y $z0 $3 $((Y + 8)) $((z0 + 37)) minecraft:air"; done
  cmd "kill @e[type=minecraft:item]"; w 10
}

# ---- Readouts (JSON from sunrise-ctl, read with python3).
put(){ # BLOCK X Z: setblock at Y, and a FAIL SETUP only when it did not take
  local b
  c setblock "$2" $Y "$3" "$1" >/dev/null; w 2
  b=$(c block "$2" $Y "$3")
  printf '%s' "$b" | grep -q "\"$1" || no "SETUP $1 at $2 $Y $3" "$b"
}
block_state(){ # X Y Z: the block state string there
  c block "$1" "$2" "$3" | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(d.get("state") or d.get("block") or "")' 2>/dev/null
}
hand(){ cmd "item replace entity @s weapon.mainhand with $1 ${2:-1}"; w 3; c select 1 >/dev/null; } # ITEM [N]: in the main hand, selected
inv_count(){ # ITEM: how many the player holds
  c inventory | python3 -c '
import json, sys
print(json.load(sys.stdin).get("counts", {}).get(sys.argv[1], 0))' "$1" 2>/dev/null || echo NaN
}
dropped(){ # ITEM [RADIUS]: how many lie on the ground within RADIUS blocks of the player
  c entities "${2:-8}" item | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(sum(e["item"]["count"] for e in d.get("entities", []) if e.get("item", {}).get("item") == sys.argv[1]))' "$1" 2>/dev/null || echo NaN
}
chat_lines(){ # N: the newest N chat lines, newest first
  c messages "${1:-10}" | python3 -c '
import json, sys
for m in json.load(sys.stdin).get("chat", []):
    print(m if isinstance(m, str) else json.dumps(m))' 2>/dev/null
}
test_count(){ # CONDITION...: the count `execute if CONDITION` reports, 0 when the test fails
  say "execute if $*" | python3 -c '
import json, re, sys
d = json.load(sys.stdin)
chat = " ".join(str(x) for x in d.get("chat", []))
m = re.search(r"count:\s*(\d+)", chat, re.I)
if m:
    print(m.group(1))
elif "Test passed" in chat:
    print(1)
elif "Test failed" in chat or d.get("success") is False:
    print(0)
elif isinstance(d.get("result"), int):
    print(d["result"])' 2>/dev/null
}
entity_count(){ test_count "entity @e[$1]"; } # SELECTOR
data_value(){ # DATA-GET-ARGS: the value `data get` prints without its type suffix; `absent` when there is none
  say "data get $*" | python3 -c '
import json, re, sys
d = json.load(sys.stdin)
chat = " ".join(str(x) for x in d.get("chat", []))
m = re.search(r"has the following (?:block|entity) data: (.*)$", chat)
print(re.sub(r"(?<=[0-9])[bsLfd]$", "", m.group(1).strip()) if m and d.get("success", True) else "absent")' 2>/dev/null
}
shot(){ # FILE: the next rendered frame as tests/results/FILE
  local rel=tests/results/$1
  c screenshot "$PWD/$rel" >/dev/null
  if [ -s "$rel" ]; then echo "  screenshot: $rel"; else no "SETUP screenshot $rel" "missing or empty"; fi
}

# ---- The report.
ingame_rows(){ # the row ids under PARITY.md's SECTION heading, in order: first table cells like C1, 2S3, MA-C4
  awk -v head="$SECTION" '/^#+ /{inside = (index($0, head) == 1)} inside && /^\| *[0-9]*[A-Z][A-Z0-9.-]*[0-9] *\|/{gsub(/ /, "", $2); print $2}' FS='|' PARITY.md
}
ingame_finish(){ # ROW lines for SECTION, INJECT lines for each mode, RESULT, then exit: 0 clean, 1 any FAIL, 3 a mode that never failed
  local r p f s st rc=0 m rows=() checked=()
  local -A in_section=() listed=()
  shutdown
  echo "== rows ($SECTION)"
  if [ ! -f PARITY.md ]; then no "SETUP no PARITY.md"; else
    mapfile -t rows < <(ingame_rows)
    [ "${#rows[@]}" -gt 0 ] || no "SETUP PARITY.md has no rows under \"$SECTION\""
  fi
  for r in "${rows[@]}"; do in_section[$r]=1; done
  mapfile -t checked < <(printf '%s\n' "${!ROW_PASS[@]}" "${!ROW_FAIL[@]}" "${!ROW_SKIP[@]}" | grep -vxE 'SETUP|' | sort -u)
  for r in "${rows[@]}" "${checked[@]}"; do
    [ -z "${listed[$r]:-}" ] || continue
    listed[$r]=1
    p=${ROW_PASS[$r]:-0}; f=${ROW_FAIL[$r]:-0}; s=${ROW_SKIP[$r]:-0}
    if [ "$f" -gt 0 ]; then st=FAIL; elif [ "$p" -gt 0 ]; then st=ok; elif [ "$s" -gt 0 ]; then st=skipped; else st="no check"; fi
    [ -n "${in_section[$r]:-}" ] || st="$st (not in section)"
    printf 'ROW %-6s %-8s pass=%s fail=%s skip=%s\n' "$r" "$st" "$p" "$f" "$s"
  done
  for m in "${ACTIVE_MODES[@]}"; do
    echo "INJECT $m=1 armed=${INJECT_ARMS[$m]:-0} failed=${INJECT_FIRED[$m]:-0}"
    if [ "${INJECT_FIRED[$m]:-0}" -eq 0 ]; then no "SETUP $m=1 injected no failure: the suite has no live injection point"; rc=3; fi
  done
  echo "RESULT pass=$pass fail=$fail skip=$skips"
  FINISHED=1
  [ "$rc" -ne 0 ] || [ "$fail" -eq 0 ] || rc=1
  exit "$rc"
}
ingame_exit(){ # EXIT trap: quit the game, mark an unfinished run, flush the filtered log
  local rc=$?
  trap - EXIT INT TERM HUP
  shutdown
  if [ -z "$FINISHED" ]; then
    echo "RESULT pass=$pass fail=$fail skip=$skips (aborted before ingame_finish)"
    [ "$rc" -ne 0 ] || rc=1
  fi
  exec >&- 2>&-
  [ -z "$LOG_PID" ] || wait "$LOG_PID" 2>/dev/null
  exit "$rc"
}
