//! The farmland and infusion crystal tint sources (MA-2 `ma-2-rust-client`).

use mod_api::{
    RegisterBlockTintSourcesEvent, RegisterItemTintSourcesEvent, Registrar, RegistrationContext,
};

/// Registers this module's content; filled in by its MA-2 lane.
pub(crate) fn register(_: &mut dyn Registrar) {}

/// The block tint sources; filled in by its MA-2 lane.
pub(crate) fn register_block_tint_sources(
    _: &RegistrationContext,
    _: &mut RegisterBlockTintSourcesEvent<'_>,
) {
}

/// The item tint sources; filled in by its MA-2 lane.
pub(crate) fn register_item_tint_sources(
    _: &RegistrationContext,
    _: &mut RegisterItemTintSourcesEvent<'_>,
) {
}
