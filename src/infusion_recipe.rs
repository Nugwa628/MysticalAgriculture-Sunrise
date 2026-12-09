//! The `mysticalagriculture:infusion` recipe type: registration, the reload cache and matching (`ma-3-rust-recipe`).
#![expect(dead_code, reason = "seam stub; ma-3-rust-recipe fills it")]

use crate::altar_wire::Cells;
use mod_api::{Host, ItemStack, Registrar, ReloadContext};

/// A matched recipe: its id, the assembled result and each cell's remainder.
pub(crate) struct Matched {
    pub id: String,
    pub result: ItemStack,
    pub remainders: [Option<ItemStack>; 9],
}

/// Register the recipe type and its raw serializer.
pub(crate) fn register(r: &mut dyn Registrar) {
    let _ = r;
}

/// Rebuild the recipe cache from the loaded recipes.
pub(crate) fn on_tags_updated(context: &dyn ReloadContext) {
    let _ = context;
}

/// Drop the recipe cache (server start and stop).
pub(crate) fn clear() {}

/// The first cached recipe the cells match.
pub(crate) fn find(host: &dyn Host, cells: &Cells<ItemStack>) -> Option<Matched> {
    let _ = (host, cells);
    todo!("ma-3-rust-recipe")
}
