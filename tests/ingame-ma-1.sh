#!/bin/bash
# MA-1 in game (docs/slices/ma-1.md §6): SELFTEST=1 flips six assertions (S1-S6, S1 the ripe-crop essence) and NEGATIVE=1 (N1) expects essence from a young crop, so both must exit 1; DROPS_SELFTEST has no injection point here and exits 3.

# shellcheck source=tests/lib/ingame-common.sh disable=SC1091
source "$(dirname "$0")/lib/ingame-common.sh"

CROP=mysticalagriculture:inferium_crop
SEEDS=mysticalagriculture:inferium_seeds
ESS=mysticalagriculture:inferium_essence
INGOT=mysticalagriculture:inferium_ingot
PROS=mysticalagriculture:prosperity_ingot
WHEAT=minecraft:wheat
FARM=$((Y - 1))
RING=(100 101 102 103 105 106 107 108)

# ---- Suite helpers.
mode(){ cmd "gamemode $1 @s"; w 2; }
clear_items(){ cmd "kill @e[type=minecraft:item]"; w 5; }
stand(){ c tp "$1.5" "$Y" "$(($2 + 2)).5" >/dev/null; w 3; } # X Z: the player two blocks south of X Z
set_at(){ c setblock "$1" "$2" "$3" "$4" >/dev/null; w 2; } # X Y Z STATE
plant(){ # STATE X Z: farmland under X Y Z and STATE on it; a FAIL SETUP when it does not read back
  local got
  set_at "$2" $FARM "$3" minecraft:farmland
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
near(){ # LABEL GOT WANT TOL
  if awk -v g="$2" -v w="$3" -v t="$4" 'BEGIN{exit !(g ~ /^-?[0-9]+(\.[0-9]+)?$/ && g - w <= t && w - g <= t)}'; then
    ok "$1 (=$2, want $3±$4)"
  else
    no "$1" "got [$2], want $3±$4"
  fi
}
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
outline(){ # X Z: the outline height read from the top face, aimed from one block south so the ray is steep enough to land on a 2-px top
  c tp "$1.5" "$Y" "$(($2 + 1)).5" >/dev/null; w 3
  c look-at block "$1" "$Y" "$2" up >/dev/null; w 2; target "$1" "$Y" "$2"
}
aim_low(){ # X Z: the crosshair on the low point the meal must hit (X+.5 Y+.1 Z+.5); a FAIL SETUP and false when it is not on X Y Z
  local t
  stand "$1" "$2"; c look-at "$1.5" "$Y.1" "$2.5" >/dev/null; w 2
  t=$(target "$1" "$Y" "$2")
  case $t in off*) no "SETUP the crosshair is not on $1 $Y $2" "$t"; return 1 ;; esac
}
player_rest(){ # `yes|no Y`: whether the player is on the ground, and its feet height
  c state | python3 -c "$PY_FIND"'
g = find(d, "on_ground")
p = find(d, "position")
print(("yes" if g and g["on_ground"] else "no"), ("%.4f" % vec(p["position"])[1]) if p else "none")' 2>/dev/null
}
BRK='' INV0='' INV1='' GROUND=''
brk(){ # X Z: break as the player, then let the drops settle (the reply's `drops` misses an item spawned 3+ ticks after the break)
  stand "$1" "$2"
  INV0=$(c inventory)
  BRK=$(c break "$1" "$Y" "$2" 2>&1); w 20
  INV1=$(c inventory); GROUND=$(c entities 6 item)
  echo "  break $1 $Y $2: $(printf '%s' "$BRK" | head -c 300)"
}
broke(){ # ITEM|NAMESPACE: how many of ITEM (or of every item in NAMESPACE:) the last `brk` left on the ground or put in the inventory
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

# ---- Crafting, ported from the cases of tools/craft_check.py: grid 100-108 at a crafting table, result 200.
CX=24 CZ=24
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
craft_take(){ c click-slot 200 >/dev/null; w 5; c click-slot 9 >/dev/null; w 3; c close >/dev/null; w 5; } # the result into slot 9, then close (any grid leftover returns to the inventory)

ingame_init "## Slice 1:"
launch fresh
ingame_platform -2 -2 40 40 20 44
rule random_tick_speed 0
rule block_drops true

echo "== registry, outline and collision"
mode creative
for n in 0 1 2 3 4 5 6 7; do
  set_at 0 $FARM 0 minecraft:farmland
  set_at 0 "$Y" 0 "${CROP}[age=$n]"
  same "1C1 ${CROP}[age=$n] reads back" "$(block_state 0 "$Y" 0)" "${CROP}[age=$n]"
done
set_at 0 "$Y" 0 minecraft:air
try setblock 0 "$Y" 0 "${CROP}[age=8]"; w 2
refusal "1C1 age=8 is refused and the block stays air" "$(is_air 0 "$Y" 0)"
for n in 0 7; do
  set_at 0 "$Y" 0 "${CROP}[age=$n]"
  near "1C1 the crop's outline at age $n is 4 px" "$(outline 0 0)" 0.25 0.001
done
set_at 0 "$Y" 0 "${WHEAT}[age=7]"
near "1C1 control: the wheat outline at age 7 is 16 px" "$(outline 0 0)" 1.0 0.001
set_at 0 "$Y" 0 "${WHEAT}[age=0]"
near "1C1 control: the wheat outline at age 0 is 2 px" "$(outline 0 0)" 0.125 0.001
set_at 0 "$Y" 0 minecraft:air

plant "${CROP}[age=7]" 12 0
mode survival
c tp 12.5 "$Y.3" 0.5 >/dev/null; w 40 # above the 4-px outline; a fall under 0.5 cannot trample the farmland
read -r grounded feet <<< "$(player_rest)"
echo "  dropped onto the ripe crop: on_ground=$grounded feet=$feet"
same "1C1 the player falls through the crop onto the farmland" "$grounded" yes
near "1C1 the player's feet rest on the farmland top" "$feet" "$FARM.9375" 0.001
check "1C1 the farmland under the crop is still farmland" "$(block_state 12 $FARM 0)" '^minecraft:farmland'
same "1C1 the crop still stands after the player fell through it" "$(block_state 12 "$Y" 0)" "${CROP}[age=7]"
mode creative

echo "== unknown ids"
cmd "clear @s"
try setblock 24 "$Y" 0 mysticalagriculture:not_a_block; w 2
refusal "1C1 setblock of an unknown mysticalagriculture block is refused" "$(is_air 24 "$Y" 0)"
try give mysticalagriculture:not_an_item; w 2
refusal "1I1 give of an unknown mysticalagriculture item is refused" "$(yes_if [ "$(inv_count mysticalagriculture:not_an_item)" = 0 ])"
try give "$CROP"; w 2
refusal "1C1 give of the crop is refused (the crop has no item)" "$(yes_if [ "$(inv_count "$CROP")" = 0 ])"

echo "== items"
cmd "clear @s"
c give "$ESS" 5 >/dev/null; c give "$INGOT" 5 >/dev/null; c give "$PROS" 5 >/dev/null; w 3
same "1I1 give inferium_essence 5" "$(inv_count "$ESS")" 5
same "1I2 give inferium_ingot 5" "$(inv_count "$INGOT")" 5
same "1I3 give prosperity_ingot 5" "$(inv_count "$PROS")" 5

echo "== planting"
cmd "clear @s"
c give "$SEEDS" 5 >/dev/null; c give minecraft:stick 1 >/dev/null; w 3
same "1C2 give inferium_seeds 5" "$(inv_count "$SEEDS")" 5
set_at 36 $FARM 0 minecraft:farmland
set_at 38 $FARM 0 minecraft:farmland
c tp 38.5 "$Y" 3.5 >/dev/null; w 3
c place 36 "$Y" 0 --item "$SEEDS" >/dev/null 2>&1; w 3
same "1C2 seeds on farmland plant the crop at age 0" "$(block_state 36 "$Y" 0)" "${CROP}[age=0]"
c place 38 "$Y" 0 --item minecraft:stick >/dev/null 2>&1; w 3
if inject SELFTEST; then want="^$CROP"; else want='^minecraft:air'; fi # S6
check "1C2 control: a stick on farmland places nothing" "$(block_state 38 "$Y" 0)" "$want"
c place 40 "$Y" 0 --item "$SEEDS" >/dev/null 2>&1; w 3
same "1C2 control: seeds over plain dirt place nothing" "$(is_air 40 "$Y" 0)" yes

echo "== growth (water at 0 $FARM 12)"
set_at 0 $((FARM - 1)) 12 minecraft:stone
set_at 0 $FARM 12 minecraft:water
plant "${CROP}[age=0]" 1 12
plant "${CROP}[age=3]" 2 12
plant "${WHEAT}[age=0]" 3 12
stand 2 13
long_wait 300
if inject SELFTEST; then want=1; else want=0; fi # S4
same "1G1 random_tick_speed 0 holds the age-0 crop for 300 ticks" "$(age_of "$CROP" 1 12)" "$want"
same "1G1 random_tick_speed 0 holds the age-3 crop for 300 ticks" "$(age_of "$CROP" 2 12)" 3
rule random_tick_speed 400
t=0
while [ "$t" -lt 400 ]; do
  w 20; t=$((t + 20))
  a=$(age_of "$CROP" 1 12); b=$(age_of "$CROP" 2 12); wh=$(age_of "$WHEAT" 3 12)
  if isnum "$a" && isnum "$b" && isnum "$wh" && [ "$a" -gt 0 ] && [ "$b" -gt 3 ] && [ "$wh" -gt 0 ]; then break; fi
done
echo "  after $t ticks at speed 400: ages $(age_of "$CROP" 1 12) and $(age_of "$CROP" 2 12), wheat $(age_of "$WHEAT" 3 12)"
between "1G1 the age-0 crop grows under random ticks" "$(age_of "$CROP" 1 12)" 1 7
between "1G1 the age-3 crop grows under random ticks" "$(age_of "$CROP" 2 12)" 4 7
between "1G1 control: wheat in the same plot grows under the same ticks" "$(age_of "$WHEAT" 3 12)" 1 7
t=0
while [ "$t" -lt 1600 ]; do
  a=$(age_of "$CROP" 1 12); b=$(age_of "$CROP" 2 12)
  if [ "$a" = 7 ] && [ "$b" = 7 ]; then break; fi
  w 40; t=$((t + 40))
done
long_wait 200
same "1G1 the first crop reaches age 7 and stays there" "$(age_of "$CROP" 1 12)" 7
same "1G1 the second crop reaches age 7 and stays there" "$(age_of "$CROP" 2 12)" 7
rule random_tick_speed 0

echo "== bone meal (survival)"
plant "${CROP}[age=0]" 12 12
plant "${CROP}[age=7]" 14 12
plant "${WHEAT}[age=0]" 16 12
mode survival
cmd "clear @s"; hand minecraft:bone_meal 8
if aim_low 12 12; then
  c use-item >/dev/null; w 5
  if inject SELFTEST; then want=1; else want=0; fi # S3
  same "1G2 bone meal leaves the young crop at age 0" "$(age_of "$CROP" 12 12)" "$want"
  same "1G2 the meal is spent on the young crop (8 -> 7)" "$(inv_count minecraft:bone_meal)" 7
fi
cmd "clear @s"; hand minecraft:bone_meal 8
if aim_low 14 12; then
  c use-item >/dev/null; w 5
  same "1G2 bone meal leaves the ripe crop at age 7" "$(age_of "$CROP" 14 12)" 7
  same "1G2 the ripe crop takes no meal (stays 8)" "$(inv_count minecraft:bone_meal)" 8
fi
cmd "clear @s"; hand minecraft:bone_meal 8
if aim_low 16 12; then
  c use-item >/dev/null; w 5
  between "1G2 control: bone meal grows wheat" "$(age_of "$WHEAT" 16 12)" 1 7
  same "1G2 control: the meal is spent on wheat (8 -> 7)" "$(inv_count minecraft:bone_meal)" 7
fi
cmd "clear @s"
mode creative

echo "== harvest by hand (survival)"
clear_items
plant "${CROP}[age=7]" 24 12
plant "${CROP}[age=0]" 26 12
plant "${WHEAT}[age=7]" 28 12
mode survival
brk 24 12
if inject SELFTEST; then want=0; else want=1; fi # S1
same "1D2 the ripe crop drops 1 essence" "$(broke "$ESS")" "$want"
same "1D2 the ripe crop drops 1 seed" "$(broke "$SEEDS")" 1
clear_items
brk 26 12
if inject NEGATIVE; then want=1; else want=0; fi # N1
same "1D2 the young crop drops no essence" "$(broke "$ESS")" "$want"
same "1D2 the young crop drops 1 seed" "$(broke "$SEEDS")" 1
clear_items
brk 28 12
between "1D2 control: ripe wheat drops wheat" "$(broke "$WHEAT")" 1 64
same "1D2 control: ripe wheat drops no mysticalagriculture item" "$(broke mysticalagriculture:)" 0
clear_items

echo "== gamerule block_drops false (survival)"
plant "${CROP}[age=7]" 36 12
same "1D2 gamerule block_drops false is accepted" "$(success_of gamerule block_drops false)" true
brk 36 12
same "1D2 control: with block_drops off the ripe crop drops no essence" "$(broke "$ESS")" 0
same "1D2 control: with block_drops off the ripe crop drops no seed" "$(broke "$SEEDS")" 0
rule block_drops true
mode creative
clear_items

echo "== the carried loot table (/loot spawn ... mine ...)"
plant "${CROP}[age=7]" 0 24
stand 0 25
same "1D1 loot spawn mine of the ripe crop runs" "$(success_of loot spawn 0 $((Y + 1)) 24 mine 0 "$Y" 24)" true
w 10
if inject SELFTEST; then want=0; else want=1; fi # S2
same "1D1 the table gives the ripe crop 1 essence" "$(dropped "$ESS" 6)" "$want"
same "1D1 the table gives the ripe crop 1 seed" "$(dropped "$SEEDS" 6)" 1
clear_items
set_at 0 "$Y" 24 "${CROP}[age=0]"
same "1D1 loot spawn mine of the young crop runs" "$(success_of loot spawn 0 $((Y + 1)) 24 mine 0 "$Y" 24)" true
w 10
same "1D1 the table gives the young crop no essence" "$(dropped "$ESS" 6)" 0
same "1D1 the table gives the young crop 1 seed" "$(dropped "$SEEDS" 6)" 1
clear_items

echo "== harvest by a piston (level side)"
plant "${CROP}[age=7]" 14 24
set_at 13 "$Y" 24 "minecraft:piston[facing=east]"
stand 13 26
set_at 12 "$Y" 24 minecraft:redstone_block
w 10
nocheck "1D2 the piston removed the ripe crop" "$(block_state 14 "$Y" 24)" "$CROP"
same "1D2 the piston-broken ripe crop drops 1 essence" "$(dropped "$ESS" 6)" 1
same "1D2 the piston-broken ripe crop drops 1 seed" "$(dropped "$SEEDS" 6)" 1
clear_items

echo "== harvest by an explosion"
cmd "fill 33 $((FARM - 1)) 33 39 $((FARM - 1)) 39 minecraft:bedrock" # the platform is one block thick over open air: keep blast-scattered drops in range
plant "${CROP}[age=7]" 36 36
c tp 36.5 "$Y" 28.5 >/dev/null; w 3
clear_items
cmd "summon minecraft:tnt 36.5 $((Y + 1)) 36.5 {fuse:0}"
w 20
echo "  after the blast, items within 10: $(c entities 10 item | head -c 300)"
nocheck "1D2 the explosion removed the ripe crop" "$(block_state 36 "$Y" 36)" "$CROP"
same "1D2 the exploded ripe crop drops 1 essence (once)" "$(dropped "$ESS" 10)" 1
same "1D2 the exploded ripe crop drops 1 seed (once)" "$(dropped "$SEEDS" 10)" 1
clear_items

echo "== recipes"
craft_open "$ESS" 8 minecraft:wheat_seeds 1
grid "$ESS" "${RING[@]}"; grid minecraft:wheat_seeds 104
same "1R1 8 essence round 1 wheat seed make inferium_seeds" "$(slot_item 200)" "$SEEDS x1"
craft_take
same "1R1 the crafted seed reaches the inventory" "$(inv_count "$SEEDS")" 1
same "1R1 the 8 essence are consumed" "$(inv_count "$ESS")" 0
same "1R1 the wheat seed is consumed" "$(inv_count minecraft:wheat_seeds)" 0
craft_open "$ESS" 8 minecraft:stick 1
grid "$ESS" "${RING[@]}"; grid minecraft:stick 104
if inject SELFTEST; then want="$SEEDS x1"; else want=empty; fi # S5
same "1R1 control: a stick in the centre makes nothing" "$(slot_item 200)" "$want"
craft_open "$PROS" 1 "$ESS" 2
grid "$PROS" 100; grid "$ESS" 101 102
same "1R2 1 prosperity ingot + 2 essence make inferium_ingot" "$(slot_item 200)" "$INGOT x1"
craft_take
same "1R2 the crafted ingot reaches the inventory" "$(inv_count "$INGOT")" 1
same "1R2 the prosperity ingot is consumed" "$(inv_count "$PROS")" 0
same "1R2 the 2 essence are consumed" "$(inv_count "$ESS")" 0
craft_open "$PROS" 1 minecraft:wheat_seeds 2
grid "$PROS" 100; grid minecraft:wheat_seeds 101 102
same "1R2 control: prosperity ingot + 2 wheat seeds make nothing" "$(slot_item 200)" empty
c close >/dev/null 2>&1; w 5

echo "== English names"
cmd "clear @s"
for pair in "$ESS:Inferium Essence" "$SEEDS:Inferium Seeds" "$INGOT:Inferium Ingot" "$PROS:Prosperity Ingot" "minecraft:stick:Stick"; do
  id=${pair%:*}; name=${pair##*:}
  label="1A2 give $id names it \"$name\""
  [ "$id" = minecraft:stick ] && label="1A2 control: give $id names it \"$name\""
  check "$label" "$(say "give @s $id")" "$name"
done
cmd "clear @s"

shutdown
echo "== assets (game log scan after quit)"
# Pin messages: sunrise-client-render/src/model_library.rs:154, sprites.rs:566, models/catalog.rs:434; start line: cargo-sunrise-mod/src/dev.rs:803.
logs=("$GAMELOG")
[ -f "$GAME_DIR/logs/latest.log" ] && logs+=("$GAME_DIR/logs/latest.log")
started=$(cat "${logs[@]}" | grep -c -E "^Starting .* with $MOD_ID\$")
between "1A1 control: the game log names the mod as started" "$started" 1 99
missing=$(cat "${logs[@]}" | grep -E "Sunrise: (missing model|using the missing texture for|blockstate definition) .*$MOD_ID")
[ -z "$missing" ] || printf '%s\n' "$missing" | head -5 | sed 's/^/  /'
same "1A1 no missing model, texture or blockstate line names the mod" "$(printf '%s' "$missing" | grep -c .)" 0

ingame_finish
