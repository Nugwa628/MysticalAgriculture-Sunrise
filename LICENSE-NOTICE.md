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
- `src/runtime.rs` is the Horizon port's clean-room Rust rewrite of the inferium crop's drop rules, unchanged.
- `tools/` and `docs/horizon/` are the Horizon port's tooling and notes, kept in the repository only.
- The Sunrise glue and seam in `src/lib.rs`, `src/support.rs`, and `src/seam.rs`, the manifest and the build setup are the Sunrise port's.

## Cucumber

Nothing from BlakeBr0's Cucumber library is carried. If a Cucumber recipe type or helper is implemented here later,
this section will credit it (Cucumber by BlakeBr0, MIT, branch `26.1`).

## Minecraft

No Mojang file is included. `data/minecraft/tags/` files, if any, only add this mod's ids to vanilla tags.
