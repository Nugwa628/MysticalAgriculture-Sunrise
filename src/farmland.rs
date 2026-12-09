//! The inferium farmland Parts, conversion and the till recipe kind (MA-2 `ma-2-rust-farm`).

use mod_api::{FarmlandTrampleEvent, Flow, Registrar, ServerHost};

/// Registers this module's content; filled in by its MA-2 lane.
pub(crate) fn register(_: &mut dyn Registrar) {}

/// A landing on farmland: essence farmland is never trampled; filled in by its MA-2 lane.
pub(crate) fn on_trample(_: &mut dyn ServerHost, _: &mut FarmlandTrampleEvent) -> Flow {
    Flow::Continue
}
