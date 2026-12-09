//! Mystical Agriculture for Sunrise: the inferium crop, its farmland-aware harvest and its bone-meal answers.
//!
//! The rules (the harvest formula, the secondary-seed chance per farmland tier, ripeness) live in [`runtime`], a plain
//! module with no `mod_api` types, so `cargo test` exercises them without the game. `support` is the glue: the crop's
//! block Part, the two drop hooks and the harvest's random source. The add-on ids are in [`seam`].
//!
//! # Where Horizon 0.2.1's hooks went
//!
//! | Horizon 0.2.1 | here |
//! |---|---|
//! | `#[mod_api::horizon_mod] impl Hooks` | `#[mod_api::sunrise_mod] impl Hooks` |
//! | `Hooks::loot_drops` for every break | [`Hooks::block_drops`] for every non-explosion break, [`Hooks::loot_drops`] for explosion breaks only (`context.explosion`); each replaces the crop's drop list, so a break is counted once |
//! | the two harvest rolls from the level's random | one mod-owned process-global source, as upstream's `Math.random()` |
//! | `#[mod_api::horizon_part] impl BlockPart`: `is_valid_bonemeal_target` | `#[mod_api::sunrise_part] impl BlockPart`, the same answer: a young crop takes the meal, a ripe one does not |
//! | `BlockPart::is_bonemeal_success` | the same Part: the meal never grows the crop |
//! | `r.block_part(r.block_key(id), Part)` | same |
//! | `pub mod runtime` / `mod support` | same |
//!
//! `register` resolves the crop, the essence and the seeds by id and attaches the Part; a missing id refuses the mod at
//! load instead of failing silently at the first break. Where the hooks do not act (`/loot … mine`), the carried loot
//! table rolls as it stands.
mod altar;
mod altar_client;
mod altar_rules;
mod altar_wire;
mod client;
mod farm_rules;
mod farmland;
mod infusion_recipe;
mod infusion_rules;
mod item_rules;
mod items;
mod ores;
pub mod runtime;
pub mod seam;
mod soulstone;
mod support;
mod worldgen;

use mod_api::{
    self, BlockDropsEvent, ClientHost, FarmlandTrampleEvent, Flow, Hooks, LevelHost,
    LootDropsEvent, RegisterBlockTintSourcesEvent, RegisterItemTintSourcesEvent, Registrar,
    RegistrationContext, ReloadContext, RenderGuiPostEvent, ServerAboutToStartEvent, ServerHost,
    ServerStoppedEvent, TagsUpdateCause, TagsUpdatedEvent,
};

#[derive(Default)]
struct Mod;

#[mod_api::sunrise_mod]
impl Hooks for Mod {
    /// Resolve the ids the hooks compare and attach the crop's bone-meal Part.
    fn register(&self, r: &mut dyn Registrar, _: &RegistrationContext) {
        support::register(r);
        worldgen::register(r);
        soulstone::register(r);
        farmland::register(r);
        farm_rules::register(r);
        items::register(r);
        ores::register(r);
        item_rules::register(r);
        client::register(r);
        infusion_recipe::register(r);
        altar::register(r);
        altar_client::register(r);
    }

    /// Essence farmland is never trampled.
    fn farmland_trample(
        &self,
        host: &mut dyn ServerHost,
        event: &mut FarmlandTrampleEvent,
    ) -> Flow {
        farmland::on_trample(host, event)
    }

    /// Cache hoe durability and recipe-named item ids for `farmland_till`, then the infusion recipes on server data load.
    fn tags_updated(&self, context: &dyn ReloadContext, event: &mut TagsUpdatedEvent) {
        farmland::on_tags_updated(context);
        if matches!(event.cause, TagsUpdateCause::ServerDataLoad { .. }) {
            infusion_recipe::on_tags_updated(context);
        }
    }

    /// A fresh server starts with no infusion recipes cached.
    fn server_about_to_start(&self, _: &mut dyn ServerHost, _: &mut ServerAboutToStartEvent) {
        infusion_recipe::clear();
    }

    /// A stopped server keeps no infusion recipes cached.
    fn server_stopped(&self, _: &mut dyn ServerHost, _: &mut ServerStoppedEvent) {
        infusion_recipe::clear();
    }

    /// The infusion altar's recipe HUD.
    fn render_gui_post(&self, host: &dyn ClientHost, event: &mut RenderGuiPostEvent<'_>) {
        altar_client::render_gui_post(host, event);
    }

    /// The farmland block tint.
    fn register_block_tint_sources(
        &self,
        context: &RegistrationContext,
        event: &mut RegisterBlockTintSourcesEvent<'_>,
    ) {
        client::register_block_tint_sources(context, event);
    }

    /// The infusion crystal item tint.
    fn register_item_tint_sources(
        &self,
        context: &RegistrationContext,
        event: &mut RegisterItemTintSourcesEvent<'_>,
    ) {
        client::register_item_tint_sources(context, event);
    }

    /// A player, mob or level-side break: an inferium crop drops its harvest, rolled from the farmland under it.
    fn block_drops(&self, level: &dyn LevelHost, event: &mut BlockDropsEvent<'_>) -> Flow {
        support::on_block_drops(level, event);
        Flow::Continue
    }

    /// An explosion break of an inferium crop drops the same harvest; other loot is left alone.
    fn loot_drops(&self, host: &mut dyn ServerHost, event: &mut LootDropsEvent<'_, '_>) {
        support::on_loot_drops(host, event);
    }
}
