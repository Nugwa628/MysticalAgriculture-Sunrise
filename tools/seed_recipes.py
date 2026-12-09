#!/usr/bin/env python3
"""Generate the seed infusion recipes of Mystical Agriculture crops (MA-3, D-MA3-A).

Mystical Agriculture 9.0.12 builds one `mysticalagriculture:infusion` recipe per crop at runtime
(MIT, BlakeBr0/MysticalAgriculture, branch `26.1`, commit c1597f2, `crafting/DynamicRecipeManager.java`
`makeSeedRecipe`). This tool writes the same recipes as data files, because Sunrise has no runtime
recipe injection. The shape is upstream's: the altar input is the crafting seed of the crop's type,
the eight pedestal ingredients alternate the crop's material and its tier essence, `[M, E, M, E, M, E,
M, E]`, and the result is the crop's seeds under the id `<name>_seeds_infusion`.

The in-repo crop list `CROPS` is empty until Slice 6 registers the resource crops. Slice 6 fills it.

Run: python3 -I tools/seed_recipes.py [--self-test | --check | --write]
  --self-test  check the shape against a fixture for `stone`, plus the refusals; no files are read.
  --check      compare data/mysticalagriculture/recipe/*_seeds_infusion.json with `CROPS`; exit 1 on a
               missing, differing or unexpected file (no writes).
  --write      write the files for `CROPS` and remove unexpected `*_seeds_infusion.json` files.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
MOD = "mysticalagriculture"
RECIPE_DIR = f"data/{MOD}/recipe"
SUFFIX = "_seeds_infusion"
INFUSION_TYPE = f"{MOD}:infusion"

# `CropType.getCraftingSeedItem` (lib/ModCorePlugin.java:48-49); the mob seed base is Slice 7's.
CRAFTING_SEEDS = {
    "resource": f"{MOD}:prosperity_seed_base",
    "mob": f"{MOD}:soulium_seed_base",
}

# Each crop is {name, essence, material, type}: a bare name, the tier essence's item id, the material's
# item id or "#tag", and "resource" or "mob". Slice 6 adds the resource crops here.
CROPS: list[dict[str, str]] = []

_NAME = re.compile(r"^[a-z0-9_]+$")
_INGREDIENT = re.compile(r"^#?[a-z0-9_.-]+:[a-z0-9_./-]+$")


def _validate(crop: dict[str, str]) -> None:
    missing = {"name", "essence", "material", "type"} - crop.keys()
    if missing:
        raise ValueError(f"crop {crop.get('name', '?')!r} lacks {sorted(missing)}")
    if not _NAME.match(crop["name"]):
        raise ValueError(f"crop name {crop['name']!r} must be a bare lower-case name")
    if crop["type"] not in CRAFTING_SEEDS:
        raise ValueError(f"crop {crop['name']!r} has unknown type {crop['type']!r}")
    if not _INGREDIENT.match(crop["material"]):
        raise ValueError(f"crop {crop['name']!r} material {crop['material']!r} is not an id or #tag")
    if not _INGREDIENT.match(crop["essence"]) or crop["essence"].startswith("#"):
        raise ValueError(f"crop {crop['name']!r} essence {crop['essence']!r} is not an item id")


def emit(crops: list[dict[str, str]]) -> dict[str, dict]:
    """The recipe file for every crop, keyed by its path under the package root."""
    files: dict[str, dict] = {}
    for crop in crops:
        _validate(crop)
        path = f"{RECIPE_DIR}/{crop['name']}{SUFFIX}.json"
        if path in files:
            raise ValueError(f"crop {crop['name']!r} is listed twice")
        material, essence = crop["material"], crop["essence"]
        files[path] = {
            "type": INFUSION_TYPE,
            "input": CRAFTING_SEEDS[crop["type"]],
            "ingredients": [material, essence] * 4,
            "result": {"id": f"{MOD}:{crop['name']}_seeds"},
        }
    return files


def _json(value: object) -> bytes:
    return (json.dumps(value, indent=2) + "\n").encode()


def _on_disk() -> list[str]:
    return sorted(
        path.relative_to(ROOT).as_posix() for path in (ROOT / RECIPE_DIR).glob(f"*{SUFFIX}.json")
    )


def check() -> int:
    wanted = emit(CROPS)
    pending = 0
    for path, recipe in sorted(wanted.items()):
        file = ROOT / path
        if not file.is_file():
            pending += 1
            print("missing " + path)
        elif file.read_bytes() != _json(recipe):
            pending += 1
            print("differs " + path)
    for path in _on_disk():
        if path not in wanted:
            pending += 1
            print("unexpected " + path)
    print(f"{len(wanted)} seed infusion recipes, {pending} pending")
    return 1 if pending else 0


def write() -> int:
    wanted = emit(CROPS)
    for path in _on_disk():
        if path not in wanted:
            (ROOT / path).unlink()
            print("remove " + path)
    for path, recipe in sorted(wanted.items()):
        file = ROOT / path
        if file.is_file() and file.read_bytes() == _json(recipe):
            continue
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(_json(recipe))
        print("write " + path)
    print(f"{len(wanted)} seed infusion recipes")
    return 0


STONE_FIXTURE = {
    f"{RECIPE_DIR}/stone{SUFFIX}.json": {
        "type": "mysticalagriculture:infusion",
        "input": "mysticalagriculture:prosperity_seed_base",
        "ingredients": [
            "minecraft:stone", "mysticalagriculture:inferium_essence",
            "minecraft:stone", "mysticalagriculture:inferium_essence",
            "minecraft:stone", "mysticalagriculture:inferium_essence",
            "minecraft:stone", "mysticalagriculture:inferium_essence",
        ],
        "result": {"id": "mysticalagriculture:stone_seeds"},
    }
}


def self_test() -> int:
    stone = {
        "name": "stone",
        "essence": f"{MOD}:inferium_essence",
        "material": "minecraft:stone",
        "type": "resource",
    }
    failures: list[str] = []

    def expect(label: str, ok: bool) -> None:
        print(("  ok   " if ok else "  FAIL ") + label)
        if not ok:
            failures.append(label)

    got = emit([stone])
    expect("stone matches the fixture", got == STONE_FIXTURE)
    recipe = got[f"{RECIPE_DIR}/stone{SUFFIX}.json"]
    expect("eight ingredients alternate material and essence", recipe["ingredients"] == ["minecraft:stone", f"{MOD}:inferium_essence"] * 4)
    expect("the empty list emits nothing", emit([]) == {})
    expect("a tag material is kept as written", emit([{**stone, "name": "wood", "material": "#minecraft:logs"}])[f"{RECIPE_DIR}/wood{SUFFIX}.json"]["ingredients"][0] == "#minecraft:logs")
    expect("a mob crop takes the soulium seed base", emit([{**stone, "type": "mob"}])[f"{RECIPE_DIR}/stone{SUFFIX}.json"]["input"] == f"{MOD}:soulium_seed_base")
    for label, bad in (
        ("an unknown type", {**stone, "type": "plant"}),
        ("a namespaced name", {**stone, "name": f"{MOD}:stone"}),
        ("a missing essence", {k: v for k, v in stone.items() if k != "essence"}),
        ("a tag as the essence", {**stone, "essence": "#c:essences"}),
        ("a bare material", {**stone, "material": "stone"}),
    ):
        try:
            emit([bad])
            refused = False
        except ValueError:
            refused = True
        expect(f"{label} is refused", refused)
    try:
        emit([stone, stone])
        refused = False
    except ValueError:
        refused = True
    expect("a duplicate name is refused", refused)
    print(f"seed_recipes self-test: {len(failures)} failure(s)")
    return 1 if failures else 0


def main() -> int:
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--self-test", action="store_true")
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--write", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    return check() if args.check else write()


if __name__ == "__main__":
    sys.exit(main())
