//! Altar and pedestal rendering, ghost pedestals and the recipe HUD (`ma-3-rust-client`).
use mod_api::{ClientHost, Registrar, RenderGuiPostEvent};

/// Register the block entity renderers.
pub(crate) fn register(r: &mut dyn Registrar) {
    let _ = r;
}

/// Draw the matched recipe's result while the crosshair is on an altar.
pub(crate) fn render_gui_post(host: &dyn ClientHost, event: &mut RenderGuiPostEvent<'_>) {
    let _ = (host, event);
}
