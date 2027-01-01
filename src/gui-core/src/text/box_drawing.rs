//! The box-drawing block, described rather than drawn (`BoxDrawing.cs`).
//!
//! Ghostty renders these characters with its own geometry instead of the
//! font's glyphs, which is what lets it offer a thickness adjustment; this
//! table is the same idea. Every character of U+2500..U+257F is covered, so a
//! terminal that draws its boxes with them looks the same here. The renderer
//! turns a [`BoxSpec`] into rectangles, so the strokes land exactly on the
//! cell edges and "adjust-box-thickness" has something to scale.

/// How thick one arm of a box-drawing glyph is.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum BoxWeight {
    #[default]
    None = 0,
    Light = 1,
    Heavy = 2,
    Double = 3,
}

/// The diagonal strokes U+2571..U+2573 use instead of arms.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum BoxDiagonal {
    #[default]
    None = 0,
    /// ╱
    Forward = 1,
    /// ╲
    Backward = 2,
    /// ╳
    Cross = 3,
}

/// What one cell of the box-drawing block is made of: an arm toward each
/// edge, or a diagonal.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct BoxSpec {
    pub left: BoxWeight,
    pub right: BoxWeight,
    pub up: BoxWeight,
    pub down: BoxWeight,
    pub dashes: i32,
    pub rounded: bool,
    pub diagonal: BoxDiagonal,
}

impl BoxSpec {
    /// True when the horizontal arm is the double line (two parallel strokes).
    pub fn horizontal_double(&self) -> bool {
        self.left == BoxWeight::Double || self.right == BoxWeight::Double
    }

    /// True when the vertical arm is the double line.
    pub fn vertical_double(&self) -> bool {
        self.up == BoxWeight::Double || self.down == BoxWeight::Double
    }
}

const fn spec(
    left: BoxWeight,
    right: BoxWeight,
    up: BoxWeight,
    down: BoxWeight,
) -> BoxSpec {
    BoxSpec {
        left,
        right,
        up,
        down,
        dashes: 0,
        rounded: false,
        diagonal: BoxDiagonal::None,
    }
}

const fn dashed(mut spec: BoxSpec, dashes: i32) -> BoxSpec {
    spec.dashes = dashes;
    spec
}

const fn rounded(mut spec: BoxSpec) -> BoxSpec {
    spec.rounded = true;
    spec
}

const fn diagonal(spec: BoxSpec, diagonal: BoxDiagonal) -> BoxSpec {
    BoxSpec {
        diagonal,
        ..spec
    }
}

use BoxWeight::{Double as D, Heavy as H, Light as L, None as N};

/// The primitives of one box-drawing character (U+2500..U+257F), or `None`
/// when the rune is outside the block.
pub fn try_get(rune: char) -> Option<BoxSpec> {
    let value = rune as u32;
    if !(0x2500..=0x257F).contains(&value) {
        return None;
    }
    let spec = match rune {
        '\u{2500}' => spec(L, L, N, N),
        '\u{2501}' => spec(H, H, N, N),
        '\u{2502}' => spec(N, N, L, L),
        '\u{2503}' => spec(N, N, H, H),
        '\u{2504}' => dashed(spec(L, L, N, N), 3),
        '\u{2505}' => dashed(spec(H, H, N, N), 3),
        '\u{2506}' => dashed(spec(N, N, L, L), 3),
        '\u{2507}' => dashed(spec(N, N, H, H), 3),
        '\u{2508}' => dashed(spec(L, L, N, N), 4),
        '\u{2509}' => dashed(spec(H, H, N, N), 4),
        '\u{250A}' => dashed(spec(N, N, L, L), 4),
        '\u{250B}' => dashed(spec(N, N, H, H), 4),

        '\u{250C}' => spec(N, L, N, L),
        '\u{250D}' => spec(N, H, N, L),
        '\u{250E}' => spec(N, L, N, H),
        '\u{250F}' => spec(N, H, N, H),
        '\u{2510}' => spec(L, N, N, L),
        '\u{2511}' => spec(H, N, N, L),
        '\u{2512}' => spec(L, N, N, H),
        '\u{2513}' => spec(H, N, N, H),
        '\u{2514}' => spec(N, L, L, N),
        '\u{2515}' => spec(N, H, L, N),
        '\u{2516}' => spec(N, L, H, N),
        '\u{2517}' => spec(N, H, H, N),
        '\u{2518}' => spec(L, N, L, N),
        '\u{2519}' => spec(H, N, L, N),
        '\u{251A}' => spec(L, N, H, N),
        '\u{251B}' => spec(H, N, H, N),

        '\u{251C}' => spec(N, L, L, L),
        '\u{251D}' => spec(N, H, L, L),
        '\u{251E}' => spec(N, L, H, L),
        '\u{251F}' => spec(N, L, L, H),
        '\u{2520}' => spec(N, L, H, H),
        '\u{2521}' => spec(N, H, H, L),
        '\u{2522}' => spec(N, H, L, H),
        '\u{2523}' => spec(N, H, H, H),
        '\u{2524}' => spec(L, N, L, L),
        '\u{2525}' => spec(H, N, L, L),
        '\u{2526}' => spec(L, N, H, L),
        '\u{2527}' => spec(L, N, L, H),
        '\u{2528}' => spec(L, N, H, H),
        '\u{2529}' => spec(H, N, H, L),
        '\u{252A}' => spec(H, N, L, H),
        '\u{252B}' => spec(H, N, H, H),

        '\u{252C}' => spec(L, L, N, L),
        '\u{252D}' => spec(H, L, N, L),
        '\u{252E}' => spec(L, H, N, L),
        '\u{252F}' => spec(H, H, N, L),
        '\u{2530}' => spec(L, L, N, H),
        '\u{2531}' => spec(H, L, N, H),
        '\u{2532}' => spec(L, H, N, H),
        '\u{2533}' => spec(H, H, N, H),
        '\u{2534}' => spec(L, L, L, N),
        '\u{2535}' => spec(H, L, L, N),
        '\u{2536}' => spec(L, H, L, N),
        '\u{2537}' => spec(H, H, L, N),
        '\u{2538}' => spec(L, L, H, N),
        '\u{2539}' => spec(H, L, H, N),
        '\u{253A}' => spec(L, H, H, N),
        '\u{253B}' => spec(H, H, H, N),

        '\u{253C}' => spec(L, L, L, L),
        '\u{253D}' => spec(H, L, L, L),
        '\u{253E}' => spec(L, H, L, L),
        '\u{253F}' => spec(H, H, L, L),
        '\u{2540}' => spec(L, L, H, L),
        '\u{2541}' => spec(L, L, L, H),
        '\u{2542}' => spec(L, L, H, H),
        '\u{2543}' => spec(H, L, H, L),
        '\u{2544}' => spec(L, H, H, L),
        '\u{2545}' => spec(H, L, L, H),
        '\u{2546}' => spec(L, H, L, H),
        '\u{2547}' => spec(H, H, H, L),
        '\u{2548}' => spec(H, H, L, H),
        '\u{2549}' => spec(H, L, H, H),
        '\u{254A}' => spec(L, H, H, H),
        '\u{254B}' => spec(H, H, H, H),

        '\u{254C}' => dashed(spec(L, L, N, N), 2),
        '\u{254D}' => dashed(spec(H, H, N, N), 2),
        '\u{254E}' => dashed(spec(N, N, L, L), 2),
        '\u{254F}' => dashed(spec(N, N, H, H), 2),

        '\u{2550}' => spec(D, D, N, N),
        '\u{2551}' => spec(N, N, D, D),

        '\u{2552}' => spec(N, D, N, L),
        '\u{2553}' => spec(N, L, N, D),
        '\u{2554}' => spec(N, D, N, D),
        '\u{2555}' => spec(D, N, N, L),
        '\u{2556}' => spec(L, N, N, D),
        '\u{2557}' => spec(D, N, N, D),
        '\u{2558}' => spec(N, D, L, N),
        '\u{2559}' => spec(N, L, D, N),
        '\u{255A}' => spec(N, D, D, N),
        '\u{255B}' => spec(D, N, L, N),
        '\u{255C}' => spec(L, N, D, N),
        '\u{255D}' => spec(D, N, D, N),

        '\u{255E}' => spec(N, D, L, L),
        '\u{255F}' => spec(N, L, D, D),
        '\u{2560}' => spec(N, D, D, D),
        '\u{2561}' => spec(D, N, L, L),
        '\u{2562}' => spec(L, N, D, D),
        '\u{2563}' => spec(D, N, D, D),

        '\u{2564}' => spec(D, D, N, L),
        '\u{2565}' => spec(L, L, N, D),
        '\u{2566}' => spec(D, D, N, D),
        '\u{2567}' => spec(D, D, L, N),
        '\u{2568}' => spec(L, L, D, N),
        '\u{2569}' => spec(D, D, D, N),
        '\u{256A}' => spec(D, D, L, L),
        '\u{256B}' => spec(L, L, D, D),
        '\u{256C}' => spec(D, D, D, D),

        '\u{256D}' => rounded(spec(N, L, N, L)),
        '\u{256E}' => rounded(spec(L, N, N, L)),
        '\u{256F}' => rounded(spec(L, N, L, N)),
        '\u{2570}' => rounded(spec(N, L, L, N)),

        '\u{2571}' => diagonal(spec(N, N, N, N), BoxDiagonal::Forward),
        '\u{2572}' => diagonal(spec(N, N, N, N), BoxDiagonal::Backward),
        '\u{2573}' => diagonal(spec(N, N, N, N), BoxDiagonal::Cross),

        '\u{2574}' => spec(L, N, N, N),
        '\u{2575}' => spec(N, N, L, N),
        '\u{2576}' => spec(N, L, N, N),
        '\u{2577}' => spec(N, N, N, L),
        '\u{2578}' => spec(H, N, N, N),
        '\u{2579}' => spec(N, N, H, N),
        '\u{257A}' => spec(N, H, N, N),
        '\u{257B}' => spec(N, N, N, H),
        '\u{257C}' => spec(L, H, N, N),
        '\u{257D}' => spec(N, N, L, H),
        '\u{257E}' => spec(H, L, N, N),
        '\u{257F}' => spec(N, N, H, L),

        _ => return None,
    };
    Some(spec)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_block_character_is_described() {
        for value in 0x2500u32..=0x257F {
            let rune = char::from_u32(value).unwrap();
            assert!(try_get(rune).is_some(), "U+{value:04X} missing");
        }
    }

    #[test]
    fn outside_the_block_is_none() {
        assert!(try_get('\u{24FF}').is_none());
        assert!(try_get('\u{2580}').is_none());
        assert!(try_get('A').is_none());
    }

    #[test]
    fn known_specs() {
        // ─ light horizontal
        let spec = try_get('\u{2500}').unwrap();
        assert_eq!((spec.left, spec.right, spec.up, spec.down), (BoxWeight::Light, BoxWeight::Light, BoxWeight::None, BoxWeight::None));
        assert!(!spec.horizontal_double());

        // ═ double horizontal
        let spec = try_get('\u{2550}').unwrap();
        assert_eq!((spec.left, spec.right), (BoxWeight::Double, BoxWeight::Double));
        assert!(spec.horizontal_double());

        // ╋ heavy cross
        let spec = try_get('\u{254B}').unwrap();
        assert_eq!(
            (spec.left, spec.right, spec.up, spec.down),
            (BoxWeight::Heavy, BoxWeight::Heavy, BoxWeight::Heavy, BoxWeight::Heavy)
        );

        // ┄ light triple dash horizontal
        let spec = try_get('\u{2504}').unwrap();
        assert_eq!(spec.dashes, 3);

        // ╭ rounded
        let spec = try_get('\u{256D}').unwrap();
        assert!(spec.rounded);

        // ╳ cross diagonal
        let spec = try_get('\u{2573}').unwrap();
        assert_eq!(spec.diagonal, BoxDiagonal::Cross);

        // ╴ light left arm only
        let spec = try_get('\u{2574}').unwrap();
        assert_eq!(spec.left, BoxWeight::Light);
        assert_eq!(spec.right, BoxWeight::None);
    }
}
