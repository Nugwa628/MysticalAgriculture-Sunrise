#!/bin/bash
# MA-2 in game (docs/slices/ma-2.md §6): phase A on test terrain, phase B on seeded vanilla terrain (D-MA2-D); SELFTEST=1 flips twelve assertions (S1-S12) and NEGATIVE=1 one (N1), so both must exit 1.

# shellcheck source=tests/lib/ingame-common.sh disable=SC1091
source "$(dirname "$0")/lib/ingame-common.sh"

MA=mysticalagriculture
CROP=$MA:inferium_crop
SEEDS=$MA:inferium_seeds
ESS=$MA:inferium_essence
FARMLAND=$MA:inferium_farmland
FERT=$MA:fertilized_essence
MYST=$MA:mystical_fertilizer
CRYSTAL=$MA:infusion_crystal
MASTER=$MA:master_infusion_crystal
WHEAT=minecraft:wheat
FARM=$((Y - 1))
SILK='[minecraft:enchantments={"minecraft:silk_touch":1}]'
PROBE=(python3 -I tests/png_probe.py)

BLOCKS=(prosperity_ore deepslate_prosperity_ore inferium_ore deepslate_inferium_ore soulium_ore soulstone soulstone_cobble
  prosperity_block inferium_block soulium_block prosperity_ingot_block inferium_ingot_block soulium_ingot_block
  prosperity_gemstone_block inferium_gemstone_block soulium_gemstone_block inferium_farmland)
ITEMS=(prosperity_shard prosperity_nugget prosperity_gemstone inferium_nugget inferium_gemstone soulium_dust soulium_ingot
  soulium_nugget soulium_gemstone fertilized_essence mystical_fertilizer infusion_crystal master_infusion_crystal)
STORAGE=(prosperity_block inferium_block soulium_block prosperity_ingot_block inferium_ingot_block soulium_ingot_block
  prosperity_gemstone_block inferium_gemstone_block soulium_gemstone_block)
ORES=(prosperity_ore deepslate_prosperity_ore inferium_ore deepslate_inferium_ore soulium_ore)
TAB_ORDER=(prosperity_block inferium_block soulium_block prosperity_ingot_block inferium_ingot_block soulium_ingot_block
  prosperity_gemstone_block inferium_gemstone_block soulium_gemstone_block inferium_farmland prosperity_ore
  deepslate_prosperity_ore inferium_ore deepslate_inferium_ore soulium_ore soulstone soulstone_cobble prosperity_shard
  inferium_essence prosperity_ingot inferium_ingot soulium_ingot prosperity_nugget inferium_nugget soulium_nugget
  prosperity_gemstone inferium_gemstone soulium_gemstone soulium_dust infusion_crystal master_infusion_crystal
  fertilized_essence mystical_fertilizer inferium_seeds)
declare -A NAME=(
  [prosperity_ore]="Prosperity Ore" [deepslate_prosperity_ore]="Deepslate Prosperity Ore" [inferium_ore]="Inferium Ore"
  [deepslate_inferium_ore]="Deepslate Inferium Ore" [soulium_ore]="Soulium Ore" [soulstone]="Soulstone"
  [soulstone_cobble]="Cobbled Soulstone" [prosperity_block]="Prosperity Block" [inferium_block]="Inferium Block"
  [soulium_block]="Soulium Block" [prosperity_ingot_block]="Prosperity Ingot Block" [inferium_ingot_block]="Inferium Ingot Block"
  [soulium_ingot_block]="Soulium Ingot Block" [prosperity_gemstone_block]="Prosperity Gemstone Block"
  [inferium_gemstone_block]="Inferium Gemstone Block" [soulium_gemstone_block]="Soulium Gemstone Block"
  [inferium_farmland]="Inferium Farmland" [prosperity_shard]="Prosperity Shard" [prosperity_nugget]="Prosperity Nugget"
  [prosperity_gemstone]="Prosperity Gemstone" [inferium_nugget]="Inferium Nugget" [inferium_gemstone]="Inferium Gemstone"
  [soulium_dust]="Soulium Dust" [soulium_ingot]="Soulium Ingot" [soulium_nugget]="Soulium Nugget"
  [soulium_gemstone]="Soulium Gemstone" [fertilized_essence]="Fertilized Essence" [mystical_fertilizer]="Mystical Fertilizer"
  [infusion_crystal]="Infusion Crystal" [master_infusion_crystal]="Master Infusion Crystal")
row_of(){ # ID: the PARITY row of a block or item id of this slice
  case $1 in
    prosperity_ore|deepslate_prosperity_ore) echo 2B1 ;;
    inferium_ore|deepslate_inferium_ore) echo 2B2 ;;
    soulium_ore) echo 2B3 ;;
    soulstone|soulstone_cobble) echo 2B4 ;;
    *_ingot_block) echo 2B6 ;;
    *_gemstone_block) echo 2B7 ;;
    *_block) echo 2B5 ;;
    inferium_farmland) echo 2F1 ;;
    prosperity_shard) echo 2I1 ;;
    prosperity_*) echo 2I2 ;;
    inferium_*) echo 2I3 ;;
    soulium_*) echo 2I4 ;;
    fertilized_essence) echo 2I5 ;;
    mystical_fertilizer) echo 2I6 ;;
    infusion_crystal) echo 2I7 ;;
    master_infusion_crystal) echo 2I8 ;;
    *) echo SETUP ;;
  esac
}

# ---- Suite helpers (the MA-1 ones this suite reuses, plus its own).
mode(){ cmd "gamemode $1 @s"; w 2; }
clear_items(){ cmd "kill @e[type=minecraft:item]"; cmd "kill @e[type=minecraft:experience_orb]"; w 5; }
stand(){ cmd "tp @s $1.5 $Y $(($2 + 2)).5"; c --timeout 180 wait-ready >/dev/null; w 3; } # X Z: the player two blocks south of X Z (a server teleport: a survival client's long move can be refused), its chunks on the client
set_at(){ c setblock "$1" "$2" "$3" "$4" >/dev/null; w 2; } # X Y Z STATE
plant(){ # STATE X Z [GROUND]: GROUND (vanilla farmland) under X Y Z and STATE on it; a FAIL SETUP when it does not read back
  local got
  set_at "$2" $FARM "$3" "${4:-minecraft:farmland}"
  set_at "$2" "$Y" "$3" "$1"
  got=$(block_state "$2" "$Y" "$3")
  [ "$got" = "$1" ] || no "SETUP $1 at $2 $Y $3" "reads back [$got]"
}
age_of(){ block_state "$2" "$Y" "$3" | sed -nE "s/^$1\[(.*,)?age=([0-9]+).*/\2/p"; } # BLOCK X Z: its age, empty when another block stands there
is_air(){ case $(block_state "$1" "$2" "$3") in minecraft:air*) echo yes ;; *) echo no ;; esac; } # X Y Z
yes_if(){ if "$@"; then echo yes; else echo no; fi; } # TEST...: `yes` when the test holds
success_of(){ say "$*" | python3 -c 'import json, sys; print(str(json.load(sys.stdin).get("success")).lower())' 2>/dev/null; } # COMMAND: true when it ran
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
aim_low(){ # X Z: the crosshair on the low point of the block at X Y Z (X+.5 Y+.1 Z+.5); a FAIL SETUP and false when it is not on X Y Z
  local t
  stand "$1" "$2"; c look-at "$1.5" "$Y.1" "$2.5" >/dev/null; w 2
  t=$(target "$1" "$Y" "$2")
  case $t in off*) no "SETUP the crosshair is not on $1 $Y $2" "$t"; return 1 ;; esac
}
aim_ground(){ # X Z: the crosshair on the top face of the block at X FARM Z, from two blocks south; false when it is not
  local t
  stand "$1" "$2"; c look-at block "$1" $FARM "$2" up >/dev/null; w 2
  t=$(target "$1" $FARM "$2")
  case $t in off*) no "SETUP the crosshair is not on $1 $FARM $2" "$t"; return 1 ;; esac
}
use_held(){ c use-item >/dev/null; w 5; }
xp_total(){ c state | python3 -c "$PY_FIND"'
x = find(d, "xp")
print(x["xp"]["total"] if x else "NaN")' 2>/dev/null || echo NaN; }
INV0='' INV1='' GROUND='' XP0=0 XP1=0 BRK=''
snap_before(){ INV0=$(c inventory); XP0=$(xp_total); }
snap_after(){ INV1=$(c inventory); GROUND=$(c entities "$1"); XP1=$(xp_total); } # RADIUS: the inventory, the entities within RADIUS and the experience now
brk(){ # X Z: clear old drops, then break X Y Z as the player with the held item and let the drops and orbs settle
  clear_items
  stand "$1" "$2"
  snap_before
  BRK=$(c break "$1" "$Y" "$2" --timeout 40 2>&1); w 20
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
xp_gained(){ # the experience the last snapshot pair shows: absorbed by the player plus the orbs still on the ground
  python3 -c '
import json, sys
orbs = sum(e.get("value", 0) for e in json.loads(sys.argv[1]).get("entities", []) if e.get("kind") == "orb")
print(int(float(sys.argv[3]) - float(sys.argv[2])) + orbs)' "$GROUND" "$XP0" "$XP1" 2>/dev/null || echo NaN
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
need(){ [ "$2" = "$3" ] || no "SETUP $1" "got [$2], want [$3]"; } # WHAT GOT WANT: a FAIL SETUP only when the arrangement is not as built
census_errors(){ python3 -c 'import json, sys; print("; ".join(json.loads(sys.argv[1]).get("errors", []))[:300])' "$1" 2>/dev/null; } # CENSUS

# ---- Crafting, the MA-1 grid helper: grid 100-108 at a crafting table, result 200.
CX=88 CZ=96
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
craft_take(){ craft_pick; c close >/dev/null; w 5; } # the result into slot 9, then close (any grid leftover returns to the inventory)
PY_PLAN='
import json, sys
TAGS = {"c:ingots/iron": "minecraft:iron_ingot", "c:gems/diamond": "minecraft:diamond", "minecraft:hoes": "minecraft:wooden_hoe"}
for m in ("prosperity", "inferium", "soulium"):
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
kind = r.get("type")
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
craft_recipe(){ # ROW NAME [wrong]: craft data/…/recipe/NAME.json on the grid; `wrong` swaps its first ingredient for a stick and wants an empty result
  local row=$1 name=$2 how=${3:-right} f plan want_id want_n gives=() ins=() puts=() kind it slots p left
  f=data/$MA/recipe/$name.json
  [ -f "$f" ] || { no "$row recipe $name" "no $f"; return; }
  plan=$(python3 -c "$PY_PLAN" "$f" "$how" 2>&1) || { no "$row recipe $name" "$plan"; return; }
  while read -r kind it slots; do
    case $kind in
      RESULT) want_id=$it; want_n=$slots ;;
      PUT) read -ra p <<< "$slots"; gives+=("$it" "${#p[@]}"); ins+=("$it"); puts+=("$it $slots") ;;
    esac
  done <<< "$plan"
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
  craft_take
  left=$(c inventory | python3 -c '
import json, sys
counts = json.load(sys.stdin).get("counts", {})
print("made=%s left=%s" % (counts.get(sys.argv[1], 0), sum(counts.get(k, 0) for k in sys.argv[2:])))' "$want_id" "${ins[@]}" 2>/dev/null)
  same "$row $name: the result reaches the inventory and the inputs are consumed" "$left" "made=$want_n left=0"
}

# ---- Furnaces: input slot 0, fuel slot 1, result slot 2 (blockctl.rs `container` fills the first empty slot).
furnace_load(){ # X Z ITEM: a furnace at X Y Z holding ITEM x1 and one coal
  set_at "$1" "$Y" "$2" minecraft:air; set_at "$1" "$Y" "$2" minecraft:furnace
  c container "$1" "$Y" "$2" "$3" 1 >/dev/null; c container "$1" "$Y" "$2" minecraft:coal 1 >/dev/null
}
furnace_out(){ # X Z: `ITEM xCOUNT` in the result slot, or `empty`
  c container "$1" "$Y" "$2" | python3 -c '
import json, sys
s = json.load(sys.stdin).get("slots", [])
o = s[2] if len(s) > 2 else None
print("%s x%s" % (o["item"], o["count"]) if o else "empty")' 2>/dev/null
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

# ---- Screenshots: pixel boxes of an open screen's slots (ui bounds are GUI pixels; the PNG is window pixels).
slot_boxes(){ # UI-JSON PNG SLOT: `IX0 IY0 IX1 IY1 BX0 BY0 BX1 BY1`, the item interior and the durability-bar strip of SLOT in the PNG
  local size
  size=$("${PROBE[@]}" size "$2") || return 1
  python3 -c '
import json, sys
d = json.loads(sys.argv[1])
w = {x["id"]: x for x in d.get("widgets", [])}["slot-" + sys.argv[3]]
gw = d["gui_size"][0]
s = float(sys.argv[2].split()[0]) / gw
x, y = w["bounds"][0], w["bounds"][1]
px = lambda v: str(int(v * s))
print(" ".join(px(v) for v in (x + 3, y + 3, x + 13, y + 13, x + 2, y + 13, x + 15, y + 15)))' "$1" "$size" "$3" 2>/dev/null
}
tint_of(){ # TINTED-RGB PLAIN-RGB: `yes` when TINTED / PLAIN per channel is 0x748E00 / 255 (R, G within 0.10; B at most 0.15), else the ratios
  python3 -c '
import sys
t, p = [float(v) for v in sys.argv[1:4]], [max(float(v), 1.0) for v in sys.argv[4:7]]
r = [a / b for a, b in zip(t, p)]
ok = abs(r[0] - 0x74 / 255) <= 0.10 and abs(r[1] - 0x8E / 255) <= 0.10 and r[2] <= 0.15
print("yes" if ok else "no %.3f %.3f %.3f" % tuple(r))' "$@" 2>/dev/null || echo NaN
}
cyan_of(){ awk -v r="$1" -v g="$2" -v b="$3" 'BEGIN{printf "%d", (g + b) / 2 - r}'; } # R G B: (G+B)/2 - R

# ---- Plots on one platform (dirt at y 99, Y = 100), each at least 8 blocks from the next.
ingame_init "## Slice 2:"
"${PROBE[@]}" --self-test >/dev/null || no "SETUP tests/png_probe.py --self-test failed"
launch fresh
ingame_platform -2 -2 92 100 50 104
rule random_tick_speed 0
rule block_drops true
rule advance_weather false
cmd "weather clear"
mode creative

echo "== bind: blocks, states and items (z 0)"
c tp 23.5 "$Y" 4.5 >/dev/null; c --timeout 180 wait-ready >/dev/null; w 5 # `block` reads the client: the row must be within render distance
declare -A POS=()
x=0
for b in "${BLOCKS[@]}"; do
  [ "$b" = inferium_farmland ] && continue
  put "$MA:$b" "$x" 0
  POS[$b]="$x 0"
  same "$(row_of "$b") $MA:$b reads back" "$(block_state "$x" "$Y" 0)" "$MA:$b"
  x=$((x + 2))
done
for n in 0 1 2 3 4 5 6 7; do
  set_at 40 "$Y" 0 "${FARMLAND}[moisture=$n]"
  same "2F1 ${FARMLAND}[moisture=$n] reads back" "$(block_state 40 "$Y" 0)" "${FARMLAND}[moisture=$n]"
done
POS[inferium_farmland]="40 0"
set_at 42 $FARM 0 "${FARMLAND}[moisture=7]"; set_at 42 "$Y" 0 "${CROP}[age=7]"
POS[inferium_crop]="42 0"
try setblock 44 "$Y" 0 "$MA:not_a_block"; w 2
refusal "2F1 control: setblock of $MA:not_a_block is refused and the block stays air" "$(is_air 44 "$Y" 0)"
for it in "${ITEMS[@]}"; do
  cmd "clear @s"
  case $it in
    infusion_crystal|master_infusion_crystal)
      c give "$MA:$it" 2 >/dev/null; w 3
      same "$(row_of "$it") give $it 2 fills two slots of one" "$(c inventory | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(" ".join(str(s["count"]) for s in d.get("hotbar", []) + d.get("main", []) if s.get("item") == sys.argv[1]))' "$MA:$it" 2>/dev/null)" "1 1" ;;
    *) c give "$MA:$it" 5 >/dev/null; w 3
       same "$(row_of "$it") give $it 5" "$(inv_count "$MA:$it")" 5 ;;
  esac
done
cmd "clear @s"; hand "$CRYSTAL"
same "2I7 the crystal reports max_damage 999" "$(c inventory | python3 -c '
import json, sys
h = json.load(sys.stdin).get("held") or {}
print(h.get("max_damage", "none"))' 2>/dev/null)" 999
# Sunrise's item predicates match only a component's presence for template components, not its value: values come from `inventory`.
same "2I7 the crystal has no enchantment_glint_override" "$(test_count "items entity @s weapon.mainhand *[minecraft:enchantment_glint_override]")" 0
hand "$MASTER"
same "2I8 the master crystal has enchantment_glint_override" "$(test_count "items entity @s weapon.mainhand *[minecraft:enchantment_glint_override]")" 1
same "2I8 the master crystal is not damageable" "$(c inventory | python3 -c '
import json, sys
h = json.load(sys.stdin).get("held") or {}
print(h.get("max_damage", "none"))' 2>/dev/null)" none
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
tag_file(){ python3 -c 'import json, sys; print(" ".join(v.split(":", 1)[1] for v in json.load(open(sys.argv[1])).get("values", []) if isinstance(v, str) and v.startswith("mysticalagriculture:")))' "$1" 2>/dev/null; } # PATH: this mod's ids listed in a carried tag file
tag_blocks 2T1 minecraft:mineable/pickaxe "${STORAGE[@]}" "${ORES[@]}" soulstone soulstone_cobble
tag_blocks 2T1 minecraft:mineable/shovel inferium_farmland
tag_blocks 2T1 minecraft:needs_iron_tool prosperity_ore deepslate_prosperity_ore prosperity_gemstone_block inferium_gemstone_block soulium_gemstone_block
tag_blocks 2T1 minecraft:needs_stone_tool inferium_ore deepslate_inferium_ore prosperity_ingot_block inferium_ingot_block soulium_ingot_block
for m in prosperity inferium; do tag_blocks 2T2 "c:ores/$m" "${m}_ore" "deepslate_${m}_ore"; done
tag_blocks 2T2 c:ores/soulium soulium_ore
tag_blocks 2T2 c:ores_in_ground/stone prosperity_ore inferium_ore
tag_blocks 2T2 c:ores_in_ground/deepslate deepslate_prosperity_ore deepslate_inferium_ore
tag_blocks 2T2 c:ores_in_ground/soulstone soulium_ore
for pair in prosperity_shard:prosperity_block prosperity_ingot:prosperity_ingot_block prosperity_gemstone:prosperity_gemstone_block \
  inferium_essence:inferium_block inferium_ingot:inferium_ingot_block inferium_gemstone:inferium_gemstone_block \
  soulium_dust:soulium_block soulium_ingot:soulium_ingot_block soulium_gemstone:soulium_gemstone_block; do
  tag_blocks 2T2 "c:storage_blocks/${pair%%:*}" "${pair##*:}"
done
# The spec names c:ore_rates/singular without its members: they are read from the carried tag files.
read -ra singular <<< "$(tag_file data/c/tags/block/ore_rates/singular.json)"
if [ "${#singular[@]}" -gt 0 ]; then tag_blocks 2T2 c:ore_rates/singular "${singular[@]}"; else no "2T2 c:ore_rates/singular (block) lists this mod's ores" "no ids in data/c/tags/block/ore_rates/singular.json"; fi
tag_blocks 2T3 minecraft:supports_crops inferium_farmland
tag_blocks 2T3 minecraft:grows_crops inferium_farmland
tag_blocks 2T3 minecraft:crops inferium_crop
tag_blocks 2T3 $MA:crops inferium_crop
put minecraft:stone 46 0
same "2T2 control: minecraft:stone is not in #c:ores/prosperity" "$(test_count "block 46 $Y 0 #c:ores/prosperity")" 0
for m in prosperity inferium; do tag_items 2T2 "c:ores/$m" "${m}_ore" "deepslate_${m}_ore"; done
tag_items 2T2 c:ores/soulium soulium_ore
tag_items 2T2 c:ores_in_ground/stone prosperity_ore inferium_ore
tag_items 2T2 c:ores_in_ground/deepslate deepslate_prosperity_ore deepslate_inferium_ore
tag_items 2T2 c:ores_in_ground/soulstone soulium_ore
for pair in prosperity_shard:prosperity_block prosperity_ingot:prosperity_ingot_block prosperity_gemstone:prosperity_gemstone_block \
  inferium_essence:inferium_block inferium_ingot:inferium_ingot_block inferium_gemstone:inferium_gemstone_block \
  soulium_dust:soulium_block soulium_ingot:soulium_ingot_block soulium_gemstone:soulium_gemstone_block; do
  tag_items 2T2 "c:storage_blocks/${pair%%:*}" "${pair##*:}"
done
read -ra singular <<< "$(tag_file data/c/tags/item/ore_rates/singular.json)"
if [ "${#singular[@]}" -gt 0 ]; then tag_items 2T2 c:ore_rates/singular "${singular[@]}"; else no "2T2 c:ore_rates/singular (item) lists this mod's ores" "no ids in data/c/tags/item/ore_rates/singular.json"; fi
for m in prosperity inferium soulium; do
  tag_items 2T2 "c:gems/$m" "${m}_gemstone"
  tag_items 2T2 "c:ingots/$m" "${m}_ingot"
  tag_items 2T2 "c:nuggets/$m" "${m}_nugget"
done
tag_items 2T2 c:fertilizers fertilized_essence mystical_fertilizer
tag_items 2T2 $MA:inferium_tool_materials inferium_ingot
tag_items 2T2 $MA:repairs_inferium_armor inferium_ingot
tag_items 2T2 $MA:soulium_tool_materials soulium_ingot
tag_items 2T3 minecraft:enchantable/durability infusion_crystal
tag_items 2T4 $MA:infusion_crystals infusion_crystal master_infusion_crystal
hand minecraft:stick
same "2T4 control: a stick is not in #$MA:infusion_crystals" "$(test_count "items entity @s weapon.mainhand #$MA:infusion_crystals")" 0
cmd "clear @s"
cmd "fill 0 $Y 0 46 $Y 0 minecraft:air"; cmd "fill 0 $FARM 0 46 $FARM 0 minecraft:dirt"
clear_items

echo "== English names (give feedback)"
for id in "${BLOCKS[@]}" "${ITEMS[@]}"; do
  check "2A2 give $MA:$id names it \"${NAME[$id]}\"" "$(say "give @s $MA:$id")" "${NAME[$id]}"
done
check "2A2 control: give minecraft:stick names it \"Stick\"" "$(say "give @s minecraft:stick")" "Stick"
cmd "clear @s"

echo "== dry-out (z 30; random_tick_speed 1000)"
set_at 0 $FARM 30 "${FARMLAND}[moisture=7]"
set_at 2 $FARM 30 "${FARMLAND}[moisture=0]"
set_at 4 $FARM 30 "minecraft:farmland[moisture=0]"
set_at 15 $((FARM - 1)) 30 minecraft:stone; set_at 15 $FARM 30 minecraft:water
set_at 12 $FARM 30 "${FARMLAND}[moisture=0]"
c tp 8.5 "$Y" 34.5 >/dev/null; w 5
rule random_tick_speed 1000
long_wait 300
rule random_tick_speed 0
same "2F2 inferium farmland at moisture 7 with no water dries to moisture 0" "$(block_state 0 $FARM 30)" "${FARMLAND}[moisture=0]"
if inject SELFTEST; then want=minecraft:dirt; else want="${FARMLAND}[moisture=0]"; fi # S2
same "2F2 inferium farmland at moisture 0 with no water stays farmland" "$(block_state 2 $FARM 30)" "$want"
same "2F2 control: vanilla farmland at moisture 0 with no crop turns to dirt" "$(block_state 4 $FARM 30)" minecraft:dirt
same "2F2 inferium farmland 3 blocks from water is wetted to 7" "$(block_state 12 $FARM 30)" "${FARMLAND}[moisture=7]"
set_at 20 $FARM 30 "${FARMLAND}[moisture=7]"
set_at 20 "$Y" 30 minecraft:stone; w 3
same "2F2 a solid block set above inferium farmland turns it to dirt" "$(block_state 20 $FARM 30)" minecraft:dirt

echo "== farmland block: planting (z 20)"
set_at 0 $FARM 20 "${FARMLAND}[moisture=7]"
set_at 2 $FARM 20 "${FARMLAND}[moisture=7]"
set_at 4 $FARM 20 minecraft:stone
cmd "clear @s"; c give "$SEEDS" 4 >/dev/null; c give minecraft:wheat_seeds 4 >/dev/null; w 3
c tp 2.5 "$Y" 23.5 >/dev/null; w 3
c place 0 "$Y" 20 --item "$SEEDS" >/dev/null 2>&1; w 3
same "2F1 inferium seeds plant on inferium farmland" "$(block_state 0 "$Y" 20)" "${CROP}[age=0]"
c place 2 "$Y" 20 --item minecraft:wheat_seeds >/dev/null 2>&1; w 3
same "2F1 wheat seeds plant on inferium farmland" "$(block_state 2 "$Y" 20)" "${WHEAT}[age=0]"
c place 4 "$Y" 20 --item "$SEEDS" >/dev/null 2>&1; w 3
same "2F1 control: inferium seeds on stone place nothing" "$(is_air 4 "$Y" 20)" yes
cmd "clear @s"

echo "== trample (z 40, survival)"
set_at 0 $FARM 40 "${FARMLAND}[moisture=7]"
set_at 4 $FARM 40 "minecraft:farmland[moisture=7]"
mode survival
c tp 0.5 $((Y + 4)) 40.5 >/dev/null; w 40
if inject SELFTEST; then want=minecraft:dirt; else want="${FARMLAND}[moisture=7]"; fi # S3
same "2F3 a survival player landing from 4 blocks leaves inferium farmland" "$(block_state 0 $FARM 40)" "$want"
c tp 4.5 $((Y + 4)) 40.5 >/dev/null; w 40
same "2F3 control: the same landing tramples vanilla farmland to dirt" "$(block_state 4 $FARM 40)" minecraft:dirt
mode creative

echo "== essence conversion (z 60, survival)"
set_at 0 $FARM 60 "minecraft:farmland[moisture=5]"
set_at 3 $FARM 60 "${FARMLAND}[moisture=5]"
set_at 6 $FARM 60 minecraft:dirt
mode survival
cmd "clear @s"; hand "$ESS" 3
if aim_ground 0 60; then
  use_held
  same "2F5 essence on vanilla farmland makes inferium farmland, moisture kept" "$(block_state 0 $FARM 60)" "${FARMLAND}[moisture=5]"
  same "2F5 the conversion spends one essence (3 -> 2)" "$(inv_count "$ESS")" 2
fi
cmd "clear @s"; hand "$ESS" 3
if aim_ground 3 60; then
  use_held
  same "2F5 control: essence on inferium farmland leaves it" "$(block_state 3 $FARM 60)" "${FARMLAND}[moisture=5]"
  if inject NEGATIVE; then want=2; else want=3; fi # N1
  same "2F5 control: essence on inferium farmland is not spent (stays 3)" "$(inv_count "$ESS")" "$want"
fi
cmd "clear @s"; hand "$ESS" 3
if aim_ground 6 60; then
  use_held
  same "2F5 control: essence on dirt leaves it" "$(block_state 6 $FARM 60)" minecraft:dirt
  same "2F5 control: essence on dirt is not spent (stays 3)" "$(inv_count "$ESS")" 3
fi
cmd "clear @s"
mode creative

echo "== farmland drops (z 50)"
clear_items
cmd "fill 0 $((FARM - 1)) 50 79 $((FARM - 1)) 50 minecraft:stone"
cmd "fill 0 $FARM 50 79 $FARM 50 ${FARMLAND}[moisture=7]"
c tp 40.5 "$Y" 53.5 >/dev/null; w 5
need "80 inferium farmland in the row" "$(of "$(census 0 $FARM 50 79 $FARM 50)" "$FARMLAND")" 80
snap_before
cmd "fill 0 $FARM 50 79 $FARM 50 minecraft:air destroy"; w 40
snap_after 48
same "2F4 80 broken inferium farmland drop 80 dirt" "$(broke minecraft:dirt)" 80
between "2F4 80 broken inferium farmland drop 6..36 essence (p 0.25)" "$(broke "$ESS")" 6 36
same "2F4 broken inferium farmland drop no farmland" "$(broke "$FARMLAND")" 0
clear_items
set_at 90 $((FARM - 1)) 50 minecraft:stone
set_at 90 $FARM 50 "${FARMLAND}[moisture=7]"
cmd "fill 90 $Y 50 90 $Y 50 minecraft:air"
mode survival
hand "minecraft:diamond_shovel$SILK"
clear_items; c tp 90.5 "$Y" 52.5 >/dev/null; w 3
snap_before
BRK=$(c break 90 $FARM 50 --timeout 40 2>&1); w 20
snap_after 6
echo "  break 90 $FARM 50: $(printf '%s' "$BRK" | head -c 200)"
same "2F4 a silk-touch shovel drops the inferium farmland itself, no dirt" "$(broke "$FARMLAND") $(broke minecraft:dirt)" "1 0"
cmd "clear @s"
mode creative
clear_items

echo "== harvest on inferium farmland (x 0..19, z 70..79; control x 30..49)"
cmd "fill 0 $FARM 70 19 $FARM 79 ${FARMLAND}[moisture=7]"
cmd "fill 0 $Y 70 19 $Y 79 ${CROP}[age=7]"
cmd "fill 30 $FARM 70 49 $FARM 79 minecraft:farmland[moisture=7]"
cmd "fill 30 $Y 70 49 $Y 79 ${CROP}[age=7]"
c tp 25.5 "$Y" 75.5 >/dev/null; c --timeout 180 wait-ready >/dev/null; w 5
need "200 ripe crops on inferium farmland" "$(of "$(census 0 "$Y" 70 19 "$Y" 79)" "$CROP")" 200
need "200 ripe crops on vanilla farmland" "$(of "$(census 30 "$Y" 70 49 "$Y" 79)" "$CROP")" 200
c tp 10.5 "$Y" 75.5 >/dev/null; w 5
snap_before
cmd "fill 0 $Y 70 19 $Y 79 minecraft:air destroy"; w 40
snap_after 24
same "2D5 200 ripe crops on inferium farmland drop exactly 200 essence" "$(broke "$ESS")" 200
seeds=$(broke "$SEEDS")
if inject SELFTEST; then lo=200; hi=200; else lo=216; hi=268; fi # S1
between "2D5 200 ripe crops on inferium farmland drop 200 + 16..68 seeds (p 0.2)" "$seeds" "$lo" "$hi"
clear_items
c tp 40.5 "$Y" 75.5 >/dev/null; w 5
snap_before
cmd "fill 30 $Y 70 49 $Y 79 minecraft:air destroy"; w 40
snap_after 24
same "2D5 control: 200 ripe crops on vanilla farmland drop 200 essence" "$(broke "$ESS")" 200
same "2D5 control: 200 ripe crops on vanilla farmland drop exactly 200 seeds" "$(broke "$SEEDS")" 200
clear_items
mode survival
for hx in 60 62 64 66 68; do
  plant "${CROP}[age=7]" "$hx" 70 "${FARMLAND}[moisture=7]"
  cmd "clear @s"
  brk "$hx" 70
  same "2D5 a ripe crop on inferium farmland broken by hand drops 1 essence" "$(broke "$ESS")" 1
done
mode creative
clear_items

echo "== tool tiers (x 0, z 10, survival)"
tier(){ # ROW TOOL BLOCK ITEM LO HI: TOOL breaks BLOCK, and ITEM (or a namespace) drops LO..HI times
  local row=$1 tool=$2 blk=$3 item=$4
  put "$MA:$blk" 0 10
  if [ "$tool" = hand ]; then cmd "clear @s"; c select 1 >/dev/null; else cmd "clear @s"; hand "$tool"; fi
  brk 0 10
  same "$row ${tool#minecraft:} breaks $blk" "$(is_air 0 "$Y" 10)" yes
  between "$row ${tool#minecraft:} on $blk drops $item $5..$6" "$(broke "$item")" "$5" "$6"
}
mode survival
for b in prosperity_ore deepslate_prosperity_ore; do tier 2B1 minecraft:wooden_pickaxe "$b" "$MA:" 0 0; done
for b in inferium_ore deepslate_inferium_ore; do tier 2B2 minecraft:wooden_pickaxe "$b" "$MA:" 0 0; done
tier 2B3 minecraft:wooden_pickaxe soulium_ore "$MA:soulium_dust" 1 3
tier 2B3 hand soulium_ore "$MA:" 0 0
for b in prosperity_block inferium_block soulium_block; do tier 2B5 minecraft:wooden_pickaxe "$b" "$MA:$b" 1 1; done
for b in prosperity_ingot_block inferium_ingot_block soulium_ingot_block; do
  tier 2B6 minecraft:wooden_pickaxe "$b" "$MA:" 0 0
  tier 2B6 minecraft:stone_pickaxe "$b" "$MA:$b" 1 1
done
for b in prosperity_gemstone_block inferium_gemstone_block soulium_gemstone_block; do
  tier 2B7 minecraft:wooden_pickaxe "$b" "$MA:" 0 0
  tier 2B7 minecraft:iron_pickaxe "$b" "$MA:$b" 1 1
done
for b in inferium_ore deepslate_inferium_ore; do tier 2B2 minecraft:stone_pickaxe "$b" "$ESS" 2 4; done
for b in prosperity_ore deepslate_prosperity_ore; do tier 2B1 minecraft:iron_pickaxe "$b" "$MA:prosperity_shard" 1 4; done
tier 2D4 minecraft:wooden_pickaxe soulstone "$MA:soulstone_cobble" 1 1
cmd "clear @s"
mode creative

echo "== ore drops (x 10, z 10, survival, diamond pickaxe x10 each)"
mode survival
for b in "${ORES[@]}"; do
  case $b in
    *prosperity*) row=2D1; item=$MA:prosperity_shard; lo=1; hi=4 ;;
    *inferium*) row=2D2; item=$ESS; lo=2; hi=4 ;;
    *) row=2D3; item=$MA:soulium_dust; lo=1; hi=3 ;;
  esac
  counts=() xps=0
  for n in 1 2 3 4 5 6 7 8 9 10; do
    put "$MA:$b" 10 10
    cmd "clear @s"; hand minecraft:diamond_pickaxe
    brk 10 10
    counts+=("$(broke "$item")")
    xp=$(xp_gained); isnum "$xp" && [ "$xp" -gt 0 ] && xps=$((xps + 1))
  done
  echo "  $b x10: $item ${counts[*]}, breaks with experience $xps"
  read -r mn mx <<< "$(printf '%s\n' "${counts[@]}" | sort -n | sed -n '1p;$p' | tr '\n' ' ')"
  between "$row $b x10: the smallest $item drop" "$mn" "$lo" "$hi"
  between "$row $b x10: the largest $item drop" "$mx" "$lo" "$hi"
  same "$row $b x10: every break gives experience" "$xps" 10
  put "$MA:$b" 10 10
  cmd "clear @s"; hand "minecraft:diamond_pickaxe$SILK"
  brk 10 10
  same "$row silk touch on $b drops the ore itself" "$(broke "$MA:$b")" 1
  if [ "$b" = prosperity_ore ] && inject SELFTEST; then want=1; else want=0; fi # S12
  same "$row silk touch on $b drops no $item" "$(broke "$item")" "$want"
  same "$row silk touch on $b gives no experience" "$(xp_gained)" 0
done
cmd "clear @s"
mode creative

echo "== soulstone and storage blocks (x 20, z 10, survival)"
mode survival
put "$MA:soulstone" 20 10
cmd "clear @s"; hand "minecraft:diamond_pickaxe$SILK"
brk 20 10
same "2D4 silk touch on soulstone drops soulstone, no cobble" "$(broke "$MA:soulstone") $(broke "$MA:soulstone_cobble")" "1 0"
put "$MA:soulstone" 20 10
cmd "clear @s"; hand minecraft:diamond_pickaxe
brk 20 10
same "2D4 a pickaxe on soulstone drops 1 cobbled soulstone, no soulstone" "$(broke "$MA:soulstone_cobble") $(broke "$MA:soulstone")" "1 0"
for b in soulstone_cobble "${STORAGE[@]}"; do
  put "$MA:$b" 20 10
  cmd "clear @s"; hand minecraft:diamond_pickaxe
  brk 20 10
  same "2D4 a pickaxe on $b drops itself x1" "$(broke "$MA:$b")" 1
done
cmd "clear @s"
mode creative
clear_items

echo "== fertilized essence (z 86, survival)"
plant "${CROP}[age=0]" 0 86
plant "${CROP}[age=5]" 2 86
plant "${CROP}[age=7]" 4 86
plant "${WHEAT}[age=0]" 6 86
plant "${CROP}[age=0]" 20 86
mode survival
cmd "clear @s"; hand "$FERT" 8
if aim_low 0 86; then
  use_held
  if inject SELFTEST; then lo=0; hi=0; else lo=2; hi=5; fi # S4
  between "2G1 fertilized essence grows a young inferium crop 2..5 ages" "$(age_of "$CROP" 0 86)" "$lo" "$hi"
  same "2G1 the essence is spent on the young crop (8 -> 7)" "$(inv_count "$FERT")" 7
fi
cmd "clear @s"; hand "$FERT" 8
if aim_low 2 86; then
  use_held
  same "2G1 fertilized essence on an age-5 crop caps at age 7" "$(age_of "$CROP" 2 86)" 7
  same "2G1 the essence is spent on the age-5 crop (8 -> 7)" "$(inv_count "$FERT")" 7
fi
cmd "clear @s"; hand "$FERT" 8
if aim_low 4 86; then
  use_held
  same "2G1 fertilized essence leaves a ripe crop at age 7" "$(age_of "$CROP" 4 86)" 7
  same "2G1 the ripe crop takes no essence (stays 8)" "$(inv_count "$FERT")" 8
fi
cmd "clear @s"; hand "$FERT" 8
if aim_low 6 86; then
  use_held
  between "2G1 fertilized essence grows wheat 2..5 ages, as bone meal" "$(age_of "$WHEAT" 6 86)" 2 5
  same "2G1 the essence is spent on wheat (8 -> 7)" "$(inv_count "$FERT")" 7
fi
cmd "clear @s"; hand minecraft:bone_meal 8
if aim_low 20 86; then
  use_held
  same "2G1 control: bone meal leaves a young inferium crop at age 0" "$(age_of "$CROP" 20 86)" 0
  same "2G1 control: the bone meal is spent on the young crop (8 -> 7)" "$(inv_count minecraft:bone_meal)" 7
fi
echo "  2G1(d) contested probe (F2): fertilized essence on an oak sapling with room, up to 10 uses"
plant "minecraft:oak_sapling[stage=0]" 12 86 minecraft:dirt
cmd "clear @s"; hand "$FERT" 10
uses=0 trace=
if aim_low 12 86; then
  for n in 1 2 3 4 5 6 7 8 9 10; do
    st=$(block_state 12 "$Y" 86)
    case $st in minecraft:oak_sapling*) ;; *) break ;; esac
    c look-at 12.5 "$Y.1" 86.5 >/dev/null; w 1
    use_held; uses=$((uses + 1))
    trace+=" $uses:$(block_state 12 "$Y" 86 | sed -E 's/^minecraft://'):$(inv_count "$FERT")"
  done
fi
echo "  uses (use:block:essence left):$trace"
left=$(inv_count "$FERT"); spent=NaN
isnum "$left" && spent=$((10 - left))
check "2G1 the sapling became a tree within 10 uses" "$(block_state 12 "$Y" 86)" '^minecraft:oak_log'
same "2G1 fertilized essence spent on the sapling equals the uses until the tree (bone_meal true on a valid target)" "$spent" "$uses"
cmd "clear @s"
mode creative

echo "== mystical fertilizer (z 92, survival)"
plant "${CROP}[age=0]" 0 92
plant "${WHEAT}[age=0]" 2 92
plant "minecraft:beetroots[age=0]" 4 92
plant "${CROP}[age=7]" 6 92
set_at 10 $FARM 92 minecraft:grass_block; set_at 10 "$Y" 92 minecraft:air
set_at 14 $FARM 92 minecraft:stone
mode survival
cmd "clear @s"; hand "$MYST" 8
if aim_low 0 92; then
  use_held
  if inject SELFTEST; then want=0; else want=7; fi # S5
  same "2G2 mystical fertilizer ripens a young inferium crop at once" "$(age_of "$CROP" 0 92)" "$want"
  same "2G2 one is spent on the inferium crop (8 -> 7)" "$(inv_count "$MYST")" 7
fi
for spec in "$WHEAT 2 7" "minecraft:beetroots 4 3"; do
  read -r cb cx want <<< "$spec"
  cmd "clear @s"; hand "$MYST" 8
  if aim_low "$cx" 92; then
    use_held
    same "2G2 mystical fertilizer ripens ${cb#minecraft:} at once (age $want)" "$(age_of "$cb" "$cx" 92)" "$want"
    same "2G2 one is spent on ${cb#minecraft:} (8 -> 7)" "$(inv_count "$MYST")" 7
  fi
done
cmd "clear @s"; hand "$MYST" 8
if aim_ground 10 92; then
  use_held; w 5
  st=$(block_state 10 "$Y" 92)
  echo "  above the fertilized grass block: [$st]"
  same "2G2 mystical fertilizer on a grass block grows a plant above it, as bone meal" "$(case $st in ''|minecraft:air*) echo no ;; *) echo yes ;; esac)" yes
  same "2G2 one is spent on the grass block (8 -> 7)" "$(inv_count "$MYST")" 7
fi
cmd "clear @s"; hand "$MYST" 8
if aim_low 6 92; then
  use_held
  same "2G2 control: a ripe crop takes no mystical fertilizer (stays 8)" "$(inv_count "$MYST")" 8
fi
cmd "clear @s"; hand "$MYST" 8
if aim_ground 14 92; then
  use_held
  same "2G2 control: stone takes no mystical fertilizer (stays 8)" "$(inv_count "$MYST")" 8
fi

echo "== sapling (D-MA2-A (a): Engine-blocked, the workaround recorded)"
plant "minecraft:oak_sapling[stage=0]" 20 92 minecraft:dirt
cmd "clear @s"; hand "$MYST" 8
if aim_low 20 92; then
  use_held
  st=$(block_state 20 "$Y" 92); left=$(inv_count "$MYST")
  echo "  oak sapling after one mystical fertilizer: $st, fertilizer left $left"
  if [ "$st" = "minecraft:oak_sapling[stage=0]" ] && [ "$left" = 8 ]; then
    skip "2G3 mystical fertilizer grows a sapling into a tree at once" "Engine-blocked (F1): the workaround holds, the sapling is unchanged and nothing is spent"
  else
    no "2G3 the D-MA2-A workaround: the sapling is unchanged and the fertilizer not spent" "block $st, fertilizer left $left"
  fi
fi
cmd "clear @s"
mode creative
clear_items

echo "== recipes (crafting table at $CX $Y $CZ)"
R1=(prosperity_ingot prosperity_gemstone prosperity_block prosperity_block_uncraft prosperity_ingot_block
  prosperity_ingot_block_uncraft prosperity_gemstone_block prosperity_gemstone_block_uncraft prosperity_ingot_recraft
  prosperity_ingot_uncraft)
R2=(inferium_block inferium_block_uncraft inferium_ingot_block inferium_ingot_block_uncraft inferium_ingot_recraft
  inferium_ingot_uncraft inferium_gemstone inferium_gemstone_block inferium_gemstone_block_uncraft)
R3=(soulium_block soulium_block_uncraft soulium_ingot soulium_ingot_recraft soulium_ingot_uncraft soulium_ingot_block
  soulium_ingot_block_uncraft soulium_gemstone soulium_gemstone_block soulium_gemstone_block_uncraft)
for r in "${R1[@]}"; do craft_recipe 2R1 "$r"; done
craft_recipe 2R1 "${R1[0]}" wrong
for r in "${R2[@]}"; do craft_recipe 2R2 "$r"; done
craft_recipe 2R2 "${R2[0]}" wrong
for r in "${R3[@]}"; do craft_recipe 2R3 "$r"; done
craft_recipe 2R3 "${R3[0]}" wrong
craft_recipe 2R5 infusion_crystal
craft_recipe 2R5 infusion_crystal wrong
craft_recipe 2R6 mystical_fertilizer
craft_recipe 2R6 mystical_fertilizer_better
craft_recipe 2R6 mystical_fertilizer wrong
craft_recipe 2R7 inferium_farmland
craft_recipe 2R7 inferium_farmland wrong
c close >/dev/null 2>&1; w 5

echo "== smelting (furnaces at z 96)"
furnace_load 60 96 "$MA:prosperity_ore"
furnace_load 62 96 "$MA:deepslate_inferium_ore"
furnace_load 64 96 "$MA:soulium_ore"
furnace_load 66 96 "$MA:soulstone_cobble"
furnace_load 68 96 minecraft:cobblestone
c tp 64.5 "$Y" 99.5 >/dev/null
w 220
same "2R1 prosperity ore smelts to a prosperity shard (#c:ores/prosperity)" "$(furnace_out 60 96)" "$MA:prosperity_shard x1"
same "2R2 deepslate inferium ore smelts to inferium essence (#c:ores/inferium)" "$(furnace_out 62 96)" "$ESS x1"
same "2R3 soulium ore smelts to soulium dust (#c:ores/soulium)" "$(furnace_out 64 96)" "$MA:soulium_dust x1"
same "2R4 cobbled soulstone smelts to soulstone" "$(furnace_out 66 96)" "$MA:soulstone x1"
same "2R4 control: cobblestone smelts to stone in the same 220 ticks" "$(furnace_out 68 96)" "minecraft:stone x1"

echo "== farmland_till (the hoe takes 1 damage)"
craft_open minecraft:wooden_hoe 1 minecraft:dirt 1
grid minecraft:wooden_hoe 100; grid minecraft:dirt 101
same "2R8 a wooden hoe + dirt make farmland" "$(slot_item 200)" "minecraft:farmland x1"
craft_pick
if inject SELFTEST; then want="minecraft:wooden_hoe d=0 e=no"; else want="minecraft:wooden_hoe d=1 e=no"; fi # S7
same "2R8 the hoe stays in the grid with damage 1" "$(slot_stack 100)" "$want"
c close >/dev/null; w 5
same "2R8 the crafted farmland reaches the inventory" "$(inv_count minecraft:farmland)" 1
craft_open minecraft:wooden_hoe 1 "$ESS" 1 minecraft:dirt 1
grid minecraft:wooden_hoe 100; grid "$ESS" 101; grid minecraft:dirt 102
same "2R8 a wooden hoe + essence + dirt make inferium farmland" "$(slot_item 200)" "$FARMLAND x1"
craft_pick
same "2R8 the hoe stays in the grid with damage 1 (inferium farmland)" "$(slot_stack 100)" "minecraft:wooden_hoe d=1 e=no"
c close >/dev/null; w 5
craft_open "minecraft:wooden_hoe[minecraft:damage=58]" 1 minecraft:dirt 1
grid minecraft:wooden_hoe 100; grid minecraft:dirt 101
same "2R8 a hoe at damage 58 + dirt make farmland" "$(slot_item 200)" "minecraft:farmland x1"
craft_pick
same "2R8 a hoe at damage 58 (max 59) is used up by the craft" "$(slot_stack 100)" empty
c close >/dev/null; w 5
craft_open "$ESS" 1 minecraft:dirt 1
grid "$ESS" 100; grid minecraft:dirt 101
same "2R8 control: essence + dirt with no hoe make nothing" "$(slot_item 200)" empty
c close >/dev/null; w 5

echo "== crystal remainder (world pack ma2probe)"
PACK=$GAME_DIR/saves/$WORLD/datapacks/ma2probe
mkdir -p "$PACK/data/ma2probe/recipe"
# Data pack format 121: DATA_PACK_FORMAT in crates/sunrise-core/src/version.rs:15 at the pin (the prepared resources carry no data pack meta).
printf '%s\n' '{"pack":{"description":"MA-2 crystal remainder probe","min_format":[121,0],"max_format":[121,0]}}' > "$PACK/pack.mcmeta"
printf '%s\n' '{"type":"minecraft:crafting_shapeless","ingredients":["#mysticalagriculture:infusion_crystals","minecraft:stick"],"result":{"id":"minecraft:paper","count":1}}' > "$PACK/data/ma2probe/recipe/crystal_probe.json"
printf '%s\n' '{"type":"minecraft:crafting_shapeless","ingredients":["minecraft:dead_bush","minecraft:stick"],"result":{"id":"minecraft:paper","count":1}}' > "$PACK/data/ma2probe/recipe/pack_probe.json"
need "/reload after writing the probe pack" "$(success_of reload)" true
w 40
craft_open minecraft:dead_bush 1 minecraft:stick 1
grid minecraft:dead_bush 100; grid minecraft:stick 101
probe_loaded=$(slot_item 200)
c close >/dev/null; w 5
crystal_case(){ # LABEL ITEM: craft ITEM (with components) + a stick into paper through #infusion_crystals; REMAINDER is grid slot 100 afterwards
  local made
  REMAINDER="not crafted"
  craft_open "$2" 1 minecraft:stick 1
  grid "${2%%\[*}" 100; grid minecraft:stick 101
  made=$(slot_item 200)
  same "2T4 $1 + a stick match the probe recipe through #$MA:infusion_crystals" "$made" "minecraft:paper x1"
  [ "$made" != "minecraft:paper x1" ] || { craft_pick; REMAINDER=$(slot_stack 100); }
  c close >/dev/null; w 5
}
if [ "$probe_loaded" != "minecraft:paper x1" ]; then
  no "SETUP probe pack not loaded" "dead bush + stick made [$probe_loaded]"
  for r in 2X1 2X2 2T4; do skip "$r crystal remainder" "the ma2probe pack did not load"; done
else
  REMAINDER=
  crystal_case "a crystal at damage 0" "$CRYSTAL"
  same "2X1 the crystal at damage 0 comes back at damage 1, bare" "$REMAINDER" "$CRYSTAL d=1 e=no"
  crystal_case "a crystal at damage 998" "${CRYSTAL}[minecraft:damage=998]"
  same "2X1 the crystal at damage 998 comes back at 999" "$REMAINDER" "$CRYSTAL d=999 e=no"
  crystal_case "a crystal at damage 999" "${CRYSTAL}[minecraft:damage=999]"
  if inject SELFTEST; then want="$CRYSTAL d=1000 e=no"; else want=empty; fi # S6
  same "2X1 the crystal at damage 999 is used up (no crystal comes back)" "$REMAINDER" "$want"
  crystal_case "the master crystal" "$MASTER"
  same "2X2 the master crystal comes back undamaged" "$REMAINDER" "$MASTER d=0 e=no"
  crystal_case "a crystal with Unbreaking III at damage 500" "${CRYSTAL}[minecraft:damage=500,minecraft:enchantments={\"minecraft:unbreaking\":3}]"
  check "2X1 Unbreaking III: the remainder is damage 0 or 501 and bare (D-MA2-B, 9.0.12)" "$REMAINDER" "^$CRYSTAL d=\(0\|501\) e=no\$"
fi
craft_open minecraft:diamond 1 minecraft:stick 1
grid minecraft:diamond 100; grid minecraft:stick 101
same "2X1 control: a diamond + a stick make nothing" "$(slot_item 200)" empty
c close >/dev/null; w 5
cmd "clear @s"

echo "== tints (farmland x 41..56, z 60..69 seen from above; hotbar slots in the inventory screen)"
cmd "fill 41 $FARM 60 48 $FARM 69 minecraft:farmland[moisture=7]"
cmd "fill 49 $FARM 60 56 $FARM 69 ${FARMLAND}[moisture=7]"
cmd "fill 41 $Y 60 56 $((Y + 8)) 69 minecraft:air"
cmd "time set 6000"
mode spectator
c tp 49.0 $((Y + 4)) 64.5 >/dev/null; w 10
c look 180 90 >/dev/null; w 10
c key f1 tap >/dev/null; w 20
shot ma2-farmland-tint.png
c key f1 tap >/dev/null; w 5
mode creative
PNG=tests/results/ma2-farmland-tint.png
if read -r pw ph < <("${PROBE[@]}" size "$PNG" 2>/dev/null); then
  read -r vr vg vb < <("${PROBE[@]}" mean "$PNG" $((pw * 15 / 100)) $((ph * 30 / 100)) $((pw * 40 / 100)) $((ph * 70 / 100)))
  read -r ir ig ib < <("${PROBE[@]}" mean "$PNG" $((pw * 60 / 100)) $((ph * 30 / 100)) $((pw * 85 / 100)) $((ph * 70 / 100)))
  echo "  vanilla farmland patch mean RGB $vr $vg $vb; inferium farmland patch mean RGB $ir $ig $ib"
  same "2K1 control: the vanilla farmland patch is brown (R > G)" "$(yes_if [ "${vr:-0}" -gt "${vg:-0}" ])" yes
  if inject SELFTEST; then want=no; else want=yes; fi # S11
  same "2K1 the inferium farmland patch is the vanilla patch times 0x748E00" "$(tint_of "$ir" "$ig" "$ib" "$vr" "$vg" "$vb" | cut -d' ' -f1)" "$want"
  echo "  inferium / vanilla patch per channel: $(tint_of "$ir" "$ig" "$ib" "$vr" "$vg" "$vb")"
else
  no "2K1 the farmland screenshot decodes" "tests/png_probe.py size $PNG failed"
fi
mode survival
cmd "clear @s"
cmd "item replace entity @s hotbar.0 with $CRYSTAL"
cmd "item replace entity @s hotbar.1 with ${CRYSTAL}[minecraft:damage=900]"
cmd "item replace entity @s hotbar.2 with minecraft:wooden_pickaxe[minecraft:damage=30]"
cmd "item replace entity @s hotbar.3 with $FARMLAND"
cmd "item replace entity @s hotbar.4 with minecraft:farmland"
c select 9 >/dev/null; w 5
c open-inventory >/dev/null; w 10
UI=$(c ui)
shot ma2-hotbar-tint.png
PNG=tests/results/ma2-hotbar-tint.png
read -ra s0 <<< "$(slot_boxes "$UI" "$PNG" 0)"
read -ra s1 <<< "$(slot_boxes "$UI" "$PNG" 1)"
read -ra s2 <<< "$(slot_boxes "$UI" "$PNG" 2)"
read -ra s3 <<< "$(slot_boxes "$UI" "$PNG" 3)"
read -ra s4 <<< "$(slot_boxes "$UI" "$PNG" 4)"
if [ "${#s0[@]}" -eq 8 ] && [ "${#s1[@]}" -eq 8 ] && [ "${#s2[@]}" -eq 8 ] && [ "${#s3[@]}" -eq 8 ] && [ "${#s4[@]}" -eq 8 ]; then
  read -r fr fg fb < <("${PROBE[@]}" mean "$PNG" "${s0[@]:0:4}")
  read -r dr dg db < <("${PROBE[@]}" mean "$PNG" "${s1[@]:0:4}")
  read -r ar ag ab < <("${PROBE[@]}" mean "$PNG" "${s3[@]:0:4}")
  read -r vr vg vb < <("${PROBE[@]}" mean "$PNG" "${s4[@]:0:4}")
  fresh=$(cyan_of "$fr" "$fg" "$fb"); worn=$(cyan_of "$dr" "$dg" "$db")
  echo "  crystal at damage 0 RGB $fr $fg $fb (cyan $fresh); at damage 900 RGB $dr $dg $db (cyan $worn)"
  echo "  inferium farmland item RGB $ar $ag $ab; vanilla farmland item RGB $vr $vg $vb"
  same "2K2 a fresh crystal is cyan ((G+B)/2 - R > 60)" "$(yes_if [ "$fresh" -gt 60 ])" yes
  same "2K2 a crystal at damage 900 is greyer than a fresh one" "$(yes_if [ "$worn" -lt "$fresh" ])" yes
  same "2K1 the inferium farmland item is the vanilla item times 0x748E00" "$(tint_of "$ar" "$ag" "$ab" "$vr" "$vg" "$vb")" yes
  same "2K1 control: the vanilla farmland item is brown (R > G)" "$(yes_if [ "${vr:-0}" -gt "${vg:-0}" ])" yes
  pick_bar=$("${PROBE[@]}" bar "$PNG" "${s2[@]:4:4}")
  crys_bar=$("${PROBE[@]}" bar "$PNG" "${s1[@]:4:4}")
  echo "  bar-coloured pixels under the pickaxe $pick_bar, under the crystal at damage 900 $crys_bar"
  between "2I7 control: a wooden pickaxe at damage 30 shows a durability bar" "$pick_bar" 1 100000
  same "2I7 a crystal at damage 900 shows no durability bar" "$crys_bar" 0
else
  no "2K2 the hotbar slots are found in the inventory screen" "ui has no slot-0..4 bounds or the PNG did not decode"
fi
c close >/dev/null; w 5
cmd "clear @s"; c select 1 >/dev/null
mode creative

echo "== creative tab"
c open-inventory >/dev/null; w 10
tab_list="" building=no
for page in 1 2 3 4 5; do
  for t in $(tab_points); do
    c click-at "${t%,*}" "${t#*,}" >/dev/null; w 3
    shown=$(ui_display)
    case $shown in "minecraft:oak_log "*) building=yes ;; esac
    case $shown in "$MA:"*) tab_list=$shown; echo "  the $MA tab is at $t on page $page"; break 2 ;; esac
  done
  nxt=$(ui_ids button ">" | head -1)
  [ -n "$nxt" ] || break
  c click "$nxt" >/dev/null; w 3
done
c close >/dev/null; w 5
same "2N1 control: the Building Blocks tab (first item minecraft:oak_log) is found" "$building" yes
if inject SELFTEST; then want=absent; else want=found; fi # S10
same "2N1 a creative tab lists this mod's items" "$(if [ -n "$tab_list" ]; then echo found; else echo absent; fi)" "$want"
want_list=$(printf '%s ' "${TAB_ORDER[@]/#/$MA:}")
got_list=$(printf '%s\n' "$tab_list" | tr ' ' '\n' | grep -v '^-$' | tr '\n' ' ')
same "2N1 the tab lists the 34 ids in the 9.0.12 order" "${got_list% }" "${want_list% }"
check "2N1 the tab title key itemGroup.$MA reads \"Mystical Agriculture\"" "$(say 'tellraw @s {"translate":"itemGroup.mysticalagriculture"}')" "Mystical Agriculture"

echo "== features, deterministic (9-cubes at z 18 and x 40..84, a 21-cube at x 40 z 28, the control at x 70 z 30)"
cmd "fill 40 $((Y + 9)) 28 60 $((Y + 22)) 48 minecraft:air"
cube(){ cmd "fill $1 $Y $2 $(($1 + $3 - 1)) $((Y + $3 - 1)) $(($2 + $3 - 1)) $4"; w 5; } # X Z SIZE BLOCK: a solid cube from X Y Z
# The client never sees a `minecraft:ore` feature's writes, so the cubes are counted on the server: each counted block is replaced by FILLER.
srv_count(){ # X Z SIZE BLOCK FILLER: how many BLOCK the server holds in the cube at X Y Z
  say "fill $1 $Y $2 $(($1 + $3 - 1)) $((Y + $3 - 1)) $(($2 + $3 - 1)) $5 replace $4" | python3 -c '
import json, sys
print(json.load(sys.stdin).get("result", "NaN"))' 2>/dev/null || echo NaN
}
place_feature(){ success_of "place feature $MA:$1 $2 $3 $4"; } # FEATURE X Y Z
for f in inferium prosperity; do
  case $f in inferium) bx=40 ;; *) bx=64 ;; esac
  row=2W1; [ "$f" = prosperity ] && row=2W2
  cube "$bx" 18 9 minecraft:stone
  same "$row place feature $MA:${f}_ore in a stone cube runs" "$(place_feature "${f}_ore" $((bx + 4)) $((Y + 4)) 22)" true
  w 5
  between "$row the stone cube holds 1..30 ${f}_ore" "$(srv_count "$bx" 18 9 "$MA:${f}_ore" minecraft:stone)" 1 30
  same "$row the stone cube holds no deepslate_${f}_ore" "$(srv_count "$bx" 18 9 "$MA:deepslate_${f}_ore" minecraft:stone)" 0
  cube $((bx + 12)) 18 9 minecraft:deepslate
  same "$row place feature $MA:${f}_ore in a deepslate cube runs" "$(place_feature "${f}_ore" $((bx + 16)) $((Y + 4)) 22)" true
  w 5
  between "$row the deepslate cube holds 1..30 deepslate_${f}_ore" "$(srv_count $((bx + 12)) 18 9 "$MA:deepslate_${f}_ore" minecraft:deepslate)" 1 30
  same "$row the deepslate cube holds no ${f}_ore" "$(srv_count $((bx + 12)) 18 9 "$MA:${f}_ore" minecraft:deepslate)" 0
done
soul_ratio(){ # LABEL SOULSTONE SOULIUM: soulium / (soulstone + soulium) within 2%..9%, when the total is at least 300
  local total=$(($2 + $3))
  if [ "$total" -lt 300 ]; then no "SETUP too few soulstone" "$1: $2 soulstone + $3 soulium"; return; fi
  between "$1 (per mille of $total)" $((1000 * $3 / total)) 20 90
}
cube 40 28 21 minecraft:netherrack
for n in 1 2 3 4 5 6 7 8 9 10; do
  [ "$(place_feature soulstone 50 $((Y + 10)) 38)" = true ] || no "2W3 place feature $MA:soulstone run $n"
done
w 5
ss=$(srv_count 40 28 21 "$MA:soulstone" minecraft:netherrack); su=$(srv_count 40 28 21 "$MA:soulium_ore" minecraft:netherrack)
echo "  netherrack cube after 10 soulstone features: soulstone $ss, soulium ore $su"
if inject SELFTEST; then lo=0; hi=0; else lo=1; hi=9261; fi # S8
between "2W3 the netherrack cube holds soulstone" "$ss" "$lo" "$hi"
soul_ratio "2W3 soulium ore is 2%..9% of the placed soulstone blocks" "${ss:-0}" "${su:-0}"
cube 70 30 9 minecraft:stone
place_feature soulstone 74 $((Y + 4)) 34 >/dev/null
w 5
same "2W3 control: the soulstone feature writes nothing into a stone cube" \
  "$(srv_count 70 30 9 "$MA:soulstone" minecraft:stone) $(srv_count 70 30 9 "$MA:soulium_ore" minecraft:stone)" "0 0"

echo "== nether (4x4 chunks at 0 0, y 0..127)"
cmd "execute in minecraft:the_nether run forceload add -32 -32 31 31"
cmd "execute in minecraft:the_nether run tp @s 0.5 64 0.5"
c --timeout 180 wait-ready >/dev/null || no "SETUP the nether did not become ready"
w 40
cen=$(census -32 0 -32 31 127 31)
[ -z "$(census_errors "$cen")" ] || no "SETUP nether census" "$(census_errors "$cen")"
ss=$(of "$cen" "$MA:soulstone"); su=$(of "$cen" "$MA:soulium_ore"); nr=$(of "$cen" minecraft:netherrack)
echo "  nether 64x128x64: soulstone $ss, soulium ore $su, netherrack $nr"
between "2W4 control: the nether census sees netherrack" "$nr" 1 999999999
between "2W4 nether biomes generate soulstone" "$ss" 1 999999999
soul_ratio "2W3 nether soulium ore is 2%..9% of the soulstone clusters" "${ss:-0}" "${su:-0}"
cmd "execute in minecraft:overworld run tp @s 50.5 $Y 104.5"
c --timeout 180 wait-ready >/dev/null || no "SETUP the overworld did not become ready again"
w 20

echo "== phase B: vanilla terrain, seed ${SEED:-1}"
shutdown
WORLD=$MOD_ID-$SUITE-vanilla
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
launch fresh vanilla
cmd "forceload add -32 -32 31 31"
c tp 0.5 200 0.5 >/dev/null
c --timeout 180 wait-ready >/dev/null || no "SETUP the vanilla terrain did not become ready"
w 100
declare -A BAND=()
for band in "-64 -1" "0 31" "32 71" "72 199" "200 319"; do
  read -r y0 y1 <<< "$band"
  BAND[$y0]=$(census -32 "$y0" -32 31 "$y1" 31)
  [ -z "$(census_errors "${BAND[$y0]}")" ] || no "SETUP overworld census y $y0..$y1" "$(census_errors "${BAND[$y0]}")"
  echo "  y $y0..$y1: inferium $(of "${BAND[$y0]}" "$MA:inferium_ore") + deepslate $(of "${BAND[$y0]}" "$MA:deepslate_inferium_ore"), prosperity $(of "${BAND[$y0]}" "$MA:prosperity_ore") + deepslate $(of "${BAND[$y0]}" "$MA:deepslate_prosperity_ore"), soulium $(of "${BAND[$y0]}" "$MA:soulium_ore"), iron $(of "${BAND[$y0]}" minecraft:iron_ore minecraft:deepslate_iron_ore)"
done
sum_bands(){ # ID... -- Y0...: the ids summed over the bands that start at the given heights
  local ids=() t=0 v y
  while [ "$1" != -- ]; do ids+=("$1"); shift; done
  shift
  for y in "$@"; do v=$(of "${BAND[$y]}" "${ids[@]}"); isnum "$v" || { echo NaN; return; }; t=$((t + v)); done
  echo "$t"
}
ALL=(-64 0 32 72 200)
INF=("$MA:inferium_ore" "$MA:deepslate_inferium_ore")
PRO=("$MA:prosperity_ore" "$MA:deepslate_prosperity_ore")
between "2W4 control: vanilla iron ore generates in the same chunks" "$(sum_bands minecraft:iron_ore minecraft:deepslate_iron_ore -- "${ALL[@]}")" 1 999999999
if inject SELFTEST; then lo=0; hi=0; else lo=1; hi=999999999; fi # S9
between "2W4 inferium ore (both) generates in the overworld" "$(sum_bands "${INF[@]}" -- "${ALL[@]}")" "$lo" "$hi"
same "2W1 no inferium ore at y 72 and above" "$(sum_bands "${INF[@]}" -- 72 200)" 0
between "2W2 prosperity ore (both) generates in the overworld" "$(sum_bands "${PRO[@]}" -- "${ALL[@]}")" 1 999999999
same "2W2 no prosperity ore at y 32 and above" "$(sum_bands "${PRO[@]}" -- 32 72 200)" 0
between "2W1 deepslate inferium ore generates below y 0" "$(sum_bands "$MA:deepslate_inferium_ore" -- -64)" 1 999999999
between "2W2 deepslate prosperity ore generates below y 0" "$(sum_bands "$MA:deepslate_prosperity_ore" -- -64)" 1 999999999
same "2W4 no soulium ore in the overworld" "$(sum_bands "$MA:soulium_ore" -- "${ALL[@]}")" 0

shutdown
echo "== assets (game log scan after quit, both launches)"
# Pin messages: sunrise-client-render/src/model_library.rs:154, sprites.rs:566, models/catalog.rs:434; start line: cargo-sunrise-mod/src/dev.rs:803.
logs=("$GAMELOG")
[ -f "$GAME_DIR/logs/latest.log" ] && logs+=("$GAME_DIR/logs/latest.log")
started=$(cat "${logs[@]}" | grep -c -E "^Starting .* with $MOD_ID\$")
between "2A1 control: the game log names the mod as started" "$started" 1 99
missing=$(cat "${logs[@]}" | grep -E "Sunrise: (missing model|using the missing texture for|blockstate definition) .*$MOD_ID")
[ -z "$missing" ] || printf '%s\n' "$missing" | head -5 | sed 's/^/  /'
same "2A1 no missing model, texture or blockstate line names the mod" "$(printf '%s' "$missing" | grep -c .)" 0

ingame_finish
