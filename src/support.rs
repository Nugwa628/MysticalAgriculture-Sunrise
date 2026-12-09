//! The game-side glue for [`runtime`]: the crop's bone-meal Part, the two drop hooks and the harvest's random source.
use crate::runtime::{self, Ground};
use mod_api::{
    BlockDropsEvent, BlockKey, BlockMetadata, BlockPart, BlockState, HostBlockStates,
    IsBonemealSuccessEvent, IsValidBonemealTargetEvent, ItemDrop, ItemKey, ItemStack, LevelHost,
    LevelRandomHost, LevelSide, LootDropsEvent, Registrar, ServerHost,
};
use std::hash::{BuildHasher, RandomState};
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering};

/// The crop and the two items it drops, resolved once in [`register`].
struct Keys {
    crop: BlockKey,
    essence: ItemKey,
    seeds: ItemKey,
}

static KEYS: OnceLock<Keys> = OnceLock::new();

/// Resolve the crop and its drops by id and attach the crop's bone-meal Part.
pub fn register(r: &mut dyn Registrar) {
    let crop = r.block_key(runtime::CROP);
    let keys = Keys {
        crop,
        essence: r.item_key(runtime::ESSENCE),
        seeds: r.item_key(runtime::SEEDS),
    };
    let _ = KEYS.set(keys);
    r.block_part(crop, Crop);
}

/// The inferium crop's own Part: `MysticalCropBlock`'s bone-meal answers.
struct Crop;

#[mod_api::sunrise_part]
impl BlockPart for Crop {
    /// `isValidBonemealTarget`: a young crop takes the meal (it is spent), a ripe one does not.
    fn is_valid_bonemeal_target(
        &self,
        level: LevelSide,
        event: &mut IsValidBonemealTargetEvent,
    ) -> Option<bool> {
        let (LevelSide::Server(level) | LevelSide::Client(level)) = level;
        age(&level.block_states(), event.state).map(|age| !runtime::is_ripe(age))
    }

    /// `isBonemealSuccess`: the meal never grows the crop.
    fn is_bonemeal_success(&self, _: &mut dyn LevelRandomHost, event: &mut IsBonemealSuccessEvent) {
        event.success = false;
    }
}

/// Every non-explosion break of the crop: replace the prepared drops with the harvest.
pub fn on_block_drops(level: &dyn LevelHost, event: &mut BlockDropsEvent<'_>) {
    let Some(keys) = KEYS.get() else { return };
    if event.state.block() != keys.crop || event.drops.is_empty() {
        return;
    }
    let Some(age) = age(&level.block_states(), event.state) else {
        return;
    };
    let pos = event.pos;
    let below = level
        .block_state([pos.x, pos.y - 1, pos.z])
        .and_then(|state| level.state_block(state));
    let stacks = harvest_stacks(keys.essence, keys.seeds, age, below, next_f64);
    let drops: Vec<ItemDrop> = stacks
        .into_iter()
        .enumerate()
        .filter_map(|(index, (item, count))| {
            let template = event.drops.get(index).or_else(|| event.drops.get(0))?;
            Some(ItemDrop::new(
                ItemStack::new(item, count)?,
                template.position(),
                template.delta_movement(),
                template.pickup_delay(),
            ))
        })
        .collect();
    event.drops.clear();
    for drop in drops {
        // A resolved key with a count of at most 3 is always a valid stack.
        let _ = event.drops.push(drop);
    }
}

/// An explosion break of the crop (the one break `block_drops` does not hear): replace the loot.
pub fn on_loot_drops(host: &mut dyn ServerHost, event: &mut LootDropsEvent<'_, '_>) {
    let Some(keys) = KEYS.get() else { return };
    let context = event.context;
    let Some(([x, y, z], state)) = context.block else {
        return;
    };
    if context.explosion.is_none() || state.block() != keys.crop || event.drops.is_empty() {
        return;
    }
    let host: &dyn ServerHost = host;
    let Some(age) = age(&host.block_states(), state) else {
        return;
    };
    let below = host
        .level(context.dimension)
        .and_then(|level| level.block(host, [x, y - 1, z]))
        .and_then(|block| block.id(host));
    let stacks = harvest_stacks(keys.essence, keys.seeds, age, below, next_f64);
    event.drops.clear();
    for (item, count) in stacks {
        if let Some(stack) = ItemStack::new(item, count) {
            // The list logs a refused entry itself.
            let _ = event.drops.push(stack);
        }
    }
}

/// The crop's `age` property, 0 through [`runtime::MAX_AGE`].
fn age(states: &impl BlockMetadata, state: BlockState) -> Option<u8> {
    states.property(state, "age").ok()??.parse().ok()
}

/// [`runtime::harvest`] for the block id under the crop, as `(item, count)` stacks: essence (if any), then seeds.
fn harvest_stacks<K: Copy>(
    essence: K,
    seeds: K,
    age: u8,
    below: Option<&str>,
    roll: impl FnMut() -> f64,
) -> Vec<(K, u32)> {
    let ground = below.map_or(Ground::Plain, Ground::from_block);
    let harvest = runtime::harvest(age, ground, runtime::SECONDARY_SEED_DROPS, roll);
    [(essence, harvest.essence), (seeds, harvest.seeds)]
        .into_iter()
        .filter(|&(_, count)| count > 0)
        .collect()
}

/// SplitMix64's golden-ratio increment.
const GOLDEN_GAMMA: u64 = 0x9E37_79B9_7F4A_7C15;

/// The mod's one process-global random source, like upstream's `Math.random()`: seeded once per process.
static SEED: OnceLock<AtomicU64> = OnceLock::new();

/// A uniform draw in [0, 1) from the top 53 bits of the next SplitMix64 output, lock-free.
pub(crate) fn next_f64() -> f64 {
    let state = SEED.get_or_init(|| AtomicU64::new(RandomState::new().hash_one(0u8)));
    let mut z = state
        .fetch_add(GOLDEN_GAMMA, Ordering::Relaxed)
        .wrapping_add(GOLDEN_GAMMA);
    z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^= z >> 31;
    (z >> 11) as f64 * (1.0 / (1u64 << 53) as f64)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn stacks_with(age: u8, below: &str, rolls: &[f64]) -> Vec<(&'static str, u32)> {
        let mut rolls = rolls.iter().copied();
        harvest_stacks(runtime::ESSENCE, runtime::SEEDS, age, Some(below), || {
            rolls.next().expect("an unplanned draw")
        })
    }

    #[test]
    fn the_random_source_stays_in_the_unit_interval_and_moves() {
        let draws: Vec<f64> = (0..10_000).map(|_| next_f64()).collect();
        assert!(draws.iter().all(|draw| (0.0..1.0).contains(draw)));
        assert!(draws.windows(2).all(|pair| pair[0] != pair[1]));
        assert!(draws.iter().any(|&draw| draw < 0.5));
        assert!(draws.iter().any(|&draw| draw >= 0.5));
    }

    #[test]
    fn a_young_crop_leaves_one_seed_and_draws_nothing() {
        assert_eq!(
            stacks_with(0, "minecraft:farmland", &[]),
            [(runtime::SEEDS, 1)]
        );
        assert_eq!(
            stacks_with(6, "mysticalagriculture:inferium_farmland", &[]),
            [(runtime::SEEDS, 1)]
        );
    }

    #[test]
    fn a_ripe_crop_on_plain_farmland_leaves_one_essence_then_one_seed() {
        assert_eq!(
            stacks_with(runtime::MAX_AGE, "minecraft:farmland", &[0.0]),
            [(runtime::ESSENCE, 1), (runtime::SEEDS, 1)]
        );
    }

    #[test]
    fn a_ripe_crop_on_inferium_farmland_rolls_the_fifth_chance_of_a_second_seed() {
        let farmland = "mysticalagriculture:inferium_farmland";
        assert_eq!(
            stacks_with(runtime::MAX_AGE, farmland, &[0.19]),
            [(runtime::ESSENCE, 1), (runtime::SEEDS, 2)]
        );
        assert_eq!(
            stacks_with(runtime::MAX_AGE, farmland, &[0.2]),
            [(runtime::ESSENCE, 1), (runtime::SEEDS, 1)]
        );
    }

    #[test]
    fn a_ripe_crop_on_prudentium_farmland_rolls_an_extra_essence_then_a_tenth_seed_chance() {
        let farmland = "mysticalagriculture:prudentium_farmland";
        assert_eq!(
            stacks_with(runtime::MAX_AGE, farmland, &[0.49, 0.09]),
            [(runtime::ESSENCE, 2), (runtime::SEEDS, 2)]
        );
        assert_eq!(
            stacks_with(runtime::MAX_AGE, farmland, &[0.5, 0.1]),
            [(runtime::ESSENCE, 1), (runtime::SEEDS, 1)]
        );
    }

    #[test]
    fn a_ripe_crop_on_tertium_farmland_leaves_two_essence_and_draws_only_the_seed_chance() {
        let farmland = "mysticalagriculture:tertium_farmland";
        let mut draws = 0;
        let stacks = harvest_stacks(
            runtime::ESSENCE,
            runtime::SEEDS,
            runtime::MAX_AGE,
            Some(farmland),
            || {
                draws += 1;
                0.09
            },
        );
        assert_eq!(stacks, [(runtime::ESSENCE, 2), (runtime::SEEDS, 2)]);
        assert_eq!(draws, 1);
        assert_eq!(
            stacks_with(runtime::MAX_AGE, farmland, &[0.1]),
            [(runtime::ESSENCE, 2), (runtime::SEEDS, 1)]
        );
    }

    #[test]
    fn an_unreadable_ground_counts_as_plain() {
        assert_eq!(
            harvest_stacks(
                runtime::ESSENCE,
                runtime::SEEDS,
                runtime::MAX_AGE,
                None,
                || 0.0
            ),
            [(runtime::ESSENCE, 1), (runtime::SEEDS, 1)]
        );
    }
}
