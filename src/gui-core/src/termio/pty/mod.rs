//! Cross-platform PTY abstraction.

#[cfg(unix)]
pub mod unix;
#[cfg(windows)]
pub mod windows;

#[derive(Clone, Debug)]
pub struct PtyLaunch {
    pub program: String,
    pub args: Vec<String>,
    pub argv0: Option<String>,
    pub cwd: Option<std::path::PathBuf>,
    pub env: Vec<(String, String)>,
    pub term: String,
    pub cols: u16,
    pub rows: u16,
    pub cell_width_px: u32,
    pub cell_height_px: u32,
    /// ConPTY only: ask the console where its cursor is (DSR) and start there,
    /// so a restored pane draws under the history instead of at the top.
    /// Unused on unix (termios handles this natively).
    pub inherit_cursor: bool,
}

pub trait PtyProcess: Send + Sync {
    fn write(&self, data: &[u8]) -> std::io::Result<usize>;
    fn resize(&self, cols: u16, rows: u16, cell_w_px: u32, cell_h_px: u32) -> std::io::Result<()>;
    fn pid(&self) -> u32;
    fn exit_code(&self) -> Option<i32>;
    fn foreground_pgid(&self) -> Option<u32>;
    fn has_foreground_child(&self) -> bool;
    fn current_working_directory(&self) -> Option<std::path::PathBuf>;
    fn stop(&self);
}

pub fn spawn_pty(
    spec: PtyLaunch,
    on_output: std::sync::Arc<dyn Fn(&[u8]) + Send + Sync>,
    on_exit: std::sync::Arc<dyn Fn(i32) + Send + Sync>,
) -> std::io::Result<std::sync::Arc<dyn PtyProcess>> {
    #[cfg(unix)]
    {
        unix::spawn_pty(spec, on_output, on_exit)
    }
    #[cfg(windows)]
    {
        windows::spawn_pty(spec, on_output, on_exit)
    }
    #[cfg(not(any(unix, windows)))]
    {
        let _ = (spec, on_output, on_exit);
        Err(std::io::Error::new(
            std::io::ErrorKind::Unsupported,
            "PTY spawning is only supported on unix and windows targets",
        ))
    }
}
