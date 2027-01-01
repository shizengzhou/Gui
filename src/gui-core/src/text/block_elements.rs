//! The block-elements block, described rather than drawn (`BlockElements.cs`).
//!
//! The same idea as the box-drawing table: every character of U+2580..U+259F
//! is covered; a rune that is not in the table returns `None` so the renderer
//! keeps the font's glyph for it. The renderer turns a [`BlockSpec`] into
//! fills, the way Ghostty and Windows Terminal draw these characters from the
//! cell geometry: a font's full block rarely spans the exact cell, so a bar or
//! a ramp built from blocks gets a ragged edge and a height of its own.

/// One filled rectangle of a block element, in eighths of the cell: (0,0) is
/// the top left corner and (8,8) the bottom right one, so every edge of a
/// block lands on a cell edge whatever the font's own glyph does.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct BlockRect {
    pub left: u8,
    pub top: u8,
    pub right: u8,
    pub bottom: u8,
}

impl BlockRect {
    pub const WHOLE: BlockRect = BlockRect {
        left: 0,
        top: 0,
        right: 8,
        bottom: 8,
    };

    pub const fn new(left: u8, top: u8, right: u8, bottom: u8) -> Self {
        BlockRect {
            left,
            top,
            right,
            bottom,
        }
    }

    pub fn is_empty(&self) -> bool {
        self.right <= self.left || self.bottom <= self.top
    }
}

/// How much of the cell one of the shade characters (U+2591..U+2593) covers.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum BlockShade {
    #[default]
    None = 0,
    Light = 1,
    Medium = 2,
    Dark = 3,
}

/// What one character of the block-elements block is made of: at most two
/// filled rectangles, or a shade over the whole cell.
#[derive(Debug, Clone, Copy, PartialEq, Default)]
pub struct BlockSpec {
    pub first: BlockRect,
    pub second: BlockRect,
    pub shade: BlockShade,
}

impl BlockSpec {
    /// True when nothing would be drawn, which is what an undescribed rune yields.
    pub fn is_empty(&self) -> bool {
        self.first.is_empty() && self.second.is_empty()
    }

    /// The share of the cell the character covers; 1 for every solid block.
    pub fn coverage(&self) -> f32 {
        match self.shade {
            BlockShade::Light => 0.25,
            BlockShade::Medium => 0.5,
            BlockShade::Dark => 0.75,
            _ => 1.0,
        }
    }
}

const fn fill(left: u8, top: u8, right: u8, bottom: u8) -> BlockRect {
    BlockRect::new(left, top, right, bottom)
}

const fn rects(first: BlockRect, second: BlockRect) -> BlockSpec {
    BlockSpec {
        first,
        second,
        shade: BlockShade::None,
    }
}

const fn shaded(first: BlockRect, shade: BlockShade) -> BlockSpec {
    BlockSpec {
        first,
        second: BlockRect {
            left: 0,
            top: 0,
            right: 0,
            bottom: 0,
        },
        shade,
    }
}

/// The primitives of one block-element character (U+2580..U+259F), or `None`
/// when the rune is outside the block.
pub fn try_get(rune: char) -> Option<BlockSpec> {
    let value = rune as u32;
    if !(0x2580..=0x259F).contains(&value) {
        return None;
    }
    let spec = match rune {
        '\u{2580}' => rects(fill(0, 0, 8, 4), BlockRect::default()), // UPPER HALF BLOCK
        '\u{2581}' => rects(fill(0, 7, 8, 8), BlockRect::default()), // LOWER ONE EIGHTH BLOCK
        '\u{2582}' => rects(fill(0, 6, 8, 8), BlockRect::default()), // LOWER ONE QUARTER BLOCK
        '\u{2583}' => rects(fill(0, 5, 8, 8), BlockRect::default()), // LOWER THREE EIGHTHS BLOCK
        '\u{2584}' => rects(fill(0, 4, 8, 8), BlockRect::default()), // LOWER HALF BLOCK
        '\u{2585}' => rects(fill(0, 3, 8, 8), BlockRect::default()), // LOWER FIVE EIGHTHS BLOCK
        '\u{2586}' => rects(fill(0, 2, 8, 8), BlockRect::default()), // LOWER THREE QUARTERS BLOCK
        '\u{2587}' => rects(fill(0, 1, 8, 8), BlockRect::default()), // LOWER SEVEN EIGHTHS BLOCK
        '\u{2588}' => rects(BlockRect::WHOLE, BlockRect::default()), // FULL BLOCK
        '\u{2589}' => rects(fill(0, 0, 7, 8), BlockRect::default()), // LEFT SEVEN EIGHTHS BLOCK
        '\u{258A}' => rects(fill(0, 0, 6, 8), BlockRect::default()), // LEFT THREE QUARTERS BLOCK
        '\u{258B}' => rects(fill(0, 0, 5, 8), BlockRect::default()), // LEFT FIVE EIGHTHS BLOCK
        '\u{258C}' => rects(fill(0, 0, 4, 8), BlockRect::default()), // LEFT HALF BLOCK
        '\u{258D}' => rects(fill(0, 0, 3, 8), BlockRect::default()), // LEFT THREE EIGHTHS BLOCK
        '\u{258E}' => rects(fill(0, 0, 2, 8), BlockRect::default()), // LEFT ONE QUARTER BLOCK
        '\u{258F}' => rects(fill(0, 0, 1, 8), BlockRect::default()), // LEFT ONE EIGHTH BLOCK
        '\u{2590}' => rects(fill(4, 0, 8, 8), BlockRect::default()), // RIGHT HALF BLOCK
        '\u{2591}' => shaded(BlockRect::WHOLE, BlockShade::Light),   // LIGHT SHADE
        '\u{2592}' => shaded(BlockRect::WHOLE, BlockShade::Medium),  // MEDIUM SHADE
        '\u{2593}' => shaded(BlockRect::WHOLE, BlockShade::Dark),    // DARK SHADE
        '\u{2594}' => rects(fill(0, 0, 8, 1), BlockRect::default()), // UPPER ONE EIGHTH BLOCK
        '\u{2595}' => rects(fill(7, 0, 8, 8), BlockRect::default()), // RIGHT ONE EIGHTH BLOCK
        '\u{2596}' => rects(fill(0, 4, 4, 8), BlockRect::default()), // QUADRANT LOWER LEFT
        '\u{2597}' => rects(fill(4, 4, 8, 8), BlockRect::default()), // QUADRANT LOWER RIGHT
        '\u{2598}' => rects(fill(0, 0, 4, 4), BlockRect::default()), // QUADRANT UPPER LEFT
        '\u{2599}' => rects(fill(0, 0, 4, 8), fill(4, 4, 8, 8)), // UPPER LEFT AND LOWER LEFT AND LOWER RIGHT
        '\u{259A}' => rects(fill(0, 0, 4, 4), fill(4, 4, 8, 8)), // UPPER LEFT AND LOWER RIGHT
        '\u{259B}' => rects(fill(0, 0, 8, 4), fill(0, 4, 4, 8)), // UPPER LEFT AND UPPER RIGHT AND LOWER LEFT
        '\u{259C}' => rects(fill(0, 0, 8, 4), fill(4, 4, 8, 8)), // UPPER LEFT AND UPPER RIGHT AND LOWER RIGHT
        '\u{259D}' => rects(fill(4, 0, 8, 4), BlockRect::default()), // QUADRANT UPPER RIGHT
        '\u{259E}' => rects(fill(4, 0, 8, 4), fill(0, 4, 4, 8)), // UPPER RIGHT AND LOWER LEFT
        '\u{259F}' => rects(fill(4, 0, 8, 4), fill(0, 4, 8, 8)), // UPPER RIGHT AND LOWER LEFT AND LOWER RIGHT
        _ => return None,
    };
    Some(spec)
}

/// Whether a shade's dot grid fills the dot at this row and column. The three
/// shades are one checkerboard counted differently, the way kitty draws them:
/// a light shade keeps the dots of even rows and columns, a medium one keeps
/// the pairs of equal parity, and a dark one is the light shade's complement,
/// so the two tile a cell exactly.
pub fn shade_dot(shade: BlockShade, row: i32, column: i32) -> bool {
    match shade {
        BlockShade::Light => (row & 1) == 0 && (column & 1) == 0,
        BlockShade::Medium => ((row ^ column) & 1) == 0,
        BlockShade::Dark => !((row & 1) == 0 && (column & 1) == 0),
        _ => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_block_character_is_described() {
        for value in 0x2580u32..=0x259F {
            let rune = char::from_u32(value).unwrap();
            assert!(try_get(rune).is_some(), "U+{value:04X} missing");
        }
    }

    #[test]
    fn outside_the_block_is_none() {
        assert!(try_get('\u{257F}').is_none());
        assert!(try_get('\u{25A0}').is_none());
    }

    #[test]
    fn known_specs() {
        // █ FULL BLOCK covers everything.
        let spec = try_get('\u{2588}').unwrap();
        assert_eq!(spec.first, BlockRect::WHOLE);
        assert!(!spec.is_empty());
        assert_eq!(spec.coverage(), 1.0);

        // ▀ UPPER HALF BLOCK.
        let spec = try_get('\u{2580}').unwrap();
        assert_eq!(spec.first, BlockRect::new(0, 0, 8, 4));

        // ▕ RIGHT ONE EIGHTH BLOCK.
        let spec = try_get('\u{2595}').unwrap();
        assert_eq!(spec.first, BlockRect::new(7, 0, 8, 8));

        // ▚ UPPER LEFT AND LOWER RIGHT: two rectangles.
        let spec = try_get('\u{259A}').unwrap();
        assert_eq!(spec.first, BlockRect::new(0, 0, 4, 4));
        assert_eq!(spec.second, BlockRect::new(4, 4, 8, 8));

        // Shades cover a quarter, a half and three quarters.
        assert_eq!(try_get('\u{2591}').unwrap().coverage(), 0.25);
        assert_eq!(try_get('\u{2592}').unwrap().coverage(), 0.5);
        assert_eq!(try_get('\u{2593}').unwrap().coverage(), 0.75);
    }

    #[test]
    fn shade_dots_tile_exactly() {
        // Light and dark are complements: the two tile a cell exactly.
        for row in 0..8 {
            for column in 0..8 {
                let light = shade_dot(BlockShade::Light, row, column);
                let dark = shade_dot(BlockShade::Dark, row, column);
                assert_ne!(light, dark, "row {row} column {column}");
            }
        }
        // Light keeps even rows and columns.
        assert!(shade_dot(BlockShade::Light, 0, 0));
        assert!(!shade_dot(BlockShade::Light, 1, 1));
        // Medium keeps the pairs of equal parity.
        assert!(shade_dot(BlockShade::Medium, 0, 0));
        assert!(shade_dot(BlockShade::Medium, 1, 1));
        assert!(!shade_dot(BlockShade::Medium, 1, 0));
        assert!(!shade_dot(BlockShade::None, 0, 0));
    }
}
