//! Filtered-list and theme-picker stepping (`PaletteSelection.cs`,
//! `ThemeWindow.cs`).

/// `PaletteSelection.Step`: arrow-key stepping for the command palette. Rows
/// the filter hid are skipped, the selection wraps at both ends, and a list
/// where nothing survived the filter is left alone so the highlight never
/// parks on a row the user can neither see nor reach.
///
/// `current` is the row count when nothing is selected yet (a freshly opened
/// submenu); the first arrow then picks the first or last visible row
/// depending on its direction.
pub fn palette_step(visible: &[bool], current: i32, down: bool) -> i32 {
    let count = visible.len() as i32;
    if count == 0 {
        return current;
    }

    // "Nothing selected yet" and a stale index both start one step outside the
    // list, so the first iteration lands on its first or last row.
    let mut next = if current < 0 || current >= count {
        if down { -1 } else { count }
    } else {
        current
    };

    for _ in 0..count {
        next = if down {
            (next + 1).rem_euclid(count)
        } else {
            (next + count - 1).rem_euclid(count)
        };
        if visible[next as usize] {
            return next;
        }
    }

    current
}

/// `ThemeWindow.ClampStart`: clamps the window's first row so it can still
/// fill itself from the list.
pub fn theme_window_clamp_start(start: i32, count: i32, visible: i32) -> i32 {
    if count <= 0 || visible <= 0 {
        return 0;
    }
    start.clamp(0, (count - visible).max(0))
}

/// `ThemeWindow.Step`: the row to highlight after one arrow key and the
/// window's first row. The selection wraps at both ends and the window
/// scrolls only as far as the new row needs. `selected` is -1 when nothing is
/// selected yet.
pub fn theme_window_step(count: i32, selected: i32, down: bool, visible: i32, start: i32) -> (i32, i32) {
    if count <= 0 {
        return (selected, 0);
    }

    let next = if selected < 0 || selected >= count {
        if down { 0 } else { count - 1 }
    } else if down {
        (selected + 1) % count
    } else {
        (selected + count - 1) % count
    };

    (next, theme_window_start_for(next, count, visible, start))
}

/// `ThemeWindow.Scroll`: scrolls the window by one page (the mouse wheel
/// step), clamped to the list.
pub fn theme_window_scroll(count: i32, start: i32, up: bool, visible: i32) -> i32 {
    let step = if up { -visible } else { visible };
    theme_window_clamp_start(start + step, count, visible)
}

fn theme_window_start_for(index: i32, count: i32, visible: i32, start: i32) -> i32 {
    if visible <= 0 {
        return 0;
    }
    if index < start {
        return index;
    }
    if index >= start + visible {
        return index - visible + 1;
    }
    theme_window_clamp_start(start, count, visible)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn palette_steps_skip_hidden_rows_and_wrap() {
        let visible = [true, false, true, false, true];
        assert_eq!(palette_step(&visible, 5, true), 0); // nothing selected: first visible
        assert_eq!(palette_step(&visible, 5, false), 4); // nothing selected: last visible
        assert_eq!(palette_step(&visible, 0, true), 2); // hidden row skipped
        assert_eq!(palette_step(&visible, 2, true), 4);
        assert_eq!(palette_step(&visible, 4, true), 0); // wrap
        assert_eq!(palette_step(&visible, 0, false), 4); // wrap backwards
        assert_eq!(palette_step(&[false, false], 5, true), 5); // nothing visible: unchanged
        assert_eq!(palette_step(&[], 2, true), 2);
    }

    #[test]
    fn theme_window_keeps_the_highlight_visible() {
        assert_eq!(theme_window_step(10, -1, true, 5, 0), (0, 0));
        assert_eq!(theme_window_step(10, 4, true, 5, 0), (5, 1)); // window scrolls
        assert_eq!(theme_window_step(10, 5, false, 5, 1), (4, 1));
        assert_eq!(theme_window_step(10, 9, true, 5, 5), (0, 0)); // wrap to top
        assert_eq!(theme_window_step(10, 0, false, 5, 0), (9, 5)); // wrap to bottom
        assert_eq!(theme_window_step(0, 3, true, 5, 0), (3, 0)); // empty list
    }

    #[test]
    fn theme_window_scroll_pages() {
        assert_eq!(theme_window_scroll(20, 0, false, 5), 5);
        assert_eq!(theme_window_scroll(20, 5, true, 5), 0);
        assert_eq!(theme_window_scroll(20, 18, false, 5), 15); // clamped
        assert_eq!(theme_window_scroll(20, 2, true, 5), 0); // clamped at zero
        assert_eq!(theme_window_scroll(0, 3, false, 5), 0);
    }

    #[test]
    fn clamp_start_fills_the_window() {
        assert_eq!(theme_window_clamp_start(7, 10, 5), 5);
        assert_eq!(theme_window_clamp_start(-2, 10, 5), 0);
        assert_eq!(theme_window_clamp_start(3, 10, 0), 0);
        assert_eq!(theme_window_clamp_start(3, 0, 5), 0);
    }
}
