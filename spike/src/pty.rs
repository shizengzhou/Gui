//! ConPTY session (through portable-pty's ConPTY backend) plus a detached reader thread.

use portable_pty::{native_pty_system, Child, CommandBuilder, MasterPty, PtySize};
use std::io::{Read, Write};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::thread;

/// The VT parser's replies (DSR/DA and friends) are written back through this handle.
pub static WRITER: OnceLock<Arc<Mutex<Box<dyn Write + Send>>>> = OnceLock::new();

pub struct PtySession {
    pub writer: Arc<Mutex<Box<dyn Write + Send>>>,
    pub pending: Arc<Mutex<Vec<u8>>>,
    pub bytes_in: Arc<AtomicU64>,
    master: Arc<Mutex<Box<dyn MasterPty + Send>>>,
    child: Arc<Mutex<Box<dyn Child + Send + Sync>>>,
    pub size: PtySize,
}

impl PtySession {
    pub fn spawn(cols: u16, rows: u16) -> Result<Self, String> {
        let mut command = CommandBuilder::new("cmd.exe");
        command.env("TERM", "xterm-256color");
        Self::spawn_with(cols, rows, command)
    }

    pub fn spawn_with(cols: u16, rows: u16, command: CommandBuilder) -> Result<Self, String> {
        let pty_system = native_pty_system();
        let size = PtySize {
            rows,
            cols,
            pixel_width: 0,
            pixel_height: 0,
        };
        let pair = pty_system
            .openpty(size)
            .map_err(|error| format!("openpty: {error}"))?;

        let child = pair
            .slave
            .spawn_command(command)
            .map_err(|error| format!("spawn command: {error}"))?;
        drop(pair.slave);

        let mut reader = pair
            .master
            .try_clone_reader()
            .map_err(|error| format!("clone reader: {error}"))?;
        let writer = pair
            .master
            .take_writer()
            .map_err(|error| format!("take writer: {error}"))?;
        let writer = Arc::new(Mutex::new(writer));
        let _ = WRITER.set(Arc::clone(&writer));

        let pending = Arc::new(Mutex::new(Vec::<u8>::new()));
        let bytes_in = Arc::new(AtomicU64::new(0));
        let reader_queue = Arc::clone(&pending);
        let reader_bytes = Arc::clone(&bytes_in);
        thread::Builder::new()
            .name("conpty-reader".into())
            .spawn(move || {
                let mut buffer = [0u8; 65536];
                loop {
                    match reader.read(&mut buffer) {
                        Ok(0) => break,
                        Ok(count) => {
                            reader_bytes.fetch_add(count as u64, Ordering::Relaxed);
                            let mut queue = reader_queue.lock().unwrap();
                            queue.extend_from_slice(&buffer[..count]);
                            // The UI thread drains this every frame; a runaway producer
                            // is capped so a stalled UI cannot grow without bound.
                            if queue.len() > 16 * 1024 * 1024 {
                                let keep = queue.len() - 8 * 1024 * 1024;
                                queue.drain(..keep);
                            }
                        }
                        Err(_) => break,
                    }
                }
            })
            .map_err(|error| format!("spawn reader thread: {error}"))?;

        Ok(Self {
            writer,
            pending,
            bytes_in,
            master: Arc::new(Mutex::new(pair.master)),
            child: Arc::new(Mutex::new(child)),
            size,
        })
    }

    pub fn resize(&mut self, cols: u16, rows: u16) {
        if (cols, rows) == (self.size.cols, self.size.rows) {
            return;
        }
        self.size = PtySize {
            rows,
            cols,
            pixel_width: 0,
            pixel_height: 0,
        };
        if let Ok(master) = self.master.lock() {
            let _ = master.resize(self.size);
        }
    }

    pub fn send(&self, bytes: &[u8]) {
        if bytes.is_empty() {
            return;
        }
        if let Ok(mut writer) = self.writer.lock() {
            let _ = writer.write_all(bytes);
            let _ = writer.flush();
        }
    }

    pub fn drain(&self) -> Vec<u8> {
        let mut queue = self.pending.lock().unwrap();
        std::mem::take(&mut *queue)
    }
}

impl Drop for PtySession {
    fn drop(&mut self) {
        if let Ok(mut child) = self.child.lock() {
            let _ = child.kill();
        }
    }
}
