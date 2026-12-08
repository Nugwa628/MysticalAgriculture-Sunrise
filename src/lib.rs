//! Mystical Agriculture for Sunrise: scaffold with no hooks yet; the drop rules are in [`runtime`].
pub mod runtime;

use mod_api::{self, Hooks};

#[derive(Default)]
struct Mod;

#[mod_api::sunrise_mod]
impl Hooks for Mod {}
