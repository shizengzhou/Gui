#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct GuiScrollbar {
    pub total: u64,
    pub offset: u64,
    pub len: u64,
}

#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct GuiTheme {
    pub struct_size: u32,
    pub fg: u32,
    pub bg: u32,
    pub cursor: u32,
    pub flags: u32,
    pub selection_bg: u32,
    pub selection_fg: u32,
    pub palette: [u32; 256],
}

impl Default for GuiTheme {
    fn default() -> Self {
        Self {
            struct_size: std::mem::size_of::<GuiTheme>() as u32,
            fg: 0,
            bg: 0,
            cursor: 0,
            flags: 0,
            selection_bg: 0,
            selection_fg: 0,
            palette: [0; 256],
        }
    }
}

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct GuiFrameRow {
    pub viewport_y: i32,
    pub dirty: u32,
    pub flags: u32,
    pub reserved: u32,
    pub row_id: u64,
    pub hash: u64,
}

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct GuiFrameCell {
    pub grapheme_offset: u32,
    pub grapheme_len: u32,
    pub fg_rgb: u32,
    pub bg_rgb: u32,
    pub underline_rgb: u32,
    pub style_flags: u32,
    pub cell_width: u32,
    pub hyperlink_id: u32,
}

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct GuiImagePlacement {
    pub image_id: u64,
    pub generation: u64,
    pub protocol: u32,
    pub layer: u32,
    pub z: u32,
    pub placement_id: u32,
    pub kitty_kind: i32,
    pub viewport_col: i32,
    pub viewport_row: i32,
    pub grid_cols: u32,
    pub grid_rows: u32,
    pub offset_x: u32,
    pub offset_y: u32,
    pub pixel_w: u32,
    pub pixel_h: u32,
    pub source_x: u32,
    pub source_y: u32,
    pub source_w: u32,
    pub source_h: u32,
}

#[derive(Clone, Debug)]
pub struct FrameSnapshot {
    pub cols: u16,
    pub rows: u16,
    pub dirty: u32,
    pub flags: u32,
    pub cursor_x: u16,
    pub cursor_y: u16,
    pub cursor_style: u32,
    pub cursor_flags: u32,
    pub default_bg: u32,
    pub default_fg: u32,
    pub cursor_color: u32,
    pub scrollbar: GuiScrollbar,
    pub revision: u64,
    pub selection_hash: u64,
    pub search_total: u64,
    pub search_selected: u64,
    pub row_items: Vec<GuiFrameRow>,
    pub cell_items: Vec<GuiFrameCell>,
    pub strings: Vec<u8>,
    pub images: Vec<GuiImagePlacement>,
}

#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct GuiEvent {
    pub kind: u32,
    pub flags: u32,
    pub a: i64,
    pub b: i64,
    pub title_offset: u32,
    pub title_len: u32,
    pub body_offset: u32,
    pub body_len: u32,
}

#[derive(Clone, Debug)]
pub struct EventRecord {
    pub kind: u32,
    pub flags: u32,
    pub a: i64,
    pub b: i64,
    pub title: Vec<u8>,
    pub body: Vec<u8>,
}

impl EventRecord {
    pub fn simple(kind: u32, a: i64, b: i64) -> Self {
        Self {
            kind,
            flags: 0,
            a,
            b,
            title: Vec::new(),
            body: Vec::new(),
        }
    }

    pub fn text(kind: u32, flags: u32, a: i64, b: i64, body: Vec<u8>) -> Self {
        Self {
            kind,
            flags,
            a,
            b,
            title: Vec::new(),
            body,
        }
    }
}

#[derive(Debug)]
pub struct GuiEventBatch {
    pub events: Vec<GuiEvent>,
    pub strings: Vec<u8>,
    pub dropped: u64,
}

impl GuiEventBatch {
    pub fn from_records(records: Vec<EventRecord>, dropped: u64) -> Self {
        let mut strings = Vec::new();
        let mut events = Vec::with_capacity(records.len());
        for record in records {
            let title_offset = strings.len() as u32;
            strings.extend_from_slice(&record.title);
            let body_offset = strings.len() as u32;
            strings.extend_from_slice(&record.body);
            events.push(GuiEvent {
                kind: record.kind,
                flags: record.flags,
                a: record.a,
                b: record.b,
                title_offset,
                title_len: record.title.len() as u32,
                body_offset,
                body_len: record.body.len() as u32,
            });
        }
        Self {
            events,
            strings,
            dropped,
        }
    }
}

pub fn pack_rgb(r: u8, g: u8, b: u8) -> u32 {
    ((r as u32) << 16) | ((g as u32) << 8) | b as u32
}

pub fn fnv1a64(bytes: &[u8]) -> u64 {
    let mut hash: u64 = 0xcbf29ce484222325;
    for &byte in bytes {
        hash ^= byte as u64;
        hash = hash.wrapping_mul(0x100000001b3);
    }
    hash
}
