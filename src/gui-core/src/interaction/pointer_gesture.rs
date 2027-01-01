//! The pointer state a press starts (`PointerGesture.cs`): Ghostty's
//! click-repeat rule (a press on the same cell inside
//! "click-repeat-interval" continues a double or triple click) and the drag
//! flag a release reads (a press the pointer left must not open a link).

/// Ghostty's non-macOS default for "click-repeat-interval".
pub const DEFAULT_REPEAT_INTERVAL_MS: i64 = 500;

#[derive(Debug, Clone, Copy, Default)]
pub struct PointerGesture {
    time: i64,
    x: i32,
    y: i32,
    count: i32,

    anchor_x: i32,
    anchor_y: i32,
    dragged: bool,
}

impl PointerGesture {
    /// The count of the last press, 1..=3.
    pub fn click_count(&self) -> i32 {
        self.count
    }

    /// True once the pointer left the press cell while the press is held.
    pub fn dragged(&self) -> bool {
        self.dragged
    }

    /// `Press`: records a press on a cell and returns how many clicks the
    /// press continues: 2 selects the word under the pointer and 3 or later
    /// the line. A press after the interval or on another cell starts over at
    /// 1; a non-positive interval means the 500 ms default.
    pub fn press(&mut self, now_ms: i64, cell_x: i32, cell_y: i32, interval_ms: i64) -> i32 {
        let interval = if interval_ms > 0 { interval_ms } else { DEFAULT_REPEAT_INTERVAL_MS };
        let repeat = self.count > 0
            && now_ms - self.time <= interval
            && cell_x == self.x
            && cell_y == self.y;
        self.count = if repeat { (self.count + 1).min(3) } else { 1 };
        self.time = now_ms;
        self.x = cell_x;
        self.y = cell_y;
        self.count
    }

    /// `BeginDrag`: starts the drag check for a selection press on a cell.
    pub fn begin_drag(&mut self, cell_x: i32, cell_y: i32) {
        self.anchor_x = cell_x;
        self.anchor_y = cell_y;
        self.dragged = false;
    }

    /// `DragTo`: returns true once the pointer has left the press cell. Motion
    /// inside that cell is not a drag; leaving the surface always is, even
    /// when the clamped cell still reads as the anchor, because the pointer is
    /// outside the text the press started on.
    pub fn drag_to(&mut self, cell_x: i32, cell_y: i32, outside: bool) -> bool {
        if self.dragged {
            return true;
        }
        if !outside && cell_x == self.anchor_x && cell_y == self.anchor_y {
            return false;
        }
        self.dragged = true;
        true
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn click_repeat_counts_up_to_three() {
        let mut gesture = PointerGesture::default();
        assert_eq!(gesture.press(0, 5, 5, 500), 1);
        assert_eq!(gesture.press(100, 5, 5, 500), 2);
        assert_eq!(gesture.press(200, 5, 5, 500), 3);
        assert_eq!(gesture.press(300, 5, 5, 500), 3); // capped at triple
        // Another cell starts over.
        assert_eq!(gesture.press(400, 6, 5, 500), 1);
        // Past the interval starts over.
        assert_eq!(gesture.press(400 + 501, 5, 5, 500), 1);
    }

    #[test]
    fn non_positive_interval_uses_the_default() {
        let mut gesture = PointerGesture::default();
        assert_eq!(gesture.press(0, 5, 5, 0), 1);
        // 501 ms later than the press: outside the 500 ms default.
        assert_eq!(gesture.press(501, 5, 5, -1), 1);
        // Exactly 500 ms: inside.
        let mut gesture = PointerGesture::default();
        assert_eq!(gesture.press(0, 5, 5, -1), 1);
        assert_eq!(gesture.press(500, 5, 5, -1), 2);
    }

    #[test]
    fn drag_flag_rules() {
        let mut gesture = PointerGesture::default();
        gesture.begin_drag(5, 5);
        assert!(!gesture.drag_to(5, 5, false)); // motion inside the cell
        assert!(gesture.drag_to(6, 5, false)); // left the cell
        assert!(gesture.drag_to(6, 5, false)); // sticky once dragged

        let mut gesture = PointerGesture::default();
        gesture.begin_drag(5, 5);
        assert!(gesture.drag_to(5, 5, true)); // leaving the surface always drags
    }
}
