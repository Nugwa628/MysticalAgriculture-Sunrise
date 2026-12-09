//! Pure altar and pedestal rules: clicks, the tick step, the comparator and the item particle (`ma-3-rust-altar`).
#![expect(dead_code, reason = "seam stub; ma-3-rust-altar fills it")]

/// What a right-click on the altar or a pedestal does.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Click {
    Insert,
    Extract(u32),
    Pass,
    Nothing,
}

/// The altar's saved state.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub(crate) struct AltarState {
    pub progress: i32,
    pub active: bool,
    pub recipe_id: Option<String>,
}

/// What one server tick of the altar does.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Step {
    Reset,
    Idle,
    Advance,
    Craft,
}

/// A pedestal right-click.
pub(crate) fn pedestal_click(slot_full: bool, hand_empty: bool) -> Click {
    let _ = (slot_full, hand_empty);
    todo!("ma-3-rust-altar")
}

/// An altar right-click: output first; the wand passes only when the input is full.
pub(crate) fn altar_click(
    output_full: bool,
    input_full: bool,
    hand_empty: bool,
    hand_is_wand: bool,
) -> Click {
    let _ = (output_full, input_full, hand_empty, hand_is_wand);
    todo!("ma-3-rust-altar")
}

/// One altar tick from its state, its input, its redstone and the matched recipe id.
pub(crate) fn step(
    state: AltarState,
    input_full: bool,
    powered: bool,
    matched: Option<&str>,
) -> (AltarState, Step) {
    let _ = (state, input_full, powered, matched);
    todo!("ma-3-rust-altar")
}

/// The comparator signal over the block's slots.
pub(crate) fn comparator(filled: &[bool]) -> i32 {
    let _ = filled;
    todo!("ma-3-rust-altar")
}

/// The item particle's position and velocity for a pedestal, from three random draws.
pub(crate) fn item_particle(ped: [i32; 3], altar: [i32; 3], r: [f64; 3]) -> ([f64; 3], [f64; 3]) {
    let _ = (ped, altar, r);
    todo!("ma-3-rust-altar")
}
