#![cfg(feature = "vt")]

use gui_core::terminal::vt::bridge::{
    GuiClipboardReadReply, GuiClipboardReadReq, GuiClipboardWriteReply, GuiClipboardWriteReq,
};
use gui_core::terminal::vt::session::{SessionCallbacks, SessionCore, SessionOptions};
use std::ffi::c_void;
use std::ptr;
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicUsize, Ordering};
use std::sync::{Arc, Condvar, Mutex, Weak};
use std::thread;
use std::time::Duration;

#[derive(Default)]
struct Counters {
    wake: AtomicUsize,
    write: AtomicUsize,
    clipboard_read: AtomicUsize,
    clipboard_write: AtomicUsize,
}

unsafe extern "C" fn count_wake(userdata: *mut c_void, _revision: u64) {
    let state = &*(userdata as *const Counters);
    state.wake.fetch_add(1, Ordering::SeqCst);
}

unsafe extern "C" fn count_write(userdata: *mut c_void, _data: *const u8, _len: usize) {
    let state = &*(userdata as *const Counters);
    state.write.fetch_add(1, Ordering::SeqCst);
}

unsafe extern "C" fn count_clipboard_read(
    userdata: *mut c_void,
    _req: *const GuiClipboardReadReq,
    reply: *mut GuiClipboardReadReply,
) -> i32 {
    let state = &*(userdata as *const Counters);
    state.clipboard_read.fetch_add(1, Ordering::SeqCst);
    if !reply.is_null() {
        (*reply).result = 1;
        (*reply).contents = ptr::null();
        (*reply).contents_len = 0;
        (*reply).available = ptr::null();
        (*reply).available_len = 0;
        (*reply).remember = 0;
    }
    1
}

unsafe extern "C" fn count_clipboard_write(
    userdata: *mut c_void,
    _req: *const GuiClipboardWriteReq,
    reply: *mut GuiClipboardWriteReply,
) -> i32 {
    let state = &*(userdata as *const Counters);
    state.clipboard_write.fetch_add(1, Ordering::SeqCst);
    if !reply.is_null() {
        (*reply).result = 1;
        (*reply).remember = 0;
    }
    1
}

fn trigger_all(session: &SessionCore) {
    session.feed_vt(b"wake\r\n").unwrap();
    session.write_input(b"out").unwrap();
    session
        .feed_vt(b"\x1b]52;c;aGVsbG8=\x1b\\")
        .unwrap();
    session.feed_vt(b"\x1b]52;c;?\x1b\\").unwrap();
}

#[test]
fn clear_callbacks_stops_all_four_host_callbacks() {
    let counters = Box::new(Counters::default());
    let userdata = (&*counters as *const Counters) as usize;
    let callbacks = SessionCallbacks {
        userdata,
        on_wake: Some(count_wake),
        write_output: Some(count_write),
        clipboard_read: Some(count_clipboard_read),
        clipboard_write: Some(count_clipboard_write),
    };
    let session = SessionCore::create(None, None, SessionOptions::default(), callbacks).unwrap();
    trigger_all(&session);
    assert!(counters.wake.load(Ordering::SeqCst) > 0);
    assert!(counters.write.load(Ordering::SeqCst) > 0);
    assert!(counters.clipboard_write.load(Ordering::SeqCst) > 0);
    assert!(counters.clipboard_read.load(Ordering::SeqCst) > 0);

    assert!(session.clear_callbacks());
    let wake = counters.wake.load(Ordering::SeqCst);
    let write = counters.write.load(Ordering::SeqCst);
    let clipboard_read = counters.clipboard_read.load(Ordering::SeqCst);
    let clipboard_write = counters.clipboard_write.load(Ordering::SeqCst);

    trigger_all(&session);
    assert_eq!(counters.wake.load(Ordering::SeqCst), wake, "wake after clear");
    assert_eq!(counters.write.load(Ordering::SeqCst), write, "write after clear");
    assert_eq!(
        counters.clipboard_read.load(Ordering::SeqCst),
        clipboard_read,
        "clipboard read after clear"
    );
    assert_eq!(
        counters.clipboard_write.load(Ordering::SeqCst),
        clipboard_write,
        "clipboard write after clear"
    );
    drop(session);
    drop(counters);
}

struct BlockInner {
    entered: bool,
    release: bool,
}

struct BlockState {
    inner: Mutex<BlockInner>,
    cv: Condvar,
    wake_calls: AtomicUsize,
}

unsafe extern "C" fn blocking_wake(userdata: *mut c_void, _revision: u64) {
    let state = &*(userdata as *const BlockState);
    state.wake_calls.fetch_add(1, Ordering::SeqCst);
    let mut inner = state.inner.lock().unwrap();
    inner.entered = true;
    state.cv.notify_all();
    while !inner.release {
        inner = state.cv.wait(inner).unwrap();
    }
}

#[test]
fn clear_callbacks_waits_for_inflight_and_blocks_new_callbacks() {
    let state = Arc::new(BlockState {
        inner: Mutex::new(BlockInner {
            entered: false,
            release: false,
        }),
        cv: Condvar::new(),
        wake_calls: AtomicUsize::new(0),
    });
    let userdata = Arc::as_ptr(&state) as usize;
    let session = SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks {
            userdata,
            on_wake: Some(blocking_wake),
            ..SessionCallbacks::default()
        },
    )
    .unwrap();

    let feeder = {
        let session = Arc::clone(&session);
        thread::spawn(move || {
            session.feed_vt(b"inflight\r\n").unwrap();
        })
    };

    {
        let mut inner = state.inner.lock().unwrap();
        while !inner.entered {
            inner = state.cv.wait(inner).unwrap();
        }
    }

    let cleared = Arc::new(AtomicBool::new(false));
    let clearer = {
        let session = Arc::clone(&session);
        let cleared = Arc::clone(&cleared);
        thread::spawn(move || {
            let result = session.clear_callbacks();
            cleared.store(result, Ordering::SeqCst);
        })
    };

    // clear must block while the host callback is still in flight.
    thread::sleep(Duration::from_millis(80));
    assert!(
        !cleared.load(Ordering::SeqCst),
        "clear_callbacks returned before in-flight callback exited"
    );

    // New callbacks are rejected as soon as clearing starts.
    session.feed_vt(b"during-clear\r\n").unwrap();
    assert_eq!(
        state.wake_calls.load(Ordering::SeqCst),
        1,
        "new callback entered host while clear was waiting"
    );

    state.inner.lock().unwrap().release = true;
    state.cv.notify_all();
    feeder.join().unwrap();
    clearer.join().unwrap();
    assert!(cleared.load(Ordering::SeqCst));

    session.feed_vt(b"after-clear\r\n").unwrap();
    assert_eq!(state.wake_calls.load(Ordering::SeqCst), 1);
    drop(session);
}

struct SelfCloseState {
    session: Mutex<Option<Weak<SessionCore>>>,
    wake_calls: AtomicUsize,
    clear_result: AtomicI32,
}

unsafe extern "C" fn self_closing_wake(userdata: *mut c_void, _revision: u64) {
    let state = &*(userdata as *const SelfCloseState);
    state.wake_calls.fetch_add(1, Ordering::SeqCst);
    let session = state
        .session
        .lock()
        .unwrap()
        .as_ref()
        .and_then(Weak::upgrade);
    if let Some(session) = session {
        let result = session.clear_callbacks();
        state
            .clear_result
            .store(if result { 1 } else { 0 }, Ordering::SeqCst);
    }
}

#[test]
fn clear_callbacks_from_inside_callback_defers_without_waiting_on_self() {
    let state = Box::new(SelfCloseState {
        session: Mutex::new(None),
        wake_calls: AtomicUsize::new(0),
        clear_result: AtomicI32::new(-1),
    });
    let userdata = (&*state as *const SelfCloseState) as usize;
    let session = SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks {
            userdata,
            on_wake: Some(self_closing_wake),
            ..SessionCallbacks::default()
        },
    )
    .unwrap();
    *state.session.lock().unwrap() = Some(Arc::downgrade(&session));

    session.feed_vt(b"first\r\n").unwrap();
    assert_eq!(state.wake_calls.load(Ordering::SeqCst), 1);
    assert_eq!(
        state.clear_result.load(Ordering::SeqCst),
        0,
        "callback-internal clear must report deferred cleanup"
    );

    session.feed_vt(b"second\r\n").unwrap();
    assert_eq!(
        state.wake_calls.load(Ordering::SeqCst),
        1,
        "deferred clear must still stop new callbacks after callback exit"
    );
    // Re-invoking clear from outside the callback waits for and reports completion.
    assert!(session.clear_callbacks());
    drop(session);
    drop(state);
}

struct ClipboardBlockState {
    inner: Mutex<BlockInner>,
    cv: Condvar,
    read_calls: AtomicUsize,
}

unsafe extern "C" fn blocking_clipboard_read(
    userdata: *mut c_void,
    _req: *const GuiClipboardReadReq,
    reply: *mut GuiClipboardReadReply,
) -> i32 {
    let state = &*(userdata as *const ClipboardBlockState);
    state.read_calls.fetch_add(1, Ordering::SeqCst);
    {
        let mut inner = state.inner.lock().unwrap();
        inner.entered = true;
        state.cv.notify_all();
        while !inner.release {
            inner = state.cv.wait(inner).unwrap();
        }
    }
    if !reply.is_null() {
        (*reply).result = 1;
        (*reply).contents = ptr::null();
        (*reply).contents_len = 0;
        (*reply).available = ptr::null();
        (*reply).available_len = 0;
        (*reply).remember = 0;
    }
    1
}

#[test]
fn clear_callbacks_waits_for_inflight_clipboard_callback() {
    let state = Arc::new(ClipboardBlockState {
        inner: Mutex::new(BlockInner {
            entered: false,
            release: false,
        }),
        cv: Condvar::new(),
        read_calls: AtomicUsize::new(0),
    });
    let userdata = Arc::as_ptr(&state) as usize;
    let session = SessionCore::create(
        None,
        None,
        SessionOptions::default(),
        SessionCallbacks {
            userdata,
            clipboard_read: Some(blocking_clipboard_read),
            ..SessionCallbacks::default()
        },
    )
    .unwrap();

    let feeder = {
        let session = Arc::clone(&session);
        thread::spawn(move || {
            session.feed_vt(b"\x1b]52;c;?\x1b\\").unwrap();
        })
    };
    {
        let mut inner = state.inner.lock().unwrap();
        while !inner.entered {
            inner = state.cv.wait(inner).unwrap();
        }
    }

    let cleared = Arc::new(AtomicBool::new(false));
    let clearer = {
        let session = Arc::clone(&session);
        let cleared = Arc::clone(&cleared);
        thread::spawn(move || {
            let result = session.clear_callbacks();
            cleared.store(result, Ordering::SeqCst);
        })
    };
    thread::sleep(Duration::from_millis(80));
    assert!(
        !cleared.load(Ordering::SeqCst),
        "clear_callbacks returned while clipboard callback was in flight"
    );

    state.inner.lock().unwrap().release = true;
    state.cv.notify_all();
    feeder.join().unwrap();
    clearer.join().unwrap();
    assert!(cleared.load(Ordering::SeqCst));

    session.feed_vt(b"\x1b]52;c;?\x1b\\").unwrap();
    assert_eq!(state.read_calls.load(Ordering::SeqCst), 1);
    drop(session);
}
