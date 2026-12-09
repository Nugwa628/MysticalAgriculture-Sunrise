#!/bin/bash
# MA-3 in game (docs/slices/ma-3.md §6): the Infusion Altar on test terrain with the ma3probe world pack; SELFTEST=1 flips twelve assertions (S1-S12) and NEGATIVE=1 one (N1), so both must exit 1.

# shellcheck source=tests/lib/ingame-common.sh disable=SC1091
source "$(dirname "$0")/lib/ingame-common.sh"

MA=mysticalagriculture
ALTAR=$MA:infusion_altar
PED=$MA:infusion_pedestal
WAND=$MA:wand
SEEDBASE=$MA:prosperity_seed_base
ESS=$MA:inferium_essence
DIRT=minecraft:dirt
FLOOR=$((Y - 1))
PROBE=(python3 -I tests/png_probe.py)
# Pedestal offsets from the altar in recipe slot order (InfusionAltarTileEntity.java:34-36), as "DX DZ".
OFFS=("3 0" "0 3" "-3 0" "0 -3" "2 2" "2 -2" "-2 2" "-2 -2")
SEED_RING=("$DIRT" "$ESS" "$DIRT" "$ESS" "$DIRT" "$ESS" "$DIRT" "$ESS")
TAB_ORDER=(prosperity_block inferium_block soulium_block prosperity_ingot_block inferium_ingot_block soulium_ingot_block
  prosperity_gemstone_block inferium_gemstone_block soulium_gemstone_block inferium_farmland prosperity_ore
  deepslate_prosperity_ore inferium_ore deepslate_inferium_ore soulium_ore soulstone soulstone_cobble infusion_pedestal
  infusion_altar prosperity_shard inferium_essence prosperity_ingot inferium_ingot soulium_ingot prosperity_nugget
  inferium_nugget soulium_nugget prosperity_gemstone inferium_gemstone soulium_gemstone prosperity_seed_base soulium_dust
  infusion_crystal master_infusion_crystal fertilized_essence mystical_fertilizer wand inferium_seeds)
TOOLTIP="Activate with a Wand or Redstone signal."

# ---- Suite helpers (the MA-2 ones this suite reuses, plus its own).
mode(){ cmd "gamemode $1 @s"; w 2; }
clear_items(){ cmd "kill @e[type=minecraft:item]"; cmd "kill @e[type=minecraft:experience_orb]"; w 5; }
stand(){ cmd "tp @s $1.5 $Y $(($2 + 2)).5"; c --timeout 180 wait-ready >/dev/null; w 3; } # X Z: the player two blocks south of X Z (a server teleport: a survival client's long move can be refused), its chunks on the client
hover(){ cmd "tp @s $1 $2 $3"; c --timeout 180 wait-ready >/dev/null; w 5; } # X Y Z: a server teleport for a spectator camera
set_at(){ c setblock "$1" "$2" "$3" "$4" >/dev/null; w 2; } # X Y Z STATE
is_air(){ case $(block_state "$1" "$2" "$3") in minecraft:air*) echo yes ;; *) echo no ;; esac; } # X Y Z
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
aim_top(){ # X Z: the player two blocks south, the crosshair on the top face of the block at X Y Z; a FAIL SETUP and false when it is not on X Y Z
  local t
  stand "$1" "$2"; c look-at block "$1" "$Y" "$2" up >/dev/null; w 2
  t=$(target "$1" "$Y" "$2")
  case $t in off*) no "SETUP the crosshair is not on $1 $Y $2" "$t"; return 1 ;; esac
}
down_at(){ # X Z FX FZ: a spectator above X+FX Y+2 Z+FZ looking straight down; prints the hit height on X Y Z (or `off: …`)
  hover "$(awk -v a="$1" -v f="$3" 'BEGIN{printf "%.4f", a + f}')" $((Y + 2)) "$(awk -v a="$2" -v f="$4" 'BEGIN{printf "%.4f", a + f}')"
  c look 0 90 >/dev/null; w 3
  target "$1" "$Y" "$2"
}
use_held(){ c use-item >/dev/null; w 5; }
INV0='' INV1='' GROUND=''
snap_before(){ INV0=$(c inventory); }
snap_after(){ INV1=$(c inventory); GROUND=$(c entities "$1"); } # RADIUS: the inventory and the entities within RADIUS now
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
brk(){ # X Z SECONDS: clear old drops, then break X Y Z as the player with the held item and let the drops settle
  clear_items
  stand "$1" "$2"
  snap_before
  BRK=$(c break "$1" "$Y" "$2" --timeout "$3" 2>&1); w 20
  snap_after 6
  echo "  break $1 $Y $2: $(printf '%s' "$BRK" | head -c 200)"
}

# ---- Block entity slots, read on the server (`data get block`; the engine saves a ModContainer's slots as vanilla `Items`).
PY_SLOT='
import json, re, sys
d = json.load(sys.stdin)
chat = " ".join(str(x) for x in d.get("chat", []))
m = re.search(r"has the following block data: (.*)$", chat)
if not m or d.get("success") is False:
    print("no entity")
    sys.exit()
s = m.group(1)
k = re.search(r"\"?Items\"?\s*:\s*\[", s)
if not k:
    print("empty")
    sys.exit()
entries, depth, cur, quote, esc = [], 0, "", None, False
for ch in s[k.end():]:
    if quote:
        if depth == 1:
            cur += ch
        if esc:
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == quote:
            quote = None
        continue
    if ch in "\"'"'"'":
        quote = ch
        if depth == 1:
            cur += ch
        continue
    if ch in "{[":
        depth += 1
        if depth == 1 and ch == "{":
            cur = ""
        continue
    if ch in "}]":
        if depth == 0:
            break
        if depth == 1:
            entries.append(cur)
        depth -= 1
        continue
    if depth == 1:
        cur += ch
want = int(sys.argv[1])
for e in entries:
    sl = re.search(r"\"?Slot\"?\s*:\s*(-?\d+)", e)
    it = re.search(r"\"?\bid\"?\s*:\s*\"([^\"]+)\"", e)
    n = re.search(r"\"?\bcount\"?\s*:\s*(\d+)", e)
    if sl and it and int(sl.group(1)) == want:
        print("%s x%s" % (it.group(1), n.group(1) if n else 1))
        break
else:
    print("empty")
'
slot_at(){ say "data get block $1 $2 $3" | python3 -c "$PY_SLOT" "$4" 2>/dev/null || echo NaN; } # X YY Z N: `ITEM xCOUNT` in slot N, `empty`, or `no entity`
slot(){ slot_at "$1" "$Y" "$2" "$3"; } # X Z N: slot N of the block entity at X Y Z
set_slot(){ cmd "item replace block $1 $Y $2 container.$3 with $4"; } # X Z N ITEM: slot N of the block entity at X Y Z (minecraft:air empties it)
nbt(){ data_value "block $1 $Y $2 $3"; } # X Z PATH: the saved value at PATH of the block entity at X Y Z, `absent` when none
ring_build(){ # AX AZ: an altar at AX Y AZ and the eight pedestals at their offsets
  local o dx dz
  put "$ALTAR" "$1" "$2"
  for o in "${OFFS[@]}"; do read -r dx dz <<< "$o"; put "$PED" $(($1 + dx)) $(($2 + dz)); done
}
ring_load(){ # AX AZ INPUT ITEM...: the output emptied, INPUT in the altar and each ITEM on the pedestal of its offset (`-` or missing: empty)
  local ax=$1 az=$2 k dx dz it
  set_slot "$ax" "$az" 1 minecraft:air
  set_slot "$ax" "$az" 0 "$3"
  shift 3
  for k in 0 1 2 3 4 5 6 7; do
    it=${1:--}; [ $# -gt 0 ] && shift
    [ "$it" = - ] && it=minecraft:air
    read -r dx dz <<< "${OFFS[$k]}"
    set_slot $((ax + dx)) $((az + dz)) 0 "$it"
  done
  w 3
}
ring_items(){ # AX AZ: the item id on each pedestal in offset order, `-` for an empty one
  local o dx dz s out=()
  for o in "${OFFS[@]}"; do
    read -r dx dz <<< "$o"
    s=$(slot $(($1 + dx)) $(($2 + dz)) 0)
    case $s in empty) out+=(-) ;; *) out+=("${s% x*}") ;; esac
  done
  echo "${out[*]}"
}
power(){ # AX AZ on|off: a redstone block east of the altar, or air there
  if [ "$3" = on ]; then cmd "setblock $(($1 + 1)) $Y $2 minecraft:redstone_block"; else cmd "setblock $(($1 + 1)) $Y $2 minecraft:air"; fi
  w 1
}
crafted(){ slot "$1" "$2" 1; } # AX AZ: the altar output

# ---- Crafting, the MA-1 grid helper: grid 100-108 at a crafting table, result 200.
CX=40 CZ=36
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
craft_open(){ # ITEM COUNT...: a fresh crafting table, the inventory holding exactly these items, its menu open
  c close >/dev/null 2>&1; w 5
  set_at "$CX" "$Y" "$CZ" minecraft:air; set_at "$CX" "$Y" "$CZ" minecraft:crafting_table
  c tp "$((CX - 1)).5" "$Y" "$CZ.5" >/dev/null; w 3
  cmd "clear @s"
  while [ $# -ge 2 ]; do c give "$1" "$2" >/dev/null; shift 2; done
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
craft_take(){ c click-slot 200 >/dev/null; w 5; c click-slot 9 >/dev/null; w 3; c close >/dev/null; w 5; } # the result into slot 9, then close
PY_PLAN='
import json, sys
TAGS = {"c:ingots/gold": "minecraft:gold_ingot", "c:rods/wooden": "minecraft:stick", "c:stones": "minecraft:stone"}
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
ui_slot_of(){ # ITEM: `CX CY X0 Y0` GUI points (the slot's centre, the window's title row) of the display slot holding ITEM on the open creative tab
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

# ---- Screenshots: boxes as fractions of the frame; luminance is the channel mean.
frac_mean(){ # PNG FX0 FY0 FX1 FY1 (per mille of the width and height): the mean `R G B` of that box
  local pw ph
  read -r pw ph < <("${PROBE[@]}" size "$1" 2>/dev/null) || return 1
  "${PROBE[@]}" mean "$1" $((pw * $2 / 1000)) $((ph * $3 / 1000)) $((pw * $4 / 1000)) $((ph * $5 / 1000))
}
centre_mean(){ frac_mean "$1" 485 470 515 530; } # PNG: the mean `R G B` of the box around the frame centre (3% wide, 6% tall)
lum(){ awk -v r="$1" -v g="$2" -v b="$3" 'BEGIN{printf "%d", (r + g + b) / 3}'; } # R G B
absdiff(){ awk -v a="$1" -v b="$2" 'BEGIN{d = a - b; printf "%d", d < 0 ? -d : d}'; } # A B
scene_shot(){ c key f1 tap >/dev/null; w 10; shot "$1"; c key f1 tap >/dev/null; w 5; } # FILE: a frame with the HUD hidden
camera(){ mode spectator; hover "$1" "$Y" "$2"; c look-at "$3" "$4" "$5" >/dev/null; w 20; } # X Z TX TY TZ: a spectator at X Y Z looking at the point TX TY TZ
ctl_serves(){ c hello | python3 -c '
import json, sys
f = json.load(sys.stdin).get("features", [])
sys.exit(0 if sys.argv[1] in (f if isinstance(f, (list, dict)) else []) else 1)' "$1" 2>/dev/null; } # GROUP: true when the game's control protocol serves the command group

# ---- Plots on one platform (dirt at y 99, Y = 100). Rings: A at 0 0, B (controls) at 20 0, U (chunk edge) at 46 24, G (ghosts) at 56 12.
ingame_init "## Slice 3:"
"${PROBE[@]}" --self-test >/dev/null || no "SETUP tests/png_probe.py --self-test failed"
launch fresh
ingame_platform -8 -8 72 40 30 38
rule random_tick_speed 0
rule block_drops true
rule advance_weather false
cmd "weather clear"
mode creative

echo "== bind: blocks and items (z 30)"
stand 12 30
put "$ALTAR" 10 30
same "3B1 $ALTAR reads back" "$(block_state 10 "$Y" 30)" "$ALTAR"
put "$PED" 12 30
same "3B2 $PED reads back" "$(block_state 12 "$Y" 30)" "$PED"
put minecraft:stone 14 30
try setblock 16 "$Y" 30 "$MA:not_a_block"; w 2
refusal "3B1 control: setblock of $MA:not_a_block is refused and the block stays air" "$(is_air 16 "$Y" 30)"
cmd "clear @s"; c give "$WAND" 2 >/dev/null; w 3
same "3I1 give wand 2 fills two slots of one" "$(c inventory | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(" ".join(str(s["count"]) for s in d.get("hotbar", []) + d.get("main", []) if s.get("item") == sys.argv[1]))' "$WAND" 2>/dev/null)" "1 1"
cmd "clear @s"; c give "$SEEDBASE" 5 >/dev/null; w 3
same "3I2 give prosperity_seed_base 5" "$(inv_count "$SEEDBASE")" 5
cmd "clear @s"

echo "== tags"
same "3T1 $ALTAR is in #minecraft:mineable/pickaxe" "$(test_count "block 10 $Y 30 #minecraft:mineable/pickaxe")" 1
same "3T1 $PED is in #minecraft:mineable/pickaxe" "$(test_count "block 12 $Y 30 #minecraft:mineable/pickaxe")" 1
put "$DIRT" 18 30
same "3T1 control: dirt is not in #minecraft:mineable/pickaxe" "$(test_count "block 18 $Y 30 #minecraft:mineable/pickaxe")" 0
set_at 18 "$Y" 30 minecraft:air

echo "== shapes (a spectator looking straight down)"
mode spectator
same "3B1 the altar's top at its centre is 14/16" "$(down_at 10 30 0.5 0.5)" 0.8750
same "3B1 the altar's 8-pixel base at its south edge (x+0.5, z+0.985)" "$(down_at 10 30 0.5 0.985)" 0.5000
same "3B2 the pedestal's top at its centre is 14/16" "$(down_at 12 30 0.5 0.5)" 0.8750
same "3B2 the pedestal's rim at (x+0.25, z+0.25) is 16/16" "$(down_at 12 30 0.25 0.25)" 1.0000
same "3B1 control: stone's top is 16/16" "$(down_at 14 30 0.5 0.5)" 1.0000
mode creative
cmd "fill 10 $Y 30 14 $Y 30 minecraft:air"

echo "== break (x 10, z 34, survival)"
mode survival
for b in "$ALTAR:3B1" "$PED:3B2"; do
  id=${b%:*}; row=${b##*:}
  put "$id" 10 34
  cmd "clear @s"; hand minecraft:diamond_pickaxe
  brk 10 34 40
  same "$row a diamond pickaxe breaks ${id#"$MA":}" "$(is_air 10 "$Y" 34)" yes
  same "$row a diamond pickaxe on ${id#"$MA":} drops it x1" "$(broke "$id")" 1
  put "$id" 10 34
  cmd "clear @s"; c select 1 >/dev/null
  brk 10 34 75
  same "$row a bare hand on ${id#"$MA":} (needs a tool) drops nothing" "$(broke "$MA:")" 0
  set_at 10 "$Y" 34 minecraft:air
done
cmd "clear @s"
mode creative
clear_items

echo "== pedestal clicks (pedestal at 30 8, survival)"
put "$PED" 30 8
put minecraft:stone 33 8
mode survival
cmd "clear @s"; hand "$DIRT" 3
if aim_top 30 8; then
  use_held
  if inject SELFTEST; then want=empty; else want="$DIRT x1"; fi # S3
  same "3X1 dirt x3 used on an empty pedestal puts one on it" "$(slot 30 8 0)" "$want"
  same "3X1 the hand keeps 2" "$(inv_count "$DIRT")" 2
  clear_items; snap_before
  use_held; w 5
  snap_after 3
  same "3X1 a second use takes it off the pedestal" "$(slot 30 8 0)" empty
  same "3X1 the dirt comes to the player (inventory + ground within 3)" "$(broke "$DIRT")" 1
  cmd "clear @s"; c select 1 >/dev/null
  use_held
  same "3X1 an empty hand on an empty pedestal leaves it empty" "$(slot 30 8 0)" empty
fi
cmd "clear @s"; hand "$DIRT" 3
if aim_top 33 8; then
  use_held
  same "3X1 control: dirt used on stone places a dirt block (vanilla use, no slot)" "$(block_state 33 $((Y + 1)) 8)" "$DIRT"
fi
if ctl_serves sounds; then
  no "SETUP sunrise-ctl serves sounds: this suite has no reader for it yet (3K5)"
else
  skip "3K5 entity.item.pickup once on a pedestal insert" "no sound probe: sunrise-ctl at the pin reports no heard sounds"
fi
cmd "clear @s"
mode creative
cmd "fill 30 $Y 8 33 $((Y + 1)) 8 minecraft:air"
clear_items

echo "== altar clicks (altar at 36 8, survival)"
put "$ALTAR" 36 8
mode survival
cmd "clear @s"; hand "$SEEDBASE" 2
if aim_top 36 8; then
  use_held
  same "3X2 the seed base goes into the empty input" "$(slot 36 8 0)" "$SEEDBASE x1"
  same "3X2 the hand keeps 1 seed base" "$(inv_count "$SEEDBASE")" 1
  cmd "clear @s"; hand "$DIRT" 3; clear_items; snap_before
  use_held; w 5
  snap_after 3
  same "3X2 dirt on a full input takes the input out, not in" "$(slot 36 8 0)" empty
  same "3X2 the seed base comes to the player" "$(broke "$SEEDBASE")" 1
  same "3X2 the dirt stays in the hand" "$(inv_count "$DIRT")" 3
  set_slot 36 8 1 minecraft:diamond; w 3
  clear_items; snap_before
  use_held; w 5
  snap_after 3
  same "3X2 with the output full, a click takes the output first" "$(slot 36 8 1)" empty
  same "3X2 the diamond comes to the player" "$(broke minecraft:diamond)" 1
  same "3X2 the input stays empty (no insert on the same click)" "$(slot 36 8 0)" empty
  set_slot 36 8 0 "$SEEDBASE"; w 3
  cmd "clear @s"; hand "$WAND"
  use_held
  if inject SELFTEST; then want=empty; else want="$SEEDBASE x1"; fi # S4
  same "3X2 the wand on a full input passes: the input stays" "$(slot 36 8 0)" "$want"
  same "3I1 the wand is not spent" "$(inv_count "$WAND")" 1
fi
cmd "clear @s"
mode creative
cmd "setblock 36 $Y 8 minecraft:air"
clear_items

echo "== comparators (pedestal 30 14, altar 36 14; comparators east, facing west)"
put "$PED" 30 14; set_at 31 "$Y" 14 "minecraft:comparator[facing=west]"
put "$ALTAR" 36 14; set_at 37 "$Y" 14 "minecraft:comparator[facing=west]"
set_slot 30 14 0 "$DIRT"; set_slot 36 14 0 "$SEEDBASE"; w 6
if inject SELFTEST; then want=0; else want=15; fi # S9
same "3X9 a comparator reads 15 from a pedestal with one item" "$(nbt 31 14 OutputSignal)" "$want"
same "3X9 a comparator reads 15 from an altar with an input" "$(nbt 37 14 OutputSignal)" 15
set_slot 36 14 0 minecraft:air; set_slot 36 14 1 minecraft:diamond; w 6
same "3X9 a comparator reads 15 from an altar with only an output" "$(nbt 37 14 OutputSignal)" 15
set_slot 30 14 0 minecraft:air; set_slot 36 14 1 minecraft:air; w 6
same "3X9 an empty pedestal reads 0" "$(nbt 31 14 OutputSignal)" 0
same "3X9 an empty altar reads 0" "$(nbt 37 14 OutputSignal)" 0

echo "== hoppers (pedestal 30 20, altar 36 20)"
put "$PED" 30 20
set_at 30 $((Y + 1)) 20 "minecraft:hopper[facing=down]"
cmd "item replace block 30 $((Y + 1)) 20 container.0 with $DIRT 3"
w 40
same "3X10 a hopper above a pedestal puts in one dirt" "$(slot 30 20 0)" "$DIRT x1"
same "3X10 the hopper keeps 2" "$(slot_at 30 $((Y + 1)) 20 0)" "$DIRT x2"
set_at 30 $((Y + 1)) 20 minecraft:air
set_at 30 "$FLOOR" 20 "minecraft:hopper[facing=down]"
w 40
same "3X10 a hopper under a pedestal takes its item out" "$(slot 30 20 0) $(slot_at 30 "$FLOOR" 20 0)" "empty $DIRT x1"
put "$ALTAR" 36 20
set_slot 36 20 1 minecraft:diamond
set_at 36 $((Y + 1)) 20 "minecraft:hopper[facing=down]"
cmd "item replace block 36 $((Y + 1)) 20 container.0 with $DIRT 1"
w 40
if inject SELFTEST; then want="$DIRT x1"; else want=empty; fi # S10
same "3X10 a hopper above an altar with a full output puts nothing in" "$(slot 36 20 0)" "$want"
set_slot 36 20 1 minecraft:air
w 40
same "3X10 with the output empty the hopper fills the input" "$(slot 36 20 0)" "$DIRT x1"
set_at 36 $((Y + 1)) 20 minecraft:air
set_slot 36 20 1 minecraft:diamond
set_at 36 "$FLOOR" 20 "minecraft:hopper[facing=down]"
w 40
same "3X10 a hopper under an altar pulls the output" "$(slot 36 20 1) $(slot_at 36 "$FLOOR" 20 0)" "empty minecraft:diamond x1"
same "3X10 the hopper under the altar leaves the input" "$(slot 36 20 0)" "$DIRT x1"
cmd "fill 30 $FLOOR 20 36 $((Y + 1)) 20 minecraft:air"; cmd "fill 30 $FLOOR 20 36 $FLOOR 20 $DIRT"

echo "== drops (z 26, creative, setblock destroy)"
stand 28 26
put "$ALTAR" 26 26; set_slot 26 26 0 "$SEEDBASE"; set_slot 26 26 1 minecraft:diamond
put "$PED" 28 26; set_slot 28 26 0 "$DIRT"
put "$PED" 30 26
w 3
clear_items; snap_before
cmd "setblock 26 $Y 26 minecraft:air destroy"; w 20
snap_after 6
same "3X8 a broken altar drops altar, input and output (1 1 1)" "$(broke "$ALTAR") $(broke "$SEEDBASE") $(broke minecraft:diamond)" "1 1 1"
clear_items; snap_before
cmd "setblock 28 $Y 26 minecraft:air destroy"; w 20
snap_after 6
same "3X8 a broken pedestal drops pedestal and dirt (1 1)" "$(broke "$PED") $(broke "$DIRT")" "1 1"
clear_items; snap_before
cmd "setblock 30 $Y 26 minecraft:air destroy"; w 20
snap_after 6
same "3X8 control: an empty pedestal drops only itself" "$(broke "$MA:") $(broke "$DIRT")" "1 0"
cmd "clear @s"
clear_items

echo "== recipes (crafting table at $CX $Y $CZ)"
craft_recipe 3R1 infusion_altar
craft_recipe 3R1 infusion_altar wrong
craft_recipe 3R1 infusion_pedestal
craft_recipe 3R1 infusion_pedestal wrong
craft_recipe 3R2 wand
craft_recipe 3R2 wand wrong
craft_recipe 3R3 prosperity_seed_base
craft_recipe 3R3 prosperity_seed_base wrong
c close >/dev/null 2>&1; w 5
if python3 -I tools/seed_recipes.py --self-test >/dev/null 2>&1; then ok "3R5 tools/seed_recipes.py --self-test"; else no "3R5 tools/seed_recipes.py --self-test" "exit $?"; fi
cmd "clear @s"

echo "== the ma3probe world pack"
PACK=$GAME_DIR/saves/$WORLD/datapacks/ma3probe
R=$PACK/data/ma3probe/recipe
mkdir -p "$R"
# Data pack format 121: DATA_PACK_FORMAT in crates/sunrise-core/src/version.rs:15 at the pin, as MA-2.
printf '%s\n' '{"pack":{"description":"MA-3 infusion altar probe","min_format":[121,0],"max_format":[121,0]}}' > "$PACK/pack.mcmeta"
# seedlike: tools/seed_recipes.py's shape (crafting seed + [M, E] x4) for a fake crop, its result swapped for a diamond.
printf '%s\n' '{"type":"mysticalagriculture:infusion","input":"mysticalagriculture:prosperity_seed_base","ingredients":["minecraft:dirt","mysticalagriculture:inferium_essence","minecraft:dirt","mysticalagriculture:inferium_essence","minecraft:dirt","mysticalagriculture:inferium_essence","minecraft:dirt","mysticalagriculture:inferium_essence"],"result":{"id":"minecraft:diamond"}}' > "$R/seedlike.json"
printf '%s\n' '{"type":"mysticalagriculture:infusion","input":"minecraft:stick","ingredients":["#minecraft:logs","minecraft:stone"],"result":{"id":"minecraft:paper"}}' > "$R/logs.json"
printf '%s\n' '{"type":"mysticalagriculture:infusion","input":"minecraft:bone","ingredients":["minecraft:water_bucket"],"result":{"id":"minecraft:paper"}}' > "$R/bucket.json"
printf '%s\n' '{"type":"mysticalagriculture:infusion","input":"minecraft:iron_sword","ingredients":["minecraft:diamond"],"result":{"id":"minecraft:diamond_sword"},"transfer_components":true}' > "$R/transfer.json"
printf '%s\n' '{"type":"mysticalagriculture:infusion","input":"minecraft:feather","ingredients":[],"result":{"id":"minecraft:emerald"}}' > "$R/empty.json"
printf '%s\n' '{"type":"mysticalagriculture:infusion","input":"minecraft:feather","ingredients":["minecraft:dirt","minecraft:dirt","minecraft:dirt","minecraft:dirt","minecraft:dirt","minecraft:dirt","minecraft:dirt","minecraft:dirt","minecraft:dirt"],"result":{"id":"minecraft:emerald"}}' > "$R/nine.json"
printf '%s\n' '{"type":"minecraft:crafting_shapeless","ingredients":["minecraft:dead_bush","minecraft:stick"],"result":{"id":"minecraft:paper","count":1}}' > "$R/pack_probe.json"
need "/reload after writing the probe pack" "$(success_of reload)" true
w 40
craft_open minecraft:dead_bush 1 minecraft:stick 1
grid minecraft:dead_bush 100; grid minecraft:stick 101
probe_loaded=$(slot_item 200)
c close >/dev/null 2>&1; w 5
cmd "clear @s"
PROBE_OK=yes
if [ "$probe_loaded" != "minecraft:paper x1" ]; then
  PROBE_OK=no
  no "SETUP probe pack not loaded" "dead bush + stick made [$probe_loaded]"
  for r in 3R4 3X3 3X4 3X5 3X6 3X7 3K3; do skip "$r infusion legs" "the ma3probe pack did not load"; done
fi
GLOGS=("$GAMELOG")
[ -f "$GAME_DIR/logs/latest.log" ] && GLOGS+=("$GAME_DIR/logs/latest.log")

echo "== rings A (0 0), B (20 0), U (46 24)"
stand 0 4
ring_build 0 0
stand 20 4
ring_build 20 0
stand 46 28
ring_build 46 24
stand 0 4

if [ "$PROBE_OK" = yes ]; then
  echo "== recipe load"
  between "3R4 the log names ma3probe:empty (no ingredients) as skipped" "$(cat "${GLOGS[@]}" | grep -c 'ma3probe:empty')" 1 99
  between "3R4 the log names ma3probe:nine (9 ingredients) as skipped" "$(cat "${GLOGS[@]}" | grep -c 'ma3probe:nine')" 1 99
  same "3R4 control: the log names no valid probe as skipped" "$(cat "${GLOGS[@]}" | grep -E 'ma3probe:(seedlike|logs|bucket|transfer)' | grep -ci skip)" 0
  ring_load 0 0 minecraft:feather
  power 0 0 on; w 110; power 0 0 off
  same "3R4 the skipped 0-ingredient recipe never crafts (feather, empty ring, powered)" "$(crafted 0 0)" empty

  echo "== seedlike craft (ring A)"
  ring_load 0 0 "$SEEDBASE" "${SEED_RING[@]}"
  w 120
  same "3X5 unpowered for 120 ticks: no output" "$(crafted 0 0)" empty
  if inject SELFTEST; then lo=1; hi=100000; else lo=0; hi=0; fi # S2
  between "3X3 unpowered: progress stays 0" "$(nbt 0 0 progress)" "$lo" "$hi"
  same "3X4 the full seedlike ring matches while unpowered (recipe_id)" "$(nbt 0 0 recipe_id)" '"ma3probe:seedlike"'
  power 0 0 on; w 95
  between "3X3 powered 95 ticks: progress 90..99" "$(nbt 0 0 progress)" 90 99
  same "3X5 before 100 active ticks: no output yet" "$(crafted 0 0)" empty
  w 10
  made=$(crafted 0 0)
  if inject SELFTEST; then want=empty; else want="minecraft:diamond x1"; fi # S1
  same "3X5 100 active ticks: the output is the result" "$made" "$want"
  same "3R5 the seed-infusion shape (seed base + [dirt, essence] x4) crafts through the altar" "$made" "minecraft:diamond x1"
  same "3X5 the altar input is consumed" "$(slot 0 0 0)" empty
  same "3X5 all eight pedestals are emptied" "$(ring_items 0 0)" "- - - - - - - -"
  same "3X3 progress is 0 after the craft" "$(nbt 0 0 progress)" 0
  same "3X3 the craft clears the latch (active 0)" "$(nbt 0 0 active)" 0
  SEED_COMPONENTS=$(nbt 0 0 'Items[{Slot:1b}].components')
  power 0 0 off
  ring_load 0 0 "$SEEDBASE" "${SEED_RING[@]}"
  w 120
  same "3X3 with the redstone gone and the latch cleared, a refilled ring does not craft" "$(crafted 0 0)" empty

  echo "== latch and controls (ring B)"
  ring_load 20 0 "$SEEDBASE" minecraft:stone "$ESS" "$DIRT" "$ESS" "$DIRT" "$ESS" "$DIRT" "$ESS"
  power 20 0 on; w 120
  if inject NEGATIVE; then want="minecraft:diamond x1"; else want=empty; fi # N1
  same "3X4 control: stone in place of one dirt, powered 120 ticks: no craft" "$(crafted 20 0)" "$want"
  same "3X3 control: no match clears the latch each tick (active 0)" "$(nbt 20 0 active)" 0
  power 20 0 off
  ring_load 0 0 "$SEEDBASE" "${SEED_RING[@]}"
  power 0 0 on; w 2; power 0 0 off
  w 105
  same "3X3 a 2-tick redstone pulse latches: crafted 105 ticks later" "$(crafted 0 0)" "minecraft:diamond x1"

  echo "== wand (ring A)"
  ring_load 0 0 "$SEEDBASE" "${SEED_RING[@]}"
  put minecraft:stone 6 6
  cmd "clear @s"; hand "$WAND"
  if aim_top 6 6; then
    use_held; w 20
    same "3X3 control: the wand used on stone activates nothing (progress 0)" "$(nbt 0 0 progress)" 0
  fi
  set_at 6 "$Y" 6 minecraft:air
  cmd "clear @s"; hand "$WAND"
  if aim_top 0 0; then
    use_held; w 105
    same "3X3 the wand on a loaded altar activates it: crafted 105 ticks later" "$(crafted 0 0)" "minecraft:diamond x1"
    same "3I1 the wand is not spent by activating" "$(inv_count "$WAND")" 1
  fi
  cmd "clear @s"

  echo "== count and order (ring A)"
  ring_load 0 0 "$SEEDBASE" "$ESS" "$DIRT" "$DIRT" "$ESS" "$ESS" "$DIRT" "$ESS" "$DIRT"
  power 0 0 on; w 105; power 0 0 off
  same "3X4 the 8 ingredients in a shuffled pedestal order craft" "$(crafted 0 0)" "minecraft:diamond x1"
  ring_load 0 0 "$SEEDBASE" "$DIRT" "$ESS" "$DIRT" "$ESS" "$DIRT" "$ESS" "$DIRT" -
  power 0 0 on; w 120; power 0 0 off
  if inject SELFTEST; then want="minecraft:diamond x1"; else want=empty; fi # S5
  same "3X4 seven of the eight filled, powered 120 ticks: no craft" "$(crafted 0 0)" "$want"
  same "3X4 the input stays when nothing matches" "$(slot 0 0 0)" "$SEEDBASE x1"
  ring_load 0 0 "$SEEDBASE" "${SEED_RING[@]}"
  cmd "setblock 2 $Y 2 minecraft:air"; clear_items
  power 0 0 on; w 120; power 0 0 off
  same "3X4 the pedestal at (2,0,2) broken: the other 7 do not craft" "$(crafted 0 0)" empty
  put "$PED" 2 2
  ring_load 0 0 minecraft:stick minecraft:oak_log minecraft:stone
  power 0 0 on; w 105; power 0 0 off
  same "3X4 logs probe: stick + oak log + stone craft paper" "$(crafted 0 0)" "minecraft:paper x1"
  ring_load 0 0 minecraft:stick minecraft:stone minecraft:birch_log
  power 0 0 on; w 105; power 0 0 off
  same "3X4 logs probe: a birch log matches #minecraft:logs, in either pedestal order" "$(crafted 0 0)" "minecraft:paper x1"

  echo "== unloaded pedestal chunk (ring U at 46 24; pedestals at x 48-49 are in chunk 3 1)"
  ring_load 46 24 "$SEEDBASE" "${SEED_RING[@]}"
  cmd "forceload remove 48 16 63 31"
  mode spectator
  hover 46.5 $((Y + 10)) 330.5
  w 100
  far=$(test_count "loaded 49 $Y 24"); near=$(test_count "loaded 46 $Y 24")
  echo "  loaded: pedestal chunk 3 1 = $far, altar chunk 2 1 = $near"
  if [ "$far" = 0 ] && [ "$near" = 1 ]; then
    cmd "setblock 47 $Y 24 minecraft:redstone_block"; w 120
    same "3X4 a pedestal offset in an unloaded chunk: no pedestals, no craft" "$(crafted 46 24)" empty
    cmd "forceload add 48 16 63 31"; w 40
    need "the chunk at 49 24 loaded again" "$(test_count "loaded 49 $Y 24")" 1
    w 120
    same "3X4 the chunk loaded again: the ring crafts" "$(crafted 46 24)" "minecraft:diamond x1"
    cmd "setblock 47 $Y 24 minecraft:air"
  else
    skip "3X4 a pedestal offset in an unloaded chunk stops the craft" "cannot arrange: with the altar chunk ticking (loaded=$near), its neighbour reads loaded=$far (a forced chunk keeps its neighbours at ticket level 32-33)"
    cmd "forceload add 48 16 63 31"
  fi
  mode creative
  stand 0 4

  echo "== remainder (ring A, bucket probe)"
  ring_load 0 0 minecraft:bone minecraft:water_bucket
  power 0 0 on; w 105; power 0 0 off
  same "3X5 bucket probe: bone + water bucket craft paper" "$(crafted 0 0)" "minecraft:paper x1"
  if inject SELFTEST; then want=empty; else want="minecraft:bucket x1"; fi # S6
  same "3X5 the water bucket's pedestal keeps its remainder, an empty bucket" "$(slot 3 0 0)" "$want"

  echo "== transfer_components (ring A)"
  ring_load 0 0 'minecraft:iron_sword[minecraft:damage=50,minecraft:custom_name="ma3"]' minecraft:diamond
  power 0 0 on; w 105; power 0 0 off
  same "3X6 iron sword + diamond craft a diamond sword" "$(crafted 0 0)" "minecraft:diamond_sword x1"
  if inject SELFTEST; then want=0; else want=50; fi # S7
  same "3X6 the result carries the input's damage" "$(nbt 0 0 'Items[{Slot:1b}].components."minecraft:damage"')" "$want"
  check "3X6 the result carries the input's custom name" "$(nbt 0 0 'Items[{Slot:1b}].components."minecraft:custom_name"')" ma3
  nocheck "3X6 control: the seedlike result (no transfer) has no custom name" "$SEED_COMPONENTS" ma3
  ring_load 0 0 minecraft:air
fi
clear_items

echo "== hud (ring A loaded with seedlike, unpowered; a spectator above, looking down)"
hud_box(){ # PNG: the mean `R G B` of the HUD result icon box right of the crosshair, GUI (+15..+31, -8..+8) from the centre
  local pw ph gw
  read -r pw ph < <("${PROBE[@]}" size "$1" 2>/dev/null) || return 1
  gw=$(c ui | python3 -c 'import json, sys; print(json.load(sys.stdin)["gui_size"][0])' 2>/dev/null) || return 1
  [ -n "$gw" ] || return 1
  "${PROBE[@]}" mean "$1" $((pw / 2 + 15 * pw / gw)) $((ph / 2 - 8 * pw / gw)) $((pw / 2 + 31 * pw / gw)) $((ph / 2 + 8 * pw / gw))
}
HUD_D=NaN
hud_pair(){ # X Z TAG: shots looking down at X Y Z with ring A's altar input in and out; HUD_D is the luminance difference of the HUD box
  local a b t ar ag ab br bg bb
  HUD_D=NaN
  mode spectator
  hover "$1.5" $((Y + 3)) "$2.5"
  c look 90 90 >/dev/null; w 10
  t=$(target "$1" "$Y" "$2")
  case $t in off*) no "SETUP the crosshair is not on $1 $Y $2" "$t"; return ;; esac
  set_slot 0 0 0 "$SEEDBASE"; w 10
  shot "ma3-hud-$3-in.png"
  set_slot 0 0 0 minecraft:air; w 10
  shot "ma3-hud-$3-out.png"
  read -r ar ag ab < <(hud_box "tests/results/ma3-hud-$3-in.png") || { no "SETUP HUD box of ma3-hud-$3-in.png"; return; }
  read -r br bg bb < <(hud_box "tests/results/ma3-hud-$3-out.png") || { no "SETUP HUD box of ma3-hud-$3-out.png"; return; }
  a=$(lum "$ar" "$ag" "$ab"); b=$(lum "$br" "$bg" "$bb")
  echo "  HUD box ($3) luminance: input in $a, out $b"
  HUD_D=$(absdiff "$a" "$b")
}
if [ "$PROBE_OK" = yes ]; then
  ring_load 0 0 "$SEEDBASE" "${SEED_RING[@]}"
  hud_pair 0 0 altar
  between "3K3 looking at a matched altar, the HUD result icon box right of the crosshair changes by more than 20" "$HUD_D" 21 255
  hud_pair 3 0 pedestal
  between "3K3 control: looking at a pedestal, the same box changes by at most 20" "$HUD_D" 0 20
  ring_load 0 0 minecraft:air
  mode creative
fi

echo "== particles"
if ctl_serves particles; then
  no "SETUP sunrise-ctl serves particles: this suite has no reader for it yet (3K4)"
else
  skip "3K4 item particles while crafting, smoke and happy-villager at completion" "no particle probe: sunrise-ctl at the pin reports no particles"
fi

echo "== render: floating items (pedestal K at 60 30 against a black wall; the ghost ring G at 56 12 on a black floor)"
cmd "fill 56 $FLOOR 26 66 $FLOOR 34 minecraft:black_concrete"
cmd "fill 56 $Y 27 56 $((Y + 3)) 33 minecraft:black_concrete"
cmd "fill 50 $FLOOR 6 66 $FLOOR 18 minecraft:black_concrete"
stand 60 30
put "$PED" 60 30
camera 62.5 30.5 60.5 $((Y + 1)).2 30.5
scene_shot ma3-pedestal-empty.png
set_slot 60 30 0 minecraft:gold_block; w 10
scene_shot ma3-pedestal-gold.png
read -r er eg eb < <(centre_mean tests/results/ma3-pedestal-empty.png) || no "SETUP decode ma3-pedestal-empty.png"
read -r gr gg gb < <(centre_mean tests/results/ma3-pedestal-gold.png) || no "SETUP decode ma3-pedestal-gold.png"
echo "  pedestal box RGB: empty ${er:-?} ${eg:-?} ${eb:-?}; gold block ${gr:-?} ${gg:-?} ${gb:-?}"
between "3K1 a gold block on the pedestal floats above it: R rises by more than 40" "$(( ${gr:-0} - ${er:-0} ))" 41 255
between "3K1 a gold block on the pedestal floats above it: G rises by more than 40" "$(( ${gg:-0} - ${eg:-0} ))" 41 255
camera 58.5 12.5 56.5 $((Y + 1)).1 12.5
put "$ALTAR" 56 12
scene_shot ma3-altar-empty.png
set_slot 56 12 0 minecraft:gold_block; w 10
scene_shot ma3-altar-gold.png
set_slot 56 12 0 minecraft:air
read -r er eg eb < <(centre_mean tests/results/ma3-altar-empty.png) || no "SETUP decode ma3-altar-empty.png"
read -r gr gg gb < <(centre_mean tests/results/ma3-altar-gold.png) || no "SETUP decode ma3-altar-gold.png"
echo "  altar box RGB: empty ${er:-?} ${eg:-?} ${eb:-?}; gold block ${gr:-?} ${gg:-?} ${gb:-?}"
between "3K1 a gold block in the altar floats above it: R rises by more than 40" "$(( ${gr:-0} - ${er:-0} ))" 41 255
between "3K1 a gold block in the altar floats above it: G rises by more than 40" "$(( ${gg:-0} - ${eg:-0} ))" 41 255

echo "== render: ghost pedestals (the box at G's offset (3,0,0) = 59 12, seen from the east)"
cmd "setblock 56 $Y 12 minecraft:air"; w 5
camera 63.5 12.5 59.5 "$Y.5" 12.5
scene_shot ma3-ghost-none.png
put "$ALTAR" 56 12; w 10
scene_shot ma3-ghost-ghost.png
put "$PED" 59 12; w 10
scene_shot ma3-ghost-real.png
cmd "setblock 59 $Y 12 minecraft:air"; w 5
GHOST_BG=
if read -r nr ng nb < <(centre_mean tests/results/ma3-ghost-none.png) \
  && read -r hr hg hb < <(centre_mean tests/results/ma3-ghost-ghost.png) \
  && read -r rr rg rb < <(centre_mean tests/results/ma3-ghost-real.png); then
  GHOST_BG=$(lum "$nr" "$ng" "$nb"); lg=$(lum "$hr" "$hg" "$hb"); lr=$(lum "$rr" "$rg" "$rb")
  echo "  box luminance: no altar $GHOST_BG, altar alone (ghost) $lg, real pedestal $lr"
  between "3K2 control: a real pedestal at the offset changes the box by more than 25" "$(absdiff "$lr" "$GHOST_BG")" 26 255
  if inject SELFTEST; then lo=0; hi=25; else lo=26; hi=255; fi # S11
  between "3K2 an altar alone draws a ghost at the empty offset (box changes by more than 25)" "$(absdiff "$lg" "$GHOST_BG")" "$lo" "$hi"
  # At vertex alpha 0.5 the ghost sits between the background and the real pedestal (§2.6), so it cannot also equal the real shot.
  between "3K2 the ghost is translucent: (ghost - none) / (real - none) is 20..80 percent" \
    "$(awk -v g="$lg" -v n="$GHOST_BG" -v r="$lr" 'BEGIN{if (r == n) print "NaN"; else printf "%d", 100 * (g - n) / (r - n)}')" 20 80
else
  no "3K2 the ghost screenshots decode" "tests/png_probe.py mean failed"
fi
mode creative

if [ "$PROBE_OK" = yes ]; then
  echo "== persist: ring P at 0 200, off the forceloaded platform, unloaded mid-craft before the save"
  hover 0.5 $((Y + 1)) 204.5
  cmd "fill -6 $FLOOR 194 6 $FLOOR 206 $DIRT"
  cmd "fill -6 $Y 194 6 $((Y + 4)) 206 minecraft:air"
  stand 0 202
  ring_build 0 200
  ring_load 0 200 "$SEEDBASE" "${SEED_RING[@]}"
  # The latch keeps the craft running after the redstone goes, until the chunk stops ticking: read, then leave at once.
  power 0 200 on; w 40; power 0 200 off
  P0=$(nbt 0 200 progress)
  mode spectator
  hover 0.5 $((Y + 10)) 640.5
  between "3X7 mid-craft when the ring was left: progress 40..60" "$P0" 40 60
  w 100
  need "ring P's chunk unloaded before the save" "$(test_count "loaded 0 $Y 200")" 0
fi
set_slot 60 30 0 minecraft:gold_block
save_and_relaunch
mode creative

if [ "$PROBE_OK" = yes ]; then
  stand 0 202
  p=$(nbt 0 200 progress); a=$(nbt 0 200 active); inp=$(slot 0 200 0); ring=$(ring_items 0 200)
  echo "  ring P after the relaunch: progress $p, active $a, input $inp"
  if inject SELFTEST; then lo=0; hi=0; else lo=${P0:-40}; hi=99; fi # S8
  between "3X7 progress survives the save and relaunch (at least the $P0 it was left at)" "$p" "$lo" "$hi"
  same "3X7 the latch survives (active 1, no redstone)" "$a" 1
  same "3X7 the altar input survives" "$inp" "$SEEDBASE x1"
  same "3X7 the pedestal items survive" "$ring" "${SEED_RING[*]}"
  w 70
  same "3X7 the resumed craft completes" "$(crafted 0 200)" "minecraft:diamond x1"
fi

echo "== render after the relaunch (3K6)"
camera 62.5 30.5 60.5 $((Y + 1)).2 30.5
scene_shot ma3-pedestal-gold-relog.png
read -r er eg eb < <(centre_mean tests/results/ma3-pedestal-empty.png)
if read -r gr gg gb < <(centre_mean tests/results/ma3-pedestal-gold-relog.png); then
  echo "  pedestal box RGB after the relaunch: $gr $gg $gb"
  between "3K6 the pedestal's gold block renders after a relog (R rises by more than 40)" "$(( gr - ${er:-0} ))" 41 255
else
  no "3K6 ma3-pedestal-gold-relog.png decodes"
fi
camera 63.5 12.5 59.5 "$Y.5" 12.5
scene_shot ma3-ghost-relog.png
if [ -n "$GHOST_BG" ] && read -r hr hg hb < <(centre_mean tests/results/ma3-ghost-relog.png); then
  between "3K6 the ghost renders after a relog (box changes by more than 25)" "$(absdiff "$(lum "$hr" "$hg" "$hb")" "$GHOST_BG")" 26 255
else
  no "3K6 the ghost shots decode" "no background box from phase 1 or the relog shot did not decode"
fi
mode creative
stand 30 34

echo "== creative tab and the altar tooltip"
cmd "clear @s"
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
tip=none
if [ -n "$tab_list" ] && read -r sx sy bx by < <(ui_slot_of "$ALTAR"); then
  c drag-at "$bx" "$by" "$sx" "$sy" >/dev/null; w 10
  tip=$( { c ui; c narration; } | grep -o "$TOOLTIP" | head -1)
fi
c close >/dev/null; w 5
same "3N1 control: the Building Blocks tab (first item minecraft:oak_log) is found" "$building" yes
if inject SELFTEST; then want=absent; else want=found; fi # S12
same "3N1 a creative tab lists this mod's items" "$(if [ -n "$tab_list" ]; then echo found; else echo absent; fi)" "$want"
want_list=$(printf '%s ' "${TAB_ORDER[@]/#/$MA:}")
got_list=$(printf '%s\n' "$tab_list" | tr ' ' '\n' | grep -v '^-$' | tr '\n' ' ')
same "3N1 the tab lists the 38 ids in the 9.0.12 order" "${got_list% }" "${want_list% }"
if [ "$tip" = "$TOOLTIP" ]; then
  ok "3I3 the hovered altar in the creative tab shows \"$TOOLTIP\""
else
  skip "3I3 the hovered altar shows \"$TOOLTIP\"" "no tooltip readout: neither ui nor narration carries the hovered slot's tooltip"
fi

echo "== English names"
for pair in "infusion_altar:Infusion Altar" "infusion_pedestal:Infusion Pedestal" "wand:Wand" "prosperity_seed_base:Prosperity Seed Base"; do
  check "3A2 give $MA:${pair%%:*} names it \"${pair#*:}\"" "$(say "give @s $MA:${pair%%:*}")" "${pair#*:}"
done
check "3A2 control: give minecraft:stick names it \"Stick\"" "$(say "give @s minecraft:stick")" "Stick"
check "3A2 the tooltip key reads \"$TOOLTIP\"" "$(say 'tellraw @s {"translate":"tooltip.mysticalagriculture.activate_with_redstone"}')" "$TOOLTIP"
cmd "clear @s"

shutdown
echo "== assets (game log scan after quit, both launches)"
# Pin messages: sunrise-client-render/src/model_library.rs:154, sprites.rs:566, models/catalog.rs:434; start line: cargo-sunrise-mod/src/dev.rs:803.
logs=("$GAMELOG")
[ -f "$GAME_DIR/logs/latest.log" ] && logs+=("$GAME_DIR/logs/latest.log")
started=$(cat "${logs[@]}" | grep -c -E "^Starting .* with $MOD_ID\$")
between "3A1 control: the game log names the mod as started" "$started" 1 99
missing=$(cat "${logs[@]}" | grep -E "Sunrise: (missing model|using the missing texture for|blockstate definition) .*$MOD_ID")
[ -z "$missing" ] || printf '%s\n' "$missing" | head -5 | sed 's/^/  /'
same "3A1 no missing model, texture or blockstate line names the mod" "$(printf '%s' "$missing" | grep -c .)" 0

ingame_finish
