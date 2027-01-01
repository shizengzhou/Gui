//! The geometry tables behind [`builtin_glyphs`], ported from Windows Terminal's
//! `src/renderer/atlas/BuiltinGlyphs.cpp` so both terminals fill these characters
//! from the same cell geometry instead of a font's outline. One entry per
//! character, in code point order, and one line per primitive; keep the two in
//! step when either changes. Converted mechanically from
//! `windows/Gui.Core/Text/BuiltinGlyphs.Table.cs`.

use super::builtin_glyphs::{GlyphInstruction, GlyphPos, GlyphShape};

const fn g(
    shape: GlyphShape,
    beg_x: GlyphPos,
    beg_y: GlyphPos,
    end_x: GlyphPos,
    end_y: GlyphPos,
) -> GlyphInstruction {
    GlyphInstruction { shape, beg_x, beg_y, end_x, end_y }
}

/// U+E0B8..U+E0BF: the lower-left triangle, the slash separators, the
/// half-circle caps and the line separator.
pub(crate) static POWERLINE: &[&[GlyphInstruction]] = &[
        // U+E0B8 Lower left triangle
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+E0B9 Backslash separator
        &[
            g(GlyphShape::LightLine, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+E0BA Lower right triangle
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+E0BB Forward slash separator
        &[
            g(GlyphShape::LightLine, GlyphPos::Zero, GlyphPos::One, GlyphPos::One, GlyphPos::Zero),
        ],
        // U+E0BC Upper left triangle
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+E0BD Forward slash separator
        &[
            g(GlyphShape::LightLine, GlyphPos::Zero, GlyphPos::One, GlyphPos::One, GlyphPos::Zero),
        ],
        // U+E0BE Upper right triangle
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+E0BF Backslash separator
        &[
            g(GlyphShape::LightLine, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
];

/// U+1FB00..U+1FB94: the Symbols for Legacy Computing blocks (sextants,
/// octants, triangles, diagonals, squares and shades).
pub(crate) static LEGACY_COMPUTING: &[&[GlyphInstruction]] = &[
        // U+1FB00 BLOCK SEXTANT-1
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
        ],
        // U+1FB01 BLOCK SEXTANT-2
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
        ],
        // U+1FB02 BLOCK SEXTANT-12
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
        ],
        // U+1FB03 BLOCK SEXTANT-3
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::SixNinths),
        ],
        // U+1FB04 BLOCK SEXTANT-13
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::SixNinths),
        ],
        // U+1FB05 BLOCK SEXTANT-23
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::SixNinths),
        ],
        // U+1FB06 BLOCK SEXTANT-123
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
        ],
        // U+1FB07 BLOCK SEXTANT-4
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB08 BLOCK SEXTANT-14
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB09 BLOCK SEXTANT-24
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB0A BLOCK SEXTANT-124
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
        ],
        // U+1FB0B BLOCK SEXTANT-34
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB0C BLOCK SEXTANT-134
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB0D BLOCK SEXTANT-234
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::SixNinths),
        ],
        // U+1FB0E BLOCK SEXTANT-1234
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB0F BLOCK SEXTANT-5
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB10 BLOCK SEXTANT-15
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB11 BLOCK SEXTANT-25
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB12 BLOCK SEXTANT-125
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB13 BLOCK SEXTANT-35
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB14 BLOCK SEXTANT-235
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
        ],
        // U+1FB15 BLOCK SEXTANT-1235
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
        ],
        // U+1FB16 BLOCK SEXTANT-45
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB17 BLOCK SEXTANT-145
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB18 BLOCK SEXTANT-245
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB19 BLOCK SEXTANT-1245
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB1A BLOCK SEXTANT-345
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB1B BLOCK SEXTANT-1345
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
        ],
        // U+1FB1C BLOCK SEXTANT-2345
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB1D BLOCK SEXTANT-12345
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB1E BLOCK SEXTANT-6
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB1F BLOCK SEXTANT-16
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB20 BLOCK SEXTANT-26
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB21 BLOCK SEXTANT-126
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB22 BLOCK SEXTANT-36
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB23 BLOCK SEXTANT-136
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB24 BLOCK SEXTANT-236
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB25 BLOCK SEXTANT-1236
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB26 BLOCK SEXTANT-46
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB27 BLOCK SEXTANT-146
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
        ],
        // U+1FB28 BLOCK SEXTANT-1246
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
        ],
        // U+1FB29 BLOCK SEXTANT-346
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::SixNinths),
        ],
        // U+1FB2A BLOCK SEXTANT-1346
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB2B BLOCK SEXTANT-2346
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::SixNinths),
        ],
        // U+1FB2C BLOCK SEXTANT-12346
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB2D BLOCK SEXTANT-56
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB2E BLOCK SEXTANT-156
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
        ],
        // U+1FB2F BLOCK SEXTANT-256
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
        ],
        // U+1FB30 BLOCK SEXTANT-1256
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB31 BLOCK SEXTANT-356
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB32 BLOCK SEXTANT-1356
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB33 BLOCK SEXTANT-2356
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB34 BLOCK SEXTANT-12356
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB35 BLOCK SEXTANT-456
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB36 BLOCK SEXTANT-1456
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB37 BLOCK SEXTANT-2456
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB38 BLOCK SEXTANT-12456
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB39 BLOCK SEXTANT-3456
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB3A BLOCK SEXTANT-13456
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::ThreeNinths),
        ],
        // U+1FB3B BLOCK SEXTANT-23456
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
        ],
        // U+1FB3C LOWER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB3D LOWER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB3E LOWER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB3F LOWER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB40 LOWER LEFT BLOCK DIAGONAL UPPER LEFT TO LOWER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB41 LOWER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB42 LOWER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero, GlyphPos::ThreeNinths),
        ],
        // U+1FB43 LOWER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB44 LOWER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero, GlyphPos::SixNinths),
        ],
        // U+1FB45 LOWER RIGHT BLOCK DIAGONAL LOWER LEFT TO UPPER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB46 LOWER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero, GlyphPos::SixNinths),
        ],
        // U+1FB47 LOWER RIGHT BLOCK DIAGONAL LOWER CENTRE TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB48 LOWER RIGHT BLOCK DIAGONAL LOWER LEFT TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB49 LOWER RIGHT BLOCK DIAGONAL LOWER CENTRE TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB4A LOWER RIGHT BLOCK DIAGONAL LOWER LEFT TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB4B LOWER RIGHT BLOCK DIAGONAL LOWER CENTRE TO UPPER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB4C LOWER LEFT BLOCK DIAGONAL UPPER CENTRE TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB4D LOWER LEFT BLOCK DIAGONAL UPPER LEFT TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeNinths),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB4E LOWER LEFT BLOCK DIAGONAL UPPER CENTRE TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB4F LOWER LEFT BLOCK DIAGONAL UPPER LEFT TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB50 LOWER LEFT BLOCK DIAGONAL UPPER CENTRE TO LOWER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB51 LOWER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::One, GlyphPos::SixNinths),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB52 UPPER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB53 UPPER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::SixNinths),
        ],
        // U+1FB54 UPPER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB55 UPPER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::ThreeNinths),
        ],
        // U+1FB56 UPPER RIGHT BLOCK DIAGONAL UPPER LEFT TO LOWER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB57 UPPER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB58 UPPER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::ThreeNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB59 UPPER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB5A UPPER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::SixNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB5B UPPER LEFT BLOCK DIAGONAL LOWER LEFT TO UPPER CENTRE
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB5C UPPER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::Zero, GlyphPos::SixNinths),
        ],
        // U+1FB5D UPPER LEFT BLOCK DIAGONAL LOWER CENTRE TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB5E UPPER LEFT BLOCK DIAGONAL LOWER LEFT TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB5F UPPER LEFT BLOCK DIAGONAL LOWER CENTRE TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB60 UPPER LEFT BLOCK DIAGONAL LOWER LEFT TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB61 UPPER LEFT BLOCK DIAGONAL LOWER CENTRE TO UPPER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
        ],
        // U+1FB62 UPPER RIGHT BLOCK DIAGONAL UPPER CENTRE TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB63 UPPER RIGHT BLOCK DIAGONAL UPPER LEFT TO UPPER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::ThreeNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB64 UPPER RIGHT BLOCK DIAGONAL UPPER CENTRE TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB65 UPPER RIGHT BLOCK DIAGONAL UPPER LEFT TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB66 UPPER RIGHT BLOCK DIAGONAL UPPER CENTRE TO LOWER RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB67 UPPER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER MIDDLE RIGHT
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::SixNinths, GlyphPos::Zero, GlyphPos::ThreeNinths),
        ],
        // U+1FB68 UPPER AND RIGHT AND LOWER TRIANGULAR THREE QUARTERS BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Zero, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Half, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB69 LEFT AND LOWER AND RIGHT TRIANGULAR THREE QUARTERS BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Half, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB6A UPPER AND LEFT AND LOWER TRIANGULAR THREE QUARTERS BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Half, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB6B LEFT AND UPPER AND RIGHT TRIANGULAR THREE QUARTERS BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Half, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB6C LEFT TRIANGULAR ONE QUARTER BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Half),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB6D UPPER TRIANGULAR ONE QUARTER BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Zero),
            g(GlyphShape::ClosedFilledPath, GlyphPos::Half, GlyphPos::Half, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB6E RIGHT TRIANGULAR ONE QUARTER BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::Zero, GlyphPos::Half, GlyphPos::Half),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB6F LOWER TRIANGULAR ONE QUARTER BLOCK
        &[
            g(GlyphShape::ClosedFilledPath, GlyphPos::Zero, GlyphPos::One, GlyphPos::Half, GlyphPos::Half),
            g(GlyphShape::ClosedFilledPath, GlyphPos::One, GlyphPos::One, GlyphPos::Min, GlyphPos::Min),
        ],
        // U+1FB70 VERTICAL ONE EIGHTH BLOCK-2
        &[
            g(GlyphShape::Filled100, GlyphPos::Eighth, GlyphPos::Zero, GlyphPos::Quarter, GlyphPos::One),
        ],
        // U+1FB71 VERTICAL ONE EIGHTH BLOCK-3
        &[
            g(GlyphShape::Filled100, GlyphPos::Quarter, GlyphPos::Zero, GlyphPos::ThreeEighths, GlyphPos::One),
        ],
        // U+1FB72 VERTICAL ONE EIGHTH BLOCK-4
        &[
            g(GlyphShape::Filled100, GlyphPos::ThreeEighths, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB73 VERTICAL ONE EIGHTH BLOCK-5
        &[
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::FiveEighths, GlyphPos::One),
        ],
        // U+1FB74 VERTICAL ONE EIGHTH BLOCK-6
        &[
            g(GlyphShape::Filled100, GlyphPos::FiveEighths, GlyphPos::Zero, GlyphPos::ThreeQuarters, GlyphPos::One),
        ],
        // U+1FB75 VERTICAL ONE EIGHTH BLOCK-7
        &[
            g(GlyphShape::Filled100, GlyphPos::ThreeQuarters, GlyphPos::Zero, GlyphPos::SevenEighths, GlyphPos::One),
        ],
        // U+1FB76 HORIZONTAL ONE EIGHTH BLOCK-2
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Eighth, GlyphPos::One, GlyphPos::Quarter),
        ],
        // U+1FB77 HORIZONTAL ONE EIGHTH BLOCK-3
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Quarter, GlyphPos::One, GlyphPos::ThreeEighths),
        ],
        // U+1FB78 HORIZONTAL ONE EIGHTH BLOCK-4
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeEighths, GlyphPos::One, GlyphPos::Half),
        ],
        // U+1FB79 HORIZONTAL ONE EIGHTH BLOCK-5
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One, GlyphPos::FiveEighths),
        ],
        // U+1FB7A HORIZONTAL ONE EIGHTH BLOCK-6
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::FiveEighths, GlyphPos::One, GlyphPos::ThreeQuarters),
        ],
        // U+1FB7B HORIZONTAL ONE EIGHTH BLOCK-7
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::ThreeQuarters, GlyphPos::One, GlyphPos::SevenEighths),
        ],
        // U+1FB7C LEFT AND LOWER ONE EIGHTH BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Eighth, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Eighth, GlyphPos::SevenEighths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB7D LEFT AND UPPER ONE EIGHTH BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Eighth, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Eighth, GlyphPos::Zero, GlyphPos::One, GlyphPos::Eighth),
        ],
        // U+1FB7E RIGHT AND UPPER ONE EIGHTH BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::SevenEighths, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::SevenEighths, GlyphPos::Eighth),
        ],
        // U+1FB7F RIGHT AND LOWER ONE EIGHTH BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::SevenEighths, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SevenEighths, GlyphPos::SevenEighths, GlyphPos::One),
        ],
        // U+1FB80 UPPER AND LOWER ONE EIGHTH BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Eighth),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SevenEighths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB81 HORIZONTAL ONE EIGHTH BLOCK-1358
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Eighth),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Quarter, GlyphPos::One, GlyphPos::ThreeEighths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One, GlyphPos::FiveEighths),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::SevenEighths, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB82 UPPER ONE QUARTER BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Quarter),
        ],
        // U+1FB83 UPPER THREE EIGHTHS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeEighths),
        ],
        // U+1FB84 UPPER FIVE EIGHTHS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::FiveEighths),
        ],
        // U+1FB85 UPPER THREE QUARTERS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::ThreeQuarters),
        ],
        // U+1FB86 UPPER SEVEN EIGHTHS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::SevenEighths),
        ],
        // U+1FB87 RIGHT ONE QUARTER BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::ThreeQuarters, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB88 RIGHT THREE EIGHTHS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::FiveEighths, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB89 RIGHT FIVE EIGHTHS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::ThreeEighths, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB8A RIGHT THREE QUARTERS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Quarter, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB8B RIGHT SEVEN EIGHTHS BLOCK
        &[
            g(GlyphShape::Filled100, GlyphPos::Eighth, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB8C LEFT HALF MEDIUM SHADE
        &[
            g(GlyphShape::Filled050, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
        ],
        // U+1FB8D RIGHT HALF MEDIUM SHADE
        &[
            g(GlyphShape::Filled050, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB8E UPPER HALF MEDIUM SHADE
        &[
            g(GlyphShape::Filled050, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Half),
        ],
        // U+1FB8F LOWER HALF MEDIUM SHADE
        &[
            g(GlyphShape::Filled050, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB90 INVERSE MEDIUM SHADE
        &[
            g(GlyphShape::Invert050, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB91 UPPER HALF BLOCK AND LOWER HALF INVERSE MEDIUM SHADE
        &[
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Half),
            g(GlyphShape::Invert050, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB92 UPPER HALF INVERSE MEDIUM SHADE AND LOWER HALF BLOCK
        &[
            g(GlyphShape::Invert050, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::Half),
            g(GlyphShape::Filled100, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One, GlyphPos::One),
        ],
        // U+1FB93 [RESERVED]
        &[],
        // U+1FB94 LEFT HALF INVERSE MEDIUM SHADE AND RIGHT HALF BLOCK
        &[
            g(GlyphShape::Invert050, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One),
            g(GlyphShape::Filled100, GlyphPos::Half, GlyphPos::Zero, GlyphPos::One, GlyphPos::One),
        ],
];
