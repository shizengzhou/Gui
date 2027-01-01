//! OSC 7501 program-status records (`Gui.Core/Terminal/ProgramStatus.cs`).

use std::collections::HashMap;

pub const STATE_IDLE: i32 = 0;
pub const STATE_WORKING: i32 = 1;
pub const STATE_DONE: i32 = 2;
pub const STATE_BLOCKED: i32 = 3;
pub const STATE_ERROR: i32 = 4;

pub const KIND_NONE: i32 = 0;
pub const KIND_PERMISSION: i32 = 1;
pub const KIND_QUESTION: i32 = 2;
pub const KIND_AUTH: i32 = 3;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ProgramStatusInfo {
    pub state: i32,
    pub kind: i32,
    pub progress: i32,
    pub id: String,
    pub app: String,
    pub title: String,
    pub message: String,
}

impl ProgramStatusInfo {
    pub fn new(
        state: i32,
        kind: i32,
        progress: i32,
        id: impl Into<String>,
        app: impl Into<String>,
        title: impl Into<String>,
        message: impl Into<String>,
    ) -> Self {
        Self {
            state,
            kind,
            progress,
            id: id.into(),
            app: app.into(),
            title: title.into(),
            message: message.into(),
        }
    }
}

#[derive(Debug, Clone)]
struct Record {
    info: ProgramStatusInfo,
    sequence: i64,
}

pub struct ProgramStatusTracker {
    records: HashMap<String, Record>,
    sequence: i64,
}

impl Default for ProgramStatusTracker {
    fn default() -> Self {
        Self::new()
    }
}

impl ProgramStatusTracker {
    const MAX_RECORDS: usize = 64;

    pub fn new() -> Self {
        Self {
            records: HashMap::new(),
            sequence: 0,
        }
    }

    pub fn count(&self) -> usize {
        self.records.len()
    }

    fn rank(state: i32) -> i32 {
        match state {
            STATE_BLOCKED => 4,
            STATE_ERROR => 3,
            STATE_WORKING => 2,
            STATE_DONE => 1,
            _ => 0,
        }
    }

    pub fn current(&self) -> Option<ProgramStatusInfo> {
        let mut best: Option<&Record> = None;
        let mut best_rank = -1;
        let mut best_sequence = -1i64;
        for record in self.records.values() {
            let rank = Self::rank(record.info.state);
            if rank < best_rank {
                continue;
            }
            if rank == best_rank && record.sequence < best_sequence {
                continue;
            }
            best = Some(record);
            best_rank = rank;
            best_sequence = record.sequence;
        }
        best.map(|record| record.info.clone())
    }

    pub fn visible_current(&self) -> Option<ProgramStatusInfo> {
        let mut best: Option<&Record> = None;
        let mut best_rank = -1;
        let mut best_sequence = -1i64;
        for record in self.records.values() {
            if record.info.state == STATE_IDLE {
                continue;
            }
            if record.info.state == STATE_BLOCKED && record.info.kind == KIND_NONE {
                continue;
            }
            let rank = Self::rank(record.info.state);
            if rank < best_rank {
                continue;
            }
            if rank == best_rank && record.sequence < best_sequence {
                continue;
            }
            best = Some(record);
            best_rank = rank;
            best_sequence = record.sequence;
        }
        best.map(|record| record.info.clone())
    }

    pub fn apply(&mut self, raw: ProgramStatusInfo) -> bool {
        let before = self.current();
        let mut info = raw;
        let app = clean(&info.app);
        info.app = if app.is_empty() {
            self.inherited_app(&info.id)
        } else {
            app
        };
        info.title = clean(&info.title);
        info.message = clean(&info.message);

        let previous = self.records.get(&info.id).map(|record| record.info.clone());
        self.sequence += 1;
        let sequence = self.sequence;
        self.records.insert(
            info.id.clone(),
            Record {
                info: info.clone(),
                sequence,
            },
        );
        self.trim();

        let _attention =
            (info.state == STATE_BLOCKED || info.state == STATE_DONE || info.state == STATE_ERROR)
                && previous.as_ref() != Some(&info);
        let _ = _attention;

        before != self.current()
    }

    pub fn clear(&mut self, id: &str) -> bool {
        let before = self.current();
        if id.is_empty() {
            self.records.clear();
        } else {
            self.records.remove(id);
            let slash_prefix = format!("{id}/");
            let dot_prefix = format!("{id}.");
            let doomed: Vec<String> = self
                .records
                .keys()
                .filter(|key| key.starts_with(&slash_prefix) || key.starts_with(&dot_prefix))
                .cloned()
                .collect();
            for key in doomed {
                self.records.remove(&key);
            }
        }
        before != self.current()
    }

    pub fn clear_busy(&mut self) -> bool {
        self.remove_where(|record| {
            record.info.state == STATE_WORKING || record.info.state == STATE_BLOCKED
        })
    }

    pub fn acknowledge(&mut self) -> bool {
        self.remove_where(|record| {
            record.info.state == STATE_DONE || record.info.state == STATE_ERROR
        })
    }

    pub fn reset(&mut self) -> bool {
        if self.records.is_empty() {
            return false;
        }
        self.records.clear();
        true
    }

    fn remove_where(&mut self, remove: impl Fn(&Record) -> bool) -> bool {
        let before = self.current();
        let doomed: Vec<String> = self
            .records
            .iter()
            .filter(|(_, record)| remove(record))
            .map(|(key, _)| key.clone())
            .collect();
        if doomed.is_empty() {
            return false;
        }
        for key in doomed {
            self.records.remove(&key);
        }
        before != self.current()
    }

    fn inherited_app(&self, id: &str) -> String {
        let mut split = id.rfind(['/', '.']);
        while let Some(index) = split {
            if index == 0 {
                break;
            }
            if let Some(parent) = self.records.get(&id[..index]) {
                if !parent.info.app.is_empty() {
                    return parent.info.app.clone();
                }
            }
            let before = &id[..index];
            split = before.rfind(['/', '.']);
        }
        self.records
            .get("")
            .map(|root| root.info.app.clone())
            .unwrap_or_default()
    }

    fn trim(&mut self) {
        while self.records.len() > Self::MAX_RECORDS {
            let oldest = self
                .records
                .iter()
                .min_by_key(|(_, record)| record.sequence)
                .map(|(key, _)| key.clone());
            let Some(oldest) = oldest else { return };
            self.records.remove(&oldest);
        }
    }
}

fn is_format_char(c: char) -> bool {
    matches!(
        c,
        '\u{00AD}'
            | '\u{061C}'
            | '\u{180E}'
            | '\u{200B}'..='\u{200F}'
            | '\u{202A}'..='\u{202E}'
            | '\u{2060}'..='\u{2064}'
            | '\u{2066}'..='\u{206F}'
            | '\u{FEFF}'
            | '\u{FFF9}'..='\u{FFFB}'
    )
}

fn clean(text: &str) -> String {
    if text.is_empty() {
        return String::new();
    }
    text.chars()
        .filter(|ch| !ch.is_control() && !is_format_char(*ch))
        .collect::<String>()
        .trim()
        .to_string()
}
