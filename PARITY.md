# Parity audit: Mystical Agriculture

**Parity: 0%** (0 of 118 rows are Same). This is the skeleton, written before any Sunrise audit: every row starts Missing or Untested and nothing is claimed Same. Rows are filled in, split per crop, item and recipe from the 9.0.12 registry, and re-counted as each slice lands.

Same 0 · Differs 0 · Missing 106 · Untested 12 · Engine-blocked 0

Original: Mystical Agriculture 9.0.12 (Minecraft 26.1.2, MIT, [BlakeBr0/MysticalAgriculture](https://github.com/BlakeBr0/MysticalAgriculture)). Port: Sunrise Dev 814d486, `sunrise-mod.toml` 0.1.0-alpha.1. The parity baseline is 9.0.12 and only 9.0.12.

Status is one of Same / Differs / Missing / Untested / Engine-blocked. Parity = Same ÷ all rows; Untested counts
against it.

- **Same**: an in-game check (named build, commit, log and line) or, for pure logic, a unit test (named) shows it behaves as the original does. A row that rests only on a screenshot is Same only where a pass criterion was written before the capture and the screenshot meets it. A row whose code changed after the cited run is Untested until a run covers the change.
- **Differs**: a deliberate deviation from the original, with the reason.
- **Engine-blocked**: the pinned engine lacks something the original needs. The row names the engine gap and the workaround.
- **Untested**: code or data exists, but no check has run (or none on the audited code).
- **Missing**: no code exists. A row that cannot be ported (a compatibility with a mod Sunrise does not have) is Missing and says `not portable` with the reason.

## Evidence

- Build: Sunrise Dev `814d486` (the pin in `sunrise-mod.toml`). No in-game suite exists for this port yet; `tools/parity_counts.py --check` keeps the header and the table in step.
- Horizon-era evidence (`docs/horizon/notes.md`, `VALIDATION.md`) ran on the retired Horizon engine against the 8.0.29 jar. It is history, not Sunrise evidence, and no row rests on it.
- Engine rows rest on the engine audit of Sunrise `814d486` (`docs/engine-checks.md` in the coordination repository), whose family numbers the notes quote.
- Unit tests: the nine rules tests in `src/runtime.rs` run with `cargo test`; they cover the drop and growth logic only and do not make a hook row Same.
- Multiplayer rows are checked on a dedicated test server with two clients.
- Run `python3 tools/parity_counts.py` for the figures below.

## Slice 1: Horizon parity

The inferium crop and essence loop the Horizon port carried: data and assets exist, the game logic is not wired.

| ID | Area | Feature | Status | Notes |
|---|---|---|---|---|
| 1C1 | Crops | Inferium Crop block (ages 0-7, flower outline, empty collision) | Untested | `data/mysticalagriculture/sunrise/block/inferium_crop.json`, carried from the Horizon 0.2.1 port; no Sunrise check has run. |
| 1C2 | Crops | Inferium Seeds place the crop at age 0 | Untested | `inferium_seeds.json` with `block`; carried from the Horizon 0.2.1 port; no Sunrise check has run. |
| 1I1 | Items | Inferium Essence | Untested | `inferium_essence.json`; carried from the Horizon 0.2.1 port; no Sunrise check has run. |
| 1I2 | Items | Inferium Ingot | Untested | `inferium_ingot.json`; carried from the Horizon 0.2.1 port; no Sunrise check has run. |
| 1I3 | Items | Prosperity Ingot (carried as a recipe input only) | Untested | `prosperity_ingot.json`; carried from the Horizon 0.2.1 port; no Sunrise check has run. Prosperity Shard and the rest of the prosperity chain are Slice 2. |
| 1R1 | Recipes | Inferium Seeds recipe | Untested | `data/mysticalagriculture/recipe/inferium_seeds.json`; carried from the Horizon 0.2.1 port; no Sunrise check has run. |
| 1R2 | Recipes | Inferium Ingot recipe | Untested | `recipe/inferium_ingot.json`; carried from the Horizon 0.2.1 port; no Sunrise check has run. |
| 1D1 | Drops | Carried crop loot table in the 26.3 dialect | Untested | `loot_table/blocks/inferium_crop.json`; carried from the Horizon 0.2.1 port; no Sunrise check has run. |
| 1D2 | Drops | Ripe-crop harvest counts (`runtime::harvest`) | Untested | Rules and nine unit tests in `src/runtime.rs`, carried from Horizon; no Sunrise run exists. |
| 1G1 | Growth | Crop growth at vanilla speed on farmland | Untested | Template crop random tick; not run on Sunrise. |
| 1G2 | Growth | Bone-meal refusal on mystical crops (`is_valid_bonemeal_target`) | Missing | No hook is registered in `src/lib.rs`. |
| 1A1 | Assets | Textures, models and block state load with no missing-texture line | Untested | `assets/mysticalagriculture/`; no game log read. |
| 1A2 | Assets | English language file | Untested | `assets/mysticalagriculture/lang/`; carries five keys. |

## Slice 2: Foundations and ores

Raw materials, storage blocks, ores and the worldgen that places them.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Items | Prosperity Shard | Missing | Not carried by the Horizon port. |
| Items | Prosperity Gemstone and Nugget | Missing | Not carried by the Horizon port. |
| Items | Inferium Nugget | Missing | Not carried by the Horizon port. |
| Blocks | Inferium, Prosperity and other storage blocks | Missing | Per-block rows are split from the 9.0.12 registry when the audit starts. |
| Blocks | Inferium Ore (stone, deepslate) | Missing | Stone and deepslate templates; engine-checks family 10: available. |
| Blocks | Prosperity Ore (stone, deepslate) | Missing | As above. |
| Blocks | Nether and End ore variants | Missing | Nether and end templates; engine-checks family 10: available. |
| Worldgen | Configured and placed features for each ore | Missing | Data-only `data/<ns>/worldgen/`. |
| Worldgen | Biome modifiers (`neoforge:add_features`) | Missing | Data-only `data/<ns>/neoforge/biome_modifier/`. |
| Worldgen | Config toggles gating each ore | Missing | A workaround at the pin: a custom `LoadCondition` backed by the Common config (engine-checks family 10). |
| Items | Essence fuels (burn times) | Missing | `minecraft:cooking_fuel` item component (engine-checks family 6: available). |
| Items | Mystical Fertilizer | Missing | Not carried by the Horizon port. |
| Tags | Mineable and tool-tier block tags for ores | Missing | Not carried by the Horizon port. |
| Tags | Item and block tags the original ships (`c:` ore and ingot tags) | Missing | Tags ignore top-level load conditions (engine-checks family 11, limit 3). |
| Client | Crop flower tint | Missing | Needs `register_block_tint_sources` (engine-checks family 14: available). |
| Creative | Creative tab with the mod's items | Missing | Needs `data/<ns>/sunrise/creative_tab/*.json` (engine-checks family 15: available). |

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
| Drops | Farmland-tier bonus seed chance | Missing | `block_drops` plus `loot_drops` for explosions (engine-checks family 1). |
| Drops | Secondary seed drop | Missing | Tier rule from the original's crop settings. |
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
| Drops | Bonus seed and secondary seed rules for tiers 4 and 5 | Missing | As in Slice 4. |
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
| Drops | Each crop's resource drop through its loot table | Missing | 26.3 loot dialect, as the inferium table. |
| Config | Per-crop enable flags and the `crop_enabled` load condition | Missing | Needs `register_load_condition`; unknown condition ids refuse the whole recipe load (engine-checks family 11, limit 2). |
| Client | Per-crop tint of the crop flower and the essence item | Missing | `register_block_tint_sources` and `register_item_tint_sources` (engine-checks family 14: available). |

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
