//! Tab selection and separator rules (`TabSelection.cs`, `TabSeparators.cs`).

/// `TabSelection.AfterClose`: which tab ends up selected after one is closed.
/// Closing a tab in front of the active one only shifts its index; closing a
/// tab behind it changes nothing; closing the active tab hands the selection
/// to the tab that took its place, or to the new last tab.
pub fn after_close(active: i32, closed: i32, count_after_close: i32) -> i32 {
    if count_after_close <= 0 {
        return 0;
    }
    if closed < active {
        return active - 1;
    }
    if closed == active {
        return active.min(count_after_close - 1);
    }
    active
}

/// `TabSeparators.Show`: where the tab rail draws its thin separators. The
/// design separates two quiet, inactive tabs only: never next to the active
/// tab, never next to a hovered one, and never in front of the first tab,
/// because there is nothing on its left to separate it from.
pub fn separator_show(index: i32, active: i32, hovered: bool, previous_hovered: bool, top_rail: bool) -> bool {
    if !top_rail || index <= 0 {
        return false;
    }
    if index == active || hovered {
        return false;
    }
    if index - 1 == active || previous_hovered {
        return false;
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tab_close_hands_off_the_selection() {
        assert_eq!(after_close(2, 0, 3), 1); // closed in front: index shifts
        assert_eq!(after_close(2, 1, 3), 1);
        assert_eq!(after_close(2, 3, 3), 2); // closed behind: unchanged
        assert_eq!(after_close(2, 2, 3), 2); // active closed: successor
        assert_eq!(after_close(3, 3, 3), 2); // last closed: new last tab
        assert_eq!(after_close(0, 0, 0), 0); // nothing left
    }

    #[test]
    fn separators_separate_two_quiet_tabs_only() {
        assert!(!separator_show(0, 0, false, false, true)); // first tab
        assert!(separator_show(2, 0, false, false, true)); // between quiet tabs
        assert!(!separator_show(1, 1, false, false, true)); // at the active tab
        assert!(!separator_show(2, 1, false, false, true)); // right of the active tab
        assert!(!separator_show(2, 0, true, false, true)); // hovered
        assert!(!separator_show(2, 0, false, true, true)); // previous hovered
        assert!(!separator_show(2, 0, false, false, false)); // side rail
    }
}
