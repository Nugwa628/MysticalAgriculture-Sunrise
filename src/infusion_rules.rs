//! Pure infusion-recipe rules: shapeless perfect matching and the ingredient-count check (`ma-3-rust-recipe`).
#![expect(dead_code, reason = "seam stub; ma-3-rust-recipe fills it")]

/// The assignment stack → ingredient when every stack and every ingredient is used exactly once, from
/// `fits[stack][ingredient]`.
pub(crate) fn perfect_match(fits: &[Vec<bool>]) -> Option<Vec<usize>> {
    let _ = fits;
    todo!("ma-3-rust-recipe")
}

/// `Err` with upstream's message when an infusion recipe names 0 or more than 8 ingredients.
pub(crate) fn validate_shape(ingredients: usize) -> Result<(), String> {
    let _ = ingredients;
    todo!("ma-3-rust-recipe")
}
