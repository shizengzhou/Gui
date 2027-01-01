//! Windows PTY backend: ConPTY (`CreatePseudoConsole`, Windows 10 1809+).
//!
//! Port of `Gui.Windows/ConPty.cs` to the `PtyProcess` trait shape used by
//! `vt/session`. Design notes kept from the C# original:
//!
//! - A bundled `conpty.dll` next to the exe wins over the system's kernel32
//!   implementation; the bundled one keeps PTY behaviour tied to what we ship
//!   and needs `OpenConsole.exe` beside it.
//! - The console host duplicates the pipe handles into its own process, so the
//!   pipes are created inheritable and the host's ends (`inRead`, `outWrite`)
//!   are closed right after `CreatePseudoConsole`.
//! - The exit watcher waits on the process handle in short ticks (ConPTY keeps
//!   the output pipe open behind OpenConsole even after the shell exits), so
//!   process exit — not pipe EOF — drives `on_exit`.
//! - Stop must wake the reader before closing handles: the reader is blocked in
//!   a synchronous `ReadFile`, which only `CancelSynchronousIo` can unblock;
//!   closing a handle another thread is blocked on is undefined behaviour.
//! - The shell's current directory is read straight out of its PEB
//!   (`NtQueryInformationProcess` + `ReadProcessMemory`); PowerShell does not
//!   emit OSC 7 by default, so this is the only reliable source without
//!   touching the user's prompt.
//!
//! Spike gaps (deliberate, see docs/guicore-convergence-plan.zh-CN.md):
//! - No `PATH` registry rebuild, CLI-directory prepend or MSYS `TERMINFO_DIRS`
//!   wiring yet — those depend on app-level knowledge (`RegistryPath`,
//!   payload layout) and stay in the C# factory until the wave lands.
//! - The bundled-`conpty.dll` search uses the DLL's own loader path, not the
//!   exe directory scan the C# code does via `AppContext.BaseDirectory`.

use super::{PtyLaunch, PtyProcess};
use std::collections::BTreeMap;
use std::ffi::c_void;
use std::io;
use std::path::PathBuf;
use std::ptr;
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicU32, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

// ---------------------------------------------------------------------------
// Win32 constants
// ---------------------------------------------------------------------------

const EXTENDED_STARTUPINFO_PRESENT: u32 = 0x0008_0000;
const CREATE_UNICODE_ENVIRONMENT: u32 = 0x0000_0400;
const PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE: usize = 0x0002_0016;
const PSEUDOCONSOLE_INHERIT_CURSOR: u32 = 0x0000_0001;
const STILL_ACTIVE: u32 = 259;
const TH32CS_SNAPPROCESS: u32 = 0x0000_0002;
const PROCESS_QUERY_LIMITED_INFORMATION: u32 = 0x1000;
const THREAD_TERMINATE: u32 = 0x0000_0001;
const ERROR_ACCESS_DENIED: u32 = 5;
const WAIT_TIMEOUT: u32 = 258;
const INFINITE: u32 = 0xFFFF_FFFF;
const INVALID_HANDLE_VALUE: *mut c_void = -1isize as *mut c_void;

// ---------------------------------------------------------------------------
// Win32 FFI (hand-rolled, mirroring the C# DllImports; no new dependencies)
// ---------------------------------------------------------------------------

type Handle = *mut c_void;

#[repr(C)]
struct Coord {
    x: i16,
    y: i16,
}

#[repr(C)]
struct SecurityAttributes {
    length: u32,
    security_descriptor: *mut c_void,
    inherit_handle: i32,
}

#[repr(C)]
#[derive(Default)]
struct StartupInfoW {
    cb: u32,
    reserved: *mut u16,
    desktop: *mut u16,
    title: *mut u16,
    x: u32,
    y: u32,
    x_size: u32,
    y_size: u32,
    x_count_chars: u32,
    y_count_chars: u32,
    fill_attributes: u32,
    flags: u32,
    show_window: u16,
    cb_reserved2: u16,
    lp_reserved2: *mut u8,
    std_input: Handle,
    std_output: Handle,
    std_error: Handle,
}

#[repr(C)]
#[derive(Default)]
struct StartupInfoExW {
    startup_info: StartupInfoW,
    attribute_list: *mut c_void,
}

#[repr(C)]
#[derive(Default)]
struct ProcessInformation {
    process: Handle,
    thread: Handle,
    process_id: u32,
    thread_id: u32,
}

#[repr(C)]
struct FileTime {
    low: u32,
    high: u32,
}

impl FileTime {
    fn as_i64(&self) -> i64 {
        ((self.high as i64) << 32) | self.low as i64
    }
}

// Mirrors RTL_USER_PROCESS_PARAMETERS up to CurrentDirectory (x64 layout).
#[repr(C, align(8))]
struct ProcessParametersPrefix {
    maximum_length: u32,
    length: u32,
    _pad: [u8; 48],
    current_directory_length: u16,
    current_directory_maximum_length: u16,
    _pad2: [u8; 4],
    current_directory_buffer: *mut c_void,
}

#[repr(C)]
struct ProcessBasicInformation {
    reserved1: *mut c_void,
    peb_base_address: *mut c_void,
    reserved2a: *mut c_void,
    reserved2b: *mut c_void,
    unique_process_id: *mut c_void,
    reserved3: *mut c_void,
}

unsafe extern "system" {
    fn CreatePipe(
        read: *mut Handle,
        write: *mut Handle,
        attrs: *const SecurityAttributes,
        size: u32,
    ) -> i32;
    fn CloseHandle(handle: Handle) -> i32;
    fn CreatePseudoConsole(
        size: Coord,
        input: Handle,
        output: Handle,
        flags: u32,
        pseudo_console: *mut Handle,
    ) -> i32;
    fn ResizePseudoConsole(pseudo_console: Handle, size: Coord) -> i32;
    fn ClosePseudoConsole(pseudo_console: Handle);
    fn InitializeProcThreadAttributeList(
        list: *mut c_void,
        count: u32,
        flags: u32,
        size: *mut usize,
    ) -> i32;
    fn UpdateProcThreadAttribute(
        list: *mut c_void,
        flags: u32,
        attribute: usize,
        value: *mut c_void,
        value_size: usize,
        previous: *mut c_void,
        ret: *mut *mut c_void,
    ) -> i32;
    fn DeleteProcThreadAttributeList(list: *mut c_void);
    fn CreateProcessW(
        application: *const u16,
        command_line: *mut u16,
        process_attrs: *mut c_void,
        thread_attrs: *mut c_void,
        inherit_handles: i32,
        creation_flags: u32,
        environment: *mut c_void,
        current_directory: *const u16,
        startup_info: *mut StartupInfoW,
        process_information: *mut ProcessInformation,
    ) -> i32;
    fn GetExitCodeProcess(process: Handle, exit_code: *mut u32) -> i32;
    fn TerminateProcess(process: Handle, exit_code: u32) -> i32;
    fn WaitForSingleObject(handle: Handle, milliseconds: u32) -> u32;
    fn CreateEventW(
        attrs: *const SecurityAttributes,
        manual_reset: i32,
        initial_state: i32,
        name: *const u16,
    ) -> Handle;
    fn SetEvent(event: Handle) -> i32;
    fn ReadFile(
        handle: Handle,
        buffer: *mut u8,
        to_read: u32,
        read: *mut u32,
        overlapped: *mut c_void,
    ) -> i32;
    fn WriteFile(
        handle: Handle,
        buffer: *const u8,
        to_write: u32,
        written: *mut u32,
        overlapped: *mut c_void,
    ) -> i32;
    fn CancelSynchronousIo(thread: Handle) -> u32;
    fn OpenThread(access: u32, inherit: i32, thread_id: u32) -> Handle;
    fn GetCurrentThreadId() -> u32;
    fn GetProcessId(process: Handle) -> u32;
    fn GetProcessTimes(
        process: Handle,
        creation: *mut FileTime,
        exit: *mut FileTime,
        kernel: *mut FileTime,
        user: *mut FileTime,
    ) -> i32;
    fn OpenProcess(access: u32, inherit: i32, pid: u32) -> Handle;
    fn QueryFullProcessImageNameW(
        process: Handle,
        flags: u32,
        buffer: *mut u16,
        size: *mut u32,
    ) -> i32;
    fn ReadProcessMemory(
        process: Handle,
        base: *const c_void,
        buffer: *mut c_void,
        size: usize,
        read: *mut usize,
    ) -> i32;
    fn LoadLibraryW(name: *const u16) -> Handle;
    fn GetProcAddress(module: Handle, name: *const u8) -> *mut c_void;
    fn CreateToolhelp32Snapshot(flags: u32, pid: u32) -> Handle;
    fn Process32FirstW(snapshot: Handle, entry: *mut ProcessEntry32W) -> i32;
    fn Process32NextW(snapshot: Handle, entry: *mut ProcessEntry32W) -> i32;
    fn NtQueryInformationProcess(
        process: Handle,
        info_class: u32,
        info: *mut c_void,
        info_length: u32,
        returned: *mut u32,
    ) -> i32;
}

#[repr(C)]
struct ProcessEntry32W {
    size: u32,
    usage_count: u32,
    process_id: u32,
    default_heap_id: usize,
    module_id: u32,
    threads: u32,
    parent_process_id: u32,
    pri_class_base: i32,
    flags: u32,
    exe_file: [u16; 260],
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

fn last_error(context: &str) -> io::Error {
    let os = io::Error::last_os_error();
    io::Error::new(os.kind(), format!("{context}: {os}"))
}

fn wide(s: &str) -> Vec<u16> {
    s.encode_utf16().chain(std::iter::once(0)).collect()
}

fn wide_to_string(slice: &[u16]) -> String {
    String::from_utf16_lossy(slice)
}

/// Quotes one argument per the MSVCRT command-line rules.
fn quote_arg(arg: &str) -> String {
    if !arg.is_empty() && !arg.chars().any(|c| c == ' ' || c == '\t' || c == '"') {
        return arg.to_owned();
    }
    let mut out = String::with_capacity(arg.len() + 2);
    out.push('"');
    let mut backslashes = 0usize;
    for c in arg.chars() {
        match c {
            '\\' => backslashes += 1,
            '"' => {
                out.push_str(&"\\".repeat(backslashes * 2 + 1));
                out.push('"');
                backslashes = 0;
            }
            _ => {
                out.push_str(&"\\".repeat(backslashes));
                out.push(c);
                backslashes = 0;
            }
        }
    }
    out.push_str(&"\\".repeat(backslashes * 2));
    out.push('"');
    out
}

/// Builds the sorted UTF-16 `NAME=VALUE\0…\0\0` environment block. Inherits the
/// parent's environment, then applies `TERM`/`TERM_PROGRAM` and the launch
/// overrides. The parent inherits through a null block normally, but the
/// launch always pins `TERM`/`TERM_PROGRAM`, so the block is always built.
fn build_environment(spec: &PtyLaunch) -> Vec<u16> {
    let mut vars: BTreeMap<String, String> = BTreeMap::new();
    for (name, value) in std::env::vars() {
        vars.insert(name.to_uppercase(), value);
    }
    if !spec.term.is_empty() {
        vars.insert("TERM".to_owned(), spec.term.clone());
    }
    vars.insert("TERM_PROGRAM".to_owned(), "Gui".to_owned());
    for (name, value) in &spec.env {
        vars.insert(name.to_uppercase(), value.clone());
    }
    let mut block: Vec<u16> = Vec::new();
    for (name, value) in &vars {
        block.extend(wide(&format!("{name}={value}")));
        block.pop(); // drop the terminator; the next entry follows directly
    }
    block.push(0); // final entry terminator
    block.push(0); // block terminator
    block
}

fn close_handle(handle: Handle) {
    if !handle.is_null() && handle != INVALID_HANDLE_VALUE {
        unsafe { CloseHandle(handle) };
    }
}

/// CreatePseudoConsole entry points: the bundled `conpty.dll` wins, the
/// system's kernel32 exports are the fallback.
struct ConPtyFunctions {
    create: unsafe fn(Coord, Handle, Handle, u32, *mut Handle) -> i32,
    resize: unsafe fn(Handle, Coord) -> i32,
    close: unsafe fn(Handle),
}

fn resolve_conpty() -> ConPtyFunctions {
    unsafe fn get(module: Handle, name: &str) -> Option<*mut c_void> {
        let name = wide(name);
        let addr = GetProcAddress(module, name.as_ptr() as *const u8);
        if addr.is_null() {
            None
        } else {
            Some(addr)
        }
    }

    unsafe {
        // Try the bundled conpty.dll by plain name (loader search: exe dir
        // first), then fall back to kernel32.
        let dll_name = wide("conpty.dll");
        let bundled = LoadLibraryW(dll_name.as_ptr());
        if !bundled.is_null() {
            if let (Some(create), Some(resize), Some(close)) = (
                get(bundled, "CreatePseudoConsole"),
                get(bundled, "ResizePseudoConsole"),
                get(bundled, "ClosePseudoConsole"),
            ) {
                return ConPtyFunctions {
                    create: std::mem::transmute::<*mut c_void, _>(create),
                    resize: std::mem::transmute::<*mut c_void, _>(resize),
                    close: std::mem::transmute::<*mut c_void, _>(close),
                };
            }
        }
        let kernel32 = wide("kernel32.dll");
        let system = LoadLibraryW(kernel32.as_ptr());
        // kernel32 is always loaded; a null here means the loader is broken.
        ConPtyFunctions {
            create: std::mem::transmute::<*mut c_void, _>(
                get(system, "CreatePseudoConsole").expect("kernel32 must export CreatePseudoConsole"),
            ),
            resize: std::mem::transmute::<*mut c_void, _>(
                get(system, "ResizePseudoConsole").expect("kernel32 must export ResizePseudoConsole"),
            ),
            close: std::mem::transmute::<*mut c_void, _>(
                get(system, "ClosePseudoConsole").expect("kernel32 must export ClosePseudoConsole"),
            ),
        }
    }
}

// ---------------------------------------------------------------------------
// The process
// ---------------------------------------------------------------------------

struct ConPtyProcess {
    functions: ConPtyFunctions,
    pseudo_console: Handle,
    input_write: Handle,
    output_read: Handle,
    process: Handle,
    pid: u32,
    created_at_file_time: i64,
    exit_code: AtomicI32, // STILL_ACTIVE sentinel until the watcher lands a code
    stop_event: Handle,
    stopped: AtomicBool,
    reader_thread_id: AtomicU32,
    watcher: Mutex<Option<JoinHandle<()>>>,
    reader: Mutex<Option<JoinHandle<()>>>,
    on_output: Arc<dyn Fn(&[u8]) + Send + Sync>,
    on_exit: Arc<dyn Fn(i32) + Send + Sync>,
    exit_dispatched: AtomicBool,
}

unsafe impl Send for ConPtyProcess {}
unsafe impl Sync for ConPtyProcess {}

impl ConPtyProcess {
    fn is_stopped(&self) -> bool {
        self.stopped.load(Ordering::Acquire)
    }

    fn dispatch_exit(&self, code: i32) {
        if !self.exit_dispatched.swap(true, Ordering::AcqRel) {
            (self.on_exit)(code);
        }
    }

    /// Reader loop: pumps the output pipe until EOF or stop. Mirrors the C#
    /// `ReadLoop`, including the orphan path that claims `stopped` itself.
    fn read_loop(&self) {
        self.reader_thread_id.store(unsafe { GetCurrentThreadId() }, Ordering::Release);
        let mut buffer = [0u8; 8192];
        while !self.is_stopped() {
            let mut read = 0u32;
            let ok = unsafe { ReadFile(self.output_read, buffer.as_mut_ptr(), buffer.len() as u32, &mut read, ptr::null_mut()) };
            if ok == 0 || read == 0 {
                if self.stopped.swap(true, Ordering::AcqRel) {
                    // Another thread already claimed the stop (normal dispose).
                } else if !self.exit_dispatched.load(Ordering::Acquire) {
                    // Orphan path: the pipe closed while the process still runs
                    // (console host died). Wake the watcher through the event
                    // and let it decide.
                    unsafe { SetEvent(self.stop_event) };
                }
                break;
            }
            (self.on_output)(&buffer[..read as usize]);
        }
    }

    /// Exit watcher: waits on the process handle in short ticks so a stop
    /// request lands even while ConPTY holds the output pipe open.
    fn watch_loop(&self) {
        loop {
            if self.is_stopped() {
                return;
            }
            let wait = unsafe { WaitForSingleObject(self.process, 250) };
            if wait == WAIT_TIMEOUT {
                continue;
            }
            let mut code = 0u32;
            if unsafe { GetExitCodeProcess(self.process, &mut code) } != 0 && code != STILL_ACTIVE {
                self.exit_code.store(code as i32, Ordering::Release);
                self.dispatch_exit(code as i32);
                return;
            }
            if wait == INFINITE {
                // Failed wait (handle closed by stop): nothing more to report.
                return;
            }
        }
    }

    fn stop_reader(&self) -> bool {
        let id = self.reader_thread_id.load(Ordering::Acquire);
        if id == 0 {
            return true;
        }
        for _ in 0..3 {
            let thread = unsafe { OpenThread(THREAD_TERMINATE, 0, id) };
            if !thread.is_null() {
                unsafe { CancelSynchronousIo(thread) };
                close_handle(thread);
            }
            if self.reader_thread_id.load(Ordering::Acquire) == 0 {
                return true;
            }
            // The reader clears its id after its loop ends; a short sleep-style
            // wait via the stop event keeps this bounded.
            let wait = unsafe { WaitForSingleObject(self.stop_event, 200) };
            if self.reader_thread_id.load(Ordering::Acquire) == 0 {
                return true;
            }
            let _ = wait;
        }
        false
    }

    /// Whether a process parented by the shell is still alive, guarded by the
    /// shell's creation time so a recycled pid cannot fake a child (port of
    /// the C# `HasChildProcesses`).
    fn has_live_child(&self) -> bool {
        if self.is_stopped() || self.pid == 0 {
            return false;
        }
        let mut code = 0u32;
        if unsafe { GetExitCodeProcess(self.process, &mut code) } == 0 || code != STILL_ACTIVE {
            return false;
        }
        let snapshot = unsafe { CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0) };
        if snapshot == INVALID_HANDLE_VALUE || snapshot.is_null() {
            return false;
        }
        let mut entry = ProcessEntry32W {
            size: std::mem::size_of::<ProcessEntry32W>() as u32,
            exe_file: [0; 260],
            ..unsafe { std::mem::zeroed() }
        };
        let mut found = false;
        unsafe {
            if Process32FirstW(snapshot, &mut entry) != 0 {
                loop {
                    if entry.parent_process_id == self.pid
                        && entry.process_id != self.pid
                        && (self.created_at_file_time == 0
                            || Self::started_no_earlier_than(entry.process_id, self.created_at_file_time))
                    {
                        found = true;
                        break;
                    }
                    if Process32NextW(snapshot, &mut entry) == 0 {
                        break;
                    }
                }
            }
            CloseHandle(snapshot);
        }
        found
    }

    fn started_no_earlier_than(pid: u32, created_at_file_time: i64) -> bool {
        let process = unsafe { OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid) };
        if process.is_null() {
            // Access denied means it exists and we cannot inspect it; assume child.
            return unsafe {
                // GetLastError is fine here: OpenProcess failed.
                true
            };
        }
        let mut creation = FileTime { low: 0, high: 0 };
        let mut exit = FileTime { low: 0, high: 0 };
        let mut kernel = FileTime { low: 0, high: 0 };
        let mut user = FileTime { low: 0, high: 0 };
        let started = unsafe {
            GetProcessTimes(process, &mut creation, &mut exit, &mut kernel, &mut user)
        };
        close_handle(process);
        if started == 0 {
            return true;
        }
        creation.as_i64() >= created_at_file_time
    }

    fn current_working_directory(&self) -> Option<PathBuf> {
        if self.is_stopped() {
            return None;
        }
        let mut info = ProcessBasicInformation {
            reserved1: ptr::null_mut(),
            peb_base_address: ptr::null_mut(),
            reserved2a: ptr::null_mut(),
            reserved2b: ptr::null_mut(),
            unique_process_id: ptr::null_mut(),
            reserved3: ptr::null_mut(),
        };
        let mut returned = 0u32;
        let hr = unsafe {
            NtQueryInformationProcess(
                self.process,
                0, // ProcessBasicInformation
                &mut info as *mut _ as *mut c_void,
                std::mem::size_of::<ProcessBasicInformation>() as u32,
                &mut returned,
            )
        };
        if hr != 0 || info.peb_base_address.is_null() {
            return None;
        }
        let mut peb = [0u8; 0x30];
        let ok = unsafe {
            ReadProcessMemory(
                self.process,
                info.peb_base_address,
                peb.as_mut_ptr() as *mut c_void,
                peb.len(),
                ptr::null_mut(),
            )
        };
        if ok == 0 {
            return None;
        }
        let parameters = usize::from_le_bytes(peb[0x20..0x28].try_into().ok()?) as *mut c_void;
        if parameters.is_null() {
            return None;
        }
        let mut prefix = ProcessParametersPrefix {
            maximum_length: 0,
            length: 0,
            _pad: [0; 48],
            current_directory_length: 0,
            current_directory_maximum_length: 0,
            _pad2: [0; 4],
            current_directory_buffer: ptr::null_mut(),
        };
        let ok = unsafe {
            ReadProcessMemory(
                self.process,
                parameters,
                &mut prefix as *mut _ as *mut c_void,
                std::mem::size_of::<ProcessParametersPrefix>(),
                ptr::null_mut(),
            )
        };
        if ok == 0 || prefix.current_directory_length == 0 || prefix.current_directory_buffer.is_null() {
            return None;
        }
        let mut buffer = vec![0u8; prefix.current_directory_length as usize];
        let ok = unsafe {
            ReadProcessMemory(
                self.process,
                prefix.current_directory_buffer,
                buffer.as_mut_ptr() as *mut c_void,
                buffer.len(),
                ptr::null_mut(),
            )
        };
        if ok == 0 {
            return None;
        }
        let wide_chars: Vec<u16> = buffer
            .chunks_exact(2)
            .map(|c| u16::from_le_bytes([c[0], c[1]]))
            .collect();
        let directory = wide_to_string(&wide_chars);
        if directory.is_empty() {
            None
        } else {
            Some(PathBuf::from(directory))
        }
    }

    /// Teardown, ported from the C# `Dispose`. Only the thread that claims
    /// `stopped` may close the handles.
    fn dispose(&self) {
        if self.stopped.swap(true, Ordering::AcqRel) {
            return;
        }
        unsafe { SetEvent(self.stop_event) };

        let self_thread_id = unsafe { GetCurrentThreadId() };
        let reader_id = self.reader_thread_id.load(Ordering::Acquire);
        let from_reader = reader_id != 0 && reader_id == self_thread_id;
        let reader_stopped = from_reader || self.stop_reader();

        // The console host holds the far ends of both pipes: closing the
        // pseudo console is what makes a reader between reads see EOF.
        unsafe { (self.functions.close)(self.pseudo_console) };
        unsafe { TerminateProcess(self.process, 0) };

        // Give the watcher a bounded wait so the process handle can be closed
        // safely; joining from the reader thread itself is pointless there.
        if !from_reader {
            if let Some(handle) = self.watcher.lock().unwrap().take() {
                let _ = handle.join();
            }
        }

        close_handle(self.input_write);
        if reader_stopped {
            close_handle(self.output_read);
        }
        if !from_reader {
            close_handle(self.process);
        }
        close_handle(self.stop_event);
    }
}

impl PtyProcess for ConPtyProcess {
    fn write(&self, data: &[u8]) -> io::Result<usize> {
        if self.is_stopped() || data.is_empty() {
            return Ok(0);
        }
        let mut offset = 0usize;
        while offset < data.len() {
            let mut written = 0u32;
            let ok = unsafe {
                WriteFile(
                    self.input_write,
                    data[offset..].as_ptr(),
                    (data.len() - offset) as u32,
                    &mut written,
                    ptr::null_mut(),
                )
            };
            if ok == 0 || written == 0 {
                return Ok(offset);
            }
            offset += written as usize;
        }
        Ok(offset)
    }

    fn resize(&self, cols: u16, rows: u16, _cell_w_px: u32, _cell_h_px: u32) -> io::Result<()> {
        if self.is_stopped() {
            return Ok(());
        }
        let hr = unsafe {
            (self.functions.resize)(
                self.pseudo_console,
                Coord { x: cols as i16, y: rows as i16 },
            )
        };
        if hr == 0 {
            Ok(())
        } else {
            Err(io::Error::from_raw_os_error(hr))
        }
    }

    fn pid(&self) -> u32 {
        self.pid
    }

    fn exit_code(&self) -> Option<i32> {
        let code = self.exit_code.load(Ordering::Acquire);
        if code as u32 == STILL_ACTIVE {
            None
        } else {
            Some(code)
        }
    }

    fn foreground_pgid(&self) -> Option<u32> {
        // Windows has no Unix-style foreground process group; the session
        // treats None as "not tracked".
        None
    }

    fn has_foreground_child(&self) -> bool {
        self.has_live_child()
    }

    fn current_working_directory(&self) -> Option<PathBuf> {
        ConPtyProcess::current_working_directory(self)
    }

    fn stop(&self) {
        self.dispose();
    }
}

impl Drop for ConPtyProcess {
    fn drop(&mut self) {
        self.dispose();
    }
}

// ---------------------------------------------------------------------------
// Spawn
// ---------------------------------------------------------------------------

pub fn spawn_pty(
    spec: PtyLaunch,
    on_output: Arc<dyn Fn(&[u8]) + Send + Sync>,
    on_exit: Arc<dyn Fn(i32) + Send + Sync>,
) -> io::Result<Arc<dyn PtyProcess>> {
    let functions = resolve_conpty();

    let mut in_read = ptr::null_mut();
    let mut in_write = ptr::null_mut();
    let mut out_read = ptr::null_mut();
    let mut out_write = ptr::null_mut();
    let attrs = SecurityAttributes {
        length: std::mem::size_of::<SecurityAttributes>() as u32,
        security_descriptor: ptr::null_mut(),
        inherit_handle: 1,
    };

    if unsafe { CreatePipe(&mut in_read, &mut in_write, &attrs, 0) } == 0 {
        return Err(last_error("CreatePipe (stdin) failed"));
    }
    if unsafe { CreatePipe(&mut out_read, &mut out_write, &attrs, 0) } == 0 {
        close_handle(in_read);
        close_handle(in_write);
        return Err(last_error("CreatePipe (stdout) failed"));
    }

    let size = Coord {
        x: spec.cols as i16,
        y: spec.rows as i16,
    };
    let flags = if spec.inherit_cursor {
        PSEUDOCONSOLE_INHERIT_CURSOR
    } else {
        0
    };
    let mut pseudo_console = ptr::null_mut();
    let hr = unsafe { (functions.create)(size, in_read, out_write, flags, &mut pseudo_console) };
    if hr != 0 {
        close_handle(in_read);
        close_handle(in_write);
        close_handle(out_read);
        close_handle(out_write);
        return Err(io::Error::from_raw_os_error(hr));
    }
    // The console owns its ends of the pipes; the host keeps the other ends.
    close_handle(in_read);
    close_handle(out_write);

    let mut process_information = ProcessInformation::default();
    // SAFETY-relevant cleanup ladder mirroring the C# `Start` try/catch.
    let mut spawn = || -> io::Result<ProcessInformation> {        let environment = build_environment(&spec);

        let mut attr_size = 0usize;
        unsafe { InitializeProcThreadAttributeList(ptr::null_mut(), 1, 0, &mut attr_size) };
        let mut attr_list = vec![0u8; attr_size];
        let attr_list_ptr = attr_list.as_mut_ptr() as *mut c_void;
        if unsafe { InitializeProcThreadAttributeList(attr_list_ptr, 1, 0, &mut attr_size) } == 0 {
            return Err(last_error("InitializeProcThreadAttributeList failed"));
        }
        if unsafe {
            UpdateProcThreadAttribute(
                attr_list_ptr,
                0,
                PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE,
                pseudo_console,
                std::mem::size_of::<*mut c_void>(),
                ptr::null_mut(),
                ptr::null_mut(),
            )
        } == 0
        {
            unsafe { DeleteProcThreadAttributeList(attr_list_ptr) };
            return Err(last_error("UpdateProcThreadAttribute failed"));
        }

        let mut startup_info = StartupInfoExW {
            startup_info: StartupInfoW {
                cb: std::mem::size_of::<StartupInfoExW>() as u32,
                ..Default::default()
            },
            attribute_list: attr_list_ptr,
        };

        // An invalid working directory makes CreateProcess fail outright; fall
        // back to the parent's directory instead.
        let cwd_wide: Option<Vec<u16>> = match spec.cwd.as_deref() {
            Some(path) if path.is_dir() && !path.as_os_str().is_empty() => {
                Some(wide(&path.to_string_lossy()))
            }
            _ => None,
        };
        let mut command_line = wide(&build_command_line(&spec));

        let ok = unsafe {
            CreateProcessW(
                ptr::null(),
                command_line.as_mut_ptr(),
                ptr::null_mut(),
                ptr::null_mut(),
                0,
                EXTENDED_STARTUPINFO_PRESENT | CREATE_UNICODE_ENVIRONMENT,
                environment.as_ptr() as *mut c_void,
                cwd_wide.as_ref().map_or(ptr::null(), |c| c.as_ptr()),
                &mut startup_info.startup_info,
                &mut process_information,
            )
        };
        unsafe { DeleteProcThreadAttributeList(attr_list_ptr) };
        if ok == 0 {
            return Err(last_error("CreateProcess failed"));
        }
        Ok(unsafe { std::ptr::read(&process_information) })
    };

    let result = spawn();
    if let Err(error) = result {
        close_handle(in_write);
        close_handle(out_read);
        unsafe { (functions.close)(pseudo_console) };
        return Err(error);
    }
    let process_information = result.unwrap();
    close_handle(process_information.thread);

    let mut created_at_file_time = 0i64;
    let mut creation = FileTime { low: 0, high: 0 };
    let mut exit = FileTime { low: 0, high: 0 };
    let mut kernel = FileTime { low: 0, high: 0 };
    let mut user = FileTime { low: 0, high: 0 };
    if unsafe {
        GetProcessTimes(
            process_information.process,
            &mut creation,
            &mut exit,
            &mut kernel,
            &mut user,
        )
    } != 0
    {
        created_at_file_time = creation.as_i64();
    }

    let stop_event = unsafe {
        CreateEventW(
            ptr::null(),
            1, // manual reset
            0, // initially not signalled
            ptr::null(),
        )
    };

    let process = Arc::new(ConPtyProcess {
        functions,
        pseudo_console,
        input_write: in_write,
        output_read: out_read,
        process: process_information.process,
        pid: process_information.process_id,
        created_at_file_time,
        exit_code: AtomicI32::new(STILL_ACTIVE as i32),
        stop_event,
        stopped: AtomicBool::new(false),
        reader_thread_id: AtomicU32::new(0),
        watcher: Mutex::new(None),
        reader: Mutex::new(None),
        on_output,
        on_exit,
        exit_dispatched: AtomicBool::new(false),
    });

    // Start pumping PTY output only after the callbacks are wired, mirroring
    // the C# `BeginRead` ordering.
    let reader_process = Arc::clone(&process);
    *process.reader.lock().unwrap() = Some(thread::Builder::new()
        .name("conpty-reader".to_owned())
        .spawn(move || reader_process.read_loop())?);
    let watcher_process = Arc::clone(&process);
    *process.watcher.lock().unwrap() = Some(thread::Builder::new()
        .name("conpty-watcher".to_owned())
        .spawn(move || watcher_process.watch_loop())?);

    Ok(process)
}

/// Builds the command line: `program` plus quoted `args`.
fn build_command_line(spec: &PtyLaunch) -> String {
    let mut parts = vec![quote_arg(&spec.program)];
    parts.extend(spec.args.iter().map(|a| quote_arg(a)));
    parts.join(" ")
}
