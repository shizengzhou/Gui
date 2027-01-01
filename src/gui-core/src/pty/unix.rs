//! Unix PTY backend (`openpty` + `fork`/`setsid`/`execve`).
//!
//! Why not `posix_spawn` with `POSIX_SPAWN_SETSID`? On macOS (verified on Darwin 27,
//! and per XNU's spawn ordering) `setsid()` runs *after* file actions, so the
//! `addopen` of the slave PTY happens while the child still belongs to the parent
//! session and therefore never acquires the PTY as its controlling terminal
//! (`ps` shows `TT=??`, `tpgrp=0`, `tcgetpgrp(master)==0`). Spawning via `fork` with
//! `setsid()` before `open(slave)` in the child yields a real session leader with a
//! controlling terminal and working foreground process groups. Between `fork` and
//! `execve` the child only calls async-signal-safe C entry points on prebuilt buffers.

use super::{PtyLaunch, PtyProcess};
use std::collections::BTreeMap;
use std::ffi::{CString, OsStr};
use std::io;
use std::os::unix::ffi::OsStrExt;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicI32, Ordering};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::{self, JoinHandle, ThreadId};
use std::time::{Duration, Instant};

// `_IOW('t', 103, struct winsize)` on macOS (libc 0.2 does not export TIOCSWINSZ for Apple).
#[cfg(target_os = "macos")]
const TIOCSWINSZ_REQ: libc::c_ulong = 0x80087467;
#[cfg(target_os = "linux")]
const TIOCSWINSZ_REQ: libc::c_ulong = libc::TIOCSWINSZ as libc::c_ulong;

fn invalid_input(msg: impl Into<String>) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidInput, msg.into())
}

fn to_cstring(s: &str, what: &str) -> io::Result<CString> {
    CString::new(s.as_bytes())
        .map_err(|_| invalid_input(format!("{what} contains an interior NUL byte")))
}

fn path_to_cstring(p: &Path) -> io::Result<CString> {
    CString::new(p.as_os_str().as_bytes())
        .map_err(|_| invalid_input("cwd path contains an interior NUL byte"))
}

fn make_winsize(cols: u16, rows: u16, cell_w_px: u32, cell_h_px: u32) -> libc::winsize {
    libc::winsize {
        ws_row: rows,
        ws_col: cols,
        ws_xpixel: cell_w_px.saturating_mul(cols as u32).min(u16::MAX as u32) as u16,
        ws_ypixel: cell_h_px.saturating_mul(rows as u32).min(u16::MAX as u32) as u16,
    }
}

fn exit_status_code(status: libc::c_int) -> i32 {
    if libc::WIFEXITED(status) {
        libc::WEXITSTATUS(status)
    } else if libc::WIFSIGNALED(status) {
        -libc::WTERMSIG(status)
    } else {
        (status >> 8) & 0xff
    }
}

#[cfg(target_os = "macos")]
unsafe fn raw_errno() -> libc::c_int {
    unsafe extern "C" {
        fn __error() -> *mut libc::c_int;
    }
    unsafe { *__error() }
}

#[cfg(target_os = "linux")]
unsafe fn raw_errno() -> libc::c_int {
    unsafe extern "C" {
        fn __errno_location() -> *mut libc::c_int;
    }
    unsafe { *__errno_location() }
}

struct RawFdGuard(Option<libc::c_int>);

impl Drop for RawFdGuard {
    fn drop(&mut self) {
        if let Some(fd) = self.0.take() {
            unsafe { libc::close(fd) };
        }
    }
}

struct Shared {
    fd: AtomicI32,
    io_lock: Mutex<()>,
    pid: libc::pid_t,
    stopping: AtomicBool,
    reaped: AtomicBool,
    reap_started: AtomicBool,
    done: AtomicBool,
    exit_fired: AtomicBool,
    exit_code: Mutex<Option<i32>>,
    sync_lock: Mutex<()>,
    cv: Condvar,
    handle: Mutex<Option<JoinHandle<()>>>,
}

impl Shared {
    fn close_master(&self) {
        let _guard = self.io_lock.lock().unwrap_or_else(|e| e.into_inner());
        let fd = self.fd.swap(-1, Ordering::SeqCst);
        if fd >= 0 {
            unsafe { libc::close(fd) };
        }
    }

    /// Reaps `pid` exactly once across the whole process, stores the exit code,
    /// and invokes `on_exit` at most once.
    fn reap_and_report(&self, immediate: bool, on_exit: &Arc<dyn Fn(i32) + Send + Sync>) {
        if self
            .reap_started
            .compare_exchange(false, true, Ordering::SeqCst, Ordering::SeqCst)
            .is_err()
        {
            return;
        }

        let mut status: libc::c_int = 0;
        let mut reaped_now = false;

        if immediate {
            loop {
                let r = unsafe { libc::waitpid(self.pid, &mut status, 0) };
                if r == self.pid {
                    reaped_now = true;
                    break;
                }
                if r < 0 {
                    let err = unsafe { raw_errno() };
                    if err == libc::EINTR {
                        continue;
                    }
                    break;
                }
            }
        } else {
            // Child may be ignoring SIGHUP: give it 300ms to die on its own, then SIGKILL.
            let deadline = Instant::now() + Duration::from_millis(300);
            while Instant::now() < deadline {
                let r = unsafe { libc::waitpid(self.pid, &mut status, libc::WNOHANG) };
                if r == self.pid {
                    reaped_now = true;
                    break;
                }
                if r < 0 {
                    let err = unsafe { raw_errno() };
                    if err == libc::EINTR {
                        continue;
                    }
                    break;
                }
                // Bounded sleep via nanosleep (async-signal-safe not required here,
                // we are in the normal reader thread context).
                let ts = libc::timespec {
                    tv_sec: 0,
                    tv_nsec: 5_000_000,
                };
                unsafe { libc::nanosleep(&ts, std::ptr::null_mut()) };
            }
            if !reaped_now {
                unsafe {
                    libc::kill(-self.pid, libc::SIGKILL);
                    libc::kill(self.pid, libc::SIGKILL);
                }
                loop {
                    let r = unsafe { libc::waitpid(self.pid, &mut status, 0) };
                    if r == self.pid {
                        reaped_now = true;
                        break;
                    }
                    if r < 0 {
                        let err = unsafe { raw_errno() };
                        if err == libc::EINTR {
                            continue;
                        }
                        break;
                    }
                }
            }
        }

        if reaped_now {
            let code = exit_status_code(status);
            *self.exit_code.lock().unwrap_or_else(|e| e.into_inner()) = Some(code);
            self.reaped.store(true, Ordering::Release);
            if !self.exit_fired.swap(true, Ordering::SeqCst) {
                let cb = Arc::clone(on_exit);
                let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| cb(code)));
            }
        }

        let _guard = self.sync_lock.lock().unwrap_or_else(|e| e.into_inner());
        self.cv.notify_all();
    }

    fn signal_group(&self, sig: libc::c_int) {
        unsafe {
            libc::kill(-self.pid, sig);
            libc::kill(self.pid, sig);
        }
    }
}

impl Drop for Shared {
    fn drop(&mut self) {
        self.close_master();
    }
}

fn run_reader(
    shared: Arc<Shared>,
    on_output: Arc<dyn Fn(&[u8]) + Send + Sync>,
    on_exit: Arc<dyn Fn(i32) + Send + Sync>,
) {
    let mut buf = [0u8; 65536];
    let mut hit_eof = false;

    while !shared.stopping.load(Ordering::Acquire) {
        let fd = shared.fd.load(Ordering::Acquire);
        if fd < 0 {
            break;
        }
        let mut pfd = libc::pollfd {
            fd,
            events: libc::POLLIN | libc::POLLPRI,
            revents: 0,
        };
        let pr = unsafe { libc::poll(&mut pfd, 1, 100) };
        if pr < 0 {
            let err = unsafe { raw_errno() };
            if err == libc::EINTR {
                continue;
            }
            hit_eof = true;
            break;
        }
        if pr == 0 {
            continue;
        }
        if pfd.revents & libc::POLLNVAL != 0 {
            hit_eof = true;
            break;
        }
        if pfd.revents & (libc::POLLIN | libc::POLLPRI | libc::POLLHUP | libc::POLLERR) == 0 {
            continue;
        }

        loop {
            let n = unsafe { libc::read(fd, buf.as_mut_ptr() as *mut libc::c_void, buf.len()) };
            if n > 0 {
                let cb = &on_output;
                let slice = &buf[..n as usize];
                let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| cb(slice)));
                if shared.stopping.load(Ordering::Acquire) {
                    break;
                }
                continue;
            }
            if n == 0 {
                hit_eof = true;
                break;
            }
            let err = unsafe { raw_errno() };
            if err == libc::EINTR {
                continue;
            }
            if err == libc::EAGAIN || err == libc::EWOULDBLOCK {
                if pfd.revents & (libc::POLLHUP | libc::POLLERR) != 0 {
                    hit_eof = true;
                }
                break;
            }
            // EIO and other read errors signal the end of the PTY stream.
            hit_eof = true;
            break;
        }
        if hit_eof {
            break;
        }
    }

    let eof_or_running = hit_eof || !shared.stopping.load(Ordering::Acquire);
    shared.reap_and_report(eof_or_running, &on_exit);
    shared.close_master();

    let _guard = shared.sync_lock.lock().unwrap_or_else(|e| e.into_inner());
    shared.done.store(true, Ordering::SeqCst);
    shared.cv.notify_all();
}

pub struct UnixPty {
    shared: Arc<Shared>,
}

impl UnixPty {
    fn cwd_for_pid(&self, pid: libc::pid_t) -> Option<PathBuf> {
        if pid <= 0 {
            return None;
        }
        cwd_for_pid_impl(pid)
    }
}

impl PtyProcess for UnixPty {
    fn write(&self, data: &[u8]) -> io::Result<usize> {
        if data.is_empty() {
            return Ok(0);
        }
        let _guard = self
            .shared
            .io_lock
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        let fd = self.shared.fd.load(Ordering::Acquire);
        if fd < 0 || self.shared.stopping.load(Ordering::Acquire) {
            return Err(io::Error::new(
                io::ErrorKind::BrokenPipe,
                "pty master is closed or stopping",
            ));
        }

        let mut offset = 0usize;
        let mut stall_deadline = Instant::now() + Duration::from_secs(5);
        while offset < data.len() {
            let n = unsafe {
                libc::write(
                    fd,
                    data.as_ptr().add(offset) as *const libc::c_void,
                    data.len() - offset,
                )
            };
            if n > 0 {
                offset += n as usize;
                stall_deadline = Instant::now() + Duration::from_secs(5);
                continue;
            }
            if n == 0 {
                return Err(io::Error::new(
                    io::ErrorKind::WriteZero,
                    "pty write returned 0",
                ));
            }
            let err = unsafe { raw_errno() };
            if err == libc::EINTR {
                continue;
            }
            if err == libc::EAGAIN || err == libc::EWOULDBLOCK {
                if Instant::now() >= stall_deadline {
                    return Err(io::Error::new(
                        io::ErrorKind::TimedOut,
                        "pty write timed out waiting for POLLOUT",
                    ));
                }
                if self.shared.stopping.load(Ordering::Acquire) {
                    return Err(io::Error::new(io::ErrorKind::BrokenPipe, "pty is stopping"));
                }
                let mut pfd = libc::pollfd {
                    fd,
                    events: libc::POLLOUT,
                    revents: 0,
                };
                let pr = unsafe { libc::poll(&mut pfd, 1, 100) };
                if pr < 0 {
                    let perr = unsafe { raw_errno() };
                    if perr == libc::EINTR {
                        continue;
                    }
                    return Err(io::Error::from_raw_os_error(perr));
                }
                if pr > 0 && pfd.revents & (libc::POLLERR | libc::POLLHUP | libc::POLLNVAL) != 0 {
                    return Err(io::Error::new(
                        io::ErrorKind::BrokenPipe,
                        "pty master reported hangup/error during write",
                    ));
                }
                continue;
            }
            return Err(io::Error::from_raw_os_error(err));
        }
        Ok(data.len())
    }

    fn resize(&self, cols: u16, rows: u16, cell_w_px: u32, cell_h_px: u32) -> io::Result<()> {
        let mut ws = make_winsize(cols, rows, cell_w_px, cell_h_px);
        let _guard = self
            .shared
            .io_lock
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        let fd = self.shared.fd.load(Ordering::Acquire);
        if fd < 0 {
            return Err(io::Error::new(
                io::ErrorKind::BrokenPipe,
                "pty master is closed",
            ));
        }
        let rc = unsafe { libc::ioctl(fd, TIOCSWINSZ_REQ, &mut ws as *mut libc::winsize) };
        if rc != 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(())
    }

    fn pid(&self) -> u32 {
        self.shared.pid as u32
    }

    fn exit_code(&self) -> Option<i32> {
        *self
            .shared
            .exit_code
            .lock()
            .unwrap_or_else(|e| e.into_inner())
    }

    fn foreground_pgid(&self) -> Option<u32> {
        let _guard = self
            .shared
            .io_lock
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        let fd = self.shared.fd.load(Ordering::Acquire);
        if fd < 0 {
            return None;
        }
        let pgid = unsafe { libc::tcgetpgrp(fd) };
        if pgid > 0 {
            Some(pgid as u32)
        } else {
            None
        }
    }

    fn has_foreground_child(&self) -> bool {
        if self.shared.reaped.load(Ordering::Acquire) {
            return false;
        }
        match self.foreground_pgid() {
            Some(fg) if fg > 0 && fg != self.pid() => {
                let r = unsafe { libc::kill(-(fg as libc::pid_t), 0) };
                if r == 0 {
                    return true;
                }
                let err = unsafe { raw_errno() };
                err == libc::EPERM
            }
            _ => false,
        }
    }

    fn current_working_directory(&self) -> Option<PathBuf> {
        let fg = self.foreground_pgid().map(|p| p as libc::pid_t);
        let root = self.shared.pid;
        if let Some(fg_pid) = fg {
            if fg_pid > 0 {
                if let Some(p) = self.cwd_for_pid(fg_pid) {
                    return Some(p);
                }
            }
        }
        self.cwd_for_pid(root)
    }

    fn stop(&self) {
        let first = !self.shared.stopping.swap(true, Ordering::SeqCst);
        if first && !self.shared.reaped.load(Ordering::Acquire) {
            self.shared.signal_group(libc::SIGHUP);
        }

        let current_tid: ThreadId = thread::current().id();
        let on_reader_thread = {
            let guard = self.shared.handle.lock().unwrap_or_else(|e| e.into_inner());
            guard
                .as_ref()
                .map(|h| h.thread().id() == current_tid)
                .unwrap_or(false)
        };
        if on_reader_thread {
            // Called inside on_output/on_exit or via Drop on the reader thread itself:
            // never self-join or block waiting on our own completion. Dropping the handle
            // below detaches and the reader finishes reaping/closing after stop() returns.
            let mut guard = self.shared.handle.lock().unwrap_or_else(|e| e.into_inner());
            guard.take();
            return;
        }

        let handle = self
            .shared
            .handle
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .take();

        if let Some(handle) = handle {
            if handle.thread().id() != current_tid {
                // Wait bounded time for reader thread to finish; escalate with SIGKILL
                // if a child is ignoring SIGHUP so stop() never blocks indefinitely.
                let start = Instant::now();
                let kill_at = Duration::from_millis(400);
                let hard_deadline = Duration::from_millis(2500);
                let mut killed = false;
                {
                    let mut guard = self
                        .shared
                        .sync_lock
                        .lock()
                        .unwrap_or_else(|e| e.into_inner());
                    while !self.shared.done.load(Ordering::Acquire) {
                        let elapsed = start.elapsed();
                        if elapsed >= hard_deadline {
                            break;
                        }
                        if elapsed >= kill_at && !killed {
                            self.shared.signal_group(libc::SIGKILL);
                            killed = true;
                        }
                        let slice = Duration::from_millis(25).min(hard_deadline - elapsed);
                        let (g, _) = self
                            .shared
                            .cv
                            .wait_timeout(guard, slice)
                            .unwrap_or_else(|e| e.into_inner());
                        guard = g;
                    }
                }
                let _ = handle.join();
                if self.shared.done.load(Ordering::Acquire) {
                    self.shared.close_master();
                }
            }
        } else {
            // Another stop() caller may already own the handle; wait briefly for done.
            let deadline = Instant::now() + Duration::from_millis(1500);
            let mut guard = self
                .shared
                .sync_lock
                .lock()
                .unwrap_or_else(|e| e.into_inner());
            while !self.shared.done.load(Ordering::Acquire) {
                let now = Instant::now();
                if now >= deadline {
                    break;
                }
                let (g, _) = self
                    .shared
                    .cv
                    .wait_timeout(guard, Duration::from_millis(25).min(deadline - now))
                    .unwrap_or_else(|e| e.into_inner());
                guard = g;
            }
            if self.shared.done.load(Ordering::Acquire) {
                drop(guard);
                self.shared.close_master();
            }
        }
    }
}

impl Drop for UnixPty {
    fn drop(&mut self) {
        self.stop();
    }
}

/// Child-side failure path: strictly async-signal-safe C calls only, never returns.
unsafe fn child_abort(err_pipe_fd: libc::c_int, err: libc::c_int) -> ! {
    let bytes = err.to_ne_bytes();
    unsafe {
        libc::write(
            err_pipe_fd,
            bytes.as_ptr() as *const libc::c_void,
            bytes.len(),
        );
        libc::_exit(127);
    }
}

pub fn spawn_pty(
    spec: PtyLaunch,
    on_output: Arc<dyn Fn(&[u8]) + Send + Sync>,
    on_exit: Arc<dyn Fn(i32) + Send + Sync>,
) -> io::Result<Arc<dyn PtyProcess>> {
    if spec.program.is_empty() {
        return Err(invalid_input("program must not be empty"));
    }
    let program_c = to_cstring(&spec.program, "program")?;

    let argv0 = match &spec.argv0 {
        Some(a0) if !a0.is_empty() => a0.clone(),
        Some(_) => return Err(invalid_input("argv0 override must not be empty")),
        None => spec.program.clone(),
    };
    let mut argv_c = Vec::with_capacity(1 + spec.args.len());
    argv_c.push(to_cstring(&argv0, "argv0")?);
    for (i, arg) in spec.args.iter().enumerate() {
        argv_c.push(to_cstring(arg, &format!("args[{i}]"))?);
    }

    let cwd_c = match &spec.cwd {
        Some(dir) => Some(path_to_cstring(dir)?),
        None => None,
    };

    // Validate spec.env for NUL and invalid keys before touching any OS resource.
    for (k, v) in &spec.env {
        if k.is_empty() || k.contains('=') {
            return Err(invalid_input(format!(
                "invalid environment variable name {k:?}"
            )));
        }
        to_cstring(k, "env key")?;
        to_cstring(v, "env value")?;
    }

    let mut env_map: BTreeMap<String, String> = std::env::vars().collect();
    if !spec.term.is_empty() {
        env_map.insert("TERM".to_string(), spec.term.clone());
    }
    env_map.insert("COLORTERM".to_string(), "truecolor".to_string());
    env_map.insert("TERM_PROGRAM".to_string(), "Gui".to_string());
    env_map.insert("TERM_PROGRAM_VERSION".to_string(), "1.0".to_string());
    if !env_map.contains_key("LANG") {
        env_map.insert("LANG".to_string(), "en_US.UTF-8".to_string());
    }
    for (k, v) in &spec.env {
        env_map.insert(k.clone(), v.clone());
    }

    let mut env_c = Vec::with_capacity(env_map.len());
    for (k, v) in &env_map {
        env_c.push(to_cstring(&format!("{k}={v}"), "env entry")?);
    }

    let mut ws = make_winsize(
        spec.cols,
        spec.rows,
        spec.cell_width_px,
        spec.cell_height_px,
    );
    let mut master: libc::c_int = -1;
    let mut slave: libc::c_int = -1;
    let mut name_buf = [0 as libc::c_char; 1024];

    let rc = unsafe {
        libc::openpty(
            &mut master,
            &mut slave,
            name_buf.as_mut_ptr(),
            std::ptr::null_mut(),
            &mut ws,
        )
    };
    if rc != 0 {
        return Err(io::Error::last_os_error());
    }
    let mut master_guard = RawFdGuard(Some(master));
    let slave_guard = RawFdGuard(Some(slave));

    // FD_CLOEXEC on both ends prevents fd leaks into concurrent spawned children.
    unsafe {
        libc::fcntl(master, libc::F_SETFD, libc::FD_CLOEXEC);
        libc::fcntl(slave, libc::F_SETFD, libc::FD_CLOEXEC);
    }

    let has_nul = name_buf.iter().any(|&b| b == 0);
    if !has_nul {
        return Err(io::Error::other(
            "openpty returned an unterminated slave name",
        ));
    }
    let slave_path_c = unsafe { std::ffi::CStr::from_ptr(name_buf.as_ptr()) }.to_owned();

    // Build all pointers before fork so child never allocates.
    let mut argv_ptrs: Vec<*const libc::c_char> = argv_c
        .iter()
        .map(|s| s.as_ptr() as *const libc::c_char)
        .collect();
    argv_ptrs.push(std::ptr::null());
    let mut env_ptrs: Vec<*const libc::c_char> = env_c
        .iter()
        .map(|s| s.as_ptr() as *const libc::c_char)
        .collect();
    env_ptrs.push(std::ptr::null_mut());
    let empty_sigset = {
        let mut ss: libc::sigset_t = unsafe { std::mem::zeroed() };
        unsafe { libc::sigemptyset(&mut ss) };
        ss
    };
    let default_signals = [
        libc::SIGHUP,
        libc::SIGPIPE,
        libc::SIGINT,
        libc::SIGQUIT,
        libc::SIGTERM,
        libc::SIGCHLD,
    ];

    // CLOEXEC pipe used to report exec/chdir/open errors from child to parent.
    let mut err_pipe = [0 as libc::c_int; 2];
    if unsafe { libc::pipe(err_pipe.as_mut_ptr()) } != 0 {
        return Err(io::Error::last_os_error());
    }
    let err_r_guard = RawFdGuard(Some(err_pipe[0]));
    let err_w_guard = RawFdGuard(Some(err_pipe[1]));
    unsafe {
        libc::fcntl(err_pipe[0], libc::F_SETFD, libc::FD_CLOEXEC);
        libc::fcntl(err_pipe[1], libc::F_SETFD, libc::FD_CLOEXEC);
    }
    let err_r = err_pipe[0];
    let err_w = err_pipe[1];

    let pid = unsafe { libc::fork() };
    if pid < 0 {
        return Err(io::Error::last_os_error());
    }

    if pid == 0 {
        // Child: ONLY async-signal-safe C calls on prebuilt data. Never touch Rust
        // allocator, Mutexes, or panic machinery here.
        unsafe {
            libc::close(err_r);

            if libc::setsid() < 0 {
                child_abort(err_w, raw_errno());
            }

            // Open slave without O_NOCTTY so session leader acquires it as controlling tty.
            let sfd = libc::open(slave_path_c.as_ptr(), libc::O_RDWR, 0);
            if sfd < 0 {
                child_abort(err_w, raw_errno());
            }
            if libc::dup2(sfd, libc::STDIN_FILENO) < 0
                || libc::dup2(sfd, libc::STDOUT_FILENO) < 0
                || libc::dup2(sfd, libc::STDERR_FILENO) < 0
            {
                child_abort(err_w, raw_errno());
            }

            if sfd > libc::STDERR_FILENO {
                libc::close(sfd);
            }
            if slave > libc::STDERR_FILENO && slave != sfd {
                libc::close(slave);
            }
            if master > libc::STDERR_FILENO {
                libc::close(master);
            }

            if let Some(cwd) = &cwd_c {
                if libc::chdir(cwd.as_ptr()) != 0 {
                    child_abort(err_w, raw_errno());
                }
            }

            libc::sigprocmask(libc::SIG_SETMASK, &empty_sigset, std::ptr::null_mut());
            for sig in default_signals {
                libc::signal(sig, libc::SIG_DFL);
            }

            libc::execve(program_c.as_ptr(), argv_ptrs.as_ptr(), env_ptrs.as_ptr());
            child_abort(err_w, raw_errno());
        }
    }

    // Parent: close slave and error pipe write end immediately.
    drop(slave_guard);
    drop(err_w_guard);

    // Read until child either execs (CLOEXEC closes err_w -> EOF) or writes errno.
    let mut err_bytes = [0u8; 4];
    let mut got = 0usize;
    while got < err_bytes.len() {
        let n = unsafe {
            libc::read(
                err_r,
                err_bytes.as_mut_ptr().add(got) as *mut libc::c_void,
                err_bytes.len() - got,
            )
        };
        if n > 0 {
            got += n as usize;
            continue;
        }
        if n == 0 {
            break;
        }
        let err = unsafe { raw_errno() };
        if err == libc::EINTR {
            continue;
        }
        got = 0;
        break;
    }
    drop(err_r_guard);

    if got == 4 {
        let child_err = libc::c_int::from_ne_bytes(err_bytes);
        // Reap failed child so no zombie is left behind.
        unsafe {
            let mut st = 0;
            while libc::waitpid(pid, &mut st, 0) < 0 && raw_errno() == libc::EINTR {}
        }
        return Err(io::Error::from_raw_os_error(child_err));
    }

    let fd_flags = unsafe { libc::fcntl(master, libc::F_GETFL) };
    if fd_flags < 0
        || unsafe { libc::fcntl(master, libc::F_SETFL, fd_flags | libc::O_NONBLOCK) } != 0
    {
        let err = io::Error::last_os_error();
        unsafe {
            libc::kill(-pid, libc::SIGKILL);
            libc::kill(pid, libc::SIGKILL);
        }
        drop(master_guard);
        return Err(err);
    }
    unsafe { libc::fcntl(master, libc::F_SETFD, libc::FD_CLOEXEC) };

    let master_fd = master_guard.0.take().unwrap();
    let shared = Arc::new(Shared {
        fd: AtomicI32::new(master_fd),
        io_lock: Mutex::new(()),
        pid,
        stopping: AtomicBool::new(false),
        reaped: AtomicBool::new(false),
        reap_started: AtomicBool::new(false),
        done: AtomicBool::new(false),
        exit_fired: AtomicBool::new(false),
        exit_code: Mutex::new(None),
        sync_lock: Mutex::new(()),
        cv: Condvar::new(),
        handle: Mutex::new(None),
    });

    let reader_shared = Arc::clone(&shared);
    let handle = thread::Builder::new()
        .name("gui-pty-reader".to_string())
        .spawn(move || run_reader(reader_shared, on_output, on_exit))?;

    *shared.handle.lock().unwrap_or_else(|e| e.into_inner()) = Some(handle);

    Ok(Arc::new(UnixPty { shared }))
}

#[cfg(target_os = "macos")]
fn cwd_for_pid_impl(pid: libc::pid_t) -> Option<PathBuf> {
    let mut info: libc::proc_vnodepathinfo = unsafe { std::mem::zeroed() };
    let size = std::mem::size_of::<libc::proc_vnodepathinfo>() as libc::c_int;
    let res = unsafe {
        libc::proc_pidinfo(
            pid as libc::c_int,
            libc::PROC_PIDVNODEPATHINFO,
            0,
            &mut info as *mut libc::proc_vnodepathinfo as *mut libc::c_void,
            size,
        )
    };
    if res != size {
        return None;
    }
    let raw =
        unsafe { std::slice::from_raw_parts(info.pvi_cdir.vip_path.as_ptr() as *const u8, 1024) };
    let len = raw.iter().position(|&b| b == 0).unwrap_or(raw.len());
    if len == 0 {
        return None;
    }
    Some(PathBuf::from(OsStr::from_bytes(&raw[..len])))
}

#[cfg(target_os = "linux")]
fn cwd_for_pid_impl(pid: libc::pid_t) -> Option<PathBuf> {
    std::fs::read_link(format!("/proc/{pid}/cwd")).ok()
}

#[cfg(not(any(target_os = "macos", target_os = "linux")))]
fn cwd_for_pid_impl(_pid: libc::pid_t) -> Option<PathBuf> {
    None
}
