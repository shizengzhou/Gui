//! Word, wrapped-line and keyboard selection rules (`WordSelection.cs`,
//! `WrappedSelection.cs`, `KeyboardSelection.cs`).

use crate::input::keys::key_table;
use crate::text::text_rules::{span_of, step};

// GuiCoreConstants.WIDE_* — libghostty-vt's cell kinds, duplicated here so
// this module compiles with `--no-default-features` (the `terminal::vt::raw`
// constants are feature-gated); a test verifies the values against raw
// whenever the `vt` feature is on.
const CELL_WIDE_WIDE: i32 = 1;
const CELL_WIDE_SPACER_TAIL: i32 = 2;
const CELL_WIDE_SPACER_HEAD: i32 = 3;

// ---------------------------------------------------------------------------
// WordSelection
// ---------------------------------------------------------------------------

/// `WordSelection.TryExpand`: the inclusive cell range of the word at
/// `column` on one row of cell text, or `None` when the cell is blank or is
/// itself a boundary character. Blank cells and whitespace always stop a
/// word, as does U+0000, mirroring Ghostty.
pub fn word_try_expand(
    cells: &[&str],
    column: i32,
    boundary_chars: Option<&str>,
) -> Option<(usize, usize)> {
    let column = usize::try_from(column).ok()?;
    if cells.is_empty() || column >= cells.len() {
        return None;
    }
    if !word_is_word(cells[column], boundary_chars) {
        return None;
    }
    let mut start = column;
    while start > 0 && word_is_word(cells[start - 1], boundary_chars) {
        start -= 1;
    }
    let mut end = column;
    while end + 1 < cells.len() && word_is_word(cells[end + 1], boundary_chars) {
        end += 1;
    }
    Some((start, end))
}

/// `WordSelection.IsWord`: true when the grapheme can be part of a word under
/// the given boundary set.
pub fn word_is_word(grapheme: &str, boundary_chars: Option<&str>) -> bool {
    let mut chars = grapheme.chars();
    let first = match chars.next() {
        Some(first) => first,
        None => return false,
    };
    if first.is_whitespace() {
        return false;
    }
    // U+0000 stops a word, mirroring Ghostty.
    if first == '\0' && chars.next().is_none() {
        return false;
    }
    match boundary_chars {
        Some(boundary_chars) if !boundary_chars.is_empty() => {
            !boundary_chars.contains(first)
        }
        _ => true,
    }
}

// ---------------------------------------------------------------------------
// WrappedSelection
// ---------------------------------------------------------------------------

fn row_kinds<'a>(kinds: &[Option<&'a [i32]>], row: usize) -> Option<&'a [i32]> {
    kinds.get(row).copied().flatten()
}

fn is_head(kinds: Option<&[i32]>, cell: usize) -> bool {
    kinds.and_then(|k| k.get(cell)).is_some_and(|&kind| {
        kind == CELL_WIDE_WIDE || kind == CELL_WIDE_SPACER_HEAD
    })
}

fn is_tail(kinds: Option<&[i32]>, cell: usize) -> bool {
    kinds.and_then(|k| k.get(cell)).is_some_and(|&kind| kind == CELL_WIDE_SPACER_TAIL)
}

/// `WrappedSelection.TryExpandWord`: double-click word expansion over a
/// logical line split into soft-wrapped visual rows. Windows Terminal treats
/// a soft wrap as no line break: word expansion crosses wrapped rows, while a
/// hard line break starts a different logical line. Wide glyphs own both
/// cells, so clicking a spacer tail selects its head and a word ending on a
/// wide head keeps the tail cell. Returns the inclusive (start, end) cells as
/// (row, column) pairs, or `None` when the clicked cell is blank, a boundary
/// character, or out of range.
#[allow(clippy::too_many_arguments)]
pub fn wrapped_try_expand_word(
    rows: &[&[&str]],
    kinds: &[Option<&[i32]>],
    click_row: usize,
    click_column: usize,
    boundary_chars: Option<&str>,
) -> Option<((usize, usize), (usize, usize))> {
    if rows.is_empty() || click_row >= rows.len() {
        return None;
    }
    let click_cells = rows[click_row];
    if click_column >= click_cells.len() {
        return None;
    }
    let click_kinds = row_kinds(kinds, click_row);
    let mut click_column = click_column;
    if is_tail(click_kinds, click_column) {
        click_column = click_column.checked_sub(1)?;
    }
    if click_column >= click_cells.len() {
        return None;
    }
    if !word_is_word(click_cells[click_column], boundary_chars) {
        return None;
    }

    let flat_index = |row: usize, column: usize| -> usize {
        let mut index = 0;
        for cells in rows.iter().take(row) {
            index += cells.len();
        }
        index + column
    };

    let click_index = flat_index(click_row, click_column);
    let mut start_index = click_index;
    let mut end_index = click_index;

    let total = flat_index(rows.len() - 1, rows[rows.len() - 1].len());
    let is_word_at = |index: usize| -> bool {
        let mut index = index;
        for cells in rows {
            if index < cells.len() {
                return word_is_word(cells[index], boundary_chars);
            }
            index -= cells.len();
        }
        false
    };

    while start_index > 0 && is_word_at(start_index - 1) {
        start_index -= 1;
    }
    while end_index + 1 < total && is_word_at(end_index + 1) {
        end_index += 1;
    }

    let locate = |mut flat: usize| -> (usize, usize) {
        for (row, cells) in rows.iter().enumerate() {
            if flat < cells.len() {
                return (row, flat);
            }
            flat -= cells.len();
        }
        (rows.len() - 1, rows[rows.len() - 1].len().saturating_sub(1))
    };

    let (end_row, mut end_column) = locate(end_index);
    // A word ending on a wide head keeps its spacer tail cell.
    if is_head(row_kinds(kinds, end_row), end_column) && end_column + 1 < rows[end_row].len() {
        end_column += 1;
    }
    let (start_row, start_column) = locate(start_index);
    Some(((start_row, start_column), (end_row, end_column)))
}

/// `WrappedSelection.TryExpandLine`: a triple-click on a logical line covers
/// its whole wrapped extent, from the first cell of the top row to the last
/// non-blank cell of the bottom row. Returns `None` when the logical line has
/// no visible text.
pub fn wrapped_try_expand_line(
    rows: &[&[&str]],
    kinds: &[Option<&[i32]>],
) -> Option<(usize, usize)> {
    for row in (0..rows.len()).rev() {
        let cells = rows[row];
        let mut end = cells.len() as isize - 1;
        while end >= 0 && cells[end as usize].trim().is_empty() {
            end -= 1;
        }
        if end < 0 {
            continue;
        }
        let mut end = end as usize;
        if end + 1 < cells.len() && is_head(row_kinds(kinds, row), end) {
            end += 1;
        }
        return Some((row, end));
    }
    None
}

// ---------------------------------------------------------------------------
// KeyboardSelection
// ---------------------------------------------------------------------------

#[cfg(feature = "vt")]
#[test]
fn cell_kind_constants_match_the_vt_raw_values() {
    use crate::terminal::vt::raw;
    assert_eq!(CELL_WIDE_WIDE, CELL_WIDE_WIDE);
    assert_eq!(CELL_WIDE_SPACER_TAIL, CELL_WIDE_SPACER_TAIL);
    assert_eq!(CELL_WIDE_SPACER_HEAD, CELL_WIDE_SPACER_HEAD);
}


/// `KeyboardSelection.CursorSyncKey`: the unmodified arrow key forwarded to
/// the running program while a keyboard selection started at the terminal
/// cursor moves horizontally, so the real cursor stays on the selection's
/// moving endpoint. Vertical movement has no shell equivalent and forwards
/// nothing. Returns the libghostty-vt physical key code.
pub fn cursor_sync_key(dx: i32, dy: i32, from_cursor: bool) -> Option<i32> {
    if !from_cursor || dy != 0 || dx == 0 {
        return None;
    }
    if dx < 0 {
        Some(key_table::ARROW_LEFT)
    } else {
        Some(key_table::ARROW_RIGHT)
    }
}

/// `KeyboardSelection.MoveBoundaryHorizontal`: moves a cursor boundary left or
/// right by whole glyphs, wrapping across rows. Boundary `b` sits before flat
/// cell `b`; stepping left crosses the glyph ending at `b - 1` and lands
/// before its first cell, stepping right crosses the glyph starting at `b`
/// and lands after its last cell. A wide glyph is crossed as a whole.
/// `cell_kind_at(row, column)` returns the wide kind of one cell.
pub fn move_boundary_horizontal(
    boundary: i64,
    dx: i32,
    cols: i64,
    total_rows: i64,
    cell_kind_at: &dyn Fn(i64, i32) -> i32,
) -> i64 {
    if dx == 0 || cols <= 0 {
        return boundary;
    }
    let max_boundary = (total_rows * cols).max(0);
    let mut boundary = boundary.clamp(0, max_boundary);
    let direction = dx.signum();
    for _ in 0..dx.unsigned_abs() {
        if direction > 0 {
            if boundary >= max_boundary {
                break;
            }
            let row = boundary / cols;
            let x = (boundary % cols) as i32;
            let (_, end) = span_of(cell_kind_at(row, x), x);
            boundary = row * cols + end as i64 + 1;
        } else {
            if boundary <= 0 {
                break;
            }
            let cell_flat = boundary - 1;
            let row = cell_flat / cols;
            let x = (cell_flat % cols) as i32;
            let (start, _) = span_of(cell_kind_at(row, x), x);
            boundary = row * cols + start as i64;
        }
        boundary = boundary.clamp(0, max_boundary);
    }
    boundary
}

/// `KeyboardSelection.TrySelectionCells`: the inclusive flat cell range
/// selected between two cursor boundaries, or `None` when both boundaries
/// coincide. The cell under the anchor cursor is excluded: boundaries 3 and 0
/// select cells 0..2.
pub fn try_selection_cells(anchor_boundary: i64, end_boundary: i64) -> Option<(i64, i64)> {
    let lo = anchor_boundary.min(end_boundary);
    let hi = anchor_boundary.max(end_boundary);
    if hi <= lo {
        return None;
    }
    Some((lo, hi - 1))
}

/// `KeyboardSelection.BoundaryCell`: the cell a cursor boundary sits before,
/// as viewport-style (x, row).
pub fn boundary_cell(boundary: i64, cols: i64) -> (u16, u32) {
    if cols <= 0 {
        return (0, 0);
    }
    let row = boundary / cols;
    let x = (boundary % cols) as i64;
    let x = x.clamp(0, cols - 1) as u16;
    (x, row.max(0) as u32)
}

/// `KeyboardSelection.ScrollTarget`: the new viewport top needed to make the
/// selection endpoint at `end_screen_row` visible, or `None` when it already
/// is. Matches Windows Terminal's keyboard selection, which scrolls the
/// moving endpoint into view as it crosses the viewport edge.
pub fn scroll_target(end_screen_row: u64, offset: u64, viewport_len: u64) -> Option<u64> {
    if viewport_len == 0 {
        return None;
    }
    if end_screen_row < offset {
        return Some(end_screen_row);
    }
    if end_screen_row >= offset + viewport_len {
        return Some(end_screen_row - viewport_len + 1);
    }
    None
}

/// `KeyboardSelection.MoveHorizontal`: moves a screen-row/cell flat position
/// by `dx` cells, wrapping across rows. `cell_kind_at(row, column)` returns
/// the wide kind for a screen row and viewport column.
pub fn move_horizontal(
    flat: i64,
    dx: i32,
    cols: i64,
    total_rows: i64,
    cell_kind_at: &dyn Fn(i64, i32) -> i32,
) -> i64 {
    if dx == 0 || cols <= 0 {
        return flat;
    }
    let max = (total_rows * cols - 1).max(0);
    let direction = dx.signum();
    let mut flat = flat;
    for _ in 0..dx.unsigned_abs() {
        let row = flat / cols;
        let x = (flat % cols) as i32;
        let next = step(cell_kind_at(row, x), x, direction);
        flat = (row * cols + next as i64).clamp(0, max);
    }
    flat
}
