#!/usr/bin/env python3
"""Carry the inferium-tier slice of Mystical Agriculture 8.0.29 into this package.

The jar is the ATM10 one, resolved by SHA-1 from the pack's Crash Assistant
export (see ../SOURCE.md). Asset bytes are copied verbatim; the few data files
that 26.3 spells differently (item definitions, recipes, loot) are written from
the jar's own values, and the block/item declarations name vanilla templates.

Since the SDK format (2026-11-18) the content lives at the package root
(`assets/`, `data/`) beside `src/`: one flat `.smod` carries both halves, so
there is no `content/` folder and no second manifest any more.

MA-2 adds the foundations content (ores, materials, farmland, fertilizers,
crystals) from Mystical Agriculture 9.0.12 (MIT, BlakeBr0/MysticalAgriculture,
branch `26.1`, commit UPSTREAM_COMMIT) and three tooltip strings from Cucumber
(MIT, BlakeBr0/Cucumber, branch `26.1`, commit CUCUMBER_COMMIT). Its textures,
models, blockstates and item definitions are copied verbatim and pinned by
SHA-256 (UPSTREAM_SHA256). Its recipes, loot tables, tags, worldgen and
declarations are written here in Minecraft 26.3's dialect, from the same values.

MA-3 adds the Infusion Altar, the Infusion Pedestal, the Wand and the Prosperity Seed
Base from the same 9.0.12 commit: verbatim blockstates, models, item definitions and
textures pinned by SHA-256, plus declarations (with the exact outline shapes),
loot tables, recipes, the pickaxe tag entries, lang and the four creative-tab slots.

MA-4 adds tiers 2 and 3 (prudentium, tertium): their essence, ingot, nugget and gemstone items,
their storage blocks and farmlands, the 30 crafting recipes, loot tables, tags, lang and the
creative-tab slots, from the same 9.0.12 commit and in the same way as MA-2.

Run: python3 tools/carry_content.py [--jar PATH] [--upstream DIR] [--check]
  --jar PATH       the ATM10 jar for the MA-1 verbatim files.
  --upstream DIR   a checkout of BlakeBr0/MysticalAgriculture at UPSTREAM_COMMIT
                   for the MA-2 verbatim files; its bytes must match the pins.
  --print-pins     with --upstream: print the UPSTREAM_SHA256 literal and exit.
  --check          compare generated files on disk and verify carried verbatim
                   assets (pinned MA-2 files by SHA-256, MA-1 files by presence,
                   or by bytes when a source is given); exit 1 on a difference
                   (no writes).
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
JAR_SHA1 = "4a774506f65899683aa40b92fec972ddcc4fdc4f"
MOD = "mysticalagriculture"

# Bytes copied unchanged from the jar.
VERBATIM = [
    "assets/mysticalagriculture/blockstates/inferium_crop.json",
    *(
        f"assets/mysticalagriculture/models/block/mystical_resource_crop_{age}.json"
        for age in range(8)
    ),
    "assets/mysticalagriculture/models/block/inferium_crop.json",
    "assets/mysticalagriculture/models/item/inferium_seeds.json",
    "assets/mysticalagriculture/models/item/inferium_essence.json",
    "assets/mysticalagriculture/models/item/inferium_ingot.json",
    "assets/mysticalagriculture/models/item/prosperity_ingot.json",
    *(
        f"assets/mysticalagriculture/textures/block/mystical_resource_crop_{age}.png"
        for age in range(8)
    ),
    "assets/mysticalagriculture/textures/block/flower/inferium_flower.png",
    "assets/mysticalagriculture/textures/item/inferium_essence.png",
    "assets/mysticalagriculture/textures/item/inferium_ingot.png",
    "assets/mysticalagriculture/textures/item/prosperity_ingot.png",
    "assets/mysticalagriculture/textures/item/seeds/inferium_seeds.png",
]

ITEMS = ["inferium_seeds", "inferium_essence", "inferium_ingot", "prosperity_ingot"]

# Items the jar's own models/lang name, with the template each copies. Seeds use
# a plain item template and place their crop through `block`; the two
# materials are plain 64-stack items.
ITEM_DECLS = {
    "inferium_seeds": {
        "template": "minecraft:stick",
        "block": "mysticalagriculture:inferium_crop",
    },
    "inferium_essence": {"template": "minecraft:iron_nugget"},
    "inferium_ingot": {"template": "minecraft:iron_ingot"},
    "prosperity_ingot": {"template": "minecraft:iron_ingot"},
}

LANG = {
    "block.mysticalagriculture.inferium_crop": "Inferium Crop",
    "item.mysticalagriculture.inferium_seeds": "Inferium Seeds",
    "item.mysticalagriculture.inferium_essence": "Inferium Essence",
    "item.mysticalagriculture.inferium_ingot": "Inferium Ingot",
    "item.mysticalagriculture.prosperity_ingot": "Prosperity Ingot",
}

CROP_BLOCK = {
    "template": "minecraft:wheat",
    "item": False,
    "properties": {"hardness": 0.0},
    # MysticalCropBlock.SHAPE: a 4-pixel-high box for every age, no collision
    # (vanilla wheat's outline grows with the age; the jar's does not).
    "shapes": {"default": [[0.0, 0.0, 0.0, 1.0, 0.25, 1.0]]},
    "collision_shapes": {"default": []},
}

INFERIUM_SEEDS_RECIPE = {
    "type": "minecraft:crafting_shaped",
    "pattern": ["EEE", "ESE", "EEE"],
    "key": {
        "E": f"{MOD}:inferium_essence",
        "S": "minecraft:wheat_seeds",
    },
    "result": {"id": f"{MOD}:inferium_seeds", "count": 1},
}

INFERIUM_INGOT_RECIPE = {
    "type": "minecraft:crafting_shapeless",
    "ingredients": [
        f"{MOD}:prosperity_ingot",
        f"{MOD}:inferium_essence",
        f"{MOD}:inferium_essence",
    ],
    "result": {"id": f"{MOD}:inferium_ingot", "count": 1},
}

# The jar's getDrops for a crop on plain farmland: one seed at every age, and
# one essence plus one seed at age 7. The native half replaces this with the
# farmland-aware formula (the table is the content-only fallback).
#
# **26.3's dialect**, not 1.21.1's (the defect this slice fixes): the ripe crop is
# a singular `"condition": {"type": "minecraft:match_block", …}` — on the item
# entry and on the pool — where 1.21.1 wrote an array of `block_state_property`,
# and a pool has no `bonus_rolls` and spells its integral roll `1`. Compare
# `data/minecraft/loot_table/blocks/wheat.json` (the crop) and
# `acacia_button.json` (the pool) in the prepared 26.3 resources; `tools/data_shape.py`
# verifies every carried recipe and loot table stays in the 26.3 dialect.
RIPE = {
    "type": "minecraft:match_block",
    "blocks": f"{MOD}:inferium_crop",
    "state": {"age": "7"},
}

CROP_LOOT = {
    "type": "minecraft:block",
    "random_sequence": f"{MOD}:blocks/inferium_crop",
    "pools": [
        {
            "rolls": 1,
            "entries": [
                {
                    "type": "minecraft:alternatives",
                    "children": [
                        {
                            "type": "minecraft:item",
                            "condition": RIPE,
                            "name": f"{MOD}:inferium_essence",
                        },
                        {"type": "minecraft:item", "name": f"{MOD}:inferium_seeds"},
                    ],
                }
            ],
        },
        {
            "rolls": 1,
            "condition": RIPE,
            "entries": [{"type": "minecraft:item", "name": f"{MOD}:inferium_seeds"}],
        },
    ],
}


# ---------------------------------------------------------------------------
# MA-2: foundations (ores, materials, farmland, fertilizers, crystals).
# ---------------------------------------------------------------------------

UPSTREAM_COMMIT = "c1597f2b879291f5e69b5096c972061476af95ff"
CUCUMBER_COMMIT = "4f284ff00b08c43fd0c6deb7c7e4785f1277c3ed"

NS = MOD + ":"
SILK = "minecraft:tool/can_silk_touch"
SURVIVES = {"type": "minecraft:survives_explosion"}

MATERIALS = ("prosperity", "inferium", "soulium")
# Each essence-tier material stores as its raw form, its ingot and its gemstone.
RAW = {"prosperity": "prosperity_shard", "inferium": "inferium_essence", "soulium": "soulium_dust"}
RAW_BLOCK = {"prosperity": "prosperity_block", "inferium": "inferium_block", "soulium": "soulium_block"}

ORE_BLOCKS = [
    "prosperity_ore",
    "deepslate_prosperity_ore",
    "inferium_ore",
    "deepslate_inferium_ore",
    "soulium_ore",
]
STONE_BLOCKS = ["soulstone", "soulstone_cobble"]
RAW_BLOCKS = [RAW_BLOCK[m] for m in MATERIALS]
INGOT_BLOCKS = [f"{m}_ingot_block" for m in MATERIALS]
GEM_BLOCKS = [f"{m}_gemstone_block" for m in MATERIALS]
STORAGE_BLOCKS = RAW_BLOCKS + INGOT_BLOCKS + GEM_BLOCKS
FARMLAND = "inferium_farmland"
BLOCKS = ORE_BLOCKS + STONE_BLOCKS + STORAGE_BLOCKS + [FARMLAND]

NUGGETS = [f"{m}_nugget" for m in MATERIALS]
GEMSTONES = [f"{m}_gemstone" for m in MATERIALS]
PLAIN_ITEMS = ["prosperity_shard", *NUGGETS, *GEMSTONES, "soulium_dust"]
CRYSTALS = ["infusion_crystal", "master_infusion_crystal"]
# Tier 6 crops of Mystical Agradditions; the fertilizers step aside on them (an unregistered id is dropped).
ADDON_CROPS = ["awakened_draconium", "dragon_egg", "gaia_spirit", "nether_star", "neutronium", "nitro_crystal"]
FERTILIZERS = ["fertilized_essence", "mystical_fertilizer"]
ITEMS_2 = [*PLAIN_ITEMS, "soulium_ingot", *FERTILIZERS, *CRYSTALS]

# The shipped colour of the farmland tint: 0x748E00 with full alpha, as the signed int the
# game's item tint codec reads (vanilla's dark_oak_leaves item writes -12012264, 0xFF48B518).
FARMLAND_TINT = 0xFF748E00 - (1 << 32)

# Declarations (data/<mod>/sunrise/block, .../item) per §2.1 and §2.2 of docs/slices/ma-2.md.
BLOCK_DECLS_2: dict[str, dict] = {
    "prosperity_ore": {"template": "minecraft:lapis_ore"},
    "deepslate_prosperity_ore": {"template": "minecraft:deepslate_lapis_ore"},
    "inferium_ore": {"template": "minecraft:lapis_ore"},
    "deepslate_inferium_ore": {"template": "minecraft:deepslate_lapis_ore"},
    "soulium_ore": {"template": "minecraft:diamond_ore"},
    "soulstone": {"template": "minecraft:stone"},
    "soulstone_cobble": {"template": "minecraft:cobblestone"},
    FARMLAND: {"template": "minecraft:farmland"},
}
for _block in RAW_BLOCKS:
    BLOCK_DECLS_2[_block] = {
        "template": "minecraft:stone",
        "properties": {"hardness": 4.0, "explosion_resistance": 6.0},
    }
for _block in INGOT_BLOCKS + GEM_BLOCKS:
    BLOCK_DECLS_2[_block] = {"template": "minecraft:iron_block"}

ITEM_DECLS_2: dict[str, dict] = {item: {"template": "minecraft:iron_nugget"} for item in PLAIN_ITEMS}
ITEM_DECLS_2["soulium_ingot"] = {"template": "minecraft:iron_ingot"}
for _item in FERTILIZERS:
    ITEM_DECLS_2[_item] = {"template": "minecraft:stick"}
ITEM_DECLS_2["infusion_crystal"] = {
    "template": "minecraft:stick",
    "max_stack_size": 1,
    "components": {"minecraft:max_damage": 999, "minecraft:damage": 0},
}
ITEM_DECLS_2["master_infusion_crystal"] = {
    "template": "minecraft:stick",
    "max_stack_size": 1,
    "components": {"minecraft:enchantment_glint_override": True},
}

# ---------------------------------------------------------------------------
# MA-3: Infusion Altar, Infusion Pedestal, Wand, Prosperity Seed Base.
# ---------------------------------------------------------------------------

# Creative-tab order (D-MA3-E): the pedestal first, then the altar, as upstream lists them.
ALTAR_BLOCKS = ["infusion_pedestal", "infusion_altar"]
SEED_BASE = "prosperity_seed_base"
WAND = "wand"

# PEDESTAL_SHAPE and ALTAR_SHAPE in 16ths, in upstream's source order (block/Infusion{Pedestal,Altar}Block.java).
PEDESTAL_BOXES_16 = [
    (2, 0, 2, 5, 2, 5), (11, 0, 2, 14, 2, 5), (2, 0, 11, 5, 2, 14), (11, 0, 11, 14, 2, 14),
    (3, 2, 3, 13, 4, 13), (4, 4, 4, 12, 14, 12), (3, 14, 3, 13, 16, 5), (3, 14, 11, 13, 16, 13),
    (3, 14, 5, 5, 16, 11), (11, 14, 5, 13, 16, 11),
]
ALTAR_BOXES_16 = [
    (0, 0, 0, 16, 8, 16), (3, 13, 3, 13, 14, 13), (6, 10, 6, 10, 11, 10), (5, 11, 5, 11, 13, 11),
    (2, 13.5, 4, 3, 14.5, 12), (13, 13.5, 4, 14, 14.5, 12), (4, 13.5, 2, 12, 14.5, 3),
    (4, 13.5, 13, 12, 14.5, 14), (0.5, 8, 4, 4, 10, 12), (2, 8, 0.5, 14, 10, 4),
    (12, 8, 4, 15.5, 10, 12), (2, 8, 12, 14, 10, 15.5), (14, 8, 2, 15.5, 10, 4),
    (14, 8, 12, 15.5, 10, 14), (0.5, 8, 12, 2, 10, 14), (0.5, 8, 2, 2, 10, 4),
    (0.25, 8, 14, 2, 9, 15.75), (14, 8, 14, 15.75, 9, 15.75), (14, 8, 0.25, 15.75, 9, 2),
    (0.25, 8, 0.25, 2, 9, 2), (5, 8, 5, 11, 10, 11),
]


def _boxes(boxes_16: list[tuple]) -> list[list[float]]:
    return [[v / 16 for v in box] for box in boxes_16]


# Both blocks are BaseTileEntityBlock(id, STONE, 10.0F, 12.0F, true); the SDK requires a template, so stone carries them.
def _altar_block(boxes_16: list[tuple]) -> dict:
    return {
        "template": "minecraft:stone",
        "properties": {
            "hardness": 10.0,
            "explosion_resistance": 12.0,
            "requires_tool": True,
            "sounds": "minecraft:stone",
            "occludes": False,
        },
        "shapes": {"default": _boxes(boxes_16)},
    }


BLOCK_DECLS_3: dict[str, dict] = {
    "infusion_pedestal": _altar_block(PEDESTAL_BOXES_16),
    "infusion_altar": _altar_block(ALTAR_BOXES_16),
}
ITEM_DECLS_3: dict[str, dict] = {
    SEED_BASE: {"template": "minecraft:iron_nugget"},
    WAND: {"template": "minecraft:stick", "max_stack_size": 1},
}
ITEMS_3 = [SEED_BASE, WAND]

LANG_3 = {
    "block.mysticalagriculture.infusion_pedestal": "Infusion Pedestal",
    "block.mysticalagriculture.infusion_altar": "Infusion Altar",
    "item.mysticalagriculture.prosperity_seed_base": "Prosperity Seed Base",
    "item.mysticalagriculture.wand": "Wand",
    "tooltip.mysticalagriculture.activate_with_redstone": "Activate with a Wand or Redstone signal.",
}

# ---------------------------------------------------------------------------
# MA-4: tiers 2 and 3 (prudentium, tertium); docs/slices/ma-4.md.
# ---------------------------------------------------------------------------

TIERS_4 = ("prudentium", "tertium")
# CropTier.getEssenceItem of the tier below, as the tier-up and uncraft recipes name it.
LOWER_TIER = {"prudentium": "inferium", "tertium": "prudentium"}
# CropTier colours with full alpha, as signed ints (0xFF008C23, 0xFFB74900); ModCorePlugin.java:43-44.
TIER_TINT = {"prudentium": 0xFF008C23 - (1 << 32), "tertium": 0xFFB74900 - (1 << 32)}

RAW_BLOCKS_4 = [f"{t}_block" for t in TIERS_4]
INGOT_BLOCKS_4 = [f"{t}_ingot_block" for t in TIERS_4]
GEM_BLOCKS_4 = [f"{t}_gemstone_block" for t in TIERS_4]
STORAGE_BLOCKS_4 = RAW_BLOCKS_4 + INGOT_BLOCKS_4 + GEM_BLOCKS_4
FARMLANDS_4 = [f"{t}_farmland" for t in TIERS_4]
ESSENCES_4 = [f"{t}_essence" for t in TIERS_4]
INGOTS_4 = [f"{t}_ingot" for t in TIERS_4]
NUGGETS_4 = [f"{t}_nugget" for t in TIERS_4]
GEMSTONES_4 = [f"{t}_gemstone" for t in TIERS_4]
ITEMS_4 = [*ESSENCES_4, *INGOTS_4, *NUGGETS_4, *GEMSTONES_4]

BLOCK_DECLS_4: dict[str, dict] = {}
for _block in RAW_BLOCKS_4:
    BLOCK_DECLS_4[_block] = {
        "template": "minecraft:stone",
        "properties": {"hardness": 4.0, "explosion_resistance": 6.0},
    }
for _block in INGOT_BLOCKS_4 + GEM_BLOCKS_4:
    BLOCK_DECLS_4[_block] = {"template": "minecraft:iron_block"}
for _block in FARMLANDS_4:
    BLOCK_DECLS_4[_block] = {"template": "minecraft:farmland"}

ITEM_DECLS_4: dict[str, dict] = {item: {"template": "minecraft:iron_nugget"} for item in ITEMS_4}
for _item in INGOTS_4:
    ITEM_DECLS_4[_item] = {"template": "minecraft:iron_ingot"}

LANG_4: dict[str, str] = {}
for _t in TIERS_4:
    _name = _t.capitalize()
    LANG_4[f"block.{MOD}.{_t}_block"] = f"{_name} Block"
    LANG_4[f"block.{MOD}.{_t}_ingot_block"] = f"{_name} Ingot Block"
    LANG_4[f"block.{MOD}.{_t}_gemstone_block"] = f"{_name} Gemstone Block"
    LANG_4[f"block.{MOD}.{_t}_farmland"] = f"{_name} Farmland"
    for _kind in ("essence", "ingot", "nugget", "gemstone"):
        LANG_4[f"item.{MOD}.{_t}_{_kind}"] = f"{_name} {_kind.capitalize()}"
# CropTier.getDisplayName keys (en_us.json:355-357); tier 1's was missing (finding F1).
for _level in (1, 2, 3):
    LANG_4[f"cropTier.{MOD}.{_level}"] = str(_level)


# Creative tab order (§2.7, §4.4): upstream order, ids that exist at this slice only; each tier family sits after its inferium entry.
CREATIVE_TAB_ITEMS = [
    "prosperity_block",
    "inferium_block",
    *RAW_BLOCKS_4,
    "soulium_block",
    "prosperity_ingot_block",
    "inferium_ingot_block",
    *INGOT_BLOCKS_4,
    "soulium_ingot_block",
    "prosperity_gemstone_block",
    "inferium_gemstone_block",
    *GEM_BLOCKS_4,
    "soulium_gemstone_block",
    FARMLAND,
    *FARMLANDS_4,
    *ORE_BLOCKS,
    *STONE_BLOCKS,
    *ALTAR_BLOCKS,
    "prosperity_shard",
    "inferium_essence",
    *ESSENCES_4,
    "prosperity_ingot",
    "inferium_ingot",
    *INGOTS_4,
    "soulium_ingot",
    "prosperity_nugget",
    "inferium_nugget",
    *NUGGETS_4,
    "soulium_nugget",
    "prosperity_gemstone",
    "inferium_gemstone",
    *GEMSTONES_4,
    "soulium_gemstone",
    SEED_BASE,
    "soulium_dust",
    *CRYSTALS,
    *FERTILIZERS,
    WAND,
    "inferium_seeds",
]

LANG_2 = {
    "itemGroup.mysticalagriculture": "Mystical Agriculture",
    "block.mysticalagriculture.prosperity_block": "Prosperity Block",
    "block.mysticalagriculture.inferium_block": "Inferium Block",
    "block.mysticalagriculture.soulium_block": "Soulium Block",
    "block.mysticalagriculture.prosperity_ingot_block": "Prosperity Ingot Block",
    "block.mysticalagriculture.inferium_ingot_block": "Inferium Ingot Block",
    "block.mysticalagriculture.soulium_ingot_block": "Soulium Ingot Block",
    "block.mysticalagriculture.prosperity_gemstone_block": "Prosperity Gemstone Block",
    "block.mysticalagriculture.inferium_gemstone_block": "Inferium Gemstone Block",
    "block.mysticalagriculture.soulium_gemstone_block": "Soulium Gemstone Block",
    "block.mysticalagriculture.inferium_farmland": "Inferium Farmland",
    "block.mysticalagriculture.prosperity_ore": "Prosperity Ore",
    "block.mysticalagriculture.deepslate_prosperity_ore": "Deepslate Prosperity Ore",
    "block.mysticalagriculture.inferium_ore": "Inferium Ore",
    "block.mysticalagriculture.deepslate_inferium_ore": "Deepslate Inferium Ore",
    "block.mysticalagriculture.soulium_ore": "Soulium Ore",
    "block.mysticalagriculture.soulstone": "Soulstone",
    "block.mysticalagriculture.soulstone_cobble": "Cobbled Soulstone",
    "item.mysticalagriculture.prosperity_shard": "Prosperity Shard",
    "item.mysticalagriculture.soulium_ingot": "Soulium Ingot",
    "item.mysticalagriculture.prosperity_nugget": "Prosperity Nugget",
    "item.mysticalagriculture.inferium_nugget": "Inferium Nugget",
    "item.mysticalagriculture.soulium_nugget": "Soulium Nugget",
    "item.mysticalagriculture.prosperity_gemstone": "Prosperity Gemstone",
    "item.mysticalagriculture.inferium_gemstone": "Inferium Gemstone",
    "item.mysticalagriculture.soulium_gemstone": "Soulium Gemstone",
    "item.mysticalagriculture.soulium_dust": "Soulium Dust",
    "item.mysticalagriculture.infusion_crystal": "Infusion Crystal",
    "item.mysticalagriculture.master_infusion_crystal": "Master Infusion Crystal",
    "item.mysticalagriculture.fertilized_essence": "Fertilized Essence",
    "item.mysticalagriculture.mystical_fertilizer": "Mystical Fertilizer",
    "tooltip.mysticalagriculture.tier": "Tier: %s",
    "tooltip.mysticalagriculture.fertilized_essence_chance": "%s Drop Chance",
    "tooltip.mysticalagriculture.mystical_fertilizer": "Instantly grows a crop or sapling.",
    # Cucumber (MIT, BlakeBr0/Cucumber 26.1 @ CUCUMBER_COMMIT): the crystal's tooltips.
    "tooltip.cucumber.uses_left": "%s Uses Left",
    "tooltip.cucumber.one_use_left": "1 Use Left",
    "tooltip.cucumber.unlimited_uses": "Unlimited Uses",
}


def _id(name: str) -> str:
    return NS + name


def _ore_loot(ore: str, drop: str, low: int, high: int, sequence: bool) -> dict:
    table: dict = {"type": "minecraft:block"}
    if sequence:
        table["random_sequence"] = f"{MOD}:blocks/{ore}"
    table["pools"] = [
        {
            "rolls": 1,
            "entries": [
                {
                    "type": "minecraft:alternatives",
                    "children": [
                        {"type": "minecraft:item", "condition": SILK, "name": _id(ore)},
                        {
                            "type": "minecraft:item",
                            "modifier": [
                                {
                                    "type": "minecraft:set_count",
                                    "count": {"type": "minecraft:uniform", "min": low, "max": high},
                                },
                                {
                                    "type": "minecraft:apply_bonus",
                                    "enchantment": "minecraft:fortune",
                                    "formula": "minecraft:ore_drops",
                                },
                                {"type": "minecraft:explosion_decay"},
                            ],
                            "name": _id(drop),
                        },
                    ],
                }
            ],
        }
    ]
    return table


def _self_loot(block: str) -> dict:
    return {
        "type": "minecraft:block",
        "pools": [
            {
                "rolls": 1,
                "condition": SURVIVES,
                "entries": [{"type": "minecraft:item", "name": _id(block)}],
            }
        ],
    }


SOULSTONE_LOOT = {
    "type": "minecraft:block",
    "pools": [
        {
            "rolls": 1,
            "entries": [
                {
                    "type": "minecraft:alternatives",
                    "children": [
                        {"type": "minecraft:item", "condition": SILK, "name": _id("soulstone")},
                        {
                            "type": "minecraft:item",
                            "condition": SURVIVES,
                            "name": _id("soulstone_cobble"),
                        },
                    ],
                }
            ],
        }
    ],
}

def _farmland_loot(farmland: str, essence: str) -> dict:
    """InfusedFarmlandBlock's table: itself under silk touch, else dirt plus a 25% pop of its tier's essence."""
    return {
        "type": "minecraft:block",
        "pools": [
            {
                "rolls": 1,
                "entries": [
                    {
                        "type": "minecraft:alternatives",
                        "children": [
                            {"type": "minecraft:item", "condition": SILK, "name": _id(farmland)},
                            {
                                "type": "minecraft:item",
                                "modifier": [{"type": "minecraft:explosion_decay"}],
                                "name": "minecraft:dirt",
                            },
                        ],
                    }
                ],
            },
            {
                "rolls": 1,
                "condition": {"type": "minecraft:inverted", "term": SILK},
                "entries": [
                    {
                        "type": "minecraft:item",
                        "condition": {"type": "minecraft:random_chance", "chance": 0.25},
                        "name": _id(essence),
                    }
                ],
            },
        ],
    }


def _loot_tables() -> dict[str, dict]:
    tables = {
        "prosperity_ore": _ore_loot("prosperity_ore", "prosperity_shard", 1, 4, False),
        "deepslate_prosperity_ore": _ore_loot(
            "deepslate_prosperity_ore", "prosperity_shard", 1, 4, False
        ),
        "inferium_ore": _ore_loot("inferium_ore", "inferium_essence", 2, 4, True),
        "deepslate_inferium_ore": _ore_loot(
            "deepslate_inferium_ore", "inferium_essence", 2, 4, False
        ),
        "soulium_ore": _ore_loot("soulium_ore", "soulium_dust", 1, 3, False),
        "soulstone": SOULSTONE_LOOT,
        FARMLAND: _farmland_loot(FARMLAND, "inferium_essence"),
    }
    for block in ["soulstone_cobble", *STORAGE_BLOCKS, *ALTAR_BLOCKS, *STORAGE_BLOCKS_4]:
        tables[block] = _self_loot(block)
    for tier in TIERS_4:
        tables[f"{tier}_farmland"] = _farmland_loot(f"{tier}_farmland", f"{tier}_essence")
    return tables


def _shaped(pattern: list[str], key: dict[str, str], result: str, count: int = 1) -> dict:
    return {
        "type": "minecraft:crafting_shaped",
        "pattern": pattern,
        "key": key,
        "result": {"id": _id(result), "count": count},
    }


def _shapeless(ingredients: list[str], result: str, count: int = 1, group: str | None = None) -> dict:
    recipe: dict = {"type": "minecraft:crafting_shapeless"}
    if group is not None:
        recipe["group"] = group
    recipe["ingredients"] = ingredients
    recipe["result"] = {"id": _id(result), "count": count}
    return recipe


def _smelting(ingredient: str, result: str) -> dict:
    return {
        "type": "minecraft:smelting",
        "ingredient": ingredient,
        "result": {"id": _id(result)},
        "experience": 0.1,
        "cookingtime": 200,
    }


def _nine(item: str, result: str) -> dict:
    return _shaped(["###", "###", "###"], {"#": _id(item)}, result)


def _uncraft(item: str, result: str) -> dict:
    return _shapeless([_id(item)], result, 9)


def _recipes() -> dict[str, dict]:
    r: dict[str, dict] = {}
    # Prosperity.
    shard = _id("prosperity_shard")
    r["prosperity_ingot"] = _shaped([" # ", "#I#", " # "], {"#": shard, "I": "#c:ingots/iron"}, "prosperity_ingot")
    r["prosperity_gemstone"] = _shaped(
        [" # ", "#G#", " # "], {"#": shard, "G": "#c:gems/diamond"}, "prosperity_gemstone"
    )
    r["prosperity_shard_smelted"] = _smelting("#c:ores/prosperity", "prosperity_shard")
    r["inferium_essence_smelted"] = _smelting("#c:ores/inferium", "inferium_essence")
    r["soulium_dust_smelted"] = _smelting("#c:ores/soulium", "soulium_dust")
    r["soulstone_smelted"] = _smelting(_id("soulstone_cobble"), "soulstone")
    # Storage chains: 9 raw <-> block, 9 ingots <-> ingot block, 9 gemstones <-> gemstone block.
    for m in MATERIALS:
        r[RAW_BLOCK[m]] = _nine(RAW[m], RAW_BLOCK[m])
        r[f"{RAW_BLOCK[m]}_uncraft"] = _uncraft(RAW_BLOCK[m], RAW[m])
        r[f"{m}_ingot_block"] = _nine(f"{m}_ingot", f"{m}_ingot_block")
        r[f"{m}_ingot_block_uncraft"] = _uncraft(f"{m}_ingot_block", f"{m}_ingot")
        r[f"{m}_gemstone_block"] = _nine(f"{m}_gemstone", f"{m}_gemstone_block")
        r[f"{m}_gemstone_block_uncraft"] = _uncraft(f"{m}_gemstone_block", f"{m}_gemstone")
        r[f"{m}_ingot_recraft"] = _nine(f"{m}_nugget", f"{m}_ingot")
        r[f"{m}_ingot_uncraft"] = _uncraft(f"{m}_ingot", f"{m}_nugget")
    # The tier upgrades: prosperity plus two of the tier's raw material.
    for m in ("inferium", "soulium"):
        raw = _id(RAW[m])
        r[f"{m}_gemstone"] = _shapeless([_id("prosperity_gemstone"), raw, raw], f"{m}_gemstone")
    r["soulium_ingot"] = _shapeless(
        [_id("prosperity_ingot"), _id("soulium_dust"), _id("soulium_dust")], "soulium_ingot"
    )
    # Crystal and fertilizers.
    essence = _id("inferium_essence")
    r["infusion_crystal"] = _shaped(
        ["%#%", "#X#", "%#%"],
        {"#": shard, "%": essence, "X": "#c:gems/diamond"},
        "infusion_crystal",
    )
    r["mystical_fertilizer"] = _shaped(
        ["%#%", "#X#", "%#%"],
        {"#": "minecraft:bone_meal", "%": essence, "X": "#c:gems/diamond"},
        "mystical_fertilizer",
        4,
    )
    r["mystical_fertilizer_better"] = _shaped(
        ["%#%", "#X#", "%#%"],
        {"#": _id("fertilized_essence"), "%": essence, "X": "#c:gems/diamond"},
        "mystical_fertilizer",
        8,
    )
    # Farmland.
    r["inferium_farmland"] = _shapeless(
        [essence, "minecraft:farmland"], FARMLAND, group=f"{MOD}:farmland"
    )
    r["farmland_till"] = {
        "type": f"{MOD}:farmland_till",
        "group": f"{MOD}:farmland_till",
        "ingredients": ["#minecraft:hoes", "minecraft:dirt"],
        "result": {"id": "minecraft:farmland", "count": 1},
    }
    r["inferium_farmland_till"] = {
        "type": f"{MOD}:farmland_till",
        "group": f"{MOD}:farmland_till",
        "ingredients": ["#minecraft:hoes", essence, "minecraft:dirt"],
        "result": {"id": _id(FARMLAND), "count": 1},
    }
    r.update(_recipes_3())
    r.update(_recipes_4())
    return r


def _recipes_3() -> dict[str, dict]:
    """The four MA-3 crafting recipes, as upstream writes them (two spell the type without a namespace)."""
    gold_altar = {"G": "#c:ingots/gold", "C": "minecraft:red_wool", "S": "minecraft:stone"}
    return {
        "infusion_altar": _shaped(["GCG", " S ", "SSS"], gold_altar, "infusion_altar"),
        "infusion_pedestal": _shaped(["GCG", " S ", " S "], gold_altar, "infusion_pedestal"),
        WAND: {
            "type": "crafting_shaped",
            "pattern": ["  E", " S ", "R  "],
            "key": {"S": "#c:rods/wooden", "R": "#c:stones", "E": _id("inferium_essence")},
            "result": {"id": _id(WAND)},
        },
        SEED_BASE: {
            "type": "crafting_shaped",
            "pattern": [" # ", "#X#", " # "],
            "key": {"#": _id("prosperity_shard"), "X": "minecraft:wheat_seeds"},
            "result": {"id": _id(SEED_BASE)},
        },
    }


def _recipes_4() -> dict[str, dict]:
    """The 30 crafting recipes of prudentium and tertium (15 per tier), as upstream writes them."""
    r: dict[str, dict] = {}
    for t in TIERS_4:
        lower = LOWER_TIER[t]
        essence = _id(f"{t}_essence")
        r[f"{t}_essence"] = _shaped(
            [" # ", "#X#", " # "],
            {"#": _id(f"{lower}_essence"), "X": "#mysticalagriculture:infusion_crystals"},
            f"{t}_essence",
        )
        r[f"{t}_essence_uncraft"] = _shapeless([essence], f"{lower}_essence", 4)
        r[f"{t}_block_combine"] = _shaped(
            [" # ", "#X#", " # "],
            {"#": _id(f"{lower}_block"), "X": _id("master_infusion_crystal")},
            f"{t}_block",
        )
        r[f"{t}_block"] = _nine(f"{t}_essence", f"{t}_block")
        r[f"{t}_block_uncraft"] = _uncraft(f"{t}_block", f"{t}_essence")
        r[f"{t}_ingot"] = _shapeless([_id("prosperity_ingot"), essence, essence], f"{t}_ingot")
        r[f"{t}_ingot_block"] = _nine(f"{t}_ingot", f"{t}_ingot_block")
        r[f"{t}_ingot_block_uncraft"] = _uncraft(f"{t}_ingot_block", f"{t}_ingot")
        r[f"{t}_ingot_recraft"] = _nine(f"{t}_nugget", f"{t}_ingot")
        r[f"{t}_ingot_uncraft"] = _uncraft(f"{t}_ingot", f"{t}_nugget")
        r[f"{t}_gemstone"] = _shapeless([_id("prosperity_gemstone"), essence, essence], f"{t}_gemstone")
        r[f"{t}_gemstone_block"] = _nine(f"{t}_gemstone", f"{t}_gemstone_block")
        r[f"{t}_gemstone_block_uncraft"] = _uncraft(f"{t}_gemstone_block", f"{t}_gemstone")
        r[f"{t}_farmland"] = _shapeless([essence, "minecraft:farmland"], f"{t}_farmland", group=f"{MOD}:farmland")
        r[f"{t}_farmland_till"] = {
            "type": f"{MOD}:farmland_till",
            "group": f"{MOD}:farmland_till",
            "ingredients": ["#minecraft:hoes", essence, "minecraft:dirt"],
            "result": {"id": _id(f"{t}_farmland"), "count": 1},
        }
    return r


def _tag(values: list[str]) -> dict:
    return {"values": values}


def _tags() -> dict[str, dict]:
    """Tag files keyed by path under data/ (block/ and item/ are the 26.3 folder names)."""
    tags: dict[str, dict] = {}
    ids = [_id(b) for b in ORE_BLOCKS]

    # minecraft: block tags.
    farmlands = [FARMLAND, *FARMLANDS_4]
    tags["minecraft/tags/block/mineable/pickaxe"] = _tag(
        [
            _id(b)
            for b in RAW_BLOCKS + RAW_BLOCKS_4 + INGOT_BLOCKS + INGOT_BLOCKS_4 + GEM_BLOCKS + GEM_BLOCKS_4
            + ORE_BLOCKS + STONE_BLOCKS + ALTAR_BLOCKS
        ]
    )
    tags["minecraft/tags/block/mineable/shovel"] = _tag([_id(b) for b in farmlands])
    tags["minecraft/tags/block/needs_iron_tool"] = _tag(
        [_id("prosperity_ore"), _id("deepslate_prosperity_ore"), *(_id(b) for b in GEM_BLOCKS + GEM_BLOCKS_4)]
    )
    tags["minecraft/tags/block/needs_stone_tool"] = _tag(
        [_id("inferium_ore"), _id("deepslate_inferium_ore"), *(_id(b) for b in INGOT_BLOCKS + INGOT_BLOCKS_4)]
    )
    tags["minecraft/tags/block/supports_crops"] = _tag([_id(b) for b in farmlands])
    tags["minecraft/tags/block/grows_crops"] = _tag([_id(b) for b in farmlands])
    tags["minecraft/tags/block/crops"] = _tag(["#mysticalagriculture:crops"])
    tags["minecraft/tags/item/enchantable/durability"] = _tag([_id("infusion_crystal")])

    tags["mysticalagriculture/tags/block/crops"] = _tag([_id("inferium_crop")])
    tags["mysticalagriculture/tags/block/addon_crops"] = _tag(
        [f"mysticalagradditions:{c}_crop" for c in ADDON_CROPS]
    )
    tags["mysticalagriculture/tags/item/infusion_crystals"] = _tag([_id(c) for c in CRYSTALS])
    tags["mysticalagriculture/tags/item/inferium_tool_materials"] = _tag([_id("inferium_ingot")])
    tags["mysticalagriculture/tags/item/repairs_inferium_armor"] = _tag([_id("inferium_ingot")])
    tags["mysticalagriculture/tags/item/soulium_tool_materials"] = _tag([_id("soulium_ingot")])
    for t in TIERS_4:
        tags[f"mysticalagriculture/tags/item/{t}_tool_materials"] = _tag([_id(f"{t}_ingot")])
        tags[f"mysticalagriculture/tags/item/repairs_{t}_armor"] = _tag([_id(f"{t}_ingot")])

    # c: tags shared by the block and item folders (a block item has its block's id).
    stone = [_id("prosperity_ore"), _id("inferium_ore")]
    deepslate = [_id("deepslate_prosperity_ore"), _id("deepslate_inferium_ore")]
    for kind in ("block", "item"):
        base = f"c/tags/{kind}"
        tags[f"{base}/ores"] = _tag([f"#c:ores/{m}" for m in ("inferium", "prosperity", "soulium")])
        tags[f"{base}/ores/prosperity"] = _tag([_id("prosperity_ore"), _id("deepslate_prosperity_ore")])
        tags[f"{base}/ores/inferium"] = _tag([_id("inferium_ore"), _id("deepslate_inferium_ore")])
        tags[f"{base}/ores/soulium"] = _tag([_id("soulium_ore")])
        tags[f"{base}/ores_in_ground/stone"] = _tag(stone)
        tags[f"{base}/ores_in_ground/deepslate"] = _tag(deepslate)
        tags[f"{base}/ores_in_ground/soulstone"] = _tag([_id("soulium_ore")])
        tags[f"{base}/ore_rates/singular"] = _tag(ids)
        names = [
            ("prosperity_shard", "prosperity_block"),
            ("prosperity_ingot", "prosperity_ingot_block"),
            ("prosperity_gemstone", "prosperity_gemstone_block"),
            ("inferium_essence", "inferium_block"),
            ("inferium_ingot", "inferium_ingot_block"),
            ("inferium_gemstone", "inferium_gemstone_block"),
            ("soulium_dust", "soulium_block"),
            ("soulium_ingot", "soulium_ingot_block"),
            ("soulium_gemstone", "soulium_gemstone_block"),
            *((f"{t}_{kind}", f"{t}_block" if kind == "essence" else f"{t}_{kind}_block")
              for t in TIERS_4 for kind in ("essence", "ingot", "gemstone")),
        ]
        tags[f"{base}/storage_blocks"] = _tag(sorted(f"#c:storage_blocks/{n}" for n, _ in names))
        for name, block in names:
            tags[f"{base}/storage_blocks/{name}"] = _tag([_id(block)])
    for group, suffix in (("gems", "gemstone"), ("ingots", "ingot"), ("nuggets", "nugget")):
        materials = [*MATERIALS, *TIERS_4]
        tags[f"c/tags/item/{group}"] = _tag([f"#c:{group}/{m}" for m in materials])
        for m in materials:
            tags[f"c/tags/item/{group}/{m}"] = _tag([_id(f"{m}_{suffix}")])
    tags["c/tags/item/fertilizers"] = _tag([_id(f) for f in FERTILIZERS])
    return tags


def _ore_feature(material: str) -> dict:
    return {
        "type": "minecraft:ore",
        "discard_chance_on_air_exposure": 0.0,
        "size": 8,
        "targets": [
            {
                "state": _id(f"{material}_ore"),
                "target": {
                    "predicate_type": "minecraft:tag_match",
                    "tag": "minecraft:stone_ore_replaceables",
                },
            },
            {
                "state": _id(f"deepslate_{material}_ore"),
                "target": {
                    "predicate_type": "minecraft:tag_match",
                    "tag": "minecraft:deepslate_ore_replaceables",
                },
            },
        ],
    }


# Sunrise feature configs are flat records of scalars (sunrise-mod-api parts/features.rs:236-257): upstream's one block_match target, flattened.
SOULSTONE_FEATURE = {
    "type": _id("soulstone"),
    "discard_chance_on_air_exposure": 0.0,
    "size": 64,
    "target": "minecraft:netherrack",
    "state": _id("soulstone"),
}


def _placed(feature: str, count: int, low: int, high: int) -> dict:
    return {
        "feature": _id(feature),
        "placement": [
            {"type": "minecraft:count", "count": count},
            {"type": "minecraft:in_square"},
            {
                "type": "minecraft:height_range",
                "height": {
                    "type": "minecraft:uniform",
                    "min_inclusive": {"absolute": low},
                    "max_inclusive": {"absolute": high},
                },
            },
            {"type": "minecraft:biome"},
        ],
    }


def _biome_modifier(feature: str, biomes: str, step: str) -> dict:
    return {
        "type": "neoforge:add_features",
        "biomes": biomes,
        "features": _id(feature),
        "step": step,
    }


# Verbatim MA-2 assets (copied unchanged from upstream resources/ at UPSTREAM_COMMIT).
def _upstream_assets() -> list[str]:
    base = f"assets/{MOD}"
    paths = []
    for block in BLOCKS:
        paths.append(f"{base}/blockstates/{block}.json")
        if block != FARMLAND:
            paths.append(f"{base}/items/{block}.json")
            paths.append(f"{base}/models/block/{block}.json")
            if not block.startswith("deepslate_"):
                paths.append(f"{base}/textures/block/{block}.png")
    for block in STORAGE_BLOCKS_4:
        paths += [
            f"{base}/blockstates/{block}.json",
            f"{base}/items/{block}.json",
            f"{base}/models/block/{block}.json",
            f"{base}/textures/block/{block}.png",
        ]
    paths += [f"{base}/blockstates/{block}.json" for block in FARMLANDS_4]
    for item in ITEMS_4:
        paths += [f"{base}/items/{item}.json", f"{base}/models/item/{item}.json", f"{base}/textures/item/{item}.png"]
    for block in ALTAR_BLOCKS:
        paths += [f"{base}/blockstates/{block}.json", f"{base}/items/{block}.json", f"{base}/models/block/{block}.json"]
    paths += [f"{base}/textures/block/{t}.png" for t in ("infusion_altar_bottom", "infusion_altar_side", "infusion_pedestal_top")]
    for item in ITEMS_3:
        paths += [f"{base}/items/{item}.json", f"{base}/models/item/{item}.json", f"{base}/textures/item/{item}.png"]
    paths.append(f"{base}/models/block/infused_farmland.json")
    paths.append(f"{base}/models/block/infused_farmland_moist.json")
    for item in ITEMS_2:
        paths.append(f"{base}/items/{item}.json")
        paths.append(f"{base}/models/item/{item}.json")
        paths.append(f"{base}/textures/item/{item}.png")
    return sorted(paths)


# SHA-256 of every verbatim MA-2 file, so `--check` needs neither the jar nor a clone.
UPSTREAM_SHA256: dict[str, str] = {
    "assets/mysticalagriculture/blockstates/deepslate_inferium_ore.json": "951bfb09e529d98c0ecb9ff3520e86ff8a87b78a69defd41582fd575837131f9",
    "assets/mysticalagriculture/blockstates/deepslate_prosperity_ore.json": "e076cd5db24c10448f75e885cefd01d241eb11b6f1223b43fd5efafd51ab09b7",
    "assets/mysticalagriculture/blockstates/inferium_block.json": "e3ab27b4c46f0cc3ab2384dd8b5fa4fcad49e7455303c0d46f346e0b771c50fb",
    "assets/mysticalagriculture/blockstates/inferium_farmland.json": "37d56d363c2d52248bbd1092a048a094c3cbfff5f69e4cf0fc253d251524a9c7",
    "assets/mysticalagriculture/blockstates/inferium_gemstone_block.json": "0e25f189f895ac4529dac4ff49c5f2d54499a319272f714a993a734293cc7e96",
    "assets/mysticalagriculture/blockstates/inferium_ingot_block.json": "4c3c9e794c0d0679895022f6b4b073d52115064c90678a989231ad0f57d0c829",
    "assets/mysticalagriculture/blockstates/inferium_ore.json": "cdd3a4d6d9ca7aedd03b51e87be69416ea0a4ae25e4b8bf49a9681eb194b375d",
    "assets/mysticalagriculture/blockstates/infusion_altar.json": "1bba1580e7a0b2d14cc1f2d64cb4a3ad7c04372a3d258c6ab92c160457c2ec59",
    "assets/mysticalagriculture/blockstates/infusion_pedestal.json": "f4e6eea8328999ba1bc3c7fb3ea33bdffdf2397ba9d47dc460330db382b02d60",
    "assets/mysticalagriculture/blockstates/prosperity_block.json": "20d4a5ae3cdf31973b9967ec2d82658cda7ce1c83bfd2e79a92c256db7d35a15",
    "assets/mysticalagriculture/blockstates/prosperity_gemstone_block.json": "1f4a074e96b55e2d50658a68cf0d36ff2e63a121e4fc8df6c38f06fb27d18c32",
    "assets/mysticalagriculture/blockstates/prosperity_ingot_block.json": "8cbbc34fe84dd939871f877ae9b8502b7756e509798cf4a3c969aaabe88930c5",
    "assets/mysticalagriculture/blockstates/prosperity_ore.json": "7f34fa45b59ed9f9549ec06eeb9c6dc3f6d16fbcfb1b7256cffc8e2c85adf2ad",
    "assets/mysticalagriculture/blockstates/prudentium_block.json": "bd2ffcb313ab34986ff838c1bea8e5a813a1d68f6ab27217fb8da00f40a59025",
    "assets/mysticalagriculture/blockstates/prudentium_farmland.json": "37d56d363c2d52248bbd1092a048a094c3cbfff5f69e4cf0fc253d251524a9c7",
    "assets/mysticalagriculture/blockstates/prudentium_gemstone_block.json": "61e85ddff4cf867173a24898a7effa3be62f69ba74443018b318a63aa67ec2de",
    "assets/mysticalagriculture/blockstates/prudentium_ingot_block.json": "4435e8f3755db00d4cb8683712609c71bc411d1cd4a04513901a5d67ca690bd7",
    "assets/mysticalagriculture/blockstates/soulium_block.json": "2bac68ee436b42a2950777d7e161762dd26cf0fb8a62e6de8602dec9b61e6b1a",
    "assets/mysticalagriculture/blockstates/soulium_gemstone_block.json": "951ee5d8188955cc33244c9dc13998ef67e3fc1533747ca3d2a79486d68069dc",
    "assets/mysticalagriculture/blockstates/soulium_ingot_block.json": "2b7652c00ab74e13cb355e1c495bc8af037ba91bd9f80bced6ec7779ea0c3a99",
    "assets/mysticalagriculture/blockstates/soulium_ore.json": "e780a4b2cb21787da7f5d3590238a6df5884463c85e4d5f2ab429809bcba2e18",
    "assets/mysticalagriculture/blockstates/soulstone.json": "2b7e2d87d99178ae200682176d633953a79edf95cfc1b2a0b8c07b0aa8ed0562",
    "assets/mysticalagriculture/blockstates/soulstone_cobble.json": "cb83ba68c01621e523899e0cf6b0dfab9081e348a09fff84a139b600dccaf1d0",
    "assets/mysticalagriculture/blockstates/tertium_block.json": "aaf7cd1e160e890b50e775256548bc0eb722fa884b0bad75b9c9ebd5d92a6c93",
    "assets/mysticalagriculture/blockstates/tertium_farmland.json": "367559e145bb4cef3cff3a8ccf4e39dd26df5ff480ce8ac135753563a901c8e6",
    "assets/mysticalagriculture/blockstates/tertium_gemstone_block.json": "f164ef68fd624bb848ff008ac18a49067e58f77e9c0d458bf9af2b1e041e043a",
    "assets/mysticalagriculture/blockstates/tertium_ingot_block.json": "011539adb775d725d42c4be5c925ad28e5471fb6b75d2a5c485f0395bfff87bf",
    "assets/mysticalagriculture/items/deepslate_inferium_ore.json": "c4d3d6db979328ff0cedf2fc015f487dba9abee0f8444beda8490f1c26bd4263",
    "assets/mysticalagriculture/items/deepslate_prosperity_ore.json": "50d70344f464c76893f026f83d2552e130a2d4edc216e6345de3da0175e5dd70",
    "assets/mysticalagriculture/items/fertilized_essence.json": "4963779a26b34ce2177c5aa30f1a5db6bb7554b96ef21626eb9fe65f65f4f927",
    "assets/mysticalagriculture/items/inferium_block.json": "2b837b8f415823ed550212a143d67eaa09120e5b464866463c14c50baa215610",
    "assets/mysticalagriculture/items/inferium_gemstone.json": "333ac8ca803b131eaa05dfcd76e6549e86e72b8cfd8726c060057c920fdb90e8",
    "assets/mysticalagriculture/items/inferium_gemstone_block.json": "5b0c54a9be1442ce24a2148cff7eb6652f8c6080062899877d93dfff348f334f",
    "assets/mysticalagriculture/items/inferium_ingot_block.json": "a30c62e6c40b018fae8e5bea23f9db7203e662055e0b94189f5282adf78ca678",
    "assets/mysticalagriculture/items/inferium_nugget.json": "326499e624db98ae497dd927757be10b38295658cc44a379cf23cd4cfd264b92",
    "assets/mysticalagriculture/items/inferium_ore.json": "181d23b1a434ee6d3bea7784abbd2642243d0fd2c9487c52dbc02b78c8c6277e",
    "assets/mysticalagriculture/items/infusion_altar.json": "e42783b0599287d03559907a83f8d341e7a2e2163017f65e3e6395caeeb0cc7a",
    "assets/mysticalagriculture/items/infusion_crystal.json": "5c1d2fe5d30f26329ed7c51426ad6bb74360a1ae64b01182a8af3b87e8ee5fa1",
    "assets/mysticalagriculture/items/infusion_pedestal.json": "f0616ce7efadd81153494fbaa1617e2f89de3aaf6935b7a88c6cbae3550b2441",
    "assets/mysticalagriculture/items/master_infusion_crystal.json": "e703b280cf719ed97a72b9ebaef967fce115c410044af2de47428a111ff9cc70",
    "assets/mysticalagriculture/items/mystical_fertilizer.json": "28d5e29fe0efc7c3dcf190c6b18edac543b2a20ecac7e685d0c01fe3f7ad0a0a",
    "assets/mysticalagriculture/items/prosperity_block.json": "24992213de7123c76c0b4c54225d12aaea143e96e6cd1be971d95f32b19c70b6",
    "assets/mysticalagriculture/items/prosperity_gemstone.json": "f8dd43fea61d864fc4173b5a35199decd584cb61788515eb8d54e0a8705b24f3",
    "assets/mysticalagriculture/items/prosperity_gemstone_block.json": "6c51777074c2d64ec3c781edb17f9d7ea68f595c4d5568a19efb1152f309d6c7",
    "assets/mysticalagriculture/items/prosperity_ingot_block.json": "57e95ed258639e5a0dbe9d2afe86f883062e96f2bd6540113d11fac5fe6daaa8",
    "assets/mysticalagriculture/items/prosperity_nugget.json": "a62fcf8a2745240c42b17870de2e02c1b136094cb8fa29101da8a106b5ed5e08",
    "assets/mysticalagriculture/items/prosperity_ore.json": "e9ac3fee5404dbf149e038aefc06b83182d35ffcef6fd7da74590ca13c3dfc0c",
    "assets/mysticalagriculture/items/prosperity_seed_base.json": "07510e0138a8f605cd78d63f9277a87f33b3f347ed9f50e1bac9871919ef9d8e",
    "assets/mysticalagriculture/items/prosperity_shard.json": "6fd3cb6684cd73221f3e0b9fc9830c6d1bb8826cd445356a27630a0a00428c17",
    "assets/mysticalagriculture/items/prudentium_block.json": "2274e0755a6ed7711d37c045253bdfa1a6db9ce78f4a06db7d2bb4600e1d4dca",
    "assets/mysticalagriculture/items/prudentium_essence.json": "3e8d925a0be9abfc69731b2153a1c5da98d0b4e571dd20159bad1b647c08235f",
    "assets/mysticalagriculture/items/prudentium_gemstone.json": "035b4d1cdd471f8cebc1006a3a9bd1e8d8770844dc888886d1f11c5e147c1f1f",
    "assets/mysticalagriculture/items/prudentium_gemstone_block.json": "58af86048322809e2e02fb4a41063a689244aee22fc49a48810d6dd6a9830eef",
    "assets/mysticalagriculture/items/prudentium_ingot.json": "574d628c0900b0f20d182fb860bdf29384862d014264f3ea82865ce9583e32b8",
    "assets/mysticalagriculture/items/prudentium_ingot_block.json": "2c40effb5b791b7975ada8d9651d2ce36110bda4fbed8b33baa03c8411573ea5",
    "assets/mysticalagriculture/items/prudentium_nugget.json": "f99bd5932ec4742e5b8187adae24ecf55cf81cc1946dd8b336ddc76aa029cf28",
    "assets/mysticalagriculture/items/soulium_block.json": "671e6213c554303435556ec9e83c9a751f45af4b83a7ef585534e8d636ca9259",
    "assets/mysticalagriculture/items/soulium_dust.json": "4f5e7c17cc5317ca021c1db351cb42a68b9d8c2cd87850a4432fbb10d424c7c0",
    "assets/mysticalagriculture/items/soulium_gemstone.json": "12a9e878015c5f6e2e7bf020548d4f089b495dc0e628a1f926de7b55bc6431ec",
    "assets/mysticalagriculture/items/soulium_gemstone_block.json": "1c4a91222fd273543fec9999754e72bca65d72be4fd3857815a22cbed2a1083f",
    "assets/mysticalagriculture/items/soulium_ingot.json": "3fc4d5e6945f1f3d9641e6d8aa17ecf1230553e945ff8657dc7f34cf34f54dc8",
    "assets/mysticalagriculture/items/soulium_ingot_block.json": "a559275f2a799b37b26220bb526a2a7f585492de0537b8b5f0af5eca9b2d3668",
    "assets/mysticalagriculture/items/soulium_nugget.json": "b2f5a1435e0dc65e2e94e341a2d9ffa1c7f7024cc172466e11c1d2078516a87b",
    "assets/mysticalagriculture/items/soulium_ore.json": "e32b71e35ce4e16c5ca111f61641cb05d60efad8e9c496f7169ed13c36bb807f",
    "assets/mysticalagriculture/items/soulstone.json": "e6fe61d6675cac2ac693d8bfae48eef47d76e36ab42ebf1da32aa66a12983af5",
    "assets/mysticalagriculture/items/soulstone_cobble.json": "c865e5933a66bdccbe3be3774d283b9e9ea6e60a09bf2f176184cef092bd420c",
    "assets/mysticalagriculture/items/tertium_block.json": "ee04339f27a83ee5f71b78f6a0d1c03610ec17a4c49875d528a556ea525cfa53",
    "assets/mysticalagriculture/items/tertium_essence.json": "81d1ebf7e129f2d05caa0bbe4a0df919965947fd36c2d5022cf5ebfcc834a331",
    "assets/mysticalagriculture/items/tertium_gemstone.json": "3d4ad3afc7cd783ce97e678625b9be6844b2249369a222abefd34a476498df3d",
    "assets/mysticalagriculture/items/tertium_gemstone_block.json": "c8bcc707c983caee43f11d9cada7dd46347f27f9e7a407da7ce67fac4d38abf7",
    "assets/mysticalagriculture/items/tertium_ingot.json": "912464bb9f2f828da169ddb55938a3b4acd6ad985d86c87c47d7aeaf79c25a28",
    "assets/mysticalagriculture/items/tertium_ingot_block.json": "caf23a31723bad8f765ae02b2a220c3dc07bed15d53759476833580b5e6aa613",
    "assets/mysticalagriculture/items/tertium_nugget.json": "f59ba43d0b818f008ba80bf724d13cf70780cdc5f953a4bd574a19045d2a56c6",
    "assets/mysticalagriculture/items/wand.json": "78a6b1d64e5828bad39808e62dba9a89ae0d1f7797bd61660c20499371cbc7a1",
    "assets/mysticalagriculture/models/block/deepslate_inferium_ore.json": "fa5be6624b1fddb677519fb5418adb218a97b0f8a4d58c37ac3c9bdc3802dc3a",
    "assets/mysticalagriculture/models/block/deepslate_prosperity_ore.json": "7d438f7dbb7fc66ebc13b160bcad2c67be571500eef8e21674011809cbc993b6",
    "assets/mysticalagriculture/models/block/inferium_block.json": "1b6aaf9dd95eb05eea19127f6a998462318ecb798833d81cc28f46bf3854d30b",
    "assets/mysticalagriculture/models/block/inferium_gemstone_block.json": "99065d28b4fcf4dc9944963926d8006a7ae2075bcdd5c194244843a60fcda5f0",
    "assets/mysticalagriculture/models/block/inferium_ingot_block.json": "0722325681cb92bff8f2dd26554da01978f656e70f29a0e0be5c9b7f06ad5952",
    "assets/mysticalagriculture/models/block/inferium_ore.json": "722a3bfdcff9fc4c3dc9869afe0426de4afbce8c026a35b1be9d05710e0d39a4",
    "assets/mysticalagriculture/models/block/infused_farmland.json": "3da8feb263f8b48444d12799a80f79d7eee41c87384fad41f532ea15c71c4bad",
    "assets/mysticalagriculture/models/block/infused_farmland_moist.json": "092047e2d033dc8830a0f7862b7fa031ac6dccd0c9e403e51cb711c065328579",
    "assets/mysticalagriculture/models/block/infusion_altar.json": "00807dd309df3e8fcbac1618e55f8e751303c50d2ad149a5089a7db64bd51fce",
    "assets/mysticalagriculture/models/block/infusion_pedestal.json": "cee829cc88614a7555ac9471a7cdd0c444d72b143eaa430fe6de10a477161ce8",
    "assets/mysticalagriculture/models/block/prosperity_block.json": "7f69c83476c6f2b7c44ea1c973d44f52f8c91ef96b98bbf262458fc1f995d7ef",
    "assets/mysticalagriculture/models/block/prosperity_gemstone_block.json": "a5152a2e832287ffed27bd877505f655c9e93775a46c1d3caf68ef555a36a553",
    "assets/mysticalagriculture/models/block/prosperity_ingot_block.json": "0d4de3b22d47e0c40a829c793e63f3cd4e27f4a81ad31f91c4ae5d4c92e0d68c",
    "assets/mysticalagriculture/models/block/prosperity_ore.json": "1b66da2256c7acbb4b2a35fa4045a9262e139876ce69779183d083f94d2bd40a",
    "assets/mysticalagriculture/models/block/prudentium_block.json": "1ec812e4ace9b65ccb7741792139407480a43cd98c0945d3a4a33b5ac7f5c402",
    "assets/mysticalagriculture/models/block/prudentium_gemstone_block.json": "b63ae891c0b8a35a8b798d0c153b91e68a2be7a69c6f6ac2eaeaf5d386add78e",
    "assets/mysticalagriculture/models/block/prudentium_ingot_block.json": "1c5eee439f1fd91f61333c3125bd616826d09680c4c7802ac5d55e6c9912355d",
    "assets/mysticalagriculture/models/block/soulium_block.json": "25080af375c1c019b7b2f4938a8efc5d99d9c84e9c2cc405745bb33662d3b1af",
    "assets/mysticalagriculture/models/block/soulium_gemstone_block.json": "1d64b8d72bc9f0772448b91bb55ec25cea47d1f8b897b81e53595d14e4d395a7",
    "assets/mysticalagriculture/models/block/soulium_ingot_block.json": "9a34710b22d73e19566788e68f01bfc801beebbd07cfff46897dd74171d2f187",
    "assets/mysticalagriculture/models/block/soulium_ore.json": "27b41d416251ac6ec9a79c41cb5ca329009cf9e7323ffaa5f83f5ab8960b42a6",
    "assets/mysticalagriculture/models/block/soulstone.json": "8f0edd1736d83e33837652e08f2adc552adbcc777f2aad08b0e3856ca17cd592",
    "assets/mysticalagriculture/models/block/soulstone_cobble.json": "7aab93b0e920c922f5bf9fc1a3fc67196e2b9d7c255fb7e763f6daa511a504e2",
    "assets/mysticalagriculture/models/block/tertium_block.json": "00acb30640f0e31b60c6dfa821d7e3053ea5afb3c3c9e43b52a8862114074ab3",
    "assets/mysticalagriculture/models/block/tertium_gemstone_block.json": "4e28e60bf95a6a4d3920c7d56462cf60f8074055c8753a8e4c32ef6748f95152",
    "assets/mysticalagriculture/models/block/tertium_ingot_block.json": "8f6540c140985ed4dd05c01028864fc44f447847906d5999e7672551d9f952a2",
    "assets/mysticalagriculture/models/item/fertilized_essence.json": "2c734d0f8838c7c5c5860722d126a2fa9a875b73524cb859e60d33271b59f1f0",
    "assets/mysticalagriculture/models/item/inferium_gemstone.json": "e050718203979bee2b19f4e2e47d15c5dfdd34596f054bbad94b207cc950c7bb",
    "assets/mysticalagriculture/models/item/inferium_nugget.json": "41cb02a3786eb84ed1ac8c5e271ce7bca002c7167df5bedb27d1c7c64feace30",
    "assets/mysticalagriculture/models/item/infusion_crystal.json": "539471760eb2cf05638b20eec36e50e6728f060289c9d265e71bd47b5cefdd38",
    "assets/mysticalagriculture/models/item/master_infusion_crystal.json": "e3100f52b86aeff756bc6d1ac1e1300170d64a2886f9d09a8ad9e205d337ce45",
    "assets/mysticalagriculture/models/item/mystical_fertilizer.json": "2d1bce392700f8e8dee9083203f22e10a8c4a56f9d07dea9fb2fd5853558e39c",
    "assets/mysticalagriculture/models/item/prosperity_gemstone.json": "d8757a07db1d10457e12300f16f1cb58cc64f24d9f76b3343d5c5807244f6011",
    "assets/mysticalagriculture/models/item/prosperity_nugget.json": "7f494c6d58026f8a65e7d2e5e5712c90b36814fd63484aa1e9bff1b179802fc6",
    "assets/mysticalagriculture/models/item/prosperity_seed_base.json": "3102608539bc93d27687620931aa446ba0a6c186f3b69048d846f4fb4f32c7f5",
    "assets/mysticalagriculture/models/item/prosperity_shard.json": "15c674c791e30f1e6055928db0a83f55d0d3767b264113192b3ef0f5b46756da",
    "assets/mysticalagriculture/models/item/prudentium_essence.json": "ad4e2cee5b131d08f47dd713df52facd834ffcd552299fe5a2cab7151bf351a7",
    "assets/mysticalagriculture/models/item/prudentium_gemstone.json": "55549ae1c3ef72ce11029f4e089500622ac5ac1f6b998f7add944a0c618a04f5",
    "assets/mysticalagriculture/models/item/prudentium_ingot.json": "5e003055f9aacc0619552fecda41a4b931e41226b2529dd4354bbda4217bd995",
    "assets/mysticalagriculture/models/item/prudentium_nugget.json": "6952b48bcecb001feeb5f20fb23dcf1be3f455c5cdd92438bda7117e8a87df45",
    "assets/mysticalagriculture/models/item/soulium_dust.json": "519503e09764139b10421533582f2d59f1257759ca6b61d09c56212828d2b4d2",
    "assets/mysticalagriculture/models/item/soulium_gemstone.json": "32d9485ce83c45058850b210c01a1bf205c11def2c019b9a34a7ed2daae4d6ad",
    "assets/mysticalagriculture/models/item/soulium_ingot.json": "f636c097a4e507e45a9cd7b3b73f95197cd328fcc2cdec88e31c2cde8c6f1ffd",
    "assets/mysticalagriculture/models/item/soulium_nugget.json": "5a9f83baa9fd72b4fbd232914cfd0a3240983773e0166eda792f0fbe3a1ff3b6",
    "assets/mysticalagriculture/models/item/tertium_essence.json": "7f94941353b55e5fc928067e6b8a36925c1adc080002f49717970152c343585a",
    "assets/mysticalagriculture/models/item/tertium_gemstone.json": "4b3bd3250de5b015f9e35b722ba250257d6c29319c731a7e625fdbffa118c345",
    "assets/mysticalagriculture/models/item/tertium_ingot.json": "d1c3e9c544ea4da868da4a48b7cb523e44e2eaf58961fcec2e6e76a2bb80d663",
    "assets/mysticalagriculture/models/item/tertium_nugget.json": "c2ac169b8b20682840e9af33aae7c1277adeec220e726962a6b16a73de23011a",
    "assets/mysticalagriculture/models/item/wand.json": "7cabaac4edbf5c07ec891d3d0c6c435c7b32b0a094cab0536e7f4ab6e3690584",
    "assets/mysticalagriculture/textures/block/inferium_block.png": "a2ccf3d9a13ac0754b582a0b2de8c41c54d7bffb0cfa2c1d7d87535bd1f25d9b",
    "assets/mysticalagriculture/textures/block/inferium_gemstone_block.png": "c3aec684f17abbc4987429577f89877eaa26058fedfc99bf2ede9089375ba83f",
    "assets/mysticalagriculture/textures/block/inferium_ingot_block.png": "5f8c02df0f2c6b2b1ef741d47d02ef4bbce25f0bbc8d57d5f93623189d84502e",
    "assets/mysticalagriculture/textures/block/inferium_ore.png": "4d2a448d99c663af4710a6b993c09ac678c3d5cdd912bfb08c5430255c041b90",
    "assets/mysticalagriculture/textures/block/infusion_altar_bottom.png": "45b6ec5cd61f6806d5ef0e6c4bd15e743f9b7ca617226bbfbda3c7defe0cc9ab",
    "assets/mysticalagriculture/textures/block/infusion_altar_side.png": "360d94b6708aa9fb563027d69f927cca61e2a314abf31266251a6e3158d70e35",
    "assets/mysticalagriculture/textures/block/infusion_pedestal_top.png": "b62f07b4d67c28b78df13da486606acc4eadf4d965caf216716a1fe7ad637825",
    "assets/mysticalagriculture/textures/block/prosperity_block.png": "3f9f40d5d47d99d186481471702ba7f6124128d0e3b1b92d4a8e31e9a0e5193c",
    "assets/mysticalagriculture/textures/block/prosperity_gemstone_block.png": "ee6eeff47876c752aebc993571b622667dd9f70fc0e6a01581aef1747a25c146",
    "assets/mysticalagriculture/textures/block/prosperity_ingot_block.png": "afacce4b6eece139896df010481e08bb524567b703fe88c177c6cd18f01965f0",
    "assets/mysticalagriculture/textures/block/prosperity_ore.png": "210c8fc279d68d9e5d31e492eac428e839a33defef695105092e1049a9a6ec7c",
    "assets/mysticalagriculture/textures/block/prudentium_block.png": "55e0c0279e38e70c187d04ee068ce7a0af9a7a6d52f03d834bd3365de2776bed",
    "assets/mysticalagriculture/textures/block/prudentium_gemstone_block.png": "47a8b452efb3ba8b37a01f8061073a8c1a47ecf85f90007bb6d7705e0e85889d",
    "assets/mysticalagriculture/textures/block/prudentium_ingot_block.png": "035fc0c3324388db709ca81279d86539f49e4ca232b0ee01079ed2044390f4b2",
    "assets/mysticalagriculture/textures/block/soulium_block.png": "5f549fa04c7eb1d6e085a6dd3f895b04fd42bf04584e78b703f4072c0a294232",
    "assets/mysticalagriculture/textures/block/soulium_gemstone_block.png": "804391a762862af7a78ce7632c56a2250ddada6c9fce0ab3a6f9459bf7f10c22",
    "assets/mysticalagriculture/textures/block/soulium_ingot_block.png": "191f48568cf707b48d61c57d8be2ca8ba68d46bc51a342f1b5087ab05c8181af",
    "assets/mysticalagriculture/textures/block/soulium_ore.png": "ca7c5d826e2f103ff96f31312f0da6409829e9ec4428900b36d39ae54796eb50",
    "assets/mysticalagriculture/textures/block/soulstone.png": "c4199fb765b2e91c390ca264ddf2c41d98914d4b624300e1c54baca8b53c304f",
    "assets/mysticalagriculture/textures/block/soulstone_cobble.png": "3979ccf033856330c94aacbfd97ec0464a88b0b19a022886d235305f24e42a04",
    "assets/mysticalagriculture/textures/block/tertium_block.png": "44275bf1c9c9858afcfa9d10940e97a7b1a850654ae024337fc440e8d7a4b34c",
    "assets/mysticalagriculture/textures/block/tertium_gemstone_block.png": "2fc85ad066f6a9f5e68c3233948df6f3a095124971475e95d4da95dbbb571d7b",
    "assets/mysticalagriculture/textures/block/tertium_ingot_block.png": "f8501dfcb440cd1b43c9f86b2b92b06da2d9505d35c1db57c85e4979f071e016",
    "assets/mysticalagriculture/textures/item/fertilized_essence.png": "e755589ea0227566b52684cf5987bd7fc1abbbf0f6105da96b75cd71ed9c038f",
    "assets/mysticalagriculture/textures/item/inferium_gemstone.png": "2f7018c6537c9dbd67a8dc5ac04cb83aeb88ee006b6df436e02cc1d7d6a62847",
    "assets/mysticalagriculture/textures/item/inferium_nugget.png": "fd6f3a19e6f29c0b36d7dbfb7e26a806924204fd59574cf000523e394a38d87f",
    "assets/mysticalagriculture/textures/item/infusion_crystal.png": "067be930207bc39c619dd4027fc16add4b0bb6f475e162958d6dc3372a894b88",
    "assets/mysticalagriculture/textures/item/master_infusion_crystal.png": "c326acc5d103c0204ceb6bdc681e743e7eb027181f7ba9068c99f7742dbc37e6",
    "assets/mysticalagriculture/textures/item/mystical_fertilizer.png": "746a0737a9f455381e7620d62242bfcfec027437e403f0f9dfa439b44dabd294",
    "assets/mysticalagriculture/textures/item/prosperity_gemstone.png": "488440da8669c999d63802253f87a29ad97e99f30efb2aa2a2f1249a2691a9a0",
    "assets/mysticalagriculture/textures/item/prosperity_nugget.png": "cff6a054975095aa6f5e5ff7bc1d946ac6f204e9637b8aa0490bab3e89058442",
    "assets/mysticalagriculture/textures/item/prosperity_seed_base.png": "0e24de88c87275adc413541072b25a8f70bab0d86c6c70a87bb4a84b30d396a6",
    "assets/mysticalagriculture/textures/item/prosperity_shard.png": "6f92af54d3f196ed0336f6bec6b09b40014137ed579929012e3bba09c7a62bd0",
    "assets/mysticalagriculture/textures/item/prudentium_essence.png": "579ef904f39b767711533294d3629891459ea9a9bc47750e8cc13ad2d2ff25ee",
    "assets/mysticalagriculture/textures/item/prudentium_gemstone.png": "313096751937aed0cf5f76d45b621a9b12faf52b131b7f208a45636647eb214d",
    "assets/mysticalagriculture/textures/item/prudentium_ingot.png": "6724238accac36bd21a5d01b9ff010da9147f41fd4789c4518cc0bafb55ec347",
    "assets/mysticalagriculture/textures/item/prudentium_nugget.png": "33f20cdd07d38d81095247fcc08e604bb8a811c4dbdacd6ab4e24de4161dfd9f",
    "assets/mysticalagriculture/textures/item/soulium_dust.png": "2e106915fc02a52579cec2a0dceee15649a1d2f03d269e4afd71649518a12bf5",
    "assets/mysticalagriculture/textures/item/soulium_gemstone.png": "91604f1b5b67c64e8ff029e46387c246c532dd539eb4fc67c191234ecff048cc",
    "assets/mysticalagriculture/textures/item/soulium_ingot.png": "338f41b228f3b5de36b5a8a84ac0bac2eaa005cb3c7983720872cc15b7ce5a69",
    "assets/mysticalagriculture/textures/item/soulium_nugget.png": "ed7d096eb681f1777da70237be514788aa3d4b691eaf33c1c11f3cf04782af25",
    "assets/mysticalagriculture/textures/item/tertium_essence.png": "15fe6725469b9d2a7494c68e6729728c57918fa63b51324fd90af9531b3e6c9d",
    "assets/mysticalagriculture/textures/item/tertium_gemstone.png": "a8d4c6669c3730bbb9232447c3e61266b8590b19cfa989b231fd23b576704eaa",
    "assets/mysticalagriculture/textures/item/tertium_ingot.png": "1cb4b814189034de0e79577d06225c74c1385eb99e8c6300040bc08faa933c19",
    "assets/mysticalagriculture/textures/item/tertium_nugget.png": "22124608186a7b73b51cf9633e2011aff480848c745de702be13b673e2ad79c3",
    "assets/mysticalagriculture/textures/item/wand.png": "9fbdcef430b81f260a187da6bc8b0e201e41e3587eb660c2d75373ce7dac2395",
}


def generated() -> dict[str, bytes]:
    """Every file the carry writes beyond the verbatim bytes."""
    files: dict[str, bytes] = {}
    for item in ITEMS:
        files[f"assets/{MOD}/items/{item}.json"] = _json(
            {"model": {"type": "minecraft:model", "model": f"{MOD}:item/{item}"}}
        )
    files[f"assets/{MOD}/lang/en_us.json"] = _json({**LANG, **LANG_2, **LANG_3, **LANG_4})
    files[f"data/{MOD}/sunrise/block/inferium_crop.json"] = _json(CROP_BLOCK)
    for item, decl in ITEM_DECLS.items():
        files[f"data/{MOD}/sunrise/item/{item}.json"] = _json(decl)
    files[f"data/{MOD}/recipe/inferium_seeds.json"] = _json(INFERIUM_SEEDS_RECIPE)
    files[f"data/{MOD}/recipe/inferium_ingot.json"] = _json(INFERIUM_INGOT_RECIPE)
    files[f"data/{MOD}/loot_table/blocks/inferium_crop.json"] = _json(CROP_LOOT)

    # MA-2.
    for block, decl in {**BLOCK_DECLS_2, **BLOCK_DECLS_3, **BLOCK_DECLS_4}.items():
        files[f"data/{MOD}/sunrise/block/{block}.json"] = _json(decl)
    for item, decl in {**ITEM_DECLS_2, **ITEM_DECLS_3, **ITEM_DECLS_4}.items():
        files[f"data/{MOD}/sunrise/item/{item}.json"] = _json(decl)
    files[f"data/{MOD}/sunrise/creative_tab/creative_tab.json"] = _json(
        {
            "title": "itemGroup.mysticalagriculture",
            "icon": _id("inferium_essence"),
            "items": [_id(name) for name in CREATIVE_TAB_ITEMS],
        }
    )
    files[f"assets/{MOD}/items/{FARMLAND}.json"] = _json(
        {
            "model": {
                "type": "minecraft:model",
                "model": f"{MOD}:block/infused_farmland",
                "tints": [{"type": "minecraft:constant", "value": FARMLAND_TINT}],
            }
        }
    )
    for tier in TIERS_4:
        files[f"assets/{MOD}/items/{tier}_farmland.json"] = _json(
            {
                "model": {
                    "type": "minecraft:model",
                    "model": f"{MOD}:block/infused_farmland",
                    "tints": [{"type": "minecraft:constant", "value": TIER_TINT[tier]}],
                }
            }
        )
    for name, table in _loot_tables().items():
        files[f"data/{MOD}/loot_table/blocks/{name}.json"] = _json(table)
    for name, recipe in _recipes().items():
        files[f"data/{MOD}/recipe/{name}.json"] = _json(recipe)
    for path, tag in _tags().items():
        namespace, rest = path.split("/", 1)
        files[f"data/{namespace}/{rest}.json"] = _json(tag)
    for material in ("inferium", "prosperity"):
        files[f"data/{MOD}/worldgen/feature/{material}_ore.json"] = _json(_ore_feature(material))
    files[f"data/{MOD}/worldgen/feature/soulstone.json"] = _json(SOULSTONE_FEATURE)
    placed = {
        "inferium_ore": (16, -32, 64),
        "prosperity_ore": (12, -60, 24),
        "soulstone": (4, 0, 128),
    }
    for name, (count, low, high) in placed.items():
        files[f"data/{MOD}/worldgen/placed_feature/{name}.json"] = _json(_placed(name, count, low, high))
    modifiers = {
        "inferium_ore": ("#minecraft:is_overworld", "underground_ores"),
        "prosperity_ore": ("#minecraft:is_overworld", "underground_ores"),
        "soulstone": ("#minecraft:is_nether", "raw_generation"),
    }
    for name, (biomes, step) in modifiers.items():
        files[f"data/{MOD}/neoforge/biome_modifier/{name}.json"] = _json(
            _biome_modifier(name, biomes, step)
        )
    return files


def _json(value: object) -> bytes:
    return (json.dumps(value, indent=2) + "\n").encode()


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _read_upstream(root: Path, name: str) -> bytes:
    return (root / "src/main/resources" / name).read_bytes()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--jar", type=Path, default=None)
    parser.add_argument("--upstream", type=Path, default=None)
    parser.add_argument("--print-pins", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()

    if args.print_pins:
        if args.upstream is None:
            print("carry_content.py: --print-pins needs --upstream DIR", file=sys.stderr)
            return 2
        pins = {name: _sha256(_read_upstream(args.upstream, name)) for name in _upstream_assets()}
        print("UPSTREAM_SHA256: dict[str, str] = {")
        for name, digest in pins.items():
            print(f'    "{name}": "{digest}",')
        print("}")
        return 0

    wanted = {**generated()}
    notes = ""
    if args.jar is not None:
        if not args.jar.exists():
            print(f"{args.jar}: file not found", file=sys.stderr)
            return 2
        digest = hashlib.sha1(args.jar.read_bytes()).hexdigest()
        if digest != JAR_SHA1:
            print(f"{args.jar}: SHA-1 {digest} is not the ATM10 file {JAR_SHA1}", file=sys.stderr)
            return 1
        with zipfile.ZipFile(args.jar) as jar:
            for name in VERBATIM:
                wanted[name] = jar.read(name)
        notes += f" (jar sha1 {digest})"
    if args.upstream is not None:
        for name in _upstream_assets():
            data = _read_upstream(args.upstream, name)
            if _sha256(data) != UPSTREAM_SHA256.get(name):
                print(f"{name}: upstream bytes do not match the pinned SHA-256", file=sys.stderr)
                return 1
            wanted[name] = data
        notes += f" (upstream {UPSTREAM_COMMIT[:7]})"

    if args.jar is None and args.upstream is None and not args.check:
        print("carry_content.py: --jar PATH or --upstream DIR is required without --check", file=sys.stderr)
        return 2

    changed = 0
    for name, data in sorted(wanted.items()):
        path = ROOT / name
        current = path.read_bytes() if path.exists() else None
        if current == data:
            continue
        changed += 1
        print(("would write " if args.check else "write ") + name)
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)

    if args.check:
        for name in sorted(VERBATIM):
            path = ROOT / name
            if name not in wanted and (not path.is_file() or path.stat().st_size == 0):
                changed += 1
                print("missing asset " + name)
        for name in _upstream_assets():
            path = ROOT / name
            if name in wanted:
                continue
            if not path.is_file():
                changed += 1
                print("missing asset " + name)
            elif _sha256(path.read_bytes()) != UPSTREAM_SHA256.get(name):
                changed += 1
                print("pinned asset differs " + name)
    verb = "pending" if args.check else "written"
    total = len({*wanted, *VERBATIM, *_upstream_assets()})
    print(f"{total} files, {changed} {verb}{notes}")
    return 1 if args.check and changed else 0


if __name__ == "__main__":
    raise SystemExit(main())
