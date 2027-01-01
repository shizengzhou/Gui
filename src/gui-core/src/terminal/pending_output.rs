//! Capped pending PTY output buffer (`Gui.Core/Terminal/PendingOutput.cs`).
//!
//! Beyond `cap` the oldest bytes are dropped and the cut is moved forward to the next ESC
//! (within a 4096-byte window) so the terminal is never handed half an escape sequence.
//! The loss is announced once in the next batch taken.

pub const DEFAULT_CAP: usize = 8 * 1024 * 1024;
pub const DROPPED_NOTICE: &[u8] = b"\r\n\x1b[2m[older output dropped]\x1b[0m\r\n";
const KEEP_CAPACITY: usize = 256 * 1024;
const RESYNC_WINDOW: usize = 4096;

#[derive(Debug, Clone)]
pub struct PendingOutput {
    bytes: Vec<u8>,
    cap: usize,
    dropped: bool,
}

impl Default for PendingOutput {
    fn default() -> Self {
        Self::new(DEFAULT_CAP)
    }
}

impl PendingOutput {
    /// Creates a buffer with the given byte cap. `cap` must be greater than zero.
    pub fn new(cap: usize) -> Self {
        assert!(cap > 0, "cap must be > 0");
        Self {
            bytes: Vec::new(),
            cap,
            dropped: false,
        }
    }

    pub fn cap(&self) -> usize {
        self.cap
    }

    pub fn count(&self) -> usize {
        self.bytes.len()
    }

    pub fn len(&self) -> usize {
        self.bytes.len()
    }

    pub fn is_empty(&self) -> bool {
        self.bytes.is_empty()
    }

    /// True once output had to be thrown away to stay under `cap`, until the next `take`.
    pub fn dropped(&self) -> bool {
        self.dropped
    }

    pub fn append(&mut self, data: &[u8]) {
        if data.is_empty() {
            return;
        }
        self.bytes.extend_from_slice(data);

        let overflow = self.bytes.len().saturating_sub(self.cap);
        if overflow == 0 {
            return;
        }
        let cut = self.resync(overflow);
        self.bytes.drain(..cut);
        self.dropped = true;
    }

    /// The buffered bytes (prefixed with `DROPPED_NOTICE` once after a drop), or `None`
    /// when nothing is pending. Resets the `dropped` flag.
    pub fn take(&mut self) -> Option<Vec<u8>> {
        if self.bytes.is_empty() {
            return None;
        }

        let body = std::mem::replace(
            &mut self.bytes,
            Vec::with_capacity(KEEP_CAPACITY.min(self.cap.max(64))),
        );

        if !self.dropped {
            return Some(body);
        }

        self.dropped = false;
        let mut batch = Vec::with_capacity(DROPPED_NOTICE.len() + body.len());
        batch.extend_from_slice(DROPPED_NOTICE);
        batch.extend_from_slice(&body);
        Some(batch)
    }

    fn resync(&self, cut: usize) -> usize {
        let limit = self.bytes.len().min(cut.saturating_add(RESYNC_WINDOW));
        if cut < limit {
            if let Some(pos) = self.bytes[cut..limit].iter().position(|&b| b == 0x1B) {
                return cut + pos;
            }
        }
        cut.min(self.bytes.len())
    }
}
