# Licence notice: Mystical Agriculture for Sunrise

This mod is MIT. [LICENSE](LICENSE) carries the MIT permission text and the original creator's copyright line,
`Copyright (c) 2018 BlakeBr0`.

## Sources

| Source | Version | Licence | Role |
|---|---|---|---|
| Mystical Agriculture by BlakeBr0 (<https://github.com/BlakeBr0/MysticalAgriculture>) | branch `26.1`, release `9.0.12` | MIT | The original mod and the parity target |
| `mystical_agriculture` by AdLf0208 (<https://github.com/AdLf0208/mystical_agriculture>) | 0.2.1, `1ac086f` | MIT | The Horizon port this Sunrise port starts from |

## What came from where

- `assets/` and `data/` are the Horizon port's carried content: Mystical Agriculture's own textures, models,
  language file, recipes and loot, and the block and item declarations that name vanilla templates. The Horizon
  port read them from the Mystical Agriculture 8.0.29 jar, which declares `license="MIT"`.
- Slice 2 (ores, materials, farmland, fertilizers and crystals) is carried from Mystical Agriculture 9.0.12 at commit
  `c1597f2` of its `26.1` branch (MIT): the block and item models, textures, blockstates and item definitions are
  byte-identical (SHA-256 pinned in `tools/carry_content.py`), and the recipes, loot tables, tags, worldgen and
  language entries are rewritten from the same values in Minecraft 26.3's data dialect.
- Slice 3 (the Infusion Altar, the Infusion Pedestal, the Wand and the Prosperity Seed Base) is carried from the same
  commit the same way, with the outline shapes read from `InfusionAltarBlock` and `InfusionPedestalBlock`.
  `tools/seed_recipes.py` writes the seed infusion recipes in the shape of upstream's `DynamicRecipeManager`.
- Slice 4 (tiers 2 and 3, prudentium and tertium: materials, storage blocks and farmland) is carried from the same
  commit the same way, with the recipes, loot tables, tags and language entries rewritten from the same values.
- `src/runtime.rs` is the Horizon port's clean-room Rust rewrite of the inferium crop's drop rules, unchanged.
- `tools/` and `docs/horizon/` are the Horizon port's tooling and notes, kept in the repository only.
- The Sunrise glue and seam in `src/lib.rs`, `src/support.rs`, and `src/seam.rs`, the manifest and the build setup are the Sunrise port's.

## Cucumber

Cucumber by BlakeBr0 (<https://github.com/BlakeBr0/Cucumber>, branch `26.1`, commit `4f284ff`, MIT) is the library
behind Mystical Agriculture's ore blocks, reusable items and colour helpers. This port does not carry its code. It
re-implements, in Sunrise data and Rust, the behaviour Mystical Agriculture 9.0.12 takes from it:

- `BaseOreBlock`: the ore experience ranges, implemented via `BlockPart::exp_drop` in `src/ores.rs`.
- `BaseReusableItem`: the infusion crystals' use count, crafting remainder and tooltips.
- `ColorHelper`: the infusion crystal's saturation tint.
- `assets/mysticalagriculture/lang/en_us.json` carries three of Cucumber's English strings
  (`tooltip.cucumber.uses_left`, `tooltip.cucumber.one_use_left`, `tooltip.cucumber.unlimited_uses`).

## Minecraft

No Mojang file is included. `data/minecraft/tags/` files, if any, only add this mod's ids to vanilla tags.
