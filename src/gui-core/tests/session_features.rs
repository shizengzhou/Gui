#![cfg(feature = "vt")]

use gui_core::terminal::vt::session::{SessionCallbacks, SessionCore, SessionOptions};
use std::sync::Arc;
use std::time::{Duration, Instant};

fn new_session() -> Arc<SessionCore> {
    SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks::default(),
    )
    .unwrap()
}

fn drain_events_matching(
    session: &SessionCore,
    kind: u32,
) -> Vec<gui_core::terminal::vt::frame::EventRecord> {
    let (records, _) = session.poll_event_records();
    records.into_iter().filter(|r| r.kind == kind).collect()
}

#[test]
fn enquiry_is_answered_from_configured_bytes() {
    let session = new_session();
    session.set_enquiry_response(b"enq-reply-1");
    session.feed_vt(b"\x05").unwrap();
    assert_eq!(session.drain_output_bytes(), b"enq-reply-1");

    session.set_enquiry_response(b"second");
    session.feed_vt(b"\x05").unwrap();
    assert_eq!(session.drain_output_bytes(), b"second");
}

#[test]
fn osc_color_report_format_rewrites_or_suppresses_replies() {
    let session = new_session();
    let theme = gui_core::theme::TerminalTheme::create_design(false);
    let native_theme = gui_core::terminal::vt::frame::GuiTheme {
        fg: ((theme.foreground.r as u32) << 16)
            | ((theme.foreground.g as u32) << 8)
            | theme.foreground.b as u32,
        bg: ((theme.background.r as u32) << 16)
            | ((theme.background.g as u32) << 8)
            | theme.background.b as u32,
        cursor: 0,
        flags: 0,
        selection_bg: 0,
        selection_fg: 0,
        palette: [0; 256],
        struct_size: std::mem::size_of::<gui_core::terminal::vt::frame::GuiTheme>() as u32,
    };
    session.apply_theme(&native_theme);
    session.drain_output_bytes();
    session.set_osc_color_report_format("16-bit");
    session.feed_vt(b"\x1b]10;?\x1b\\").unwrap();
    let sixteen = session.drain_output_bytes();
    let text16 = String::from_utf8_lossy(&sixteen);
    assert!(
        text16.starts_with("\x1b]10;rgb:"),
        "expected 16-bit OSC 10 reply, got {text16:?}"
    );

    session.set_osc_color_report_format("8-bit");
    session.feed_vt(b"\x1b]10;?\x1b\\").unwrap();
    let eight = session.drain_output_bytes();
    let text8 = String::from_utf8_lossy(&eight);
    assert!(text8.starts_with("\x1b]10;rgb:"));
    assert!(
        text8.len() < sixteen.len(),
        "8-bit reply must be shorter: {text8:?}"
    );

    session.set_osc_color_report_format("none");
    session.feed_vt(b"\x1b]10;?\x1b\\").unwrap();
    assert!(
        session.drain_output_bytes().is_empty(),
        "none format must suppress OSC 10 reply"
    );
    session.feed_vt(b"\x1b[5n").unwrap();
    assert!(
        !session.drain_output_bytes().is_empty(),
        "non-color replies must still pass"
    );
}

#[test]
fn osc52_clipboard_write_and_read_emit_events_and_replies() {
    let session = new_session();
    session
        .feed_vt(b"\x1b]52;c;aGVsbG8tY2xpcA==\x1b\\")
        .unwrap();
    let events = drain_events_matching(&session, 7);
    assert_eq!(events.len(), 1);
    assert_eq!(events[0].body, b"hello-clip");
    assert_eq!(events[0].flags, 1);

    session.set_clipboard_text(b"stored-text");
    session.feed_vt(b"\x1b]52;c;?\x1b\\").unwrap();
    let reply = session.drain_output_bytes();
    let reply_str = String::from_utf8_lossy(&reply);
    assert!(
        reply_str.contains("c3RvcmVkLXRleHQ="),
        "OSC 52 read should return base64 of stored-text, got {reply_str:?}"
    );
}

#[test]
fn desktop_notifications_emit_titles_and_bodies() {
    let session = new_session();
    session.feed_vt(b"\x1b]9;SimpleNote\x07").unwrap();
    session
        .feed_vt(b"\x1b]777;notify;TitleA;BodyB\x1b\\")
        .unwrap();
    let events = drain_events_matching(&session, 10);
    assert!(
        events.len() >= 2,
        "expected desktop notification events, got {events:?}"
    );
    let flat = events
        .iter()
        .any(|e| e.body == b"SimpleNote" || e.title == b"SimpleNote");
    assert!(flat, "OSC 9 SimpleNote missing: {events:?}");
    let pair = events
        .iter()
        .any(|e| e.title == b"TitleA" && e.body == b"BodyB");
    assert!(pair, "OSC 777 title/body mismatch: {events:?}");
}

#[test]
fn osc7501_program_status_updates_badge_state_and_events() {
    let session = new_session();
    session
        .feed_vt(b"\x1b]7501;state=working:progress=42\x1b\\")
        .unwrap();
    let status = session.program_status();
    assert_eq!(status.state, 1, "working state is 1");
    assert_eq!(status.progress, 42);
    assert!(status.active);

    session
        .feed_vt(b"\x1b]7501;state=blocked:kind=question:app=demo:msg=SGVscA==\x1b\\")
        .unwrap();
    let status = session.program_status();
    assert_eq!(status.state, 3);
    assert_eq!(
        status.kind, 2,
        "QUESTION kind is 2 per GhosttyProgramStatusKind"
    );
    assert_eq!(status.message, b"Help");
    assert!(status.active);

    session.feed_vt(b"\x1b]7501;state=idle\x1b\\").unwrap();
    assert!(!session.program_status().active);

    let events = drain_events_matching(&session, 11);
    assert!(events.len() >= 3);
    let working = &events[0];
    assert_eq!(working.a, 1);
    assert_eq!(working.b, 42);
}

#[test]
fn csi_8_window_resize_request_emits_event_without_resizing_pty() {
    let session = new_session();
    session.feed_vt(b"\x1b[8;40;120t").unwrap();
    let events = drain_events_matching(&session, 12);
    assert_eq!(
        events.len(),
        1,
        "CSI 8 t must emit one resize request event"
    );
    assert_eq!(events[0].a, 120, "a carries columns");
    assert_eq!(events[0].b, 40, "b carries rows");
}

#[test]
fn ownerless_grace_kills_orphan_shell_unless_reattached() {
    let session = SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks::default(),
    )
    .unwrap();
    session
        .start_pty(
            "/bin/zsh",
            None,
            Some("xterm-256color"),
            80,
            24,
            8,
            16,
            0,
            "",
        )
        .unwrap();
    assert!(session.is_running());

    session.set_owner_attached_with_grace(false, Duration::from_millis(250));
    std::thread::sleep(Duration::from_millis(80));
    session.set_owner_attached_with_grace(true, Duration::from_millis(250));
    std::thread::sleep(Duration::from_millis(450));
    assert!(
        session.is_running(),
        "reattaching within grace must cancel the orphan kill"
    );

    session.set_owner_attached_with_grace(false, Duration::from_millis(200));
    let deadline = Instant::now() + Duration::from_secs(3);
    while Instant::now() < deadline && session.is_running() {
        std::thread::sleep(Duration::from_millis(40));
    }
    assert!(
        !session.is_running(),
        "ownerless session must stop its shell after grace expires"
    );
    session.stop();
    drop(session);
}
