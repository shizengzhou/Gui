//! The characters a terminal draws from its own cell geometry instead of a
//! font's outline (`BuiltinGlyphs.cs` + the converted tables in
//! [`super::builtin_glyphs_table`]): the rest of the Powerline symbols
//! (U+E0B8..U+E0BF) and the whole Symbols for Legacy Computing block
//! (U+1FB00..U+1FB94), ported from Windows Terminal's
//! `src/renderer/atlas/BuiltinGlyphs.cpp`.

use super::builtin_glyphs_table::{LEGACY_COMPUTING, POWERLINE};

/// What one primitive of a built-in glyph is.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum GlyphShape {
    Filled025,
    Filled050,
    Filled075,
    Filled100,
    Invert050,
    LightLine,
    HeavyLine,
    EmptyRect,
    RoundRect,
    FilledEllipsis,
    EmptyEllipsis,
    ClosedFilledPath,
    OpenLinePath,
}

/// Where a coordinate sits inside the cell: a fraction between 0 and 1, plus
/// an offset in line widths that lets the table say "half a stroke inside the
/// edge" in five bits. The members are the positions Windows Terminal's own
/// table uses, spelled without underscores.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum GlyphPos {
    Min,
    Max,
    Zero,
    ZeroAddHalf,
    One,
    OneSubHalf,
    Half,
    HalfSubHalf,
    HalfAddHalf,
    HalfSubOne,
    HalfAddOne,
    Quarter,
    ThreeQuarters,
    TwoSixths,
    ThreeSixths,
    FiveSixths,
    Eighth,
    ThreeEighths,
    FiveEighths,
    SevenEighths,
    TwoNinths,
    ThreeNinths,
    FiveNinths,
    SixNinths,
    EightNinths,
    TwoTwelfths,
    ThreeTwelfths,
    FiveTwelfths,
    SixTwelfths,
    EightTwelfths,
    NineTwelfths,
    ElevenTwelfths,
}

/// One primitive of a built-in glyph: a shape between two points of the cell.
/// A path primitive contributes its first point, its second, or both;
/// [`GlyphPos::Min`] in the X of an end leaves that point out.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct GlyphInstruction {
    pub shape: GlyphShape,
    pub beg_x: GlyphPos,
    pub beg_y: GlyphPos,
    pub end_x: GlyphPos,
    pub end_y: GlyphPos,
}

impl GlyphInstruction {
    pub fn has_beg(&self) -> bool {
        self.beg_x != GlyphPos::Min
    }

    pub fn has_end(&self) -> bool {
        self.end_x != GlyphPos::Min
    }
}

/// The absolute endpoints of one primitive, in DIP, and the stroke it is
/// drawn with.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct GlyphEndpoints {
    pub beg_x: f32,
    pub beg_y: f32,
    pub end_x: f32,
    pub end_y: f32,
    pub line_width: f32,
}

/// One cell's geometry for a built-in glyph: where it sits, how wide the light
/// stroke is and how many device pixels a DIP holds. Everything the endpoint
/// math needs is here, so the snapping stays testable without a drawing
/// surface.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct GlyphCell {
    pub left: f32,
    pub top: f32,
    pub width: f32,
    pub height: f32,
    pub light_line_width: f32,
    pub pixel_scale: f32,
}

impl GlyphCell {
    /// The corner radius the rounded rectangle shapes use.
    pub fn corner_radius(&self) -> f32 {
        (self.light_line_width * 5.0).min(self.width.min(self.height) * 0.5)
    }

    /// The absolute endpoints of one primitive. Direct2D strokes sit centred
    /// on their path, so a stroke only lands on whole pixels when the path is
    /// snapped to the device grid first and then moved back by half its width
    /// — and a hollow rectangle is inset the same way so its outline stays
    /// inside the cell. A line is then held inside the cell by half its own
    /// stroke: Windows Terminal cuts the spill with a clip, which Win2D has no
    /// call for, and a slash whose cap ran into the next cell would be the
    /// very seam this whole table exists to avoid.
    pub fn endpoints(&self, instruction: GlyphInstruction) -> GlyphEndpoints {
        let (beg_x_fraction, beg_x_line_widths) = position(instruction.beg_x);
        let (beg_y_fraction, beg_y_line_widths) = position(instruction.beg_y);
        let (end_x_fraction, end_x_line_widths) = position(instruction.end_x);
        let (end_y_fraction, end_y_line_widths) = position(instruction.end_y);

        let x0 = beg_x_fraction * self.width + beg_x_line_widths * self.light_line_width;
        let y0 = beg_y_fraction * self.height + beg_y_line_widths * self.light_line_width;
        let x1 = end_x_fraction * self.width + end_x_line_widths * self.light_line_width;
        let y1 = end_y_fraction * self.height + end_y_line_widths * self.light_line_width;

        let line_width = if instruction.shape == GlyphShape::HeavyLine {
            self.light_line_width * 2.0
        } else {
            self.light_line_width
        };
        let half = line_width * 0.5;
        let hollow = matches!(instruction.shape, GlyphShape::EmptyRect | GlyphShape::RoundRect);
        let line = matches!(instruction.shape, GlyphShape::LightLine | GlyphShape::HeavyLine);

        let offset_x = if hollow || (line && x0 == x1) { half } else { 0.0 };
        let offset_y = if hollow || (line && y0 == y1) { half } else { 0.0 };

        let mut beg_x_abs = self.left + self.snap(x0 - offset_x) + offset_x;
        let mut beg_y_abs = self.top + self.snap(y0 - offset_y) + offset_y;
        let mut end_x_abs = self.left + self.snap(x1 + offset_x) - offset_x;
        let mut end_y_abs = self.top + self.snap(y1 + offset_y) - offset_y;

        if line {
            let min_x = self.left + half;
            let max_x = self.left + self.width - half;
            let min_y = self.top + half;
            let max_y = self.top + self.height - half;

            beg_x_abs = beg_x_abs.clamp(min_x.min(max_x), max_x.max(min_x));
            end_x_abs = end_x_abs.clamp(min_x.min(max_x), max_x.max(min_x));
            beg_y_abs = beg_y_abs.clamp(min_y.min(max_y), max_y.max(min_y));
            end_y_abs = end_y_abs.clamp(min_y.min(max_y), max_y.max(min_y));
        }

        GlyphEndpoints {
            beg_x: beg_x_abs,
            beg_y: beg_y_abs,
            end_x: end_x_abs,
            end_y: end_y_abs,
            line_width,
        }
    }

    fn snap(&self, dip: f32) -> f32 {
        // MidpointRounding.AwayFromZero.
        let scaled = dip * self.pixel_scale;
        let rounded = if scaled >= 0.0 {
            (scaled + 0.5).floor()
        } else {
            (scaled - 0.5).ceil()
        };
        rounded / self.pixel_scale
    }
}

pub const POWERLINE_FIRST: i32 = 0xE0B8;
pub const POWERLINE_COUNT: i32 = 8;

pub const LEGACY_COMPUTING_FIRST: i32 = 0x1FB00;
pub const LEGACY_COMPUTING_COUNT: i32 = 0x95;

/// The primitives of one character, or `None` when the renderer must keep the
/// font's glyph: an unassigned code point has no rendition, and so does a
/// codepoint outside both ranges.
pub fn try_get(codepoint: i32) -> Option<&'static [GlyphInstruction]> {
    let instructions = if (POWERLINE_FIRST..POWERLINE_FIRST + POWERLINE_COUNT).contains(&codepoint) {
        POWERLINE[(codepoint - POWERLINE_FIRST) as usize]
    } else if (LEGACY_COMPUTING_FIRST..LEGACY_COMPUTING_FIRST + LEGACY_COMPUTING_COUNT)
        .contains(&codepoint)
    {
        LEGACY_COMPUTING[(codepoint - LEGACY_COMPUTING_FIRST) as usize]
    } else {
        return None;
    };
    if instructions.is_empty() {
        None
    } else {
        Some(instructions)
    }
}

/// Whether every primitive of an entry is one the renderer can draw. The two
/// ellipse shapes are not: they are drawn through a clip to the cell, and
/// Win2D has no call for one, so an entry that used them would spill into its
/// neighbours. No shipped entry does, and the renderer keeps the font's glyph
/// rather than draw one unclipped.
pub fn is_drawable(instructions: &[GlyphInstruction]) -> bool {
    if instructions.is_empty() {
        return false;
    }
    instructions
        .iter()
        .all(|instruction| !matches!(instruction.shape, GlyphShape::FilledEllipsis | GlyphShape::EmptyEllipsis))
}

/// The share of the cell a shade primitive covers. The inverse shade is drawn
/// as a plain half, exactly like Windows Terminal's own D2D path does it:
/// telling the two apart needs the pixel shader that path does not use.
pub fn shade_alpha(shape: GlyphShape) -> f32 {
    match shape {
        GlyphShape::Filled025 => 0.25,
        GlyphShape::Filled050 => 0.5,
        GlyphShape::Filled075 => 0.75,
        GlyphShape::Invert050 => 0.5,
        _ => 1.0,
    }
}

/// The fraction of the cell a position stands for, and how many line widths
/// it is moved by. [`GlyphPos::Min`] and [`GlyphPos::Max`] sit half a cell
/// outside, which is what makes them the "leave this point out" marker of a
/// path instruction.
pub fn position(pos: GlyphPos) -> (f32, f32) {
    match pos {
        GlyphPos::Min => (-0.5, 0.0),
        GlyphPos::Max => (1.5, 0.0),
        GlyphPos::Zero => (0.0, 0.0),
        GlyphPos::ZeroAddHalf => (0.0, 0.5),
        GlyphPos::One => (1.0, 0.0),
        GlyphPos::OneSubHalf => (1.0, -0.5),
        GlyphPos::Half => (0.5, 0.0),
        GlyphPos::HalfSubHalf => (0.5, -0.5),
        GlyphPos::HalfAddHalf => (0.5, 0.5),
        GlyphPos::HalfSubOne => (0.5, -1.0),
        GlyphPos::HalfAddOne => (0.5, 1.0),
        GlyphPos::Quarter => (0.25, 0.0),
        GlyphPos::ThreeQuarters => (0.75, 0.0),
        GlyphPos::TwoSixths => (2.0 / 6.0, 0.0),
        GlyphPos::ThreeSixths => (3.0 / 6.0, 0.0),
        GlyphPos::FiveSixths => (5.0 / 6.0, 0.0),
        GlyphPos::Eighth => (1.0 / 8.0, 0.0),
        GlyphPos::ThreeEighths => (3.0 / 8.0, 0.0),
        GlyphPos::FiveEighths => (5.0 / 8.0, 0.0),
        GlyphPos::SevenEighths => (7.0 / 8.0, 0.0),
        GlyphPos::TwoNinths => (2.0 / 9.0, 0.0),
        GlyphPos::ThreeNinths => (3.0 / 9.0, 0.0),
        GlyphPos::FiveNinths => (5.0 / 9.0, 0.0),
        GlyphPos::SixNinths => (6.0 / 9.0, 0.0),
        GlyphPos::EightNinths => (8.0 / 9.0, 0.0),
        GlyphPos::TwoTwelfths => (2.0 / 12.0, 0.0),
        GlyphPos::ThreeTwelfths => (3.0 / 12.0, 0.0),
        GlyphPos::FiveTwelfths => (5.0 / 12.0, 0.0),
        GlyphPos::SixTwelfths => (6.0 / 12.0, 0.0),
        GlyphPos::EightTwelfths => (8.0 / 12.0, 0.0),
        GlyphPos::NineTwelfths => (9.0 / 12.0, 0.0),
        GlyphPos::ElevenTwelfths => (11.0 / 12.0, 0.0),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn g(
        shape: GlyphShape,
        beg_x: GlyphPos,
        beg_y: GlyphPos,
        end_x: GlyphPos,
        end_y: GlyphPos,
    ) -> GlyphInstruction {
        GlyphInstruction {
            shape,
            beg_x,
            beg_y,
            end_x,
            end_y,
        }
    }

    fn cell(width: f32, height: f32) -> GlyphCell {
        GlyphCell {
            left: 0.0,
            top: 0.0,
            width,
            height,
            light_line_width: 1.0,
            pixel_scale: 1.0,
        }
    }

    #[test]
    fn powerline_lookup() {
        assert_eq!(try_get(0xE0B7), None); // below the range
        let triangle = try_get(0xE0B8).unwrap();
        assert_eq!(triangle.len(), 2);
        assert!(is_drawable(triangle));
        assert_eq!(try_get(0xE0B8 + POWERLINE_COUNT), None); // past the range
    }

    #[test]
    fn legacy_computing_lookup_including_reserved() {
        let sextant = try_get(0x1FB00).unwrap();
        assert_eq!(sextant.len(), 1);
        assert_eq!(sextant[0].shape, GlyphShape::Filled100);
        // U+1FB93 is reserved: an empty entry keeps the font glyph.
        assert!(try_get(0x1FB93).is_none());
        assert_eq!(try_get(0x1FB94).unwrap().len(), 2);
        assert_eq!(try_get(0x1FB00 + LEGACY_COMPUTING_COUNT), None);
    }

    #[test]
    fn every_shipped_entry_is_drawable() {
        for table in [POWERLINE, LEGACY_COMPUTING] {
            for entry in table {
                // The reserved U+1FB93 entry is empty: not drawable, the font glyph stays.
                assert!(entry.is_empty() || is_drawable(entry), "an entry uses an unclipped shape");
            }
        }
    }

    #[test]
    fn table_sizes_match_the_documented_ranges() {
        assert_eq!(POWERLINE.len() as i32, POWERLINE_COUNT);
        assert_eq!(LEGACY_COMPUTING.len() as i32, LEGACY_COMPUTING_COUNT);
    }

    #[test]
    fn positions_match_the_declaration_order() {
        assert_eq!(position(GlyphPos::Min), (-0.5, 0.0));
        assert_eq!(position(GlyphPos::Max), (1.5, 0.0));
        assert_eq!(position(GlyphPos::Zero), (0.0, 0.0));
        assert_eq!(position(GlyphPos::ZeroAddHalf), (0.0, 0.5));
        assert_eq!(position(GlyphPos::Half), (0.5, 0.0));
        assert_eq!(position(GlyphPos::HalfSubOne), (0.5, -1.0));
        assert_eq!(position(GlyphPos::ThreeNinths), (3.0 / 9.0, 0.0));
        assert_eq!(position(GlyphPos::ElevenTwelfths), (11.0 / 12.0, 0.0));
    }

    #[test]
    fn shade_alpha_and_drawable_marker() {
        assert_eq!(shade_alpha(GlyphShape::Filled025), 0.25);
        assert_eq!(shade_alpha(GlyphShape::Invert050), 0.5);
        assert_eq!(shade_alpha(GlyphShape::Filled100), 1.0);
        assert!(!is_drawable(&[]));
        assert!(!is_drawable(&[
g(            GlyphShape::FilledEllipsis,
            GlyphPos::Zero,
            GlyphPos::Zero,
            GlyphPos::One,
            GlyphPos::One
        )]));
    }

    #[test]
    fn endpoints_snap_to_the_pixel_grid() {
        // A light horizontal line across the middle: snapped to whole pixels,
        // held inside the cell by half its stroke.
        let instruction = g(GlyphShape::LightLine, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One, GlyphPos::Half);
        let endpoints = cell(10.0, 20.0).endpoints(instruction);
        assert_eq!(endpoints.beg_x, 0.5); // half the stroke inside the cell
        assert_eq!(endpoints.end_x, 9.5);
        assert_eq!(endpoints.beg_y, 10.5);
        assert_eq!(endpoints.end_y, 10.5);
        assert_eq!(endpoints.line_width, 1.0);

        // A heavy line is twice the stroke.
        let heavy = g(GlyphShape::HeavyLine, GlyphPos::Zero, GlyphPos::Half, GlyphPos::One, GlyphPos::Half);
        let endpoints = cell(10.0, 20.0).endpoints(heavy);
        assert_eq!(endpoints.line_width, 2.0);
        assert_eq!(endpoints.beg_x, 1.0);
        assert_eq!(endpoints.end_x, 9.0);

        // A hollow rectangle: the path is inset half a stroke and snapped with
        // AwayFromZero, exactly like the C# formula produces for Zero..One.
        let rect = g(GlyphShape::EmptyRect, GlyphPos::Zero, GlyphPos::Zero, GlyphPos::One, GlyphPos::One);
        let endpoints = cell(10.0, 10.0).endpoints(rect);
        assert_eq!(endpoints.beg_x, -0.5);
        assert_eq!(endpoints.end_x, 10.5);

        // Non-snapping pixel scale keeps fractional geometry on the grid.
        let snap_cell = GlyphCell {
            left: 0.0,
            top: 0.0,
            width: 10.0,
            height: 10.0,
            light_line_width: 1.0,
            pixel_scale: 2.0,
        };
        let endpoints = snap_cell.endpoints(instruction);
        // snap(5.0 - 0.5) at scale 2 keeps 4.5 on the half-DIP grid; the stroke
        // offset adds back half a width.
        assert_eq!(endpoints.beg_y, 5.0);
    }

    #[test]
    fn corner_radius_is_the_smaller_bound() {
        assert_eq!(cell(10.0, 20.0).corner_radius(), 5.0); // 5 × light stroke
        let wide_stroke = GlyphCell {
            light_line_width: 4.0,
            ..cell(10.0, 20.0)
        };
        assert_eq!(wide_stroke.corner_radius(), 5.0); // min(20, 5) wins over 20
        let thin_cell = GlyphCell {
            light_line_width: 4.0,
            ..cell(6.0, 6.0)
        };
        assert_eq!(thin_cell.corner_radius(), 3.0); // half the cell width
    }
}
