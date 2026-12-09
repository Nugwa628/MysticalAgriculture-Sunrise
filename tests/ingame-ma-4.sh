#!/bin/bash
# MA-4 in game (docs/slices/ma-4.md §6): tiers 2-3 (prudentium, tertium) on test terrain; SELFTEST=1 flips twelve assertions (S1-S12) and NEGATIVE=1 one (N1), so both must exit 1.

# shellcheck source=tests/lib/ingame-common.sh disable=SC1091
source "$(dirname "$0")/lib/ingame-common.sh"

MA=mysticalagriculture
CROP=$MA:inferium_crop
SEEDS=$MA:inferium_seeds
CRYSTAL=$MA:infusion_crystal
MASTER=$MA:master_infusion_crystal
WHEAT=minecraft:wheat
VFARM=minecraft:farmland
FARM=$((Y - 1))
SILK='[minecraft:enchantments={"minecraft:silk_touch":1}]'
PROBE=(python3 -I tests/png_probe.py)

TIERS=(prudentium tertium)
ALL_TIERS=(inferium prudentium tertium)
declare -A ESS=([inferium]=$MA:inferium_essence [prudentium]=$MA:prudentium_essence [tertium]=$MA:tertium_essence)
declare -A FL=([inferium]=$MA:inferium_farmland [prudentium]=$MA:prudentium_farmland [tertium]=$MA:tertium_farmland)
declare -A COLOR=([inferium]=748E00 [prudentium]=008C23 [tertium]=B74900)
STORAGE=(prudentium_block tertium_block prudentium_ingot_block tertium_ingot_block prudentium_gemstone_block tertium_gemstone_block)
BLOCKS=("${STORAGE[@]}" prudentium_farmland tertium_farmland)
ITEMS=(prudentium_essence tertium_essence prudentium_ingot prudentium_nugget prudentium_gemstone tertium_ingot tertium_nugget
  tertium_gemstone)
TAB_ORDER=(prosperity_block inferium_block prudentium_block tertium_block soulium_block prosperity_ingot_block
  inferium_ingot_block prudentium_ingot_block tertium_ingot_block soulium_ingot_block prosperity_gemstone_block
  inferium_gemstone_block prudentium_gemstone_block tertium_gemstone_block soulium_gemstone_block inferium_farmland
  prudentium_farmland tertium_farmland prosperity_ore deepslate_prosperity_ore inferium_ore deepslate_inferium_ore
  soulium_ore soulstone soulstone_cobble infusion_pedestal infusion_altar prosperity_shard inferium_essence
  prudentium_essence tertium_essence prosperity_ingot inferium_ingot prudentium_ingot tertium_ingot soulium_ingot
  prosperity_nugget inferium_nugget prudentium_nugget tertium_nugget soulium_nugget prosperity_gemstone inferium_gemstone
  prudentium_gemstone tertium_gemstone soulium_gemstone prosperity_seed_base soulium_dust infusion_crystal
  master_infusion_crystal fertilized_essence mystical_fertilizer wand inferium_seeds)
declare -A NAME=(
  [prudentium_block]="Prudentium Block" [tertium_block]="Tertium Block"
  [prudentium_ingot_block]="Prudentium Ingot Block" [tertium_ingot_block]="Tertium Ingot Block"
  [prudentium_gemstone_block]="Prudentium Gemstone Block" [tertium_gemstone_block]="Tertium Gemstone Block"
  [prudentium_farmland]="Prudentium Farmland" [tertium_farmland]="Tertium Farmland"
  [prudentium_essence]="Prudentium Essence" [tertium_essence]="Tertium Essence"
  [prudentium_ingot]="Prudentium Ingot" [prudentium_nugget]="Prudentium Nugget" [prudentium_gemstone]="Prudentium Gemstone"
  [tertium_ingot]="Tertium Ingot" [tertium_nugget]="Tertium Nugget" [tertium_gemstone]="Tertium Gemstone")
row_of(){ # ID: the PARITY row of a block or item id of this slice
  case $1 in
    *_ingot_block) echo 4B2 ;;
    *_gemstone_block) echo 4B3 ;;
    *_block) echo 4B1 ;;
    *_farmland) echo 4F1 ;;
    *_essence) echo 4I1 ;;
    prudentium_*) echo 4I2 ;;
    tertium_*) echo 4I3 ;;
    *) echo SETUP ;;
  esac
}

# ---- Suite helpers (the MA-2 ones this suite reuses, plus its own).
mode(){ cmd "gamemode $1 @s"; w 2; }
clear_items(){ cmd "kill @e[type=minecraft:item]"; cmd "kill @e[type=minecraft:experience_orb]"; w 5; }
stand(){ cmd "tp @s $1.5 $Y $(($2 + 2)).5"; c --timeout 180 wait-ready >/dev/null; w 3; } # X Z: the player two blocks south of X Z (a server teleport: a survival client's long move can be refused), its chunks on the client
hover(){ cmd "tp @s $1 $2 $3"; c --timeout 180 wait-ready >/dev/null; w 5; } # X Y Z: a server teleport for a spectator camera
set_at(){ c setblock "$1" "$2" "$3" "$4" >/dev/null; w 2; } # X Y Z STATE
plant(){ # STATE X Z [GROUND]: GROUND (vanilla farmland) under X Y Z and STATE on it; a FAIL SETUP when it does not read back
  local got
  set_at "$2" $FARM "$3" "${4:-$VFARM}"
  set_at "$2" "$Y" "$3" "$1"
  got=$(block_state "$2" "$Y" "$3")
  [ "$got" = "$1" ] || no "SETUP $1 at $2 $Y $3" "reads back [$got]"
}
age_of(){ block_state "$2" "$Y" "$3" | sed -nE "s/^$1\[(.*,)?age=([0-9]+).*/\2/p"; } # BLOCK X Z: its age, empty when another block stands there
id_at(){ block_state "$1" "$2" "$3" | sed 's/\[.*//'; } # X Y Z: the block id there, without its state
is_air(){ case $(block_state "$1" "$2" "$3") in minecraft:air*) echo yes ;; *) echo no ;; esac; } # X Y Z
yes_if(){ if "$@"; then echo yes; else echo no; fi; } # TEST...: `yes` when the test holds
rule(){ # NAME VALUE: set, then read back (setting the current value is an "already set" error, mod_server.rs:474)
  local r
  cmd "gamerule $1 $2"
  r=$(say "gamerule $1")
  case $r in *"Game rule $1 is currently set to $2"*) ;; *) no "SETUP gamerule $1 $2" "reads back: $r" ;; esac
}
try(){ OUT=$(c "$@" 2>&1); RC=$?; } # CTL-ARGS: the reply in OUT, the exit status in RC
refused(){ # true when the last `try` reply is an error
  [ "$RC" -ne 0 ] && return 0
  printf '%s' "$OUT" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
sys.exit(0 if "error" in d or d.get("ok") is False or d.get("success") is False else 1)'
}
refusal(){ if [ "$2" = yes ] && refused; then ok "$1"; else no "$1" "rc=$RC no-effect=$2 reply=$OUT"; fi; } # LABEL NO-EFFECT: the last `try` was refused and changed nothing
need(){ [ "$2" = "$3" ] || no "SETUP $1" "got [$2], want [$3]"; } # WHAT GOT WANT: a FAIL SETUP only when the arrangement is not as built
PY_FIND='
import json, sys
def find(o, key):
    if isinstance(o, dict):
        if key in o:
            return o
        for v in o.values():
            r = find(v, key)
            if r is not None:
                return r
    elif isinstance(o, list):
        for v in o:
            r = find(v, key)
            if r is not None:
                return r
    return None
def vec(p):
    return [p["x"], p["y"], p["z"]] if isinstance(p, dict) else list(p)
d = json.load(sys.stdin)
'
target(){ # X Y Z: the crosshair hit height above Y when the crosshair is on block X Y Z, else `off: <looking-at>`
  c looking-at | python3 -c "$PY_FIND"'
want = [int(a) for a in sys.argv[1:4]]
h = find(d, "point")
if h is None or "pos" not in h or [int(round(v)) for v in vec(h["pos"])] != want:
    print("off: " + json.dumps(d)[:300])
else:
    print("%.4f" % (vec(h["point"])[1] - want[1]))' "$1" "$2" "$3" 2>/dev/null || echo "off: no reply"
}
aim_ground(){ # X Z: the crosshair on the top face of the block at X FARM Z, from two blocks south; false when it is not
  local t
  stand "$1" "$2"; c look-at block "$1" $FARM "$2" up >/dev/null; w 2
  t=$(target "$1" $FARM "$2")
  case $t in off*) no "SETUP the crosshair is not on $1 $FARM $2" "$t"; return 1 ;; esac
}
use_held(){ c use-item >/dev/null; w 5; }
INV0='' INV1='' GROUND='' BRK=''
snap_before(){ INV0=$(c inventory); }
snap_after(){ INV1=$(c inventory); GROUND=$(c entities "$1"); } # RADIUS: the inventory and the entities within RADIUS now
brk(){ # X Z SECONDS: clear old drops, then break X Y Z as the player with the held item and let the drops settle
  clear_items
  stand "$1" "$2"
  snap_before
  BRK=$(c break "$1" "$Y" "$2" --timeout "$3" 2>&1); w 20
  snap_after 6
  echo "  break $1 $Y $2: $(printf '%s' "$BRK" | head -c 200)"
}
broke(){ # ITEM|NAMESPACE: how many of ITEM (or of every item in NAMESPACE:) the last snapshot pair shows gained, on the ground or in the inventory
  python3 -c '
import json, sys
w = sys.argv[1]
def want(k):
    return k == w or (w.endswith(":") and str(k).startswith(w))
inv0 = json.loads(sys.argv[2]).get("counts", {})
inv1 = json.loads(sys.argv[3]).get("counts", {})
ground = json.loads(sys.argv[4]).get("entities", [])
picked = sum(inv1.get(k, 0) - inv0.get(k, 0) for k in set(inv0) | set(inv1) if want(k))
print(picked + sum(e["item"]["count"] for e in ground if want(e.get("item", {}).get("item"))))' "$1" "$INV0" "$INV1" "$GROUND" 2>/dev/null || echo NaN
}
census(){ # X0 Y0 Z0 X1 Y1 Z1: the block counts of the box as one JSON object, read in pieces of at most 32768 blocks
  local x z y x1 z1 y1 dy
  for ((x = $1; x <= $4; x += 16)); do
    x1=$((x + 15 < $4 ? x + 15 : $4))
    for ((z = $3; z <= $6; z += 16)); do
      z1=$((z + 15 < $6 ? z + 15 : $6))
      dy=$((32768 / ((x1 - x + 1) * (z1 - z + 1))))
      for ((y = $2; y <= $5; y += dy)); do
        y1=$((y + dy - 1 < $5 ? y + dy - 1 : $5))
        c blocks "$x" "$y" "$z" "$x1" "$y1" "$z1"; echo
      done
    done
  done | python3 -c '
import json, sys
total, errors = {}, []
for line in sys.stdin:
    if not line.strip():
        continue
    try:
        d = json.loads(line)
    except ValueError:
        errors.append(line.strip()[:120])
        continue
    if "error" in d:
        errors.append(d["error"])
    for k, v in d.get("counts", {}).items():
        total[k] = total.get(k, 0) + v
print(json.dumps({"counts": total, "errors": errors}))'
}
of(){ # CENSUS ID...: the summed count of the ids in a census reply; NaN when the census had errors
  python3 -c '
import json, sys
d = json.loads(sys.argv[1])
print("NaN" if d.get("errors") else sum(d["counts"].get(k, 0) for k in sys.argv[2:]))' "$@" 2>/dev/null || echo NaN
}

# ---- Crafting, the MA-1 grid helper: grid 100-108 at a crafting table, result 200.
CX=96 CZ=30
menu_slot(){ # ITEM: the player-inventory slot of the open menu that holds ITEM
  c screen | python3 -c '
import json, sys
for s in json.load(sys.stdin).get("slots", []):
    if s.get("item") == sys.argv[1] and s.get("slot", 999) < 100:
        print(s["slot"])
        break' "$1" 2>/dev/null
}
slot_item(){ # SLOT: `ITEM xCOUNT`, `empty`, or `no menu`
  c screen | python3 -c '
import json, sys
d = json.load(sys.stdin)
if "slots" not in d:
    print("no menu")
    sys.exit()
for s in d["slots"]:
    if s.get("slot") == int(sys.argv[1]) and s.get("item"):
        print("%s x%s" % (s["item"], s.get("count")))
        break
else:
    print("empty")' "$1" 2>/dev/null
}
slot_stack(){ # SLOT: `ITEM d=DAMAGE e=yes|no` (e: the stack carries enchantments), `empty`, or `no menu`
  c screen | python3 -c '
import json, sys
d = json.load(sys.stdin)
if "slots" not in d:
    print("no menu")
    sys.exit()
for s in d["slots"]:
    if s.get("slot") == int(sys.argv[1]) and s.get("item"):
        print("%s d=%s e=%s" % (s["item"], s.get("damage", 0), "yes" if "enchantments" in str(s.get("components", "")) else "no"))
        break
else:
    print("empty")' "$1" 2>/dev/null
}
craft_open(){ # ITEM COUNT...: a fresh crafting table, the inventory holding exactly these items (an ITEM with [components] given by command), its menu open
  c close >/dev/null 2>&1; w 5
  set_at "$CX" "$Y" "$CZ" minecraft:air; set_at "$CX" "$Y" "$CZ" minecraft:crafting_table
  c tp "$((CX - 1)).5" "$Y" "$CZ.5" >/dev/null; w 3
  cmd "clear @s"
  while [ $# -ge 2 ]; do
    case $1 in *'['*) cmd "give @s $1 $2" ;; *) c give "$1" "$2" >/dev/null ;; esac
    shift 2
  done
  w 3
  c interact "$CX" "$Y" "$CZ" >/dev/null; w 5
  [ "$(slot_item 200)" != "no menu" ] || no "SETUP the crafting table at $CX $Y $CZ did not open"
}
grid(){ # ITEM SLOT...: one ITEM into each grid SLOT, the rest of the stack put back
  local from t
  from=$(menu_slot "$1"); shift
  [ -n "$from" ] || { no "SETUP no ${1:-item} in the open menu"; return 1; }
  c click-slot "$from" >/dev/null; w 1
  for t in "$@"; do c click-slot "$t" right >/dev/null; w 1; done
  c click-slot "$from" >/dev/null; w 2
}
craft_pick(){ c click-slot 200 >/dev/null; w 5; c click-slot 9 >/dev/null; w 3; } # the result into slot 9, the menu still open
PY_PLAN='
import json, sys
TAGS = {"minecraft:hoes": "minecraft:wooden_hoe", "mysticalagriculture:infusion_crystals": "mysticalagriculture:infusion_crystal"}
for m in ("prosperity", "inferium", "prudentium", "tertium", "soulium"):
    TAGS["c:nuggets/" + m] = "mysticalagriculture:%s_nugget" % m
    TAGS["c:ingots/" + m] = "mysticalagriculture:%s_ingot" % m
    TAGS["c:gems/" + m] = "mysticalagriculture:%s_gemstone" % m
def one(ing):
    if isinstance(ing, list):
        ing = ing[0]
    if isinstance(ing, dict):
        ing = ing.get("item") or "#" + ing["tag"]
    if ing.startswith("#"):
        if ing[1:] not in TAGS:
            sys.exit("no stand-in item for the tag " + ing)
        return TAGS[ing[1:]]
    return ing
r = json.load(open(sys.argv[1]))
kind = r.get("type", "")
if ":" not in kind:
    kind = "minecraft:" + kind
place = {}
if kind == "minecraft:crafting_shaped":
    for row, line in enumerate(r["pattern"]):
        for col, ch in enumerate(line):
            if ch != " ":
                place[100 + row * 3 + col] = one(r["key"][ch])
elif kind == "minecraft:crafting_shapeless":
    for i, ing in enumerate(r["ingredients"]):
        place[100 + i] = one(ing)
else:
    sys.exit("not a crafting recipe: %s" % kind)
if sys.argv[2] == "wrong":
    place[min(place)] = "minecraft:stick"
res = r["result"]
print("RESULT", res.get("id") or res.get("item"), res.get("count", 1))
items = {}
for s in sorted(place):
    items.setdefault(place[s], []).append(str(s))
for it, slots in items.items():
    print("PUT", it, " ".join(slots))
'
REMAINDER=
craft_recipe(){ # ROW NAME [wrong|ID]: craft data/…/recipe/NAME.json on the grid; `wrong` swaps its first ingredient for a stick and wants an empty result; ID is an ingredient that stays in the grid: its stack after the craft goes to REMAINDER and the consumed check leaves it out
  local row=$1 name=$2 how=right keep='' keep_slot='' f plan want_id want_n gives=() ins=() puts=() kind it slots p left
  case ${3:-} in '') ;; wrong) how=wrong ;; *) keep=$3 ;; esac
  REMAINDER="not crafted"
  f=data/$MA/recipe/$name.json
  [ -f "$f" ] || { no "$row recipe $name" "no $f"; return; }
  plan=$(python3 -c "$PY_PLAN" "$f" "$how" 2>&1) || { no "$row recipe $name" "$plan"; return; }
  while read -r kind it slots; do
    case $kind in
      RESULT) want_id=$it; want_n=$slots ;;
      PUT) read -ra p <<< "$slots"; gives+=("$it" "${#p[@]}"); puts+=("$it $slots")
           if [ "$it" = "$keep" ]; then keep_slot=${p[0]}; else ins+=("$it"); fi ;;
    esac
  done <<< "$plan"
  [ -z "$keep" ] || [ -n "$keep_slot" ] || { no "$row recipe $name" "no $keep in its plan: $plan"; return; }
  craft_open "${gives[@]}"
  for p in "${puts[@]}"; do
    read -r it slots <<< "$p"
    # shellcheck disable=SC2086
    grid "$it" $slots
  done
  if [ "$how" = wrong ]; then
    same "$row control: $name with a stick for its first ingredient makes nothing" "$(slot_item 200)" empty
    c close >/dev/null 2>&1; w 5
    return
  fi
  same "$row $name makes $want_id x$want_n" "$(slot_item 200)" "$want_id x$want_n"
  craft_pick
  [ -z "$keep" ] || REMAINDER=$(slot_stack "$keep_slot")
  c close >/dev/null; w 5
  left=$(c inventory | python3 -c '
import json, sys
counts = json.load(sys.stdin).get("counts", {})
print("made=%s left=%s" % (counts.get(sys.argv[1], 0), sum(counts.get(k, 0) for k in sys.argv[2:])))' "$want_id" "${ins[@]}" 2>/dev/null)
  same "$row $name: the result reaches the inventory and the inputs are consumed" "$left" "made=$want_n left=0"
}

# ---- The creative screen (ui lists no tab widgets, so tabs are clicked by position; an item tab shows its list in slots 900-944, creative.rs:247).
tab_points(){ # `X,Y` GUI points of the six top and six bottom tabs (CreativeModeInventoryScreen: 195x136, tabs 26x32 every 27)
  c ui | python3 -c '
import json, sys
gw, gh = json.load(sys.stdin)["gui_size"]
left, top = int((gw - 195) / 2), int((gh - 136) / 2)
for y in (top - 28 + 16, top + 136 - 4 + 16):
    for col in range(6):
        print("%d,%d" % (left + 27 * col + 13, y))' 2>/dev/null
}
grid_point(){ # `X Y`: the GUI point at the centre of the creative item grid (9x5 slots of 18 from 9,18)
  c ui | python3 -c '
import json, sys
gw, gh = json.load(sys.stdin)["gui_size"]
print(int((gw - 195) / 2) + 9 + 81, int((gh - 136) / 2) + 18 + 45)' 2>/dev/null
}
ui_ids(){ # KIND [LABEL]: the ids of the enabled widgets of KIND (and LABEL) on the open screen
  c ui | python3 -c '
import json, sys
for w in json.load(sys.stdin).get("widgets", []):
    if w.get("kind") == sys.argv[1] and (len(sys.argv) < 3 or w.get("label") == sys.argv[2]) and w.get("enabled", True):
        print(w["id"])' "$@" 2>/dev/null
}
ui_display(){ # the item ids in the display slots 900-944 of the open creative tab, `-` for an empty one
  c ui | python3 -c '
import json, sys
by = {w["id"]: w for w in json.load(sys.stdin).get("widgets", [])}
out = []
for i in range(900, 945):
    st = by.get("slot-%d" % i, {}).get("stack")
    out.append(st["item"] if st and st.get("item") else "-")
print(" ".join(out))' 2>/dev/null
}
ui_slot_of(){ # ITEM: `CX CY X0 Y0` GUI points (the slot's centre, the window's title row) of the slot holding ITEM on the open creative screen
  c ui | python3 -c '
import json, sys
d = json.load(sys.stdin)
gw, gh = d["gui_size"]
for w in d.get("widgets", []):
    st = w.get("stack") or {}
    if w.get("kind") == "slot" and st.get("item") == sys.argv[1]:
        print(int(w["bounds"][0]) + 8, int(w["bounds"][1]) + 8, int((gw - 195) / 2) + 8, int((gh - 136) / 2) + 6)
        break' "$1" 2>/dev/null
}
tab_merge(){ # PAGE1 PAGE2: the tab's full list from its top view and its view scrolled to the bottom (rows of 9), `-` dropped; `noscroll` when PAGE2 is not PAGE1 moved down whole rows
  python3 -c '
import sys
a, b = sys.argv[1].split(), sys.argv[2].split()
for k in range(1, 5):
    if len(a) == 45 and len(b) == 45 and b[:45 - 9 * k] == a[9 * k:]:
        print(" ".join(x for x in a[:9 * k] + b if x != "-"))
        break
else:
    print(" ".join(x for x in a if x != "-") if a == b else "noscroll")' "$1" "$2" 2>/dev/null
}

# ---- Screenshots: pixel boxes of an open screen's slots (ui bounds are GUI pixels; the PNG is window pixels).
slot_boxes(){ # UI-JSON PNG SLOT: `IX0 IY0 IX1 IY1`, the item interior of SLOT in the PNG
  local size
  size=$("${PROBE[@]}" size "$2") || return 1
  python3 -c '
import json, sys
d = json.loads(sys.argv[1])
w = {x["id"]: x for x in d.get("widgets", [])}["slot-" + sys.argv[3]]
gw = d["gui_size"][0]
s = float(sys.argv[2].split()[0]) / gw
x, y = w["bounds"][0], w["bounds"][1]
print(" ".join(str(int(v * s)) for v in (x + 3, y + 3, x + 13, y + 13)))' "$1" "$size" "$3" 2>/dev/null
}
tint_of(){ # RRGGBB TINTED-RGB PLAIN-RGB: `yes` when TINTED / PLAIN per channel is RRGGBB / 255 (within 0.10; a 00 channel at most 0.15 of PLAIN's brightest channel, since the world render leaves a constant 2-3 floor that a dark channel would turn into a large ratio), else the ratios
  python3 -c '
import sys
c = int(sys.argv[1], 16)
want = [(c >> 16) & 255, (c >> 8) & 255, c & 255]
t, p = [float(v) for v in sys.argv[2:5]], [max(float(v), 1.0) for v in sys.argv[5:8]]
r = [a / b for a, b in zip(t, p)]
ok = all(a <= 0.15 * max(p) if v == 0 else abs(x - v / 255) <= 0.10 for a, x, v in zip(t, r, want))
print("yes" if ok else "no %.3f %.3f %.3f" % tuple(r))' "$@" 2>/dev/null || echo NaN
}
order_of(){ # R G B: the channels from the largest down, as `GRB`; equal channels keep RGB order
  python3 -c '
import sys
v = [int(x) for x in sys.argv[1:4]]
print("".join(n for _, _, n in sorted(zip(v, [3, 2, 1], "RGB"), reverse=True)))' "$@" 2>/dev/null || echo NaN
}
PY_TIERPX='
import sys
sys.path.insert(0, "tests")
from png_probe import decode
w, h, rows = decode(open(sys.argv[1], "rb").read())
want = {"yellow": (255, 255, 85), "green": (85, 255, 85), "gold": (255, 170, 0)}
n = dict.fromkeys(want, 0)
for row in rows:
    for p in row:
        for k, c in want.items():
            if abs(p[0] - c[0]) <= 12 and abs(p[1] - c[1]) <= 12 and abs(p[2] - c[2]) <= 12:
                n[k] += 1
print(n["yellow"], n["green"], n["gold"])
'
tier_px(){ python3 -I -c "$PY_TIERPX" "$1" 2>/dev/null; } # PNG: how many pixels are the text colours yellow (FFFF55), green (55FF55) and gold (FFAA00)
tier_seen(){ # PNG BASE-PNG: the one text colour the PNG adds over BASE-PNG (at least 10 more pixels, the others at most 4 more): yellow, green, gold, none, or `mixed Y G O`
  local a b
  read -ra a <<< "$(tier_px "$1")"; read -ra b <<< "$(tier_px "$2")"
  if [ "${#a[@]}" -ne 3 ] || [ "${#b[@]}" -ne 3 ]; then echo undecoded; return; fi
  python3 -c '
import sys
d = [int(x) - int(y) for x, y in zip(sys.argv[1:4], sys.argv[4:7])]
names = ["yellow", "green", "gold"]
big = [n for n, v in zip(names, d) if v >= 10]
print(big[0] if len(big) == 1 and sorted(d)[1] <= 4 else "none" if max(d) <= 4 else "mixed %d %d %d" % tuple(d))' "${a[@]}" "${b[@]}"
}

# ---- Plots on one platform (dirt at y 99, Y = 100), each at least 8 blocks from the next; the crafting table at 96 30.
ingame_init "## Slice 4:"
"${PROBE[@]}" --self-test >/dev/null || no "SETUP tests/png_probe.py --self-test failed"
[ "${#TAB_ORDER[@]}" -eq 54 ] || no "SETUP TAB_ORDER lists ${#TAB_ORDER[@]} ids, want 54"
launch fresh
ingame_platform -2 -2 100 124 50 122
rule random_tick_speed 0
rule block_drops true
rule advance_weather false
cmd "weather clear"
mode creative

echo "== bind: blocks, states and items (z 0)"
stand 14 0
declare -A POS=()
x=0
for b in "${BLOCKS[@]}"; do
  put "$MA:$b" "$x" 0
  POS[$b]="$x 0"
  same "$(row_of "$b") $MA:$b reads back" "$(id_at "$x" "$Y" 0)" "$MA:$b"
  x=$((x + 2))
done
for t in "${TIERS[@]}"; do
  for n in 0 1 2 3 4 5 6 7; do
    set_at 20 "$Y" 0 "${FL[$t]}[moisture=$n]"
    same "4F1 ${FL[$t]}[moisture=$n] reads back" "$(block_state 20 "$Y" 0)" "${FL[$t]}[moisture=$n]"
  done
done
set_at 20 "$Y" 0 minecraft:air
try setblock 24 "$Y" 0 "$MA:imperium_farmland"; w 2
refusal "4F1 control: setblock of $MA:imperium_farmland (tier 4, not shipped) is refused and the block stays air" "$(is_air 24 "$Y" 0)"
for it in "${ITEMS[@]}"; do
  cmd "clear @s"
  c give "$MA:$it" 5 >/dev/null; w 3
  same "$(row_of "$it") give $it 5" "$(inv_count "$MA:$it")" 5
done
cmd "clear @s"

echo "== tags (on the bind blocks)"
tag_blocks(){ # ROW TAG ID...: each block (placed by bind) is in #TAG
  local row=$1 tag=$2 id
  shift 2
  for id in "$@"; do
    read -r bx bz <<< "${POS[$id]}"
    same "$row $MA:$id is in #$tag" "$(test_count "block $bx $Y $bz #$tag")" 1
  done
}
tag_items(){ # ROW TAG ID...: each item (an id with a namespace, or this mod's) in the main hand is in #TAG
  local row=$1 tag=$2 id
  shift 2
  for id in "$@"; do
    case $id in *:*) ;; *) id=$MA:$id ;; esac
    hand "$id"
    same "$row $id is in item tag #$tag" "$(test_count "items entity @s weapon.mainhand #$tag")" 1
  done
}
tag_blocks 4T1 minecraft:mineable/pickaxe "${STORAGE[@]}"
tag_blocks 4T1 minecraft:mineable/shovel prudentium_farmland tertium_farmland
tag_blocks 4T1 minecraft:supports_crops prudentium_farmland tertium_farmland
tag_blocks 4T1 minecraft:grows_crops prudentium_farmland tertium_farmland
tag_blocks 4T1 minecraft:needs_stone_tool prudentium_ingot_block tertium_ingot_block
read -r bx bz <<< "${POS[prudentium_gemstone_block]}"
if inject SELFTEST; then want=0; else want=1; fi # S11
same "4T1 $MA:prudentium_gemstone_block is in #minecraft:needs_iron_tool" "$(test_count "block $bx $Y $bz #minecraft:needs_iron_tool")" "$want"
tag_blocks 4T1 minecraft:needs_iron_tool tertium_gemstone_block
tag_blocks 4T2 c:storage_blocks "${STORAGE[@]}"
for t in "${TIERS[@]}"; do
  tag_blocks 4T2 "c:storage_blocks/${t}_essence" "${t}_block"
  tag_blocks 4T2 "c:storage_blocks/${t}_ingot" "${t}_ingot_block"
  tag_blocks 4T2 "c:storage_blocks/${t}_gemstone" "${t}_gemstone_block"
done
put minecraft:stone 28 0
same "4T2 control: minecraft:stone is not in #c:storage_blocks/prudentium_essence" "$(test_count "block 28 $Y 0 #c:storage_blocks/prudentium_essence")" 0
same "4T1 control: minecraft:stone is not in #minecraft:grows_crops" "$(test_count "block 28 $Y 0 #minecraft:grows_crops")" 0
tag_items 4T2 c:storage_blocks "${STORAGE[@]}"
for t in "${TIERS[@]}"; do
  tag_items 4T2 "c:storage_blocks/${t}_essence" "${t}_block"
  tag_items 4T2 "c:storage_blocks/${t}_ingot" "${t}_ingot_block"
  tag_items 4T2 "c:storage_blocks/${t}_gemstone" "${t}_gemstone_block"
  tag_items 4T2 c:gems "${t}_gemstone"
  tag_items 4T2 "c:gems/$t" "${t}_gemstone"
  tag_items 4T2 c:ingots "${t}_ingot"
  tag_items 4T2 "c:ingots/$t" "${t}_ingot"
  tag_items 4T2 c:nuggets "${t}_nugget"
  tag_items 4T2 "c:nuggets/$t" "${t}_nugget"
  tag_items 4T2 "$MA:${t}_tool_materials" "${t}_ingot"
  tag_items 4T2 "$MA:repairs_${t}_armor" "${t}_ingot"
done
hand minecraft:stick
same "4T2 control: a stick is not in item tag #c:ingots/prudentium" "$(test_count "items entity @s weapon.mainhand #c:ingots/prudentium")" 0
cmd "clear @s"
cmd "fill 0 $Y 0 30 $Y 0 minecraft:air"
clear_items

echo "== English names (give feedback and the tier lines)"
for id in "${BLOCKS[@]}" "${ITEMS[@]}"; do
  check "4A2 give $MA:$id names it \"${NAME[$id]}\"" "$(say "give @s $MA:$id")" "${NAME[$id]}"
done
check "4A2 control: give minecraft:stick names it \"Stick\"" "$(say "give @s minecraft:stick")" "Stick"
for l in 1 2 3; do
  check "4A2 tooltip.$MA.tier with cropTier.$MA.$l reads \"Tier: $l\"" \
    "$(say "tellraw @s {\"translate\":\"tooltip.$MA.tier\",\"with\":[{\"translate\":\"cropTier.$MA.$l\"}]}")" "Tier: $l"
done
cmd "clear @s"

echo "== tool tiers (x 0, z 10, survival)"
tier(){ # ROW TOOL BLOCK N: TOOL breaks BLOCK; N=1: it drops itself once (4D1), N=0: nothing of this mod drops
  local row=$1 tool=$2 blk=$3
  put "$MA:$blk" 0 10
  if [ "$tool" = hand ]; then cmd "clear @s"; c select 1 >/dev/null; else cmd "clear @s"; hand "$tool"; fi
  brk 0 10 60
  same "$row ${tool#minecraft:} breaks $blk" "$(is_air 0 "$Y" 10)" yes
  if [ "$4" = 1 ]; then
    same "4D1 ${tool#minecraft:} on $blk drops it x1 and nothing else of this mod" "$(broke "$MA:$blk") $(broke "$MA:")" "1 1"
  else
    same "$row ${tool#minecraft:} on $blk drops nothing of this mod" "$(broke "$MA:")" 0
  fi
}
mode survival
for t in "${TIERS[@]}"; do
  tier 4B1 minecraft:wooden_pickaxe "${t}_block" 1
  tier 4B2 minecraft:wooden_pickaxe "${t}_ingot_block" 0
  tier 4B2 minecraft:stone_pickaxe "${t}_ingot_block" 1
  tier 4B3 minecraft:wooden_pickaxe "${t}_gemstone_block" 0
  tier 4B3 minecraft:stone_pickaxe "${t}_gemstone_block" 0
  tier 4B3 minecraft:iron_pickaxe "${t}_gemstone_block" 1
done
tier 4B1 hand prudentium_block 0
cmd "clear @s"
mode creative
clear_items

echo "== farmland block: planting (z 20)"
set_at 0 $FARM 20 "${FL[prudentium]}[moisture=7]"
set_at 2 $FARM 20 "${FL[prudentium]}[moisture=7]"
set_at 4 $FARM 20 "${FL[tertium]}[moisture=7]"
set_at 6 $FARM 20 "${FL[tertium]}[moisture=7]"
set_at 8 $FARM 20 minecraft:stone
cmd "clear @s"; c give "$SEEDS" 4 >/dev/null; c give minecraft:wheat_seeds 4 >/dev/null; w 3
stand 4 20
for spec in "0 prudentium $SEEDS $CROP" "2 prudentium minecraft:wheat_seeds $WHEAT" "4 tertium $SEEDS $CROP" "6 tertium minecraft:wheat_seeds $WHEAT"; do
  read -r px t sd want <<< "$spec"
  c place "$px" "$Y" 20 --item "$sd" >/dev/null 2>&1; w 3
  same "4F1 ${sd#*:} plant on $t farmland" "$(block_state "$px" "$Y" 20)" "${want}[age=0]"
done
c place 8 "$Y" 20 --item "$SEEDS" >/dev/null 2>&1; w 3
same "4F1 control: inferium seeds on stone place nothing" "$(is_air 8 "$Y" 20)" yes
cmd "clear @s"

echo "== dry-out (z 30; random_tick_speed 1000; water at x 25)"
set_at 0 $FARM 30 "${FL[prudentium]}[moisture=7]"
set_at 2 $FARM 30 "${FL[prudentium]}[moisture=0]"
set_at 4 $FARM 30 "${FL[tertium]}[moisture=7]"
set_at 6 $FARM 30 "${FL[tertium]}[moisture=0]"
set_at 8 $FARM 30 "${VFARM}[moisture=0]"
set_at 25 $((FARM - 1)) 30 minecraft:stone; set_at 25 $FARM 30 minecraft:water
set_at 22 $FARM 30 "${FL[prudentium]}[moisture=0]"
set_at 28 $FARM 30 "${FL[tertium]}[moisture=0]"
stand 14 30
rule random_tick_speed 1000
long_wait 300
rule random_tick_speed 0
for t in "${TIERS[@]}"; do
  case $t in prudentium) x7=0 x0=2 xw=22 ;; *) x7=4 x0=6 xw=28 ;; esac
  same "4F2 $t farmland at moisture 7 with no water dries to moisture 0" "$(block_state "$x7" $FARM 30)" "${FL[$t]}[moisture=0]"
  if [ "$t" = prudentium ] && inject SELFTEST; then want=minecraft:dirt; else want="${FL[$t]}[moisture=0]"; fi # S3
  same "4F2 $t farmland at moisture 0 with no water stays farmland" "$(block_state "$x0" $FARM 30)" "$want"
  same "4F2 $t farmland 3 blocks from water is wetted to 7" "$(block_state "$xw" $FARM 30)" "${FL[$t]}[moisture=7]"
done
same "4F2 control: vanilla farmland at moisture 0 with no crop turns to dirt" "$(block_state 8 $FARM 30)" minecraft:dirt
for spec in "34 prudentium" "37 tertium"; do
  read -r sx t <<< "$spec"
  set_at "$sx" $FARM 30 "${FL[$t]}[moisture=7]"
  set_at "$sx" "$Y" 30 minecraft:stone; w 3
  same "4F2 a solid block set above $t farmland turns it to dirt" "$(block_state "$sx" $FARM 30)" minecraft:dirt
done

echo "== trample (z 40, survival)"
set_at 0 $FARM 40 "${FL[prudentium]}[moisture=7]"
set_at 4 $FARM 40 "${FL[tertium]}[moisture=7]"
set_at 8 $FARM 40 "${VFARM}[moisture=7]"
stand 4 40
mode survival
for spec in "0 prudentium" "4 tertium"; do
  read -r tx t <<< "$spec"
  cmd "tp @s $tx.5 $((Y + 4)) 40.5"; w 40
  if [ "$t" = prudentium ] && inject SELFTEST; then want=minecraft:dirt; else want="${FL[$t]}[moisture=7]"; fi # S4
  same "4F3 a survival player landing from 4 blocks leaves $t farmland" "$(block_state "$tx" $FARM 40)" "$want"
done
cmd "tp @s 8.5 $((Y + 4)) 40.5"; w 40
same "4F3 control: the same landing tramples vanilla farmland to dirt" "$(block_state 8 $FARM 40)" minecraft:dirt
mode creative

echo "== farmland drops (rows of 80 at z 50 and 54; silk touch at x 90)"
for t in "${TIERS[@]}"; do
  case $t in prudentium) rz=50 ;; *) rz=54 ;; esac
  clear_items
  cmd "fill 0 $((FARM - 1)) $rz 79 $((FARM - 1)) $rz minecraft:stone"
  cmd "fill 0 $FARM $rz 79 $FARM $rz ${FL[$t]}[moisture=7]"
  stand 40 "$rz"
  need "80 $t farmland in the row" "$(of "$(census 0 $FARM "$rz" 79 $FARM "$rz")" "${FL[$t]}")" 80
  snap_before
  cmd "fill 0 $FARM $rz 79 $FARM $rz minecraft:air destroy"; w 40
  snap_after 48
  same "4F4 80 broken $t farmland drop 80 dirt" "$(broke minecraft:dirt)" 80
  if [ "$t" = prudentium ] && inject SELFTEST; then lo=0; hi=0; else lo=6; hi=36; fi # S5
  between "4F4 80 broken $t farmland drop 6..36 $t essence (p 0.25)" "$(broke "${ESS[$t]}")" "$lo" "$hi"
  others=0
  for o in "${ALL_TIERS[@]}"; do [ "$o" = "$t" ] || others=$((others + $(broke "${ESS[$o]}"))); done
  same "4F4 broken $t farmland drop no other tier's essence" "$others" 0
  same "4F4 broken $t farmland drop no farmland" "$(broke "${FL[$t]}")" 0
  cmd "fill 0 $FARM $rz 79 $FARM $rz minecraft:dirt"
  clear_items
  set_at 90 $((FARM - 1)) "$rz" minecraft:stone
  set_at 90 $FARM "$rz" "${FL[$t]}[moisture=7]"
  mode survival
  cmd "clear @s"; hand "minecraft:diamond_shovel$SILK"
  stand 90 "$rz"; clear_items
  snap_before
  BRK=$(c break 90 $FARM "$rz" --timeout 40 2>&1); w 20
  snap_after 6
  echo "  break 90 $FARM $rz: $(printf '%s' "$BRK" | head -c 200)"
  same "4F4 a silk-touch shovel drops the $t farmland itself, no dirt" "$(broke "${FL[$t]}") $(broke minecraft:dirt)" "1 0"
  cmd "clear @s"
  mode creative
  set_at 90 $FARM "$rz" minecraft:dirt
  clear_items
done

echo "== essence conversion (z 60 single plots, z 66 a row of 64; survival)"
set_at 0 $FARM 60 "${VFARM}[moisture=5]"
set_at 3 $FARM 60 "${FL[prudentium]}[moisture=5]"
set_at 6 $FARM 60 "${FL[tertium]}[moisture=5]"
set_at 9 $FARM 60 "${FL[prudentium]}[moisture=5]"
set_at 12 $FARM 60 minecraft:dirt
mode survival
convert_at(){ # X ESSENCE-TIER: three of that essence in hand, used once on X FARM 60; false when the crosshair is not on it
  cmd "clear @s"; hand "${ESS[$2]}" 3
  clear_items
  aim_ground "$1" 60 || return 1
  snap_before
  use_held; w 5
  snap_after 4
}
if convert_at 0 prudentium; then
  same "4F5 (a) prudentium essence on vanilla farmland makes prudentium farmland, moisture kept" "$(block_state 0 $FARM 60)" "${FL[prudentium]}[moisture=5]"
  same "4F5 (a) the conversion spends one essence (3 -> 2)" "$(inv_count "${ESS[prudentium]}")" 2
  same "4F5 (a) vanilla farmland pops no essence (inferium, tertium gained)" "$(broke "${ESS[inferium]}") $(broke "${ESS[tertium]}")" "0 0"
fi
if convert_at 3 tertium; then
  same "4F5 (c) tertium essence on prudentium farmland makes tertium farmland, moisture kept" "$(block_state 3 $FARM 60)" "${FL[tertium]}[moisture=5]"
  same "4F5 (c) one tertium essence is spent and no tertium or inferium pops (tertium -1, inferium 0)" "$(broke "${ESS[tertium]}") $(broke "${ESS[inferium]}")" "-1 0"
  echo "  (c) prudentium essence popped: $(broke "${ESS[prudentium]}")"
fi
if convert_at 6 inferium; then
  same "4F5 (d) inferium essence on tertium farmland converts down to inferium farmland, moisture kept" "$(block_state 6 $FARM 60)" "${FL[inferium]}[moisture=5]"
  same "4F5 (d) one inferium essence is spent and no inferium or prudentium pops (inferium -1, prudentium 0)" "$(broke "${ESS[inferium]}") $(broke "${ESS[prudentium]}")" "-1 0"
  echo "  (d) tertium essence popped: $(broke "${ESS[tertium]}")"
fi
if convert_at 9 prudentium; then
  same "4F5 control: prudentium essence on prudentium farmland leaves it" "$(block_state 9 $FARM 60)" "${FL[prudentium]}[moisture=5]"
  if inject NEGATIVE; then want=2; else want=3; fi # N1
  same "4F5 control: prudentium essence on prudentium farmland is not spent (stays 3)" "$(inv_count "${ESS[prudentium]}")" "$want"
fi
if convert_at 12 prudentium; then
  same "4F5 control: prudentium essence on dirt leaves it" "$(block_state 12 $FARM 60)" minecraft:dirt
  same "4F5 control: prudentium essence on dirt is not spent (stays 3)" "$(inv_count "${ESS[prudentium]}")" 3
fi
echo "  (b) 64 inferium farmland at moisture 3, prudentium essence used on each"
cmd "fill 0 $FARM 66 63 $FARM 66 ${FL[inferium]}[moisture=3]"
cmd "clear @s"; hand "${ESS[prudentium]}" 64
clear_items
stand 32 66
snap_before
used=0
for ((cx = 0; cx < 64; cx++)); do
  aim_ground "$cx" 66 || continue
  use_held; used=$((used + 1))
done
stand 32 66; w 20
snap_after 40
converted=0
for ((cx = 0; cx < 64; cx++)); do [ "$(block_state "$cx" $FARM 66)" = "${FL[prudentium]}[moisture=3]" ] && converted=$((converted + 1)); done
echo "  (b) uses $used, converted $converted, prudentium essence left $(inv_count "${ESS[prudentium]}")"
same "4F5 (b) 64 prudentium essence turn 64 inferium farmland into prudentium farmland at moisture 3" "$converted" 64
same "4F5 (b) all 64 prudentium essence are spent" "$(inv_count "${ESS[prudentium]}")" 0
if inject SELFTEST; then lo=0; hi=0; else lo=5; hi=27; fi # S6
between "4F5 (b) 64 conversions pop 5..27 inferium essence (p 0.25)" "$(broke "${ESS[inferium]}")" "$lo" "$hi"
same "4F5 (b) the conversions pop no tertium essence" "$(broke "${ESS[tertium]}")" 0
cmd "clear @s"
mode creative
clear_items

echo "== harvest (200 ripe inferium crops each: prudentium x 0..19, tertium x 30..49, inferium control x 60..79; z 70..79)"
for spec in "0 prudentium" "30 tertium" "60 inferium"; do
  read -r hx t <<< "$spec"
  cmd "fill $hx $FARM 70 $((hx + 19)) $FARM 79 ${FL[$t]}[moisture=7]"
  cmd "fill $hx $Y 70 $((hx + 19)) $Y 79 ${CROP}[age=7]"
done
for spec in "0 prudentium" "30 tertium" "60 inferium"; do
  read -r hx t <<< "$spec"
  clear_items
  hover "$((hx + 10)).5" "$Y" 75.5
  need "200 ripe crops on $t farmland" "$(of "$(census "$hx" "$Y" 70 $((hx + 19)) "$Y" 79)" "$CROP")" 200
  snap_before
  cmd "fill $hx $Y 70 $((hx + 19)) $Y 79 minecraft:air destroy"; w 40
  snap_after 24
  ess=$(broke "${ESS[inferium]}"); seeds=$(broke "$SEEDS")
  echo "  $t farmland: essence $ess, seeds $seeds"
  case $t in
    prudentium)
      between "4D2 200 ripe crops on prudentium farmland drop 270..330 essence (200 + Bin(200, 1/2))" "$ess" 270 330
      if inject SELFTEST; then lo=200; hi=200; else lo=202; hi=238; fi # S2
      between "4D2 200 ripe crops on prudentium farmland drop 202..238 seeds (200 + Bin(200, 0.1))" "$seeds" "$lo" "$hi" ;;
    tertium)
      if inject SELFTEST; then want=200; else want=400; fi # S1
      same "4D3 200 ripe crops on tertium farmland drop exactly 400 essence" "$ess" "$want"
      between "4D3 200 ripe crops on tertium farmland drop 202..238 seeds (200 + Bin(200, 0.1))" "$seeds" 202 238 ;;
    *)
      same "4D2 control: 200 ripe crops on inferium farmland drop exactly 200 essence (2D5)" "$ess" 200 ;;
  esac
done
clear_items
mode survival
for spec in "0 prudentium" "6 prudentium" "12 prudentium" "20 tertium" "26 tertium" "32 tertium"; do
  read -r hx t <<< "$spec"
  plant "${CROP}[age=7]" "$hx" 84 "${FL[$t]}[moisture=7]"
  cmd "clear @s"; c select 1 >/dev/null
  brk "$hx" 84 10
  if [ "$t" = prudentium ]; then
    between "4D2 a ripe crop on prudentium farmland broken by hand drops 1..2 essence" "$(broke "${ESS[inferium]}")" 1 2
  else
    same "4D3 a ripe crop on tertium farmland broken by hand drops 2 essence" "$(broke "${ESS[inferium]}")" 2
  fi
done
cmd "clear @s"
mode creative
clear_items

echo "== growth (random_tick_speed 100, 600 ticks; 3 rows of 16 wheat per soil at z 89, 91, 93)"
# 9.0.12 has no tier speed: moist essence farmland is fertile exactly as moist vanilla farmland (ma-4.md §1.4); 3x16 crops per soil keep the dry control 6 sigma apart.
GROW=("moist 0 ${VFARM}[moisture=7] minecraft:water" "prudentium 20 ${FL[prudentium]}[moisture=7] minecraft:water"
  "tertium 40 ${FL[tertium]}[moisture=7] minecraft:water" "dry 70 ${VFARM}[moisture=0] minecraft:stone")
cmd "fill 0 $((FARM - 1)) 88 85 $((FARM - 1)) 94 minecraft:stone"
for g in "${GROW[@]}"; do
  read -r gn gx soil sep <<< "$g"
  for gz in 88 90 92 94; do cmd "fill $gx $FARM $gz $((gx + 15)) $FARM $gz $sep"; done
  for gz in 89 91 93; do
    cmd "fill $gx $FARM $gz $((gx + 15)) $FARM $gz $soil"
    cmd "fill $gx $Y $gz $((gx + 15)) $Y $gz ${WHEAT}[age=0]"
  done
done
hover 42.5 "$Y" 97.5
for g in "${GROW[@]}"; do
  read -r gn gx soil sep <<< "$g"
  need "48 wheat at age 0 on the $gn soil" "$(of "$(census "$gx" "$Y" 89 $((gx + 15)) "$Y" 93)" "$WHEAT")" 48
done
rule random_tick_speed 100
long_wait 600
rule random_tick_speed 0
declare -A MEAN=()
for g in "${GROW[@]}"; do
  read -r gn gx soil sep <<< "$g"
  sum=0 n=0
  for gz in 89 91 93; do
    for ((x = gx; x <= gx + 15; x++)); do
      age=$(age_of "$WHEAT" "$x" "$gz")
      isnum "$age" && { sum=$((sum + age)); n=$((n + 1)); }
    done
  done
  need "48 wheat read on the $gn soil" "$n" 48
  MEAN[$gn]=$(( n > 0 ? 100 * sum / n : 0 ))
  echo "  $gn soil: mean age x100 ${MEAN[$gn]} over $n wheat; soil at the row start now $(block_state "$gx" $FARM 89)"
done
for t in "${TIERS[@]}"; do
  between "4G1 wheat on moist $t farmland: mean age within 1.00 of moist vanilla (x100 difference)" "$(( MEAN[$t] - MEAN[moist] ))" -100 100
done
same "4G1 control: wheat on moist vanilla farmland outgrows dry vanilla farmland" "$(yes_if [ "${MEAN[moist]}" -gt "${MEAN[dry]}" ])" yes
if inject SELFTEST; then want=no; else want=yes; fi # S12
same "4G1 wheat on moist prudentium farmland outgrows dry vanilla farmland" "$(yes_if [ "${MEAN[prudentium]}" -gt "${MEAN[dry]}" ])" "$want"
same "4G1 wheat on moist tertium farmland outgrows dry vanilla farmland" "$(yes_if [ "${MEAN[tertium]}" -gt "${MEAN[dry]}" ])" yes

echo "== recipes (crafting table at $CX $Y $CZ)"
for t in "${TIERS[@]}"; do
  case $t in prudentium) chain=4R3 ;; *) chain=4R4 ;; esac
  for r in "${t}_block" "${t}_block_uncraft" "${t}_ingot" "${t}_ingot_block" "${t}_ingot_block_uncraft" "${t}_ingot_recraft" \
    "${t}_ingot_uncraft" "${t}_gemstone" "${t}_gemstone_block" "${t}_gemstone_block_uncraft"; do
    craft_recipe "$chain" "$r"
    craft_recipe "$chain" "$r" wrong
  done
  craft_recipe 4R1 "${t}_essence_uncraft"
  craft_recipe 4R1 "${t}_essence_uncraft" wrong
  craft_recipe 4R1 "${t}_essence" "$CRYSTAL"
  if [ "$t" = prudentium ] && inject SELFTEST; then want=empty; else want="$CRYSTAL d=1 e=no"; fi # S8
  same "4R1 ${t}_essence: the infusion crystal at damage 0 stays in the grid at damage 1" "$REMAINDER" "$want"
  craft_recipe 4R1 "${t}_essence" wrong
  craft_recipe 4R2 "${t}_block_combine" "$MASTER"
  same "4R2 ${t}_block_combine: the master infusion crystal stays in the grid undamaged" "$REMAINDER" "$MASTER d=0 e=no"
  craft_recipe 4R2 "${t}_block_combine" wrong
  craft_recipe 4R5 "${t}_farmland"
  craft_recipe 4R5 "${t}_farmland" wrong
  craft_open minecraft:wooden_hoe 1 "${ESS[$t]}" 1 minecraft:dirt 1
  grid minecraft:wooden_hoe 100; grid "${ESS[$t]}" 101; grid minecraft:dirt 102
  same "4R5 ${t}_farmland_till: a wooden hoe + $t essence + dirt make $t farmland" "$(slot_item 200)" "${FL[$t]} x1"
  craft_pick
  same "4R5 ${t}_farmland_till: the hoe stays in the grid with damage 1" "$(slot_stack 100)" "minecraft:wooden_hoe d=1 e=no"
  c close >/dev/null; w 5
  same "4R5 ${t}_farmland_till: the crafted $t farmland reaches the inventory" "$(inv_count "${FL[$t]}")" 1
  craft_open "${ESS[$t]}" 1 minecraft:dirt 1
  grid "${ESS[$t]}" 100; grid minecraft:dirt 101
  same "4R5 control: $t essence + dirt with no hoe make nothing" "$(slot_item 200)" empty
  c close >/dev/null; w 5
done
craft_open "${ESS[inferium]}" 4 "$CRYSTAL" 1
grid "${ESS[inferium]}" 101 103 105 107; grid "$CRYSTAL" 104
same "4R1 control: four inferium essence around a crystal make prudentium essence, never tertium" "$(slot_item 200)" "${ESS[prudentium]} x1"
c close >/dev/null; w 5
cmd "clear @s"

echo "== tints (farmland x 0..20, z 104..115 seen from above; hotbar slots in the inventory screen)"
cmd "fill 0 $FARM 104 6 $FARM 115 ${VFARM}[moisture=7]"
cmd "fill 7 $FARM 104 13 $FARM 115 ${FL[prudentium]}[moisture=7]"
cmd "fill 14 $FARM 104 20 $FARM 115 ${FL[tertium]}[moisture=7]"
cmd "fill 0 $Y 104 20 $((Y + 8)) 115 minecraft:air"
cmd "time set 6000"
mode spectator
hover 10.5 $((Y + 8)) 109.5
c look 180 90 >/dev/null; w 10
c key f1 tap >/dev/null; w 20
shot ma4-farmland-tint.png
c key f1 tap >/dev/null; w 5
mode creative
PNG=tests/results/ma4-farmland-tint.png
if read -r pw ph < <("${PROBE[@]}" size "$PNG" 2>/dev/null); then
  read -r vr vg vb < <("${PROBE[@]}" mean "$PNG" $((pw * 20 / 100)) $((ph * 40 / 100)) $((pw * 30 / 100)) $((ph * 60 / 100)))
  read -r pr pg pb < <("${PROBE[@]}" mean "$PNG" $((pw * 45 / 100)) $((ph * 40 / 100)) $((pw * 55 / 100)) $((ph * 60 / 100)))
  read -r tr tg tb < <("${PROBE[@]}" mean "$PNG" $((pw * 70 / 100)) $((ph * 40 / 100)) $((pw * 80 / 100)) $((ph * 60 / 100)))
  echo "  patch mean RGB: vanilla $vr $vg $vb; prudentium $pr $pg $pb; tertium $tr $tg $tb"
  same "4K1 control: the vanilla farmland patch is brown (R > G > B)" "$(order_of "$vr" "$vg" "$vb")" RGB
  if inject SELFTEST; then want=yes; else want=no; fi # S9
  same "4K1 the prudentium patch is green: R > G is $want" "$(yes_if [ "${pr:-0}" -gt "${pg:-0}" ])" "$want"
  same "4K1 the prudentium patch is green: G > R and G > B" "$(order_of "$pr" "$pg" "$pb" | cut -c1)" G
  same "4K1 the prudentium patch is the vanilla patch times 0x008C23" "$(tint_of "${COLOR[prudentium]}" "$pr" "$pg" "$pb" "$vr" "$vg" "$vb" | cut -d' ' -f1)" yes
  echo "  prudentium / vanilla per channel: $(tint_of "${COLOR[prudentium]}" "$pr" "$pg" "$pb" "$vr" "$vg" "$vb")"
  same "4K1 the tertium patch is orange: R > G > B" "$(order_of "$tr" "$tg" "$tb")" RGB
  same "4K1 the tertium patch is the vanilla patch times 0xB74900" "$(tint_of "${COLOR[tertium]}" "$tr" "$tg" "$tb" "$vr" "$vg" "$vb" | cut -d' ' -f1)" yes
  echo "  tertium / vanilla per channel: $(tint_of "${COLOR[tertium]}" "$tr" "$tg" "$tb" "$vr" "$vg" "$vb")"
else
  no "4K1 the farmland screenshot decodes" "tests/png_probe.py size $PNG failed"
fi
mode survival
stand 10 100
cmd "clear @s"
cmd "item replace entity @s hotbar.0 with $VFARM"
cmd "item replace entity @s hotbar.1 with ${FL[prudentium]}"
cmd "item replace entity @s hotbar.2 with ${FL[tertium]}"
c select 9 >/dev/null; w 5
c open-inventory >/dev/null; w 10
UI=$(c ui)
shot ma4-hotbar-tint.png
PNG=tests/results/ma4-hotbar-tint.png
read -ra s0 <<< "$(slot_boxes "$UI" "$PNG" 0)"
read -ra s1 <<< "$(slot_boxes "$UI" "$PNG" 1)"
read -ra s2 <<< "$(slot_boxes "$UI" "$PNG" 2)"
if [ "${#s0[@]}" -eq 4 ] && [ "${#s1[@]}" -eq 4 ] && [ "${#s2[@]}" -eq 4 ]; then
  read -r vr vg vb < <("${PROBE[@]}" mean "$PNG" "${s0[@]}")
  read -r pr pg pb < <("${PROBE[@]}" mean "$PNG" "${s1[@]}")
  read -r tr tg tb < <("${PROBE[@]}" mean "$PNG" "${s2[@]}")
  echo "  item RGB: vanilla farmland $vr $vg $vb; prudentium $pr $pg $pb; tertium $tr $tg $tb"
  same "4K1 control: the vanilla farmland item is brown (R > G)" "$(yes_if [ "${vr:-0}" -gt "${vg:-0}" ])" yes
  same "4K1 the prudentium farmland item is green: G > R and G > B" "$(order_of "$pr" "$pg" "$pb" | cut -c1)" G
  same "4K1 the prudentium farmland item is the vanilla item times 0x008C23" "$(tint_of "${COLOR[prudentium]}" "$pr" "$pg" "$pb" "$vr" "$vg" "$vb")" yes
  same "4K1 the tertium farmland item is orange: R > G > B" "$(order_of "$tr" "$tg" "$tb")" RGB
  same "4K1 the tertium farmland item is the vanilla item times 0xB74900" "$(tint_of "${COLOR[tertium]}" "$tr" "$tg" "$tb" "$vr" "$vg" "$vb")" yes
else
  no "4K1 the hotbar slots are found in the inventory screen" "ui has no slot-0..2 bounds or the PNG did not decode"
fi
c close >/dev/null; w 5
cmd "clear @s"; c select 1 >/dev/null
mode creative

echo "== creative tab and the farmland tooltips"
cmd "clear @s"
cmd "item replace entity @s hotbar.0 with minecraft:stick"
c open-inventory >/dev/null; w 10
page1="" building=no
for page in 1 2 3 4 5; do
  for t in $(tab_points); do
    c click-at "${t%,*}" "${t#*,}" >/dev/null; w 3
    shown=$(ui_display)
    case $shown in "minecraft:oak_log "*) building=yes ;; esac
    case $shown in "$MA:"*) page1=$shown; echo "  the $MA tab is at $t on page $page"; break 2 ;; esac
  done
  nxt=$(ui_ids button ">" | head -1)
  [ -n "$nxt" ] || break
  c click "$nxt" >/dev/null; w 3
done
declare -A SEEN=()
for it in "${ALL_TIERS[@]}" stick; do SEEN[$it]="no hover"; done
if [ -n "$page1" ] && read -r sx sy bx by < <(ui_slot_of "${FL[inferium]}"); then
  c drag-at "$bx" "$by" "$bx" "$((by + 1))" >/dev/null; w 10
  shot ma4-tip-none.png
  for it in "${ALL_TIERS[@]}" stick; do
    id=${FL[$it]:-minecraft:stick}
    if read -r sx sy bx by < <(ui_slot_of "$id"); then
      c drag-at "$bx" "$by" "$sx" "$sy" >/dev/null; w 10
      shot "ma4-tip-$it.png"
      SEEN[$it]=$(tier_seen "tests/results/ma4-tip-$it.png" tests/results/ma4-tip-none.png)
      echo "  hover $id: text colour added $(tier_px "tests/results/ma4-tip-$it.png") (yellow green gold) -> ${SEEN[$it]}; text readout [$( { c ui; c narration; } | grep -o 'Tier: [0-9]' | head -1)]"
      c drag-at "$bx" "$by" "$bx" "$((by + 1))" >/dev/null; w 5
    else
      SEEN[$it]="no slot"
    fi
  done
fi
tab_list=$page1
if [ -n "$page1" ] && read -r gx gy < <(grid_point); then
  c scroll-at "$gx" "$gy" -10 >/dev/null; w 5
  tab_list=$(tab_merge "$page1" "$(ui_display)")
  c scroll-at "$gx" "$gy" 10 >/dev/null; w 3
fi
c close >/dev/null; w 5
cmd "clear @s"
same "4N1 control: the Building Blocks tab (first item minecraft:oak_log) is found" "$building" yes
want_list=$(printf '%s ' "${TAB_ORDER[@]/#/$MA:}")
got_n=$(printf '%s\n' "$tab_list" | wc -w)
if inject SELFTEST; then want=38; else want=54; fi # S10
same "4N1 the $MA tab lists 54 entries (the tab scrolled to its end)" "$got_n" "$want"
same "4N1 the tab lists the 54 ids in the 9.0.12 order" "$tab_list" "${want_list% }"
same "4F6 the hovered inferium farmland adds a yellow tier name (Tier: 1, F1)" "${SEEN[inferium]}" yellow
if inject SELFTEST; then want=yellow; else want=green; fi # S7
same "4F6 the hovered prudentium farmland adds a green tier name (Tier: 2)" "${SEEN[prudentium]}" "$want"
same "4F6 the hovered tertium farmland adds a gold tier name (Tier: 3)" "${SEEN[tertium]}" gold
same "4F6 control: the hovered stick adds no tier colour" "${SEEN[stick]}" none

shutdown
echo "== assets (game log scan after quit)"
# Pin messages: sunrise-client-render/src/model_library.rs:154, sprites.rs:566, models/catalog.rs:434; start line: cargo-sunrise-mod/src/dev.rs:803.
logs=("$GAMELOG")
[ -f "$GAME_DIR/logs/latest.log" ] && logs+=("$GAME_DIR/logs/latest.log")
started=$(cat "${logs[@]}" | grep -c -E "^Starting .* with $MOD_ID\$")
between "4A1 control: the game log names the mod as started" "$started" 1 99
missing=$(cat "${logs[@]}" | grep -E "Sunrise: (missing model|using the missing texture for|blockstate definition) .*$MOD_ID")
[ -z "$missing" ] || printf '%s\n' "$missing" | head -5 | sed 's/^/  /'
same "4A1 no missing model, texture or blockstate line names the mod" "$(printf '%s' "$missing" | grep -c .)" 0

ingame_finish
