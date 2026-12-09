#!/bin/bash
# Page screenshot page/inferium-crop.png: a patch of ripe and growing Inferium crops on watered farmland, in daylight, HUD hidden, offscreen 1600x900.
#   tests/page-shot.sh [OUT.png]
export SUITE=page-shot
# shellcheck source=tests/lib/ingame-common.sh disable=SC1091
source "$(dirname "$0")/lib/ingame-common.sh"
ingame_init "## MA-1:"
OUT=${1:-page/inferium-crop.png}

CROP=mysticalagriculture:inferium_crop
set_b(){ c setblock "$1" "$2" "$3" "$4" >/dev/null; } # X Y Z STATE
printf "tutorialStep:none\n" > "$GAME_DIR/options.txt"
launch fresh
cmd "gamerule random_tick_speed 0"; cmd "gamerule spawn_mobs false"; cmd "gamemode creative"
c options-set lang en_us >/dev/null; c options-set chatVisibility 2 >/dev/null; c options-set tutorialStep none >/dev/null
ingame_platform -10 -10 26 26 8 14
cmd "time set 6000"
cmd "fill -10 $((Y - 1)) -10 26 $((Y - 1)) 26 minecraft:grass_block"
# Patch x 0..14, z 0..6: farmland, a water channel along z 3, ripe crops with young ones among them.
cmd "fill 0 $((Y - 1)) 0 14 $((Y - 1)) 6 minecraft:farmland[moisture=7]"
cmd "fill 0 $((Y - 1)) 3 14 $((Y - 1)) 3 minecraft:water"
for x in $(seq 0 14); do
  for z in 0 1 2 4 5 6; do
    age=7
    case $(( (x * 5 + z * 3) % 7 )) in 0) age=3 ;; 1) age=5 ;; 2) age=1 ;; esac
    set_b "$x" "$Y" "$z" "${CROP}[age=$age]"
  done
done
cmd "fill -1 $Y -1 15 $Y -1 minecraft:oak_fence"
cmd "fill -1 $Y 0 -1 $Y 7 minecraft:oak_fence"; cmd "fill 15 $Y 0 15 $Y 7 minecraft:oak_fence"
for p in "-3 -3" "18 -2" "-4 9" "19 9" "6 11" "10 12" "-2 -4" "16 11"; do read -r px pz <<<"$p"; set_b "$px" "$Y" "$pz" minecraft:dandelion; done
for p in "-3 2" "17 4" "3 10" "12 10" "-5 5" "20 1"; do read -r px pz <<<"$p"; set_b "$px" "$Y" "$pz" minecraft:poppy; done
for p in "-2 8" "17 -3" "5 -4" "9 -4" "-4 -1" "19 6" "13 10" "1 11"; do read -r px pz <<<"$p"; set_b "$px" "$Y" "$pz" minecraft:short_grass; done
w 20
cmd "fill 6 $Y 11 8 $((Y + 2)) 13 minecraft:stone"; c tp 7.5 $((Y + 3)) 11.5 >/dev/null; w 20
c look 180 36 >/dev/null; w 20
c key f1 tap >/dev/null; w 10
cmd "kill @e[type=minecraft:item]"; w 40
mkdir -p "$(dirname "$OUT")"
c screenshot "$PWD/$OUT" >/dev/null && echo "wrote $OUT"
cmd "gamemode creative"
# shellcheck disable=SC2034
FINISHED=1
shutdown
exit 0
