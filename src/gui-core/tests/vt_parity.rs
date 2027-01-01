#![cfg(feature = "vt")]

use gui_core::terminal::vt::raw as r;
use gui_core::terminal::vt::session::{SessionCallbacks, SessionCore, SessionOptions};
use std::ffi::c_void;
use std::ptr;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

static HOST_REPLIES: Mutex<Vec<u8>> = Mutex::new(Vec::new());

unsafe extern "C" fn capture_write(_userdata: *mut c_void, data: *const u8, len: usize) {
    if !data.is_null() && len > 0 {
        HOST_REPLIES
            .lock()
            .unwrap()
            .extend_from_slice(std::slice::from_raw_parts(data, len));
    }
}

fn collect_direct_replies(input: &[u8]) -> Vec<u8> {
    unsafe extern "C" fn write_cb(
        _t: r::GhosttyTerminal,
        ud: *mut c_void,
        data: *const u8,
        len: usize,
    ) {
        let out = &mut *(ud as *mut Vec<u8>);
        out.extend_from_slice(std::slice::from_raw_parts(data, len));
    }
    unsafe {
        let mut term: r::GhosttyTerminal = ptr::null_mut();
        assert_eq!(r::ghostty_terminal_new(ptr::null(), &mut term, 80, 24), 0);
        r::set_callback(term, r::OPT_WRITE_PTY, write_cb as *const c_void);
        let mut out = Vec::new();
        r::ghostty_terminal_set(
            term,
            r::OPT_USERDATA,
            (&mut out as *mut Vec<u8>).cast::<c_void>() as *const c_void,
        );
        r::ghostty_terminal_vt_write(term, input.as_ptr(), input.len());
        r::ghostty_terminal_free(term);
        out
    }
}

#[test]
fn native_size_option_answers_xtwinops_once_with_pixel_geometry() {
    HOST_REPLIES.lock().unwrap().clear();
    let callbacks = SessionCallbacks {
        userdata: 0,
        on_wake: None,
        write_output: Some(capture_write),
        ..SessionCallbacks::default()
    };
    let session = SessionCore::create(None, None, SessionOptions::default(), callbacks).unwrap();
    session.feed_vt(b"\x1b[14t").unwrap();
    let replies = HOST_REPLIES.lock().unwrap().clone();
    let text = String::from_utf8_lossy(&replies);
    assert_eq!(
        text, "\x1b[4;384;640t",
        "XTWINOPS 14t must reply CSI 4;height;width t exactly once, got {text:?}"
    );

    HOST_REPLIES.lock().unwrap().clear();
    session.feed_vt(b"\x1b[c").unwrap();
    let session_da = HOST_REPLIES.lock().unwrap().clone();
    let direct_da = collect_direct_replies(b"\x1b[c");
    assert!(!session_da.is_empty());
    assert_eq!(
        session_da, b"\x1b[?62;22;52c",
        "DA1 reply must advertise the host clipboard feature"
    );
    assert_eq!(
        direct_da, b"\x1b[?62;22c",
        "direct libghostty without host callbacks omits the clipboard feature"
    );
    drop(session);
}

#[test]
fn plain_format_and_theme_colors_match_direct_terminal() {
    let session = SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks::default(),
    )
    .unwrap();
    let fixture =
        "plain ascii\r\n中文🦀 wrap 测试\r\n\x1b[1;38;5;196mRED256\x1b[0m \x1b[4mUNDER\x1b[0m\r\n"
            .as_bytes();
    session.feed_vt(fixture).unwrap();

    unsafe {
        let mut direct: r::GhosttyTerminal = ptr::null_mut();
        assert_eq!(r::ghostty_terminal_new(ptr::null(), &mut direct, 80, 24), 0);
        r::ghostty_terminal_resize(direct, 80, 24, 8, 16);
        r::ghostty_terminal_vt_write(direct, fixture.as_ptr(), fixture.len());

        let mut fmt: r::GhosttyFormatter = ptr::null_mut();
        assert_eq!(
            r::ghostty_formatter_terminal_new(ptr::null(), &mut fmt, direct),
            0
        );
        let emit: i32 = r::FORMAT_PLAIN as i32;
        r::ghostty_formatter_set(fmt, r::FMT_OPT_EMIT, (&emit as *const i32).cast::<c_void>());
        let mut needed = 0usize;
        let first = r::ghostty_formatter_format_buf(fmt, ptr::null_mut(), 0, &mut needed);
        assert!(first == 0 || first == r::OUT_OF_SPACE);
        let mut buf = vec![0u8; needed.max(1)];
        let mut written = 0usize;
        assert_eq!(
            r::ghostty_formatter_format_buf(fmt, buf.as_mut_ptr(), buf.len(), &mut written),
            0
        );
        buf.truncate(written);
        r::ghostty_formatter_free(fmt);
        r::ghostty_terminal_free(direct);

        let from_session = session.format(r::FORMAT_PLAIN as u32, false).unwrap();
        assert_eq!(
            from_session, buf,
            "SessionCore plain format must equal direct libghostty formatter output"
        );
    }

    let frame = session.acquire_frame().unwrap();
    let mut found_red256 = false;
    for y in 0..frame.rows {
        let row_text = row_text_of(&frame, y as usize);
        if let Some(col) = row_text.find("RED256") {
            let cell = frame.cell_items[y as usize * frame.cols as usize + col];
            assert!(cell.style_flags & (1 << 0) != 0, "RED256 must be bold");
            let expected = gui_core::theme::color::palette_default()[196];
            assert_eq!(
                cell.fg_rgb,
                ((expected.r as u32) << 16) | ((expected.g as u32) << 8) | expected.b as u32,
                "palette index 196 must resolve via libghostty default palette"
            );
            found_red256 = true;
        }
    }
    assert!(found_red256);
    drop(session);
    assert!(row_text_of(&frame, 0).contains("plain ascii"));
}

fn row_text_of(frame: &gui_core::terminal::vt::frame::FrameSnapshot, y: usize) -> String {
    let mut bytes = Vec::new();
    let start = y * frame.cols as usize;
    for cell in &frame.cell_items[start..start + frame.cols as usize] {
        if cell.grapheme_len > 0 {
            let s = cell.grapheme_offset as usize;
            bytes.extend_from_slice(&frame.strings[s..s + cell.grapheme_len as usize]);
        }
    }
    String::from_utf8(bytes).unwrap()
}

#[test]
fn concurrent_frame_reads_are_consistent_and_outlive_session() {
    let session = SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks::default(),
    )
    .unwrap();
    session.feed_vt(b"init\r\n").unwrap();
    let keep = session.acquire_frame().unwrap();

    let mut handles = Vec::new();
    for _ in 0..4 {
        let s = Arc::clone(&session);
        handles.push(std::thread::spawn(move || {
            for _ in 0..60 {
                let f = s.acquire_frame().unwrap();
                assert_eq!(f.cell_items.len(), f.cols as usize * f.rows as usize);
                for y in 0..f.rows as usize {
                    let text = row_text_of(&f, y);
                    assert!(std::str::from_utf8(text.as_bytes()).is_ok());
                }
            }
        }));
    }
    for i in 0..80 {
        session
            .feed_vt(format!("chunk {i}\r\n").as_bytes())
            .unwrap();
    }
    for h in handles {
        h.join().unwrap();
    }
    drop(session);
    assert!(row_text_of(&keep, 0).contains("init"));
}

#[test]
fn interactive_bash_shell_integration_drives_semantic_prompt_state() {
    let session = SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks::default(),
    )
    .unwrap();
    session
        .start_pty(
            "/bin/bash",
            None,
            Some("xterm-256color"),
            80,
            24,
            8,
            16,
            1,
            "",
        )
        .expect("start bash with integration");

    let deadline = Instant::now() + Duration::from_secs(8);
    while Instant::now() < deadline && !session.shell_integration_engaged() {
        std::thread::sleep(Duration::from_millis(50));
    }
    assert!(
        session.shell_integration_engaged(),
        "bash shell integration should engage native semantic prompt"
    );

    session.write_input(b"sleep 0.4\n").unwrap();
    let mut saw_running = false;
    let deadline = Instant::now() + Duration::from_secs(4);
    while Instant::now() < deadline {
        if session.command_running() {
            saw_running = true;
            break;
        }
        std::thread::sleep(Duration::from_millis(20));
    }
    assert!(
        saw_running,
        "command_running should become true during sleep"
    );
    let deadline = Instant::now() + Duration::from_secs(6);
    while Instant::now() < deadline && session.command_running() {
        std::thread::sleep(Duration::from_millis(30));
    }
    assert!(
        !session.command_running(),
        "command_running should clear after sleep completes"
    );

    session.write_input(b"exit 7\n").unwrap();
    let deadline = Instant::now() + Duration::from_secs(5);
    while Instant::now() < deadline && session.exit_code().is_none() {
        std::thread::sleep(Duration::from_millis(30));
    }
    assert_eq!(session.exit_code(), Some(7));
    drop(session);
}
