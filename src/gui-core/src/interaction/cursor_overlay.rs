//! Cursor overlay rules (`CursorOverlay.cs`): which cell supplies the
//! cursor's glyph and width, where keyboard selection draws the cursor, and
//! how the cursor stays visible over a selection whose colours match it.

use crate::theme::color::Rgb;

/// How a row cell relates to the cursor cell.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum CursorCellMatch {
    #[default]
    None,
    Head,
    WideTail,
}

/// `CursorOverlay.MatchCell`: classifies one cell of the cursor's row. A wide
/// glyph's tail spacer carries no glyph; the head cell already supplied it on
/// the previous iteration, so the tail must not be reported as the cursor's
/// head (that left a one-cell cursor cutting the wide glyph in half). The
/// tail column is recognized from the wide head cell one cell to its left.
pub fn match_cell(col: i32, cursor_x: i32, tail_cell: bool, wide: bool, accept_wide_tail: bool) -> CursorCellMatch {
    if tail_cell {
        return CursorCellMatch::None;
    }
    if col == cursor_x {
        return CursorCellMatch::Head;
    }
    if wide && accept_wide_tail && col + 1 == cursor_x {
        return CursorCellMatch::WideTail;
    }
    CursorCellMatch::None
}

/// `CursorOverlay.OverrideCell`: the viewport cell keyboard selection draws
/// the cursor on, or `None` when there is no keyboard selection or its moving
/// endpoint is outside the viewport.
pub fn override_cell(
    keyboard_selecting: bool,
    has_selection: bool,
    end_x: u16,
    end_screen_y: u32,
    offset: i64,
    rows: i32,
) -> Option<(u16, u16)> {
    if !keyboard_selecting || !has_selection {
        return None;
    }
    let viewport_y = end_screen_y as i64 - offset;
    if viewport_y < 0 || viewport_y >= rows as i64 {
        return None;
    }
    Some((end_x, viewport_y as u16))
}

/// `CursorOverlay.SelectionColors`: the block cursor's fill and text colours.
/// Some themes (Catppuccin Frappe) give the cursor exactly the selection's
/// background and foreground, so a cursor drawn over the selection disappears
/// and the moving endpoint looks stuck. Swap the two in that case to keep the
/// block readable against the highlight; every other pair is unchanged.
pub fn selection_colors(
    cursor_fill: Rgb,
    cursor_text: Rgb,
    selection_fill: Option<Rgb>,
) -> (Rgb, Rgb) {
    match selection_fill {
        Some(background) if background == cursor_fill => (cursor_text, cursor_fill),
        _ => (cursor_fill, cursor_text),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn match_cell_rules() {
        assert_eq!(match_cell(3, 3, false, false, false), CursorCellMatch::Head);
        assert_eq!(match_cell(4, 3, false, false, false), CursorCellMatch::None);
        // A tail spacer is never the cursor.
        assert_eq!(match_cell(3, 3, true, false, false), CursorCellMatch::None);
        // The head of the wide glyph whose tail is the cursor cell (col + 1 == cursorX).
        assert_eq!(match_cell(2, 3, false, true, true), CursorCellMatch::WideTail);
        assert_eq!(match_cell(2, 3, false, true, false), CursorCellMatch::None);
        assert_eq!(match_cell(4, 3, false, true, true), CursorCellMatch::None);
    }

    #[test]
    fn override_cell_bounds() {
        assert_eq!(override_cell(true, true, 7, 2, 0, 10), Some((7, 2)));
        assert_eq!(override_cell(true, true, 7, 2, 2, 10), Some((7, 0)));
        assert_eq!(override_cell(true, true, 7, 1, 2, 10), None); // above viewport
        assert_eq!(override_cell(true, true, 7, 12, 2, 10), None); // below viewport
        assert_eq!(override_cell(true, false, 7, 2, 0, 10), None); // no selection
        assert_eq!(override_cell(false, true, 7, 2, 0, 10), None); // not selecting
    }

    #[test]
    fn selection_colors_swap_only_on_exact_match() {
        let fill = Rgb::new(10, 20, 30);
        let text = Rgb::new(200, 210, 220);
        let other = Rgb::new(1, 2, 3);
        // The cursor disappears over the selection: swap.
        assert_eq!(selection_colors(fill, text, Some(fill)), (text, fill));
        // Every other pair is unchanged.
        assert_eq!(selection_colors(fill, text, Some(other)), (fill, text));
        assert_eq!(selection_colors(fill, text, None), (fill, text));
    }
}
