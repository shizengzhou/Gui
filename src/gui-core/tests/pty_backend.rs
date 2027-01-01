#![cfg(any(target_os = "macos", target_os = "linux"))]

use gui_core::termio::pty::{spawn_pty, PtyLaunch, PtyProcess};
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{mpsc, Arc, Mutex, Weak};
use std::time::{Duration, Instant};

static UNIQUE_COUNTER: AtomicU64 = AtomicU64::new(0);

fn zsh_launch() -> PtyLaunch {
    PtyLaunch {
        program: "/bin/zsh".to_string(),
        args: vec!["-f".to_string()],
        argv0: None,
        cwd: None,
        env: Vec::new(),
        term: "xterm-256color".to_string(),
        cols: 80,
        rows: 24,
        cell_width_px: 8,
        cell_height_px: 16,
        inherit_cursor: false,
    }
}

fn output_text(buf: &Arc<Mutex<Vec<u8>>>) -> String {
    String::from_utf8_lossy(&buf.lock().unwrap()).into_owned()
}

fn wait_until<F: FnMut() -> bool>(timeout: Duration, mut cond: F) -> bool {
    let deadline = Instant::now() + timeout;
    loop {
        if cond() {
            return true;
        }
        let now = Instant::now();
        if now >= deadline {
            return cond();
        }
        let slice = Duration::from_millis(20).min(deadline - now);
        std::thread::sleep(slice);
    }
}

fn shell_quote(s: &str) -> String {
    format!("'{}'", s.replace('\'', "'\\''"))
}

struct TempDirs {
    root: PathBuf,
    one: PathBuf,
    two: PathBuf,
}

impl TempDirs {
    fn new() -> Self {
        let uniq = UNIQUE_COUNTER.fetch_add(1, Ordering::Relaxed);
        let nanos = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let root = std::env::temp_dir().join(format!(
            "gui-pty-test-{}-{}-{}",
            std::process::id(),
            uniq,
            nanos
        ));
        let one = root.join("dir_one");
        let two = root.join("dir_two");
        std::fs::create_dir_all(&one).unwrap();
        std::fs::create_dir_all(&two).unwrap();
        Self { root, one, two }
    }

    fn canonical_one(&self) -> PathBuf {
        self.one.canonicalize().unwrap()
    }

    fn canonical_two(&self) -> PathBuf {
        self.two.canonicalize().unwrap()
    }
}

impl Drop for TempDirs {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.root);
    }
}

#[test]
fn stty_size_reflects_openpty_winsize_and_resize() {
    let spec = zsh_launch();
    let out = Arc::new(Mutex::new(Vec::new()));
    let out_cb = Arc::clone(&out);
    let (exit_tx, exit_rx) = mpsc::channel();

    let pty = spawn_pty(
        spec,
        Arc::new(move |data| out_cb.lock().unwrap().extend_from_slice(data)),
        Arc::new(move |code| {
            let _ = exit_tx.send(code);
        }),
    )
    .expect("spawn zsh");

    assert_ne!(pty.pid(), 0);
    pty.write(b"stty size\n").expect("write stty size");
    assert!(
        wait_until(Duration::from_secs(5), || output_text(&out)
            .contains("24 80")),
        "expected initial winsize '24 80', got:\n{}",
        output_text(&out)
    );

    pty.resize(100, 30, 8, 16).expect("resize pty");
    pty.write(b"stty size\n")
        .expect("write stty size after resize");
    assert!(
        wait_until(Duration::from_secs(5), || output_text(&out)
            .contains("30 100")),
        "expected resized winsize '30 100', got:\n{}",
        output_text(&out)
    );

    assert_eq!(pty.foreground_pgid(), Some(pty.pid()));
    assert!(!pty.has_foreground_child());
    assert_eq!(pty.exit_code(), None);

    pty.stop();
    pty.stop(); // idempotent
    assert!(pty.exit_code().is_some());
    if let Ok(code) = exit_rx.try_recv() {
        assert_eq!(Some(code), pty.exit_code());
    }
    drop(pty);
}

#[test]
fn shell_evaluates_arithmetic_and_reports_output() {
    let spec = zsh_launch();
    let out = Arc::new(Mutex::new(Vec::new()));
    let out_cb = Arc::clone(&out);

    let pty = spawn_pty(
        spec,
        Arc::new(move |data| out_cb.lock().unwrap().extend_from_slice(data)),
        Arc::new(|_| {}),
    )
    .expect("spawn zsh");

    pty.write(b"printf 'SUM=%s\\n' \"$((12345+67890))\"\n")
        .expect("write arithmetic command");

    assert!(
        wait_until(Duration::from_secs(5), || output_text(&out)
            .contains("SUM=80235")),
        "expected SUM=80235, got:\n{}",
        output_text(&out)
    );

    pty.stop();
}

#[test]
fn cwd_matches_spawn_dir_and_tracks_cd() {
    let dirs = TempDirs::new();
    let mut spec = zsh_launch();
    spec.cwd = Some(dirs.one.clone());

    let pty = spawn_pty(spec, Arc::new(|_| {}), Arc::new(|_| {})).expect("spawn zsh");

    let target_one = dirs.canonical_one();
    assert!(
        wait_until(Duration::from_secs(5), || {
            pty.current_working_directory()
                .and_then(|p| p.canonicalize().ok())
                .map(|p| p == target_one)
                .unwrap_or(false)
        }),
        "initial cwd did not match {:?}; last reported {:?}",
        target_one,
        pty.current_working_directory()
    );

    let cmd = format!("cd {}\n", shell_quote(&dirs.two.to_string_lossy()));
    pty.write(cmd.as_bytes()).expect("write cd command");

    let target_two = dirs.canonical_two();
    assert!(
        wait_until(Duration::from_secs(5), || {
            pty.current_working_directory()
                .and_then(|p| p.canonicalize().ok())
                .map(|p| p == target_two)
                .unwrap_or(false)
        }),
        "cwd after cd did not match {:?}; last reported {:?}",
        target_two,
        pty.current_working_directory()
    );

    pty.stop();
}

#[test]
fn exit_code_7_reported_and_reaped_without_zombie() {
    let spec = zsh_launch();
    let (exit_tx, exit_rx) = mpsc::channel();

    let pty = spawn_pty(
        spec,
        Arc::new(|_| {}),
        Arc::new(move |code| {
            let _ = exit_tx.send(code);
        }),
    )
    .expect("spawn zsh");

    let pid = pty.pid() as libc::pid_t;
    pty.write(b"exit 7\n").expect("write exit 7");

    let code = exit_rx
        .recv_timeout(Duration::from_secs(5))
        .expect("on_exit callback should fire within 5s");
    assert_eq!(code, 7, "expected exit code 7");
    assert_eq!(pty.exit_code(), Some(7));
    assert!(!pty.has_foreground_child());

    // The backend must have reaped the child already: waitpid here finds no child (ECHILD).
    let mut status = 0;
    let r = unsafe { libc::waitpid(pid, &mut status, libc::WNOHANG) };
    assert_eq!(r, -1, "child {pid} should already have been reaped");
    assert_eq!(
        std::io::Error::last_os_error().raw_os_error(),
        Some(libc::ECHILD)
    );

    // Repeated stop and drop must not deadlock or error.
    pty.stop();
    pty.stop();
    let start = Instant::now();
    drop(pty);
    assert!(start.elapsed() < Duration::from_secs(2));
}

#[test]
fn invalid_nul_env_rejected_with_invalid_input() {
    let mut spec = zsh_launch();
    spec.env = vec![("GOOD".to_string(), "bad\0value".to_string())];
    let err = match spawn_pty(spec, Arc::new(|_| {}), Arc::new(|_| {})) {
        Ok(_) => panic!("expected InvalidInput for NUL in env value"),
        Err(e) => e,
    };
    assert_eq!(err.kind(), std::io::ErrorKind::InvalidInput);

    let mut spec = zsh_launch();
    spec.program = "/bin/zsh\0".to_string();
    let err = match spawn_pty(spec, Arc::new(|_| {}), Arc::new(|_| {})) {
        Ok(_) => panic!("expected InvalidInput for NUL in program"),
        Err(e) => e,
    };
    assert_eq!(err.kind(), std::io::ErrorKind::InvalidInput);
}

#[test]
fn foreground_child_detection_tracks_foreground_job() {
    let spec = zsh_launch();
    let pty = spawn_pty(spec, Arc::new(|_| {}), Arc::new(|_| {})).expect("spawn zsh");

    // Wait until shell is interactive foreground pgrp leader.
    assert!(wait_until(Duration::from_secs(5), || {
        pty.foreground_pgid() == Some(pty.pid())
    }));

    pty.write(b"sleep 20\n").expect("start foreground sleep");
    assert!(
        wait_until(Duration::from_secs(5), || pty.has_foreground_child()),
        "expected has_foreground_child() == true while sleep runs in foreground"
    );
    let fg = pty.foreground_pgid().unwrap();
    assert_ne!(fg, pty.pid());
    assert!(pty.current_working_directory().is_some());

    pty.stop();
    assert!(pty.exit_code().is_some());
}

#[test]
fn direct_child_killed_by_sigterm_maps_to_negative_signal() {
    let spec = PtyLaunch {
        program: "/bin/sleep".to_string(),
        args: vec!["30".to_string()],
        argv0: None,
        cwd: None,
        env: Vec::new(),
        term: "xterm-256color".to_string(),
        cols: 80,
        rows: 24,
        cell_width_px: 8,
        cell_height_px: 16,
        inherit_cursor: false,
    };
    let (exit_tx, exit_rx) = mpsc::channel();
    let pty = spawn_pty(
        spec,
        Arc::new(|_| {}),
        Arc::new(move |code| {
            let _ = exit_tx.send(code);
        }),
    )
    .expect("spawn sleep");

    assert_eq!(
        unsafe { libc::kill(pty.pid() as libc::pid_t, libc::SIGTERM) },
        0
    );
    let code = exit_rx
        .recv_timeout(Duration::from_secs(5))
        .expect("on_exit after SIGTERM");
    assert_eq!(code, -15, "WIFSIGNALED(SIGTERM) maps to -15");
    assert_eq!(pty.exit_code(), Some(-15));
    pty.stop();
}

#[test]
fn stop_called_from_on_exit_on_reader_thread_does_not_self_join() {
    let spec = zsh_launch();
    let slot: Arc<Mutex<Option<Weak<dyn PtyProcess>>>> = Arc::new(Mutex::new(None));
    let slot_cb = Arc::clone(&slot);
    let (exit_tx, exit_rx) = mpsc::channel();

    let pty = spawn_pty(
        spec,
        Arc::new(|_| {}),
        Arc::new(move |code| {
            if let Some(p) = slot_cb.lock().unwrap().as_ref().and_then(|w| w.upgrade()) {
                p.stop(); // running on the reader thread: must not join itself
            }
            let _ = exit_tx.send(code);
        }),
    )
    .expect("spawn zsh");

    *slot.lock().unwrap() = Some(Arc::downgrade(&pty));
    pty.write(b"exit 9\n").expect("write exit 9");

    let code = exit_rx
        .recv_timeout(Duration::from_secs(5))
        .expect("on_exit with self-stop must complete without deadlock");
    assert_eq!(code, 9);
    assert!(wait_until(Duration::from_secs(2), || pty.exit_code() == Some(9)));
    pty.stop();
}
