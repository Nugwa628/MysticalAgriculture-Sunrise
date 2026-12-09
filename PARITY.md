# Parity audit: Mystical Agriculture

**Parity: 8%** (13 of 155 rows are Same). Slice 1 rests on the MA-1 in-game run; every other row is still Missing, Untested or Engine-blocked. Rows are filled in, split per crop, item and recipe from the 9.0.12 registry, and re-counted as each slice lands.

Same 13 · Differs 0 · Missing 138 · Untested 3 · Engine-blocked 1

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
| 2B1 | Blocks | Prosperity Ore and Deepslate Prosperity Ore (iron tool) | Missing | `lapis_ore` / `deepslate_lapis_ore` templates (3.0/3.0 and 4.5/3.0, experience 2-5); pickaxe, `needs_iron_tool`. |
| 2B2 | Blocks | Inferium Ore and Deepslate Inferium Ore (stone tool) | Missing | The same templates; pickaxe, `needs_stone_tool`. |
| 2B3 | Blocks | Soulium Ore (any pickaxe) | Missing | `diamond_ore` template (3.0/3.0, experience 3-7); pickaxe only. |
| 2B4 | Blocks | Soulstone and Cobbled Soulstone | Missing | `stone` and `cobblestone` templates (1.5/6.0, 2.0/6.0). Carried because soulstone holds the soulium ore (`docs/slices/ma-2.md` §1.3). |
| 2B5 | Blocks | Prosperity, Inferium and Soulium Blocks (essence storage) | Missing | `stone` template with hardness 4.0 and resistance 6.0; pickaxe. |
| 2B6 | Blocks | Prosperity, Inferium and Soulium Ingot Blocks (stone tool) | Missing | `iron_block` template (5.0/6.0); pickaxe, `needs_stone_tool`. |
| 2B7 | Blocks | Prosperity, Inferium and Soulium Gemstone Blocks (iron tool) | Missing | `iron_block` template; pickaxe, `needs_iron_tool`. |
| 2D1 | Drops | Prosperity ores: 1-4 shards, silk touch keeps the ore, experience 2-5 | Missing | Carried loot tables, fortune `ore_drops`. |
| 2D2 | Drops | Inferium ores: 2-4 inferium essence, silk touch, experience 2-5 | Missing | As 2D1. |
| 2D3 | Drops | Soulium Ore: 1-3 soulium dust, silk touch, experience 3-7 | Missing | As 2D1. |
| 2D4 | Drops | Soulstone drops Cobbled Soulstone (silk: itself); storage blocks drop themselves | Missing | Carried loot tables. |
| 2D5 | Drops | Inferium crop on Inferium Farmland: 1 essence, 0.2 second seed (tier 1 of `runtime::harvest`) | Missing | The MA-1 harvest code, untested on essence farmland until the farmland block ships. The 10% Fertilized Essence drop is not part of the inferium crop (see Slice 6). |
| 2I1 | Items | Prosperity Shard | Missing | `iron_nugget` template. |
| 2I2 | Items | Prosperity Nugget and Gemstone | Missing | `iron_nugget` template. |
| 2I3 | Items | Inferium Nugget and Gemstone | Missing | `iron_nugget` template. |
| 2I4 | Items | Soulium Dust, Ingot, Nugget and Gemstone | Missing | `iron_nugget` template. |
| 2I5 | Items | Fertilized Essence (item and tooltip) | Missing | `stick` template plus an item Part; tooltip "10% Drop Chance". |
| 2I6 | Items | Mystical Fertilizer (item and tooltip) | Missing | `stick` template plus an item Part; tooltip "Instantly grows a crop or sapling." |
| 2I7 | Items | Infusion Crystal: 1000 uses, one per stack, no durability bar, uses-left tooltip, enchantable | Missing | `stick` template with `max_stack_size` 1 and `max_damage` 999; `item_bar` hides the bar. |
| 2I8 | Items | Master Infusion Crystal: unlimited uses, glint | Missing | `stick` template with `enchantment_glint_override`; no durability. Its recipe needs supremium and stays in Slice 5. |
| 2R1 | Recipes | Prosperity chain (12) | Missing | Carried recipes: ingot, gemstone, three blocks and their uncrafts, nugget recraft and uncraft, ore smelting. |
| 2R2 | Recipes | Inferium chain (9) | Missing | Carried recipes; `inferium_ingot` is already shipped. |
| 2R3 | Recipes | Soulium chain (11) | Missing | Carried recipes; the storage block is nine dust. |
| 2R4 | Recipes | Soulstone smelting | Missing | Cobbled soulstone smelts to soulstone. |
| 2R5 | Recipes | Infusion Crystal recipe | Missing | Shaped, essence, shards and a diamond. |
| 2R6 | Recipes | Mystical Fertilizer recipes (bone meal ×4, fertilized essence ×8) | Missing | Two carried recipes. |
| 2R7 | Recipes | Inferium Farmland recipe (essence + farmland) | Missing | Shapeless, group `mysticalagriculture:farmland`. |
| 2R8 | Recipes | `farmland_till` recipe type: hoe + dirt, hoe + essence + dirt; the hoe takes 1 damage | Missing | `register_crafting_recipe_serializer` with `remaining_items` (engine-checks family 12). |
| 2X1 | Logic | Infusion Crystal crafting remainder (1 damage per craft, gone after 1000; Unbreaking as 9.0.12) | Missing | Decision D-MA2-B: reproduces 9.0.12's Unbreaking quirk (a fresh bare crystal, enchantments dropped). `ItemPart::crafting_remainder`. |
| 2X2 | Logic | Master Infusion Crystal remainder (never damaged) | Missing | The same Part; the remainder is a fresh crystal. |
| 2F1 | Farmland | Inferium Farmland block (moisture 0-7; crops plant and grow on it) | Missing | `farmland` template. |
| 2F2 | Farmland | Never dries to dirt; a solid block above turns it to dirt | Missing | `BlockPart::random_tick` replaces the template tick (engine-checks family 3). |
| 2F3 | Farmland | Never trampled | Missing | `farmland_trample` cancel (engine-checks family 5). |
| 2F4 | Farmland | Drops: silk touch itself, else dirt plus 25% inferium essence | Missing | Carried loot table. |
| 2F5 | Farmland | Essence conversion of vanilla farmland (moisture kept) | Missing | `ItemPart::use_on` on inferium essence. Popping the old tier's essence on a tier change waits on Slice 4. |
| 2G1 | Growth | Fertilized Essence grows mystical crops 2-5 ages and acts as bone meal elsewhere | Missing | Whether `LevelRef::bone_meal` returning true means a valid target or growth is measured in the 2G1 leg (`docs/slices/ma-2.md` F2). |
| 2G2 | Growth | Mystical Fertilizer ripens crops at once and acts as bone meal elsewhere | Missing | Vanilla `CropBlock` targets are set to their maximum age. |
| 2G3 | Growth | Mystical Fertilizer grows saplings into trees at once | Engine-blocked | The engine has no host sapling growth: `BlockClass` has no sapling kind and the only growth call is `LevelRef::bone_meal`, which rolls (`docs/slices/ma-2.md` F1). Workaround: a sapling gets no effect and the fertilizer is not spent. Decision D-MA2-A. |
| 2W1 | Worldgen | Inferium ore feature (size 8, 16 per chunk, y −32..64) | Missing | Data-only `worldgen/` (engine-checks family 10). |
| 2W2 | Worldgen | Prosperity ore feature (size 8, 12 per chunk, y −60..24) | Missing | As 2W1. |
| 2W3 | Worldgen | Soulstone feature type with Soulium Ore (5% of placed blocks) | Missing | `register_feature_type` with the 9.0.12 draw order; new at the pin, not in the engine audit. |
| 2W4 | Worldgen | Biome modifiers (overworld ores, nether soulstone) | Missing | Data-only `neoforge:add_features`; the config gate is in Slice 10. |
| 2T1 | Tags | Mineable and tool-tier block tags | Missing | In-scope ids only (tags ignore load conditions, engine-checks family 11, limit 3). |
| 2T2 | Tags | `c:` ore, storage, gem, ingot, nugget and fertilizer tags | Missing | As 2T1. |
| 2T3 | Tags | Crop tags, farmland `supports_crops` / `grows_crops`, crystal `enchantable/durability` | Missing | As 2T1. |
| 2T4 | Tags | `#mysticalagriculture:infusion_crystals` | Missing | Both crystals. |
| 2K1 | Client | Inferium Farmland tint (block and item, 0x748E00) | Missing | `register_block_tint_sources` (engine-checks family 14); the item uses a constant tint. The inferium crop flower has no tint in 9.0.12. |
| 2K2 | Client | Infusion Crystal tint (cyan fading to grey with use) | Missing | `register_item_tint_sources`. |
| 2N1 | Creative | Creative tab `mysticalagriculture:creative_tab` | Missing | `creative_tab/creative_tab.json` (engine-checks family 15). |
| 2A1 | Assets | Models, textures and blockstates load with no missing line | Missing | The game-log scan from MA-1. |
| 2A2 | Assets | English names for every new block and item | Missing | One `en_us.json`. |

## Slice 3: Infusion Altar

The altar, its pedestals and the infusion recipe type.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Blocks | Infusion Altar block | Missing | Block entity with menu and renderer; engine-checks family 13: available. |
| Blocks | Infusion Pedestal block | Missing | As above. |
| Recipes | Infusion recipe type and serializer | Missing | `register_recipe_type` with a raw serializer (engine-checks family 12: available). |
| Recipes | Infusion crystal recipes (one per tier) | Missing | Per-recipe rows are split from the registry when the audit starts. |
| Recipes | Essence-to-item recipes through the altar | Missing | Cross-mod ingredients need `neoforge:conditions` on every file (engine-checks family 11). |
| Logic | Altar crafting progress and the pedestal input scan | Missing | `block_entity_tick`. |
| Logic | Altar and pedestal drops on break | Missing | Contents spill when the block breaks. |
| Logic | Hopper and pipe access to the altar and pedestals | Missing | On the pin one `ITEMS` capability serves hoppers and pipes alike. |
| Client | Altar and pedestal item rendering | Missing | `block_entity_submit` renderer. |
| Client | Altar menu and screen, shift-click | Missing | Menu JSON plus `menu_quick_move`. |
| Client | Recipe viewer category for infusion | Missing | Recipe viewer integration is Slice 10. |

## Slice 4: Tiers 2-3 (prudentium, tertium)

Everything the second and third tier add on top of inferium.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Items | Prudentium essence, ingot, nugget and gemstone | Missing | Per-item rows are split from the registry when the audit starts. |
| Items | Tertium essence, ingot, nugget and gemstone | Missing | As above. |
| Blocks | Prudentium and Tertium farmland | Missing | `minecraft:farmland` template; engine-checks family 3: `is_fertile` lets the farmland count as moist. |
| Blocks | Prudentium and Tertium storage blocks | Missing | As in Slice 2. |
| Growth | Farmland-tier growth speed | Missing | `crop_grow_pre` or `random_tick`; engine-checks family 3. |
| Drops | Farmland-tier bonus seed chance, tiers 2-3 | Untested | Wired in MA-1: `block_drops` plus `loot_drops` for explosions (engine-checks family 1) call `runtime::harvest`; no tier 2-3 farmland exists yet to test it in game. Tier 1 is row 2D5. |
| Drops | Secondary seed drop, tiers 2-3 | Untested | Wired in MA-1 through `runtime::harvest` with the tier rule from the original's crop settings; no tier 2-3 farmland exists yet to test it in game. Tier 1 is row 2D5. |
| Recipes | Seed and crux recipes for tiers 2 and 3 | Missing | Altar-made; needs Slice 3. |
| Crops | Crux gate for tiers 2 and 3 | Missing | `random_tick` returns `Flow::Cancel` without the crux (engine-checks family 3). |
| Items | Essence apples, tiers 2 and 3 | Missing | `minecraft:food` and `minecraft:consumable` components (engine-checks family 7). |

## Slice 5: Tiers 4-5 (imperium, supremium)

The fourth and fifth tier, including supremium.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Items | Imperium essence, ingot, nugget and gemstone | Missing | Per-item rows are split from the registry when the audit starts. |
| Items | Supremium essence, ingot, nugget and gemstone | Missing | As above. |
| Blocks | Imperium and Supremium farmland | Missing | As in Slice 4. |
| Blocks | Imperium and Supremium storage blocks | Missing | As in Slice 2. |
| Growth | Crux gate for tiers 4 and 5 | Missing | As in Slice 4. |
| Drops | Bonus seed and secondary seed rules for tiers 4 and 5 | Untested | Wired in MA-1 through `runtime::harvest` with the tier rule from the original's crop settings; no tier 4-5 farmland exists yet to test it in game. |
| Recipes | Seed and crux recipes for tiers 4 and 5 | Missing | Altar-made; needs Slice 3. |
| Items | Supremium-gated crystals and infusion catalysts | Missing | Not carried by the Horizon port. |
| Items | Essence apples, tiers 4 and 5 | Missing | As in Slice 4. |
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
| Viewer | Recipe viewer plugin (altar, reprocessor and the other recipe types) | Missing | Not carried by the Horizon port. |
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
| Server | Altar and machine menus sync to a second client | Missing | Depends on Slices 3 and 8. |
| Server | Soul collection credits the killing player on the server | Missing | Depends on Slice 7. |
| Server | Common config applies on a dedicated test server | Missing | Depends on Slice 10. |
| Client | Tints and renderers draw on a client that joins late | Missing | Depends on Slices 1 and 3. |
| Server | Augment effects (flight, area mining) validate on the server | Missing | Depends on Slice 9. |
