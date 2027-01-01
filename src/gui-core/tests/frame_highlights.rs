#![cfg(feature = "vt")]

use gui_core::terminal::vt::session::{SessionCallbacks, SessionCore, SessionOptions};

#[test]
fn search_highlights_are_marked_in_frame() {
    let session = SessionCore::create(
        None,
        None,
        SessionOptions { cols: 30, rows: 6, ..SessionOptions::default() },
        SessionCallbacks::default(),
    )
    .unwrap();
    session.feed_vt(b"alpha beta alpha\r\n").unwrap();
    assert!(session.search_set(b"alpha"));
    let (total, _) = session.search_stats();
    assert_eq!(total, 2);
    session.search_step(1);
    let (total, selected) = session.search_stats();
    assert_eq!(total, 2);
    assert_eq!(selected, 0);
    let frame = session.acquire_frame().unwrap();
    let mut match_cells = Vec::new();
    let mut active_cells = Vec::new();
    for (i, cell) in frame.cell_items.iter().enumerate() {
        if cell.style_flags & (1 << 15) != 0 {
            match_cells.push(i);
        }
        if cell.style_flags & (1 << 16) != 0 {
            active_cells.push(i);
        }
    }
    assert!(match_cells.contains(&0));
}


#[test]
fn mode_2027_sets_unicode_grapheme_width() {
    let session = SessionCore::create(
        None,
        None,
        SessionOptions { cols: 20, rows: 4, ..SessionOptions::default() },
        SessionCallbacks::default(),
    )
    .unwrap();
    session.set_mode_default(2027, true);
    assert!(session.mode(2027));
    let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}";
    session.feed_vt(family.as_bytes()).unwrap();
    let frame = session.acquire_frame().unwrap();
    let mut total = 0u32;
    for x in 0..20 {
        let cell = frame.cell_items[x];
        if cell.grapheme_len > 0 {
            total += cell.cell_width;
        }
    }
    assert_eq!(total, 2);
}
