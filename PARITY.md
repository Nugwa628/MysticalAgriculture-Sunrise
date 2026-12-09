# Parity audit: Mystical Agriculture

**Parity: 62%** (116 of 188 rows are Same). Slice 1 rests on the MA-1 in-game run, Slice 2 on the MA-2 run, Slice 3 on the MA-3 run and Slice 4 on the MA-4 run; every other row is still Missing, Untested or Engine-blocked. Rows are filled in, split per crop, item and recipe from the 9.0.12 registry, and re-counted as each slice lands.

Same 116 · Differs 1 · Missing 66 · Untested 4 · Engine-blocked 1

Original: Mystical Agriculture 9.0.12 (Minecraft 26.1.2, MIT, [BlakeBr0/MysticalAgriculture](https://github.com/BlakeBr0/MysticalAgriculture)). Port: Sunrise Dev 814d486, `sunrise-mod.toml` 0.1.0-alpha.1. The parity baseline is 9.0.12 and only 9.0.12.

Status is one of Same / Differs / Missing / Untested / Engine-blocked. Parity = Same ÷ all rows; Untested counts
against it.

- **Same**: an in-game check (named build, commit, log and line) or, for pure logic, a unit test (named) shows it behaves as the original does. A row that rests only on a screenshot is Same only where a pass criterion was written before the capture and the screenshot meets it. A row whose code changed after the cited run is Untested until a run covers the change.
- **Differs**: a deliberate deviation from the original, with the reason.
- **Engine-blocked**: the pinned engine lacks something the original needs. The row names the engine gap and the workaround.
- **Untested**: code or data exists, but no check has run (or none on the audited code).
- **Missing**: no code exists. A row that cannot be ported (a compatibility with a mod Sunrise does not have) is Missing and says `not portable` with the reason.

## Evidence

- Build: Sunrise Dev `814d486` (the pin in `sunrise-mod.toml`). `tools/parity_counts.py --check` keeps the header and the table in step.
- In game: `tests/ingame-ma-1.sh` (Slice 1), one offscreen singleplayer client on the shared harness `tests/lib/ingame-common.sh`. Evidence log `tests/results/ingame-ma-1-9ab5fea.log`: exit 0, every Slice 1 `ROW` line `ok`. Its fail-capable modes ran on the same commit: `tests/results/ingame-ma-1-9ab5fea-selftest.log` (`SELFTEST=1`, exit 1, `INJECT SELFTEST=1 armed=6 failed=6`, `RESULT pass=72 fail=6 skip=0`) and `tests/results/ingame-ma-1-9ab5fea-negative.log` (`NEGATIVE=1`, exit 1, `INJECT NEGATIVE=1 armed=1 failed=1`, `RESULT pass=77 fail=1 skip=0`).
- In game: `tests/ingame-ma-2.sh` (Slice 2), phase A on test terrain and phase B on seeded vanilla terrain (seed 1). Evidence log `tests/results/ingame-ma-2-b7571d0.log`: exit 0, `RESULT pass=452 fail=0 skip=1`, every Slice 2 `ROW` line `ok` except 2G3 (`skipped`, Engine-blocked). Its fail-capable modes ran on the same commit: `tests/results/ingame-ma-2-b7571d0-selftest.log` (`SELFTEST=1`, exit 1, `INJECT SELFTEST=1 armed=12 failed=12` at L656, `RESULT pass=440 fail=12 skip=1`; the twelve injected FAILs at L179, 188, 205, 314, 414, 429, 524, 537, 547, 562, 579, 594) and `tests/results/ingame-ma-2-b7571d0-negative.log` (`NEGATIVE=1`, exit 1, `INJECT NEGATIVE=1 armed=1 failed=1` at L656, `RESULT pass=451 fail=1 skip=1`; the injected FAIL at L194).
- In game: `tests/ingame-ma-3.sh` (Slice 3), test terrain with the inline `ma3probe` world pack, one save and relaunch. Evidence log `tests/results/ingame-ma-3-f8df7e5.log`: exit 0, `RESULT pass=126 fail=0 skip=4` at L220; every Slice 3 `ROW` line (L190-219) `ok` except 3I3, 3K4 and 3K5 (`skipped`: no tooltip, particle or sound readout in `sunrise-ctl` at the pin). Its fail-capable modes ran on the same commit: `tests/results/ingame-ma-3-f8df7e5-selftest.log` (`SELFTEST=1`, exit 1, `INJECT SELFTEST=1 armed=12 failed=12` at L220, `RESULT pass=114 fail=12 skip=4`; the twelve injected FAILs at L31, 47, 50, 59, 90, 94, 111, 122, 125, 156, 162, 176) and `tests/results/ingame-ma-3-f8df7e5-negative.log` (`NEGATIVE=1`, exit 1, `INJECT NEGATIVE=1 armed=1 failed=1` at L220, `RESULT pass=125 fail=1 skip=4`; the injected FAIL at L102). Screenshots from the evidence run: `tests/results/ma3-*.png`.
- In game: `tests/ingame-ma-4.sh` (Slice 4), test terrain. Evidence log `tests/results/ingame-ma-4-a6e190b.log`: exit 0, `RESULT pass=313 fail=0 skip=0` at L407; every Slice 4 `ROW` line (L380-406) `ok`. Its fail-capable modes ran on the same commit: `tests/results/ingame-ma-4-a6e190b-selftest.log` (`SELFTEST=1`, exit 1, `INJECT SELFTEST=1 armed=12 failed=12` at L407, `RESULT pass=301 fail=12 skip=0`; the twelve injected FAILs at L52, 166, 175, 180, 209, 214, 216, 240, 278, 344, 370, 373) and `tests/results/ingame-ma-4-a6e190b-negative.log` (`NEGATIVE=1`, exit 1, `INJECT NEGATIVE=1 armed=1 failed=1` at L407, `RESULT pass=312 fail=1 skip=0`; the injected FAIL at L202). Screenshots from the evidence run: `tests/results/ma4-*.png`.
- Horizon-era evidence (`docs/horizon/notes.md`, `VALIDATION.md`) ran on the retired Horizon engine against the 8.0.29 jar. It is history, not Sunrise evidence, and no row rests on it.
- Engine rows rest on the engine audit of Sunrise `814d486` (`docs/engine-checks.md` in the coordination repository), whose family numbers the notes quote.
- Unit tests: the nine rules tests in `src/runtime.rs` run with `cargo test`; they cover the drop and growth logic only and do not make a hook row Same.
- Multiplayer rows are checked on a dedicated test server with two clients.
- Run `python3 tools/parity_counts.py` for the figures below.

## Slice 1: Horizon parity

The inferium crop and essence loop the Horizon port carried, wired to Sunrise in MA-1 (`docs/slices/ma-1.md` in the coordination repository). Every row cites `tests/results/ingame-ma-1-9ab5fea.log` (Sunrise Dev 814d486, commit `9ab5fea`, `tests/ingame-ma-1.sh` offscreen singleplayer, `RESULT pass=78 fail=0 skip=0` at line 116).

| ID | Area | Feature | Status | Notes |
|---|---|---|---|---|
| 1C1 | Crops | Inferium Crop block (ages 0-7, flower outline, empty collision) | Same | `ROW 1C1 ok pass=19` (line 103): ages 0-7 read back and `age=8` is refused (lines 4-12); 4-px outline at ages 0 and 7 against wheat's 16 px and 2 px (lines 13-16); the player falls through the ripe crop onto the farmland top, 99.9375, with farmland and crop intact (lines 18-21); unknown ids and `give` of the crop are refused (lines 23, 25). |
| 1C2 | Crops | Inferium Seeds place the crop at age 0 | Same | `ROW 1C2 ok pass=4` (line 104): seeds on farmland plant `inferium_crop[age=0]`; a stick on farmland and seeds over plain dirt place nothing (lines 31-34). |
| 1I1 | Items | Inferium Essence | Same | `ROW 1I1 ok pass=2` (line 105): `give` 5 counts 5 (line 27); an unknown `mysticalagriculture:` item is refused (line 24). |
| 1I2 | Items | Inferium Ingot | Same | `ROW 1I2 ok pass=1` (line 106): `give` 5 counts 5 (line 28). |
| 1I3 | Items | Prosperity Ingot (carried as a recipe input only) | Same | `ROW 1I3 ok pass=1` (line 107): `give` 5 counts 5 (line 29). Prosperity Shard and the rest of the prosperity chain are Slice 2. |
| 1R1 | Recipes | Inferium Seeds recipe | Same | `ROW 1R1 ok pass=5` (line 108): 8 essence round 1 wheat seed craft 1 seed, all inputs consumed (lines 83-86); a stick in the centre makes nothing (line 87). |
| 1R2 | Recipes | Inferium Ingot recipe | Same | `ROW 1R2 ok pass=5` (line 109): 1 prosperity ingot + 2 essence craft 1 ingot, all inputs consumed (lines 88-91); 2 wheat seeds in place of the essence make nothing (line 92). |
| 1D1 | Drops | Carried crop loot table in the 26.3 dialect | Same | `ROW 1D1 ok pass=6` (line 110): `/loot spawn … mine …` rolls the carried table: age 7 gives 1 essence + 1 seed, age 0 gives 1 seed (lines 67-72). |
| 1D2 | Drops | Ripe-crop harvest counts (`runtime::harvest`) | Same | `ROW 1D2 ok pass=15` (line 111). Plain farmland in game; tiers by the nine unit tests in `src/runtime.rs`. Hand break: ripe 1 essence + 1 seed, young 1 seed (lines 53-57); piston 1 + 1 (lines 74-76); TNT 1 + 1, once (lines 79-81); wheat control (lines 59-60); `block_drops false` drops nothing (lines 62-65). |
| 1G1 | Growth | Crop growth at vanilla speed on farmland | Same | `ROW 1G1 ok pass=7` (line 112). The rate is the wheat template's; not measured. `random_tick_speed 0` holds ages 0 and 3 for 300 ticks (lines 36-37); under ticks both grow, wheat in the same plot grows, both reach 7 and stay (lines 39-43). |
| 1G2 | Growth | Bone-meal refusal on mystical crops (`is_valid_bonemeal_target`) | Same | `ROW 1G2 ok pass=6` (line 113): a young crop stays at age 0 and the meal is spent (8 → 7); a ripe crop takes no meal (stays 8); wheat grows and spends it (lines 45-50). |
| 1A1 | Assets | Textures, models and block state load with no missing-texture line | Same | `ROW 1A1 ok pass=2` (line 114): no missing model, texture or blockstate line names the mod in the game log, which names the mod as started (lines 100-101). |
| 1A2 | Assets | English language file | Same | `ROW 1A2 ok pass=5` (line 115): `give` feedback names Inferium Essence, Inferium Seeds, Inferium Ingot and Prosperity Ingot, with a `Stick` control (lines 94-98). The block key is file-checked only: no vanilla UI shows it. |

## Slice 2: Foundations and ores

Ores, the prosperity, inferium and soulium material chains, soulstone, inferium farmland, both fertilizers, both infusion crystals, worldgen and tags (`docs/slices/ma-2.md` in the coordination repository). Row IDs are `2<area><n>`.

| ID | Area | Feature | Status | Notes |
|---|---|---|---|---|
| 2B1 | Blocks | Prosperity Ore and Deepslate Prosperity Ore (iron tool) | Same | `lapis_ore` / `deepslate_lapis_ore` templates (3.0/3.0 and 4.5/3.0, experience 2-5); pickaxe, `needs_iron_tool`. Experience from a `BlockPart::exp_drop` (`src/ores.rs`): Sunrise samples block experience by id, not by template. In game: `tests/results/ingame-ma-2-b7571d0.log` L4-5, 220-221, 223-224, 289-290, 292-293; ROW L605 `ok`. |
| 2B2 | Blocks | Inferium Ore and Deepslate Inferium Ore (stone tool) | Same | The same templates; pickaxe, `needs_stone_tool`. In game: `tests/results/ingame-ma-2-b7571d0.log` L6-7, 226-227, 229-230, 283-284, 286-287; ROW L606 `ok`. |
| 2B3 | Blocks | Soulium Ore (any pickaxe) | Same | `diamond_ore` template (3.0/3.0, experience 3-7); pickaxe only. In game: `tests/results/ingame-ma-2-b7571d0.log` L8, 232-233, 235-236; ROW L607 `ok`. |
| 2B4 | Blocks | Soulstone and Cobbled Soulstone | Same | `stone` and `cobblestone` templates (1.5/6.0, 2.0/6.0). Carried because soulstone holds the soulium ore (`docs/slices/ma-2.md` §1.3). In game: `tests/results/ingame-ma-2-b7571d0.log` L9-10; ROW L608 `ok`. |
| 2B5 | Blocks | Prosperity, Inferium and Soulium Blocks (essence storage) | Same | `stone` template with hardness 4.0 and resistance 6.0; pickaxe. In game: `tests/results/ingame-ma-2-b7571d0.log` L11-13, 238-239, 241-242, 244-245; ROW L609 `ok`. |
| 2B6 | Blocks | Prosperity, Inferium and Soulium Ingot Blocks (stone tool) | Same | `iron_block` template (5.0/6.0); pickaxe, `needs_stone_tool`. In game: `tests/results/ingame-ma-2-b7571d0.log` L14-263 (15 checks); ROW L610 `ok`. |
| 2B7 | Blocks | Prosperity, Inferium and Soulium Gemstone Blocks (iron tool) | Same | `iron_block` template; pickaxe, `needs_iron_tool`. In game: `tests/results/ingame-ma-2-b7571d0.log` L17-281 (15 checks); ROW L611 `ok`. |
| 2D1 | Drops | Prosperity ores: 1-4 shards, silk touch keeps the ore, experience 2-5 | Same | Carried loot tables, fortune `ore_drops`. Experience 2-5 from `src/ores.rs` (`exp_drop`), every break with experience (L311), silk touch none. In game: `tests/results/ingame-ma-2-b7571d0.log` L309-311, 313-315, 327-329, 331-333; ROW L612 `ok`. |
| 2D2 | Drops | Inferium ores: 2-4 inferium essence, silk touch, experience 2-5 | Same | As 2D1. Experience from `src/ores.rs`, as 2D1. In game: `tests/results/ingame-ma-2-b7571d0.log` L345-347, 349-351, 363-365, 367-369; ROW L613 `ok`. |
| 2D3 | Drops | Soulium Ore: 1-3 soulium dust, silk touch, experience 3-7 | Same | As 2D1. Experience 3-7 from `src/ores.rs`, as 2D1. In game: `tests/results/ingame-ma-2-b7571d0.log` L381-383, 385-387; ROW L614 `ok`. |
| 2D4 | Drops | Soulstone drops Cobbled Soulstone (silk: itself); storage blocks drop themselves | Same | Carried loot tables. In game: `tests/results/ingame-ma-2-b7571d0.log` L295-412 (14 checks); ROW L615 `ok`. |
| 2D5 | Drops | Inferium crop on Inferium Farmland: 1 essence, 0.2 second seed (tier 1 of `runtime::harvest`) | Same | The MA-1 harvest code, untested on essence farmland until the farmland block ships. The 10% Fertilized Essence drop is not part of the inferium crop (see Slice 6). In game: `tests/results/ingame-ma-2-b7571d0.log` L204-207, 209, 211, 213, 215, 217; ROW L616 `ok`. |
| 2I1 | Items | Prosperity Shard | Same | `iron_nugget` template. In game: `tests/results/ingame-ma-2-b7571d0.log` L29; ROW L617 `ok`. |
| 2I2 | Items | Prosperity Nugget and Gemstone | Same | `iron_nugget` template. In game: `tests/results/ingame-ma-2-b7571d0.log` L30-31; ROW L618 `ok`. |
| 2I3 | Items | Inferium Nugget and Gemstone | Same | `iron_nugget` template. In game: `tests/results/ingame-ma-2-b7571d0.log` L32-33; ROW L619 `ok`. |
| 2I4 | Items | Soulium Dust, Ingot, Nugget and Gemstone | Same | `iron_nugget` template. In game: `tests/results/ingame-ma-2-b7571d0.log` L34-37; ROW L620 `ok`. |
| 2I5 | Items | Fertilized Essence (item and tooltip) | Same | `stick` template plus an item Part; tooltip "10% Drop Chance". In game: `tests/results/ingame-ma-2-b7571d0.log` L38; ROW L621 `ok`. |
| 2I6 | Items | Mystical Fertilizer (item and tooltip) | Same | `stick` template plus an item Part; tooltip "Instantly grows a crop or sapling." In game: `tests/results/ingame-ma-2-b7571d0.log` L39; ROW L622 `ok`. |
| 2I7 | Items | Infusion Crystal: 1000 uses, one per stack, no durability bar, uses-left tooltip, enchantable | Same | `stick` template with `max_stack_size` 1 and `max_damage` 999; `item_bar` hides the bar. In game: `tests/results/ingame-ma-2-b7571d0.log` L40, 42-43, 557-558; ROW L623 `ok`. |
| 2I8 | Items | Master Infusion Crystal: unlimited uses, glint | Same | `stick` template with `enchantment_glint_override`; no durability. Its recipe needs supremium and stays in Slice 5. The glint is checked as the component's presence (L44, with the plain crystal as control at L43): Sunrise item predicates do not match a template component's value. In game: `tests/results/ingame-ma-2-b7571d0.log` L41, 44-45; ROW L624 `ok`. |
| 2R1 | Recipes | Prosperity chain (12) | Same | Carried recipes: ingot, gemstone, three blocks and their uncrafts, nugget recraft and uncraft, ore smelting. In game: `tests/results/ingame-ma-2-b7571d0.log` L444-464, 517; ROW L625 `ok`. |
| 2R2 | Recipes | Inferium chain (9) | Same | Carried recipes; `inferium_ingot` is already shipped. In game: `tests/results/ingame-ma-2-b7571d0.log` L465-483, 518; ROW L626 `ok`. |
| 2R3 | Recipes | Soulium chain (11) | Same | Carried recipes; the storage block is nine dust. In game: `tests/results/ingame-ma-2-b7571d0.log` L484-504, 519; ROW L627 `ok`. |
| 2R4 | Recipes | Soulstone smelting | Same | Cobbled soulstone smelts to soulstone. In game: `tests/results/ingame-ma-2-b7571d0.log` L520-521; ROW L628 `ok`. |
| 2R5 | Recipes | Infusion Crystal recipe | Same | Shaped, essence, shards and a diamond. In game: `tests/results/ingame-ma-2-b7571d0.log` L505-507; ROW L629 `ok`. |
| 2R6 | Recipes | Mystical Fertilizer recipes (bone meal ×4, fertilized essence ×8) | Same | Two carried recipes. In game: `tests/results/ingame-ma-2-b7571d0.log` L508-512; ROW L630 `ok`. |
| 2R7 | Recipes | Inferium Farmland recipe (essence + farmland) | Same | Shapeless, group `mysticalagriculture:farmland`. In game: `tests/results/ingame-ma-2-b7571d0.log` L513-515; ROW L631 `ok`. |
| 2R8 | Recipes | `farmland_till` recipe type: hoe + dirt, hoe + essence + dirt; the hoe takes 1 damage | Same | `register_crafting_recipe_serializer` with `remaining_items` (engine-checks family 12). In game: `tests/results/ingame-ma-2-b7571d0.log` L523-530; ROW L632 `ok`. |
| 2X1 | Logic | Infusion Crystal crafting remainder (1 damage per craft, gone after 1000; Unbreaking as 9.0.12) | Same | Decision D-MA2-B: reproduces 9.0.12's Unbreaking quirk (a fresh bare crystal, enchantments dropped). `ItemPart::crafting_remainder`. In game: `tests/results/ingame-ma-2-b7571d0.log` L533, 535, 537, 541-542; ROW L633 `ok`. |
| 2X2 | Logic | Master Infusion Crystal remainder (never damaged) | Same | The same Part; the remainder is a fresh crystal. In game: `tests/results/ingame-ma-2-b7571d0.log` L539; ROW L634 `ok`. |
| 2F1 | Farmland | Inferium Farmland block (moisture 0-7; crops plant and grow on it) | Same | `farmland` template. In game: `tests/results/ingame-ma-2-b7571d0.log` L20-28, 184-186; ROW L635 `ok`. |
| 2F2 | Farmland | Never dries to dirt; a solid block above turns it to dirt | Same | `BlockPart::random_tick` replaces the template tick (engine-checks family 3). In game: `tests/results/ingame-ma-2-b7571d0.log` L178-182; ROW L636 `ok`. |
| 2F3 | Farmland | Never trampled | Same | `farmland_trample` cancel (engine-checks family 5). In game: `tests/results/ingame-ma-2-b7571d0.log` L188-189; ROW L637 `ok`. |
| 2F4 | Farmland | Drops: silk touch itself, else dirt plus 25% inferium essence | Same | Carried loot table. In game: `tests/results/ingame-ma-2-b7571d0.log` L198-200, 202; ROW L638 `ok`. |
| 2F5 | Farmland | Essence conversion of vanilla farmland (moisture kept) | Same | `ItemPart::use_on` on inferium essence. Popping the old tier's essence on a tier change is row 4F5. In game: `tests/results/ingame-ma-2-b7571d0.log` L191-196; ROW L639 `ok`. MA essences on `mysticalagradditions:insanium_farmland` do not convert (no farmland registry yet). |
| 2G1 | Growth | Fertilized Essence grows mystical crops 2-5 ages and acts as bone meal elsewhere | Same | Whether `LevelRef::bone_meal` returning true means a valid target or growth is measured in the 2G1 leg (`docs/slices/ma-2.md` F2). F2 measured (2G1(d), L424-427): `LevelRef::bone_meal` answers true on any valid target, as vanilla `growCrop`; one essence went on a use that did not grow the sapling, so the spend matches upstream. In game: `tests/results/ingame-ma-2-b7571d0.log` L414-423, 426-427; ROW L640 `ok`. |
| 2G2 | Growth | Mystical Fertilizer ripens crops at once and acts as bone meal elsewhere | Same | Vanilla `CropBlock` targets are set to their maximum age. In game: `tests/results/ingame-ma-2-b7571d0.log` L429-434, 436-439; ROW L641 `ok`. |
| 2G3 | Growth | Mystical Fertilizer grows saplings into trees at once | Engine-blocked | The engine has no host sapling growth: `BlockClass` has no sapling kind and the only growth call is `LevelRef::bone_meal`, which rolls (`docs/slices/ma-2.md` F1). Workaround: a sapling gets no effect and the fertilizer is not spent. Decision D-MA2-A. In game: `tests/results/ingame-ma-2-b7571d0.log` L442 (the workaround holds: unchanged sapling, nothing spent; ROW L642 `skipped`). |
| 2W1 | Worldgen | Inferium ore feature (size 8, 16 per chunk, y −32..64) | Same | Data-only `worldgen/` (engine-checks family 10). In game: `tests/results/ingame-ma-2-b7571d0.log` L566-571, 595, 598; ROW L643 `ok`. |
| 2W2 | Worldgen | Prosperity ore feature (size 8, 12 per chunk, y −60..24) | Same | As 2W1. In game: `tests/results/ingame-ma-2-b7571d0.log` L572-577, 596-597, 599; ROW L644 `ok`. |
| 2W3 | Worldgen | Soulstone feature type with Soulium Ore (5% of placed blocks) | Same | `register_feature_type` with the 9.0.12 draw order; new at the pin, not in the engine audit. The configured feature is flat (`size`, `discard_chance_on_air_exposure`, `target`, `state`) because Sunrise feature configs are flat records of scalars (`crates/sunrise-mod-api/src/parts/features.rs:236-257` at `814d486`); upstream's one `block_match` target, so generation is unchanged. Cubes counted on the server. In game: `tests/results/ingame-ma-2-b7571d0.log` L579-581, 586; ROW L645 `ok`. |
| 2W4 | Worldgen | Biome modifiers (overworld ores, nether soulstone) | Same | Data-only `neoforge:add_features`; the config gate is in Slice 10. In game: `tests/results/ingame-ma-2-b7571d0.log` L584-585, 593-594, 600; ROW L646 `ok`. |
| 2T1 | Tags | Mineable and tool-tier block tags | Same | In-scope ids only (tags ignore load conditions, engine-checks family 11, limit 3). In game: `tests/results/ingame-ma-2-b7571d0.log` L47-73; ROW L647 `ok`. |
| 2T2 | Tags | `c:` ore, storage, gem, ingot, nugget and fertilizer tags | Same | As 2T1. In game: `tests/results/ingame-ma-2-b7571d0.log` L74-97, 102-140; ROW L648 `ok`. |
| 2T3 | Tags | Crop tags, farmland `supports_crops` / `grows_crops`, crystal `enchantable/durability` | Same | As 2T1. In game: `tests/results/ingame-ma-2-b7571d0.log` L98-101, 141; ROW L649 `ok`. |
| 2T4 | Tags | `#mysticalagriculture:infusion_crystals` | Same | Both crystals. In game: `tests/results/ingame-ma-2-b7571d0.log` L142-144, 532, 534, 536, 538, 540; ROW L650 `ok`. |
| 2K1 | Client | Inferium Farmland tint (block and item, 0x748E00) | Same | `register_block_tint_sources` (engine-checks family 14); the item uses a constant tint. The inferium crop flower has no tint in 9.0.12. Screenshot `tests/results/ma2-farmland-tint.png`; the criterion is per channel: tinted ÷ vanilla = 0x748E00 ÷ 255 (R, G within 0.10, B at most 0.15). In game: `tests/results/ingame-ma-2-b7571d0.log` L546-547, 554-555; ROW L651 `ok`. |
| 2K2 | Client | Infusion Crystal tint (cyan fading to grey with use) | Same | `register_item_tint_sources`. Screenshot `tests/results/ma2-hotbar-tint.png`. In game: `tests/results/ingame-ma-2-b7571d0.log` L552-553; ROW L652 `ok`. |
| 2N1 | Creative | Creative tab `mysticalagriculture:creative_tab` | Same | `creative_tab/creative_tab.json` (engine-checks family 15). In game: `tests/results/ingame-ma-2-b7571d0.log` L561-564; ROW L653 `ok`. |
| 2A1 | Assets | Models, textures and blockstates load with no missing line | Same | The game-log scan from MA-1. In game: `tests/results/ingame-ma-2-b7571d0.log` L602-603; ROW L654 `ok`. |
| 2A2 | Assets | English names for every new block and item | Same | One `en_us.json`. In game: `tests/results/ingame-ma-2-b7571d0.log` L146-176; ROW L655 `ok`. |

## Slice 3: Infusion Altar

The altar, its pedestals, the wand, the prosperity seed base and the infusion recipe type (`docs/slices/ma-3.md` in the coordination repository). Row IDs are `3<area><n>`. The old rows for an altar menu, per-tier infusion crystal recipes and essence-to-item altar recipes are retired: none exists in 9.0.12. The recipe viewer category is part of Slice 10's recipe viewer row.

| ID | Area | Feature | Status | Notes |
|---|---|---|---|---|
| 3B1 | Blocks | Infusion Altar block (10.0/12.0, pickaxe, needs a tool, 21-box shape, drops itself) | Same | Declaration with the exact 21-box `ALTAR_SHAPE` (`docs/slices/ma-3.md` §2.1). In game: `tests/results/ingame-ma-3-f8df7e5.log` L4, 6, 14-15, 18, 21-22, 24 (reads back, top 14/16 and 8-pixel base, diamond pickaxe drops it, bare hand drops nothing); ROW L190 `ok`. |
| 3B2 | Blocks | Infusion Pedestal block (10.0/12.0, pickaxe, needs a tool, 10-box shape, drops itself) | Same | Templateless declaration with the exact `PEDESTAL_SHAPE` (§2.1). In game: `tests/results/ingame-ma-3-f8df7e5.log` L5, 16-17, 26-27, 29; ROW L191 `ok`. |
| 3I1 | Items | Wand (one per stack) | Same | `minecraft:stick` template, `max_stack_size` 1 (§2.3). In game: `tests/results/ingame-ma-3-f8df7e5.log` L7 (`give wand 2` fills two slots of one), 48, 108 (not spent); ROW L192 `ok`. |
| 3I2 | Items | Prosperity Seed Base | Same | `minecraft:iron_nugget` template (§2.3). In game: `tests/results/ingame-ma-3-f8df7e5.log` L8; ROW L193 `ok`. |
| 3I3 | Items | Altar tooltip "Activate with a Wand or Redstone signal." | Untested | `ItemPart::tooltip` on the altar's block item (§2.3). The lang key resolves (3A2, `tests/results/ingame-ma-3-f8df7e5.log` L185), but the hovered tooltip is not observed: neither `ui` nor `narration` carries it at the pin (L178 `SKIP`; ROW L194 `skipped`). |
| 3R1 | Recipes | Infusion Altar and Infusion Pedestal recipes | Same | Carried as written (§2.4). In game: `tests/results/ingame-ma-3-f8df7e5.log` L68-73 (each crafts at a table, and a stick-for-first-ingredient control makes nothing); ROW L195 `ok`. |
| 3R2 | Recipes | Wand recipe (`#c:rods/wooden`, `#c:stones`) | Same | Carried as written; both are 26.3 convention tags (§2.4). In game: `tests/results/ingame-ma-3-f8df7e5.log` L74-76; ROW L196 `ok`. |
| 3R3 | Recipes | Prosperity Seed Base recipe | Same | Carried verbatim, including the unnamespaced `crafting_shaped` type (§2.4). In game: `tests/results/ingame-ma-3-f8df7e5.log` L77-79; ROW L197 `ok`. |
| 3R4 | Recipes | `mysticalagriculture:infusion` type and serializer: 1-8 ingredients, `transfer_components`, malformed files skipped | Same | `register_recipe_type` + raw serializer, cached on `tags_updated` (§2.5, engine E8). In game (the `ma3probe` world pack): `tests/results/ingame-ma-3-f8df7e5.log` L84-87 (0- and 9-ingredient files named as skipped, no valid probe skipped, the 0-ingredient recipe never crafts); ROW L198 `ok`. |
| 3R5 | Recipes | Seed infusion recipe shape (seed base + M/E ×4 → seeds), generator unit test | Same | `tools/seed_recipes.py` with 0 crops in MA-3; Slice 6 fills the list (D-MA3-A). In game: `tests/results/ingame-ma-3-f8df7e5.log` L80 (`--self-test`), L95 (the seed-infusion shape crafts through the altar); ROW L199 `ok`. |
| 3X1 | Logic | Pedestal right-click: put one in, take it out at the player | Same | `BlockPart::use_item_on` (§2.6). In game: `tests/results/ingame-ma-3-f8df7e5.log` L31-36; ROW L200 `ok`. The pickup sound is 3K5. |
| 3X2 | Logic | Altar right-click: output first, then input; the wand passes | Same | `BlockPart::use_item_on` (§2.6). In game: `tests/results/ingame-ma-3-f8df7e5.log` L39-47 (input in, output first, the wand passes); ROW L201 `ok`. |
| 3X3 | Logic | Activation: redstone latch and wand; inactive holds progress at 0 | Same | `has_neighbor_signal` latch and `ItemPart::use_on` (§2.6). In game: `tests/results/ingame-ma-3-f8df7e5.log` L90, 92, 98-100, 103-104, 106-107 (progress 0 unpowered, 90..99 at 95 ticks, a 2-tick pulse latches, the wand activates, no match clears the latch); ROW L202 `ok`. |
| 3X4 | Logic | Matching: altar input + shapeless pedestal ingredients, exact count, missing or unloaded pedestals | Same | Perfect bipartite match over the present pedestals in offset order (§2.5-2.6). In game: `tests/results/ingame-ma-3-f8df7e5.log` L91, 102, 110-115, 118 (exact count, shuffled order, a missing pedestal, tag ingredients; a pedestal chunk that is loaded but not entity-ticking still counts, as `Level.isLoaded` does upstream); ROW L203 `ok`. The unloaded-offset rule cannot be arranged, since a ticking altar keeps every chunk within 3 blocks loaded (L119 `SKIP`). |
| 3X5 | Logic | Craft at 100 ticks: result to output, inputs consumed, container remainders left | Same | Remainders by each pedestal's own cell (D-MA3-B (a)); plain data remainder plus MA's crystal rule (D-MA3-D (a)). In game: `tests/results/ingame-ma-3-f8df7e5.log` L89, 93-94, 96-97, 121-122 (output at 100 active ticks, inputs consumed, a water bucket leaves an empty bucket); ROW L204 `ok`. |
| 3X6 | Logic | `transfer_components` copies the altar input's components to the result | Same | Component patch copied in glue (§2.5). In game: `tests/results/ingame-ma-3-f8df7e5.log` L124-127 (damage and custom name carried; the seedlike result has none); ROW L205 `ok`. |
| 3X7 | Logic | Progress, latch and contents persist across save and reload | Same | Saved keys `progress`, `active`, `recipe_id` (§2.2). In game: `tests/results/ingame-ma-3-f8df7e5.log` L159, 162-166 (a ring left mid-craft and saved resumes after the relaunch); ROW L206 `ok`. |
| 3X8 | Logic | Contents drop when the altar or a pedestal breaks | Same | The engine's base container scatter (engine E2). In game: `tests/results/ingame-ma-3-f8df7e5.log` L64-66; ROW L207 `ok`. |
| 3X9 | Logic | Comparator: 15 with any item, 0 empty | Same | `analog_output` over the filled slots (engine E7). In game: `tests/results/ingame-ma-3-f8df7e5.log` L50-54; ROW L208 `ok`. |
| 3X10 | Logic | Hoppers: pedestal in and out; altar input only while output empty, output only out | Differs | Hoppers behave as 9.0.12: `tests/results/ingame-ma-3-f8df7e5.log` L56-62 (pedestal in and out, altar input only while the output is empty, output only out); ROW L209 `ok`. Differs for bulk `ITEMS` inserts: the pin has no per-slot stack limit (no container stack-size API), so an offer of more than one is refused whole instead of trimmed to one (D-MA3-C (a)). |
| 3K1 | Client | Floating, bobbing, spinning item on pedestal and altar | Same | `block_entity_submit`; crop scale through `#minecraft:crops` approximates `instanceof CropBlock`. In game: `tests/results/ingame-ma-3-f8df7e5.log` L143-144, 148-149 (the box above the pedestal and the altar: R and G rise by more than 40 with a gold block); shot `tests/results/ma3-pedestal-gold.png`; ROW L210 `ok`. |
| 3K2 | Client | Ghost pedestals at empty altar positions | Same | Translucent `terrain_model` (engine E14). In game: `tests/results/ingame-ma-3-f8df7e5.log` L155-157 (an altar alone draws a ghost at the empty offset, translucent between the background and a real pedestal); shot `tests/results/ma3-ghost-ghost.png`; ROW L211 `ok`. |
| 3K3 | Client | HUD shows the matched recipe's result when looking at the altar | Same | `render_gui_post`; the port syncs the result stack instead of a recipe id (F4). In game: `tests/results/ingame-ma-3-f8df7e5.log` L132 (the HUD icon box changes when a matched altar's input goes in), L136 (control: none for a pedestal); shot `tests/results/ma3-hud-altar-in.png`; ROW L212 `ok`. |
| 3K4 | Client | Item particles while crafting; smoke and happy-villager on completion | Untested | `send_particles` (engine E10). `sunrise-ctl` at the pin reports no particles: `tests/results/ingame-ma-3-f8df7e5.log` L138 `SKIP`; ROW L213 `skipped`. |
| 3K5 | Client | Pickup sound on insertion | Untested | `play_sound` (engine E11). `sunrise-ctl` at the pin reports no heard sounds: `tests/results/ingame-ma-3-f8df7e5.log` L37 `SKIP`; ROW L214 `skipped`. |
| 3K6 | Client | Contents and ghosts sync to a client (render after relog) | Same | `block_entity_update_tag` with `display` and `result` (engine E12); the pedestal refreshes `display` in its tick, since a chunk load attaches its slot after `block_entity_on_load`. In game: `tests/results/ingame-ma-3-f8df7e5.log` L170, 172 (the gold block and the ghost render after the relaunch); shot `tests/results/ma3-pedestal-gold-relog.png`; ROW L215 `ok`. |
| 3N1 | Creative | Altar, pedestal, seed base and wand in the creative tab, upstream order | Same | 38 entries in upstream-relative order (D-MA3-E (a)). In game: `tests/results/ingame-ma-3-f8df7e5.log` L175-177; ROW L216 `ok`. |
| 3T1 | Tags | `mineable/pickaxe` for altar and pedestal | Same | Carried from upstream. In game: `tests/results/ingame-ma-3-f8df7e5.log` L10-12; ROW L217 `ok`. |
| 3A1 | Assets | Models, textures and blockstates load with no missing line | Same | Carried from upstream. In game: `tests/results/ingame-ma-3-f8df7e5.log` L187-188 (both launches, no missing model, texture or blockstate line); ROW L218 `ok`. |
| 3A2 | Assets | English names and the tooltip | Same | Carried from upstream. In game: `tests/results/ingame-ma-3-f8df7e5.log` L180-185 (the four names and the tooltip key); ROW L219 `ok`. |

## Slice 4: Tiers 2-3 (prudentium, tertium)

The second and third tier's materials and farmland (`docs/slices/ma-4.md` in the coordination repository). Row IDs are `4<area><n>`. The old rows for essence apples, tier cruxes and tier-wide seed recipes are retired: none exists in 9.0.12 (essence apples belong to Mystical Agradditions, a crux applies to one crop and `Crop.setCruxBlock` has no caller, and every seed infusion recipe belongs to one crop and is a Slice 6 row). The old growth row is 4G1: essence farmland gives no tier speed, since moist farmland of every tier counts as fertile. Every row rests on the MA-4 in-game run (Evidence).

| ID | Area | Feature | Status | Notes |
|---|---|---|---|---|
| 4B1 | Blocks | Prudentium and Tertium Blocks (essence storage, 4.0/6.0, pickaxe) | Same | `docs/slices/ma-4.md` §2.1. In game: `tests/results/ingame-ma-4-a6e190b.log` L4-5 (read back), 120, 138 (a wooden pickaxe breaks them), 156-157 (control: a bare hand drops nothing); ROW L380 `ok`. |
| 4B2 | Blocks | Prudentium and Tertium Ingot Blocks (stone tool) | Same | §2.1. In game: `tests/results/ingame-ma-4-a6e190b.log` L6-7, 123-124, 126, 141-142, 144 (a wooden pickaxe drops nothing, a stone pickaxe drops the block); ROW L381 `ok`. |
| 4B3 | Blocks | Prudentium and Tertium Gemstone Blocks (iron tool) | Same | §2.1. In game: `tests/results/ingame-ma-4-a6e190b.log` L8-9, 129-130, 132-133, 135, 147-148, 150-151, 153 (wooden and stone pickaxes drop nothing, an iron pickaxe drops the block); ROW L382 `ok`. |
| 4D1 | Drops | The six storage blocks drop themselves | Same | §2.4. In game: `tests/results/ingame-ma-4-a6e190b.log` L121, 127, 136, 139, 145, 154 (each drops itself x1 and nothing else of the mod with its tool); ROW L383 `ok`. |
| 4D2 | Drops | Inferium crop on Prudentium Farmland: 1 essence + 1 at 50%, 0.1 second seed | Same | `block_drops` plus `loot_drops` call `runtime::harvest` (wired since MA-1). In game: `tests/results/ingame-ma-4-a6e190b.log` L213-214 (200 ripe crops: essence 295 in 270..330, seeds 221 in 202..238), L219 (control: inferium farmland exactly 200, 2D5), L221, 223, 225 (hand breaks 1..2); ROW L384 `ok`. Tier 1 is row 2D5. |
| 4D3 | Drops | Inferium crop on Tertium Farmland: 2 essence, 0.1 second seed | Same | As 4D2: tier 3 is odd, so no extra roll. In game: `tests/results/ingame-ma-4-a6e190b.log` L216-217 (200 ripe crops: exactly 400 essence, seeds 222 in 202..238), L227, 229, 231 (hand breaks 2 each); ROW L385 `ok`. Tier 1 is row 2D5. |
| 4I1 | Items | Prudentium Essence and Tertium Essence | Same | §2.2. In game: `tests/results/ingame-ma-4-a6e190b.log` L29-30; ROW L386 `ok`. |
| 4I2 | Items | Prudentium Ingot, Nugget and Gemstone | Same | §2.2. In game: `tests/results/ingame-ma-4-a6e190b.log` L31-33; ROW L387 `ok`. |
| 4I3 | Items | Tertium Ingot, Nugget and Gemstone | Same | §2.2. In game: `tests/results/ingame-ma-4-a6e190b.log` L34-36; ROW L388 `ok`. |
| 4F1 | Farmland | Prudentium and Tertium Farmland blocks (moisture 0-7; crops plant and grow on them) | Same | `minecraft:farmland` template (§2.1). In game: `tests/results/ingame-ma-4-a6e190b.log` L10-28 (both read back at moisture 0..7; unshipped `imperium_farmland` refused), L159-163 (inferium and wheat seeds plant on both; control: none on stone); ROW L389 `ok`. |
| 4F2 | Farmland | Never dry to dirt; a solid block above turns them to dirt | Same | `BlockPart::random_tick` (§2.7, engine E2). In game: `tests/results/ingame-ma-4-a6e190b.log` L165-173 (moisture 7 dries to 0 and stays farmland, wetted to 7 near water, a solid block above makes dirt; control: dry vanilla farmland turns to dirt); ROW L390 `ok`. Tier 1 is row 2F2. |
| 4F3 | Farmland | Never trampled | Same | `Hooks::farmland_trample` (§2.7, engine E3). In game: `tests/results/ingame-ma-4-a6e190b.log` L175-177 (a survival landing from 4 blocks leaves both; control: vanilla tramples to dirt); ROW L391 `ok`. Tier 1 is row 2F3. |
| 4F4 | Farmland | Drops: silk touch itself, else dirt plus 25% of the tier's essence | Same | §2.4. In game: `tests/results/ingame-ma-4-a6e190b.log` L179-182, 184-188, 190 (80 broken: dirt 80, own essence 28 and 22 in 6..36, no other tier's essence, no farmland; a silk-touch shovel drops the farmland, no dirt); ROW L392 `ok`. |
| 4F5 | Farmland | Essence conversion across tiers (moisture kept; 25% pop of the replaced tier's essence) | Same | `ItemPart::use_on` (§2.7, engine E5). In game: `tests/results/ingame-ma-4-a6e190b.log` L192-196, 198-199 ((a) vanilla → prudentium at moisture 5, one essence spent, no pop; (c) up a tier, (d) down a tier), L201-204 (controls: same tier and dirt unchanged, essence kept), L207-210 ((b) 64 conversions at moisture 3, 64 essence spent, inferium popped 10 in 5..27, no tertium); ROW L393 `ok`. |
| 4F6 | Farmland | Tier tooltip ("Tier: 2" green, "Tier: 3" gold) | Same | `ItemPart::tooltip` (§2.7, engine E8); the tier-1 lang key fix (F1) ships with it. In game: `tests/results/ingame-ma-4-a6e190b.log` L372-375 (creative-screen hover adds a yellow, green and gold tier name for tiers 1, 2 and 3 by pixel colour, as `ui` carries no tooltip text at the pin; control: the stick adds none); the text resolves in 4A2 (L115-117); shots `tests/results/ma4-tip-*.png`; ROW L394 `ok`. |
| 4G1 | Growth | Crops on moist tier 2-3 farmland grow at moist-farmland speed | Same | No code: `#minecraft:grows_crops` and `moisture > 0` (engine E4). In game: `tests/results/ingame-ma-4-a6e190b.log` L237-241 (48 wheat per soil, 600 ticks: mean age 2.60 prudentium and 3.04 tertium against 2.62 moist vanilla, all above 1.10 dry vanilla); ROW L395 `ok`. |
| 4R1 | Recipes | Essence tier-up (4 lower + Infusion Crystal) and uncraft (1 → 4 lower) | Same | §2.5; the crystal remainder is row 2X1. In game: `tests/results/ingame-ma-4-a6e190b.log` L273-279, 321-327 (each crafts and consumes its inputs; the crystal stays at damage 1; control: a wrong ingredient makes nothing), L339 (four inferium essence make prudentium, never tertium); ROW L396 `ok`. |
| 4R2 | Recipes | Block combine (4 lower blocks + Master Infusion Crystal) | Same | §2.5. In game: `tests/results/ingame-ma-4-a6e190b.log` L280-283, 328-331 (the master crystal stays undamaged, 2X2); ROW L397 `ok`. |
| 4R3 | Recipes | Prudentium material chain (10: block, ingot, ingot block, nugget, gemstone, gemstone block, and their uncrafts) | Same | §2.5. In game: `tests/results/ingame-ma-4-a6e190b.log` L243-272 (all 10 craft and consume their inputs; each with a wrong ingredient makes nothing); ROW L398 `ok`. |
| 4R4 | Recipes | Tertium material chain (10) | Same | §2.5. In game: `tests/results/ingame-ma-4-a6e190b.log` L291-320; ROW L399 `ok`. |
| 4R5 | Recipes | Prudentium and Tertium Farmland recipes (essence + farmland; `farmland_till` with a hoe) | Same | §2.5, engine E10. In game: `tests/results/ingame-ma-4-a6e190b.log` L284-290, 332-338 (`farmland_till` leaves the wooden hoe at damage 1; control: no hoe makes nothing); ROW L400 `ok`. |
| 4T1 | Tags | Mineable, tool-tier and farmland block tags | Same | §2.6. In game: `tests/results/ingame-ma-4-a6e190b.log` L38-53, 67; ROW L401 `ok`. |
| 4T2 | Tags | `c:` gem, ingot, nugget and storage tags; tool-material and armour-repair item tags | Same | §2.6. In game: `tests/results/ingame-ma-4-a6e190b.log` L54-66, 68-96 (block and item tags; control: stone not in `#c:storage_blocks/prudentium_essence`); ROW L402 `ok`. |
| 4K1 | Client | Prudentium (0x008C23) and Tertium (0xB74900) Farmland tint, block and item | Same | `register_block_tint_sources` and a constant item tint (§2.3, engine E7). In game: `tests/results/ingame-ma-4-a6e190b.log` L343-346, 348-349 (top faces from above: each channel the vanilla patch times the colour within 0.10; a 00 channel within 0.15 of the vanilla patch's brightest channel, since the world render leaves a constant 2-3 floor), L353-357 (hotbar items); shots `tests/results/ma4-farmland-tint.png`, `tests/results/ma4-hotbar-tint.png`; ROW L403 `ok`. Tier 1 is row 2K1. |
| 4N1 | Creative | The 16 new ids in the creative tab, upstream order (54 entries) | Same | §4.4. In game: `tests/results/ingame-ma-4-a6e190b.log` L369-371 (54 ids in the 9.0.12 order, the tab scrolled to its end); ROW L404 `ok`. |
| 4A1 | Assets | Models, textures and blockstates load with no missing line | Same | §4.4. In game: `tests/results/ingame-ma-4-a6e190b.log` L377-378 (no missing model, texture or blockstate line, with the started-mod control); ROW L405 `ok`. |
| 4A2 | Assets | English names for the 16 ids and the tier names | Same | §4.4; adds `cropTier.mysticalagriculture.1` to `.3`. In game: `tests/results/ingame-ma-4-a6e190b.log` L98-117 (`give` names all 16; control: Stick; the three tier lines read "Tier: 1" to "Tier: 3"); ROW L406 `ok`. |

## Slice 5: Tiers 4-5 (imperium, supremium)

The fourth and fifth tier, including supremium. The rows for essence apples, tier cruxes and tier-wide seed recipes are retired: none exists in 9.0.12 (see Slice 4).

| Area | Feature | Status | Notes |
|---|---|---|---|
| Items | Imperium essence, ingot, nugget and gemstone | Missing | Per-item rows are split from the registry when the audit starts. |
| Items | Supremium essence, ingot, nugget and gemstone | Missing | As above. |
| Blocks | Imperium and Supremium farmland | Missing | As in Slice 4. |
| Blocks | Imperium and Supremium storage blocks | Missing | As in Slice 2. |
| Drops | Bonus seed and secondary seed rules for tiers 4 and 5 | Untested | Wired in MA-1 through `runtime::harvest` with the tier rule from the original's crop settings; no tier 4-5 farmland exists yet to test it in game. |
| Items | Supremium-gated crystals and infusion catalysts | Missing | Not carried by the Horizon port. |
| Items | Awakened supremium | Missing | Made by the awakening altar; machines are Slice 8. |

## Slice 6: Vanilla resource crops

The crops that grow vanilla resources, grouped by what they yield.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Crops | Elemental and natural crops (air, earth, water, fire, dirt, wood, stone) | Missing | Per-crop rows are split from the 9.0.12 crop registry when the audit starts. |
| Crops | Ore crops (coal, iron, gold, copper, lapis, redstone, quartz) | Missing | As above. |
| Crops | Gem crops (diamond, emerald, amethyst) | Missing | As above. |
| Crops | Dye and flower crops | Missing | As above. |
| Crops | Nether and End crops | Missing | As above. |
| Items | Seed and essence items for every vanilla resource crop | Missing | Registered from data, one item JSON per crop. |
| Recipes | Seed recipes per crop, through the altar | Missing | Altar-made; needs Slice 3. |
| Recipes | Essence-to-resource crafting for every crop | Missing | Vanilla crafting grid. |
| Drops | Fertilized Essence, 10% from resource crops (not inferium) | Missing | `MysticalCropBlock.getDrops` rolls `fertilizedEssenceChance` 0.1; `InferiumCropBlock.getDrops` never does. The item ships in Slice 2 (2I5). |
| Drops | Each crop's resource drop through its loot table | Missing | 26.3 loot dialect, as the inferium table. |
| Config | Per-crop enable flags and the `crop_enabled` load condition | Missing | Needs `register_load_condition`; unknown condition ids refuse the whole recipe load (engine-checks family 11, limit 2). |
| Client | Per-crop tint of the crop flower and the essence item | Missing | Inferium has no flower tint in 9.0.12. `register_block_tint_sources` and `register_item_tint_sources` (engine-checks family 14: available). |

## Slice 7: Mob souls and mob crops

Soul collection and the crops that yield mob drops.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Items | Soul Jar and the soul item | Missing | Names are confirmed against the 9.0.12 registry when the audit starts. |
| Items | Soulium Dagger | Missing | Per-stack attributes through `item_attribute_modifier` (engine-checks family 8). |
| Logic | Soul collection on a dagger kill | Missing | `living_death` or `loot_drops` with the weapon (engine-checks family 1). |
| Logic | Soul-type matching to a mob | Missing | Per-mob rows are split from the registry. |
| Crops | Passive mob crops (cow, chicken, pig, sheep, slime) | Missing | Per-crop rows are split from the registry. |
| Crops | Hostile mob crops (zombie, skeleton, creeper, spider, blaze, ghast) | Missing | As above. |
| Crops | Boss and special mob crops | Missing | A wither crop needs the Wither's drops; the dragon is the Ender Dragon gap in Mystical Agradditions. |
| Drops | Mob essence drops from killed mobs | Missing | `living_drops` with an editable drop list (engine-checks family 1). |
| Recipes | Mob seed recipes | Missing | Altar-made; needs Slice 3. |

## Slice 8: Machines

Block-entity machines and their recipe types.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Blocks | Seed Reprocessor | Missing | Reprocessor recipe type plus a block entity (engine-checks families 12 and 13: available). |
| Blocks | Soul Extractor | Missing | Soul extraction recipe type. |
| Blocks | Awakening Altar and Awakening Pedestal | Missing | Awakening recipe type, as the infusion altar. |
| Blocks | Essence Vessel | Missing | Names are confirmed against the 9.0.12 registry when the audit starts. |
| Blocks | Enchanter | Missing | Enchanter recipe type. |
| Blocks | Growth accelerators (tiered) | Missing | Block entity tick plus accelerated growth through the crop-tick hooks. |
| Items | Watering can (tiered) | Missing | Per-stack data component. |
| Recipes | Reprocessor, soul extraction, awakening and enchanter recipes | Missing | Per-recipe rows are split from the registry. |
| Client | Machine menus, screens and recipe previews | Missing | Menu JSON plus `MenuScreen::with_draw`. |
| Logic | Machine inventories, hoppers and persistence | Missing | `block_entity_save_additional` and `block_entity_load_additional`. |

## Slice 9: Gear and augments

Essence tools, armour and the augment system.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Gear | Essence tools, one set per tier (sword, pickaxe, axe, shovel, hoe) | Missing | `minecraft:tool` rules (engine-checks family 8: available). |
| Gear | Essence armour, one set per tier | Missing | Per-stack attributes through `item_attribute_modifier`. |
| Gear | Essence paxel mining | Missing | Several `#minecraft:mineable/*` tags in one `minecraft:tool` rule list. |
| Gear | Paxel strip, path and till | Missing | A workaround at the pin: item-class behaviour does not follow a template (engine-checks family 8). |
| Augments | Augment items and the augment slot component | Missing | A registered `ComponentType` (engine-checks family 8). |
| Augments | Attribute augments (speed, step height, jump, health) | Missing | `item_attribute_modifier`. |
| Augments | Area-of-effect mining augments | Missing | `PlayerRef::destroy_block` (engine-checks family 8). |
| Augments | Flight augment | Missing | `PlayerRef::abilities` and `set_abilities`. |
| Augments | Augment tooltips and the augment table | Missing | Menu and screen. |
| Recipes | Gear and augment recipes | Missing | Per-recipe rows are split from the registry. |

## Slice 10: Guide, config and compat

Everything around the content: guide, settings, viewers and other mods.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Guide | Guidebook pages | Missing | GuideME-Sunrise 0.1.6 as an optional dependency, pages in `assets/<ns>/ae2guide/` (engine-checks family 18: available). |
| Config | Common config (growth, drops, ore toggles, machine speeds) | Missing | A `ConfigListener` filling shared state (engine-checks family 11, limit 5). |
| Config | Config toggles gating each ore and soulstone, and the soulium ore chance (0.05) | Missing | A workaround at the pin: the ore biome modifiers are data-only with the defaults, so a toggle needs a custom `LoadCondition` backed by the Common config (engine-checks family 10). Moved from Slice 2. |
| Config | Client config | Missing | Not carried by the Horizon port. |
| Data | Conditional recipe loading with `neoforge:mod_loaded` | Missing | Built in at the pin; every cross-mod recipe must carry a condition. |
| Data | Custom load conditions registered under the original ids | Missing | `register_load_condition`. |
| Viewer | Recipe viewer plugin (altar, reprocessor and the other recipe types) | Missing | Not carried by the Horizon port. Includes the infusion category, merged from Slice 3. |
| Lang | Language files beyond English | Missing | Not carried by the Horizon port. |
| Advancements | The mod's advancements | Missing | Not carried by the Horizon port. |
| Compat | Tinkers' Construct materials, casting and melting | Missing | Not portable: Tinkers' Construct is not available on Sunrise. No dependent data is shipped. |
| Compat | Other optional-mod recipe packs (Botania, Avaritia, Draconic Evolution, Powah) | Missing | Needs an optional dependency and `neoforge:mod_loaded` on every file (engine-checks family 16: available). |
| Compat | Mystical Agradditions hand-off (tier 6 crops and the Awakening supplies it needs) | Missing | Mystical Agradditions requires this mod's essences and tags. |

## Multiplayer: a dedicated test server

Behaviour that only shows with a server and two clients.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Server | Crop growth and bone-meal refusal run on the server only | Missing | Depends on Slice 1 hooks. |
| Server | Harvest drops roll once, on the server | Missing | Depends on Slice 1 loot hooks. |
| Server | Altar and pedestal contents, and machine menus, sync to a second client | Missing | Depends on Slices 3 and 8. |
| Server | Soul collection credits the killing player on the server | Missing | Depends on Slice 7. |
| Server | Common config applies on a dedicated test server | Missing | Depends on Slice 10. |
| Client | Tints and renderers draw on a client that joins late | Missing | Depends on Slices 1 and 3. |
| Server | Augment effects (flight, area mining) validate on the server | Missing | Depends on Slice 9. |
