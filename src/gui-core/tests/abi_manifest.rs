#![cfg(feature = "vt")]
//! ABI and constant oracle tests for `gui_core::terminal::vt::bindings` against libghostty-vt 1.0.2.
//!
//! Expectations come from `ghostty_type_json()` exported by the linked library itself
//! (never from constants defined in `bindings.rs`), plus behavioral checks run against
//! the real terminal/encoder functions.

use std::collections::{HashMap, HashSet};
use std::ffi::{c_int, c_void, CStr};
use std::mem::{align_of, offset_of, size_of};
use std::ptr;
use std::slice;
use std::sync::atomic::{AtomicI32, AtomicUsize, Ordering};

use gui_core::terminal::vt::bindings::*;
use serde_json::Value;

fn load_manifest() -> Value {
    unsafe {
        let ptr = ghostty_type_json();
        assert!(!ptr.is_null(), "ghostty_type_json() returned NULL");
        let text = CStr::from_ptr(ptr)
            .to_str()
            .expect("ghostty_type_json() is not valid UTF-8");
        serde_json::from_str(text).expect("ghostty_type_json() is not valid JSON")
    }
}

fn types_of(manifest: &Value) -> &serde_json::Map<String, Value> {
    manifest
        .get("types")
        .and_then(Value::as_object)
        .expect("manifest missing object `types`")
}

fn primitive_size(name: &str) -> usize {
    match name {
        "u8" | "i8" | "bool" => 1,
        "u16" | "i16" => 2,
        "u32" | "i32" | "f32" => 4,
        "u64" | "i64" | "f64" => 8,
        "pointer" => size_of::<*mut c_void>(),
        other => panic!("unknown ABI primitive '{other}'"),
    }
}

fn desc_size(desc: &Value, types: &serde_json::Map<String, Value>) -> usize {
    match desc {
        Value::String(s) => {
            if types.get(s.as_str()).is_some() {
                types[s.as_str()]["size"]
                    .as_u64()
                    .expect("type size must be integer") as usize
            } else {
                primitive_size(s)
            }
        }
        Value::Object(map) => {
            if let Some(count) = map.get("count").and_then(Value::as_u64) {
                desc_size(&map["elem"], types) * count as usize
            } else if let Some(size) = map.get("size").and_then(Value::as_u64) {
                size as usize
            } else {
                desc_size(&map["type"], types)
            }
        }
        other => panic!("unrecognized elem descriptor {other}"),
    }
}

/// Resolves a dotted/indexed path (e.g. `value.coordinate.x`, `bits[0]`, `value.rgb`)
/// into `(absolute_byte_offset, byte_width)` using only the manifest.
fn resolve_path(
    types: &serde_json::Map<String, Value>,
    root_type: &str,
    path: &str,
) -> (usize, usize) {
    let mut current = types
        .get(root_type)
        .unwrap_or_else(|| panic!("manifest has no type '{root_type}'"));
    let mut offset = 0usize;
    let parts: Vec<&str> = path.split('.').collect();

    for (i, raw_part) in parts.iter().enumerate() {
        let (mut field_name, mut index) = (*raw_part, None);
        if let Some(bracket) = raw_part.find('[') {
            assert!(
                raw_part.ends_with(']'),
                "malformed index in '{path}' at '{raw_part}'"
            );
            field_name = &raw_part[..bracket];
            index = Some(
                raw_part[bracket + 1..raw_part.len() - 1]
                    .parse::<usize>()
                    .unwrap_or_else(|_| panic!("bad array index in '{path}'")),
            );
        }

        let fields = current
            .get("fields")
            .and_then(Value::as_object)
            .unwrap_or_else(|| panic!("type '{root_type}' has no fields while resolving '{path}'"));
        let field = fields.get(field_name).unwrap_or_else(|| {
            panic!("ABI field '{field_name}' missing while resolving '{root_type}:{path}'")
        });

        offset += field["offset"].as_u64().expect("field offset integer") as usize;
        let size = field["size"].as_u64().expect("field size integer") as usize;

        if let Some(idx) = index {
            assert_eq!(
                field["type"].as_str(),
                Some("array"),
                "'{part}' in '{path}' indexed but not an array",
                part = field_name
            );
            let elem_size = desc_size(&field["elem"], types);
            let count = field["count"].as_u64().unwrap_or(u64::MAX) as usize;
            assert!(
                idx < count,
                "index {idx} out of bounds in '{path}' (count {count})"
            );
            return (offset + idx * elem_size, elem_size);
        }

        if i == parts.len() - 1 {
            return (offset, size);
        }

        let next_name = field["type"]
            .as_str()
            .expect("intermediate field must have named type");
        current = types
            .get(next_name)
            .unwrap_or_else(|| panic!("ABI type '{next_name}' missing while resolving '{path}'"));
    }

    panic!("empty ABI path for '{root_type}'");
}

#[test]
fn abi_header_and_version_match_1_0_2() {
    let manifest = load_manifest();
    let abi = manifest.get("abi").expect("manifest missing `abi`");

    assert_eq!(
        abi["pointer_size"].as_u64().unwrap() as usize,
        size_of::<*mut c_void>()
    );
    assert_eq!(
        abi["usize_size"].as_u64().unwrap() as usize,
        size_of::<usize>()
    );
    assert_eq!(
        size_of::<c_int>(),
        4,
        "C enums use 4-byte int underlying type"
    );
    assert_eq!(
        abi["target"].as_str().unwrap(),
        std::env::consts::ARCH,
        "manifest target architecture must match test process architecture"
    );
    assert_eq!(
        abi["os"].as_str().unwrap(),
        std::env::consts::OS,
        "manifest target OS must match test process OS"
    );

    let lib_version = manifest["library_version"]
        .as_str()
        .expect("library_version string");
    assert!(
        lib_version == "1.0.2" || lib_version.starts_with("1.0.2-"),
        "expected libghostty-vt 1.0.2 manifest, got {lib_version}"
    );

    unsafe {
        let ver_ptr = ghostty_version();
        assert!(!ver_ptr.is_null(), "ghostty_version() returned NULL");
        let ver = CStr::from_ptr(ver_ptr).to_str().expect("UTF-8 version");
        assert!(
            ver == "1.0.2" || ver.starts_with("1.0.2-"),
            "ghostty_version() = {ver}, expected 1.0.2"
        );

        // Cross-check numeric version components through ghostty_build_info.
        let mut major: u64 = 0;
        let mut minor: u64 = 0;
        let mut patch: u64 = 0;
        assert_eq!(
            ghostty_build_info(
                GHOSTTY_BUILD_INFO_VERSION_MAJOR,
                (&mut major as *mut u64).cast::<c_void>()
            ),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            ghostty_build_info(
                GHOSTTY_BUILD_INFO_VERSION_MINOR,
                (&mut minor as *mut u64).cast::<c_void>()
            ),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            ghostty_build_info(
                GHOSTTY_BUILD_INFO_VERSION_PATCH,
                (&mut patch as *mut u64).cast::<c_void>()
            ),
            GHOSTTY_SUCCESS
        );
        assert_eq!((major, minor, patch), (1, 0, 2));

        // Short alias sanity (checked against manifest values in constants_oracle).
        assert_eq!(SUCCESS, GHOSTTY_SUCCESS);
        assert_eq!(OUT_OF_SPACE, GHOSTTY_OUT_OF_SPACE);
        assert_eq!(NO_VALUE, GHOSTTY_NO_VALUE);
        assert_eq!(SYS_OPT_DECODE_PNG, GHOSTTY_SYS_OPT_DECODE_PNG);
        assert_eq!(BUILD_INFO_KITTY_GRAPHICS, GHOSTTY_BUILD_INFO_KITTY_GRAPHICS);
    }
}

#[test]
fn struct_layouts_match_manifest() {
    let manifest = load_manifest();
    let types = types_of(&manifest);

    let entries = layout_entries();
    assert_eq!(entries.len(), LAYOUT_CHECKS.len());
    assert!(
        entries.len() >= 90,
        "expected broad struct/union/opaque/alias coverage, got {} entries",
        entries.len()
    );

    // Every struct and union in the manifest must be bound and checked (never skipped).
    let covered_types: HashSet<&str> = entries.iter().map(|e| e.manifest_name).collect();
    for (name, ty) in types {
        let kind = ty["kind"].as_str().unwrap_or_default();
        if kind == "struct" || kind == "union" {
            assert!(
                covered_types.contains(name.as_str()),
                "manifest {kind} '{name}' is not covered by LAYOUT_CHECKS"
            );
        }
    }

    let mut checked_fields = 0usize;
    for entry in &entries {
        let ty = types.get(entry.manifest_name).unwrap_or_else(|| {
            panic!(
                "manifest missing type '{}' from LAYOUT_CHECKS",
                entry.manifest_name
            )
        });

        let manifest_size = ty["size"].as_u64().expect("type size") as usize;
        let manifest_align = ty["align"].as_u64().expect("type align") as usize;
        assert_eq!(
            entry.size, manifest_size,
            "{}: Rust size {} != manifest size {}",
            entry.manifest_name, entry.size, manifest_size
        );
        assert_eq!(
            entry.align, manifest_align,
            "{}: Rust align {} != manifest align {}",
            entry.manifest_name, entry.align, manifest_align
        );

        let kind = ty["kind"].as_str().unwrap_or_default();
        let mut covered_roots = HashSet::new();
        for f in &entry.fields {
            let (abi_offset, abi_width) = resolve_path(types, entry.manifest_name, f.path);
            assert_eq!(
                f.offset, abi_offset,
                "{}.{}: Rust offset {} != manifest offset {}",
                entry.manifest_name, f.path, f.offset, abi_offset
            );
            assert_eq!(
                f.size, abi_width,
                "{}.{}: Rust width {} != manifest width {}",
                entry.manifest_name, f.path, f.size, abi_width
            );
            let root = f.path.split('.').next().unwrap().split('[').next().unwrap();
            covered_roots.insert(root);
            checked_fields += 1;
        }

        if kind == "struct" || kind == "union" {
            let fields = ty["fields"].as_object().expect("fields object");
            for field_name in fields.keys() {
                assert!(
                    covered_roots.contains(field_name.as_str()),
                    "{}: manifest field '{field_name}' not accounted for in layout checks",
                    entry.manifest_name
                );
            }
        }
    }

    assert!(
        checked_fields > 300,
        "expected hundreds of field offsets verified, got {checked_fields}"
    );
}

#[test]
fn enum_type_aliases_have_manifest_width() {
    let manifest = load_manifest();
    let types = types_of(&manifest);
    let enum_count = types.values().filter(|t| t["kind"] == "enum").count();
    assert_eq!(enum_count, 87);
    // All manifest enums have underlying i32 / size 4; our enum type aliases are c_int.
    for (name, ty) in types {
        if ty["kind"] == "enum" {
            assert_eq!(
                ty["size"].as_u64().unwrap() as usize,
                size_of::<c_int>(),
                "{name}"
            );
            assert_eq!(
                ty["align"].as_u64().unwrap() as usize,
                align_of::<c_int>(),
                "{name}"
            );
        }
    }

    // Spot-check scalar/packed aliases against manifest widths.
    assert_eq!(
        size_of::<GhosttyCell>(),
        types["GhosttyCell"]["size"].as_u64().unwrap() as usize
    );
    assert_eq!(
        size_of::<GhosttyStyleFlags>(),
        types["GhosttyStyleFlags"]["size"].as_u64().unwrap() as usize
    );
    assert_eq!(
        size_of::<GhosttyMods>(),
        types["GhosttyMods"]["size"].as_u64().unwrap() as usize
    );
    assert_eq!(
        size_of::<GhosttyMode>(),
        types["GhosttyMode"]["size"].as_u64().unwrap() as usize
    );

    // Sized structs get their leading `size` word populated by init_sized / ghostty_sized_init.
    let cursor: GhosttyRenderStateCursor = init_sized();
    assert_eq!(cursor.size, size_of::<GhosttyRenderStateCursor>() as u64);
    let enc_size: GhosttyMouseEncoderSize = init_sized();
    assert_eq!(enc_size.size, size_of::<GhosttyMouseEncoderSize>() as u64);
}

#[test]
fn constants_match_manifest_enums() {
    let manifest = load_manifest();
    let types = types_of(&manifest);

    // Build oracle map from manifest enum values: full C name (prefix + key) -> value.
    let mut oracle: HashMap<String, i64> = HashMap::new();
    for ty in types.values() {
        if ty["kind"] != "enum" {
            continue;
        }
        let prefix = ty["prefix"].as_str().expect("enum prefix string");
        let values = ty["values"].as_object().expect("enum values object");
        for (key, val) in values {
            let full = format!("{prefix}{key}");
            let v = val.as_i64().expect("enum value i64");
            assert!(oracle.insert(full.clone(), v).is_none(), "duplicate {full}");
        }
    }
    assert!(
        oracle.len() >= 800,
        "unexpectedly small manifest enum set: {}",
        oracle.len()
    );

    let checks = constant_checks();
    assert_eq!(
        checks.len(),
        oracle.len(),
        "constant_checks() must cover every manifest enum value exactly once"
    );

    let mut seen: HashMap<&str, i64> = HashMap::with_capacity(checks.len());
    for (name, value) in &checks {
        assert!(
            seen.insert(name, *value).is_none(),
            "duplicate entry in constant_checks(): {name}"
        );
        let expected = oracle.get(*name).unwrap_or_else(|| {
            panic!("constant '{name}' from constant_checks() is not a manifest enum constant")
        });
        assert_eq!(
            value, expected,
            "constant '{name}': Rust value {value} != manifest value {expected}"
        );
    }

    // Completeness: nothing in the manifest enum values may be omitted.
    for (name, expected) in &oracle {
        assert_eq!(
            seen.get(name.as_str()).copied(),
            Some(*expected),
            "manifest constant '{name}' ({expected}) missing from constant_checks()"
        );
    }

    // Header macro constants: verify relationships and exact macro identities where
    // the manifest also exposes an enum value for the same concept.
    assert_eq!(GHOSTTY_KITTY_KEY_ALL, 31); // OR of the five 1<<0..1<<4 protocol flags
    assert_eq!(
        GHOSTTY_KITTY_KEY_ALL,
        GHOSTTY_KITTY_KEY_DISAMBIGUATE
            | GHOSTTY_KITTY_KEY_REPORT_EVENTS
            | GHOSTTY_KITTY_KEY_REPORT_ALTERNATES
            | GHOSTTY_KITTY_KEY_REPORT_ALL
            | GHOSTTY_KITTY_KEY_REPORT_ASSOCIATED
    );
    assert_eq!(
        GHOSTTY_FORMATTER_EXTRAS_DEFAULT,
        GHOSTTY_FORMATTER_EXTRA_PALETTE
            | GHOSTTY_FORMATTER_EXTRA_STYLE
            | GHOSTTY_FORMATTER_EXTRA_HYPERLINK
    );
    assert_eq!(MODS_SHIFT, GHOSTTY_MODS_SHIFT);
    assert_eq!(KEY_MODS_CTRL, GHOSTTY_MODS_CTRL);
    assert_eq!(STYLE_FLAG_BOLD, GHOSTTY_STYLE_FLAG_BOLD);
    assert_eq!(FMT_OPT_SELECTION, GHOSTTY_FORMATTER_OPT_SELECTION);
    assert_eq!(
        OPT_MACOS_OPTION_AS_ALT,
        GHOSTTY_KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT
    );
}

fn string_slice(s: &GhosttyString) -> &[u8] {
    if s.len == 0 {
        return &[];
    }
    assert!(!s.ptr.is_null(), "GhosttyString has len > 0 but NULL ptr");
    unsafe { slice::from_raw_parts(s.ptr, s.len as usize) }
}

fn viewport_point(x: u16, y: u32) -> GhosttyPoint {
    GhosttyPoint {
        tag: POINT_VIEWPORT,
        value: GhosttyPointValue {
            coordinate: GhosttyPointCoordinate { x, y },
        },
    }
}

#[test]
fn terminal_render_selection_and_hyperlink_behavior() {
    unsafe {
        let mut term: GhosttyTerminal = ptr::null_mut();
        assert_eq!(
            ghostty_terminal_new(ptr::null(), &mut term, 80, 24),
            GHOSTTY_SUCCESS
        );
        assert!(!term.is_null());

        // Also pass term by value + point by value to exercise struct-by-value ABI.
        let payload = b"\x1b[38;2;10;20;30mHello\x1b[0m world\r\n\x1b]8;;https://example.com/link\x07link\x1b]8;;\x07\x1b]0;GuiRustTitle\x07";
        ghostty_terminal_vt_write(term, payload.as_ptr(), payload.len());

        let mut title = GhosttyString::default();
        assert_eq!(
            ghostty_terminal_get(term, TDATA_TITLE, (&mut title as *mut GhosttyString).cast()),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            std::str::from_utf8(string_slice(&title)).unwrap(),
            "GuiRustTitle",
            "TDATA_TITLE must report OSC 0 title"
        );

        let mut cols: u16 = 0;
        let mut rows: u16 = 0;
        assert_eq!(
            ghostty_terminal_get(term, TDATA_COLS, (&mut cols as *mut u16).cast()),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            ghostty_terminal_get(term, TDATA_ROWS, (&mut rows as *mut u16).cast()),
            GHOSTTY_SUCCESS
        );
        assert_eq!((cols, rows), (80, 24));

        // Render state -> row iterator -> row cells -> truecolor fg + style flags.
        let mut rs: GhosttyRenderState = ptr::null_mut();
        let mut it: GhosttyRenderStateRowIterator = ptr::null_mut();
        let mut cells: GhosttyRenderStateRowCells = ptr::null_mut();
        assert_eq!(
            ghostty_render_state_new(ptr::null(), &mut rs),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            ghostty_render_state_row_iterator_new(ptr::null(), &mut it),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            ghostty_render_state_row_cells_new(ptr::null(), &mut cells),
            GHOSTTY_SUCCESS
        );
        assert_eq!(ghostty_render_state_update(rs, term), GHOSTTY_SUCCESS);
        assert_eq!(
            ghostty_render_state_get(
                rs,
                RS_ROW_ITERATOR,
                (&mut it as *mut GhosttyRenderStateRowIterator).cast()
            ),
            GHOSTTY_SUCCESS
        );

        let mut found_fg = false;
        while ghostty_render_state_row_iterator_next(it) {
            let mut vp_y: i32 = -1;
            assert_eq!(
                ghostty_render_state_row_get(it, ROW_VIEWPORT_Y, (&mut vp_y as *mut i32).cast()),
                GHOSTTY_SUCCESS
            );
            if vp_y != 0 {
                continue;
            }
            assert_eq!(
                ghostty_render_state_row_get(
                    it,
                    ROW_DATA_CELLS,
                    (&mut cells as *mut GhosttyRenderStateRowCells).cast()
                ),
                GHOSTTY_SUCCESS
            );
            assert!(ghostty_render_state_row_cells_next(cells));
            let mut fg = GhosttyColorRgb::default();
            assert_eq!(
                ghostty_render_state_row_cells_get(
                    cells,
                    CELL_FG_COLOR,
                    (&mut fg as *mut GhosttyColorRgb).cast()
                ),
                GHOSTTY_SUCCESS
            );
            if fg.r == 10 && fg.g == 20 && fg.b == 30 {
                found_fg = true;
            }
        }
        assert!(found_fg, "render state cell (0,0) must carry RGB 10,20,30");
        // Cursor moved past existing text; check via selection + formatter copy instead,
        // which also exercises GhosttySelection/GridRef structs end-to-end.
        let mut sel = GhosttySelection::default();
        assert_eq!(ghostty_terminal_select_all(term, &mut sel), GHOSTTY_SUCCESS);
        assert_eq!(
            ghostty_terminal_set(
                term,
                OPT_SELECTION,
                (&sel as *const GhosttySelection).cast()
            ),
            GHOSTTY_SUCCESS
        );
        let mut stored = GhosttySelection::default();
        assert_eq!(
            ghostty_terminal_get(
                term,
                TDATA_SELECTION,
                (&mut stored as *mut GhosttySelection).cast()
            ),
            GHOSTTY_SUCCESS
        );

        let mut fmt: GhosttyFormatter = ptr::null_mut();
        assert_eq!(
            ghostty_formatter_terminal_new(ptr::null(), &mut fmt, term),
            GHOSTTY_SUCCESS
        );
        let emit: c_int = FORMAT_PLAIN;
        assert_eq!(
            ghostty_formatter_set(fmt, FMT_OPT_EMIT, (&emit as *const c_int).cast()),
            GHOSTTY_SUCCESS
        );
        let unwrap: bool = true;
        assert_eq!(
            ghostty_formatter_set(fmt, FMT_OPT_UNWRAP, (&unwrap as *const bool).cast()),
            GHOSTTY_SUCCESS
        );
        // Explicit selection-only option with a selection struct pointer (C# CopySelection path).
        assert_eq!(
            ghostty_formatter_set(
                fmt,
                FMT_OPT_SELECTION,
                (&stored as *const GhosttySelection).cast()
            ),
            GHOSTTY_SUCCESS
        );
        let mut needed: usize = 0;
        let r1 = ghostty_formatter_format_buf(fmt, ptr::null_mut(), 0, &mut needed);
        assert_eq!(r1, GHOSTTY_OUT_OF_SPACE);
        assert!(needed > 0);
        let mut buf = vec![0u8; needed];
        let mut written: usize = 0;
        assert_eq!(
            ghostty_formatter_format_buf(fmt, buf.as_mut_ptr(), buf.len(), &mut written),
            GHOSTTY_SUCCESS
        );
        let text = std::str::from_utf8(&buf[..written]).expect("UTF-8 formatted text");
        assert!(
            text.contains("Hello world"),
            "formatted selection text: {text:?}"
        );
        let mut alloc_ptr: *mut u8 = ptr::null_mut();
        let mut alloc_len: usize = 0;
        assert_eq!(
            ghostty_formatter_format_alloc(fmt, ptr::null(), &mut alloc_ptr, &mut alloc_len),
            GHOSTTY_SUCCESS
        );
        assert_eq!(alloc_len, written);
        ghostty_free(ptr::null(), alloc_ptr, alloc_len);
        ghostty_formatter_free(fmt);

        // Search API: needle via GhosttyString, blocking run, total matches.
        let mut search: GhosttySearch = ptr::null_mut();
        assert_eq!(
            ghostty_search_new(ptr::null(), &mut search, term),
            GHOSTTY_SUCCESS
        );
        let needle_bytes = b"Hello";
        let needle = GhosttyString {
            ptr: needle_bytes.as_ptr(),
            len: needle_bytes.len() as u64,
        };
        assert_eq!(
            ghostty_search_set(
                search,
                SEARCH_OPT_NEEDLE,
                (&needle as *const GhosttyString).cast()
            ),
            GHOSTTY_SUCCESS
        );
        assert_eq!(ghostty_search_run(search), GHOSTTY_SUCCESS);
        let mut total: u64 = 0;
        assert_eq!(
            ghostty_search_get(
                search,
                SEARCH_DATA_TOTAL_MATCHES,
                (&mut total as *mut u64).cast()
            ),
            GHOSTTY_SUCCESS
        );
        assert!(total >= 1, "search for Hello must find at least one match");
        ghostty_search_free(search);

        // Hyperlink via grid_ref (GhosttyPoint by value, GhosttyGridRef out).
        let pt = viewport_point(0, 1);
        let mut gref = GhosttyGridRef::default();
        assert_eq!(
            ghostty_terminal_grid_ref(term, pt, &mut gref),
            GHOSTTY_SUCCESS
        );
        assert_ne!(gref.node, ptr::null_mut());
        let mut uri_len: usize = 0;
        assert_eq!(
            ghostty_grid_ref_hyperlink_uri(&gref, ptr::null_mut(), 0, &mut uri_len),
            GHOSTTY_OUT_OF_SPACE
        );
        let mut uri_buf = vec![0u8; uri_len];
        let mut uri_written: usize = 0;
        assert_eq!(
            ghostty_grid_ref_hyperlink_uri(
                &gref,
                uri_buf.as_mut_ptr(),
                uri_buf.len(),
                &mut uri_written
            ),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            std::str::from_utf8(&uri_buf[..uri_written]).unwrap(),
            "https://example.com/link"
        );
        assert_eq!(
            size_of::<GhosttyGridRef>(),
            offset_of!(GhosttySelection, end)
        );

        // Explicit bold style + raw cell codepoint check (GhosttyCell packed u64 alias).
        ghostty_terminal_reset(term);
        let bold_seq = b"\x1b[1;4mB\x1b[0m";
        ghostty_terminal_vt_write(term, bold_seq.as_ptr(), bold_seq.len());
        assert_eq!(ghostty_render_state_update(rs, term), GHOSTTY_SUCCESS);
        assert_eq!(
            ghostty_render_state_get(
                rs,
                RS_ROW_ITERATOR,
                (&mut it as *mut GhosttyRenderStateRowIterator).cast()
            ),
            GHOSTTY_SUCCESS
        );
        assert!(ghostty_render_state_row_iterator_next(it));
        assert_eq!(
            ghostty_render_state_row_get(
                it,
                ROW_DATA_CELLS,
                (&mut cells as *mut GhosttyRenderStateRowCells).cast()
            ),
            GHOSTTY_SUCCESS
        );
        assert!(ghostty_render_state_row_cells_next(cells));
        let mut style = GhosttyStyle::default();
        assert_eq!(
            ghostty_render_state_row_cells_get(
                cells,
                CELL_STYLE,
                (&mut style as *mut GhosttyStyle).cast()
            ),
            GHOSTTY_SUCCESS
        );
        assert_ne!(
            style.flags & GHOSTTY_STYLE_FLAG_BOLD,
            0,
            "bold style flag expected"
        );
        assert_eq!(
            ghostty_style_underline(style.flags),
            GHOSTTY_SGR_UNDERLINE_SINGLE
        );
        let mut raw_cell: GhosttyCell = 0;
        assert_eq!(
            ghostty_render_state_row_cells_get(
                cells,
                CELL_RAW,
                (&mut raw_cell as *mut GhosttyCell).cast()
            ),
            GHOSTTY_SUCCESS
        );
        let mut cp: u32 = 0;
        assert_eq!(
            ghostty_cell_get(raw_cell, CD_CODEPOINT, (&mut cp as *mut u32).cast()),
            GHOSTTY_SUCCESS
        );
        assert_eq!(cp, b'B' as u32);

        ghostty_render_state_row_cells_free(cells);
        ghostty_render_state_row_iterator_free(it);
        ghostty_render_state_free(rs);
        ghostty_terminal_free(term);
    }
}

#[test]
fn key_paste_semantic_prompt_and_snapshot_signatures() {
    unsafe {
        let mut term: GhosttyTerminal = ptr::null_mut();
        assert_eq!(
            ghostty_terminal_new(ptr::null(), &mut term, 40, 10),
            GHOSTTY_SUCCESS
        );

        // Semantic prompt callback: OPT_SEMANTIC_PROMPT + exact GhosttyTerminalSemanticPrompt struct.
        static PROMPT_CALLS: AtomicUsize = AtomicUsize::new(0);
        static LAST_PROMPT_KIND: AtomicI32 = AtomicI32::new(0);
        unsafe extern "C" fn on_prompt(
            _term: GhosttyTerminal,
            _userdata: *mut c_void,
            prompt: *const GhosttyTerminalSemanticPrompt,
        ) {
            if !prompt.is_null() {
                LAST_PROMPT_KIND.store((*prompt).kind, Ordering::SeqCst);
                PROMPT_CALLS.fetch_add(1, Ordering::SeqCst);
            }
        }
        PROMPT_CALLS.store(0, Ordering::SeqCst);
        let cb_ptr: *const c_void = (on_prompt as *const ()).cast();
        assert_eq!(
            ghostty_terminal_set(term, OPT_SEMANTIC_PROMPT, cb_ptr),
            GHOSTTY_SUCCESS
        );
        let osc133 = b"\x1b]133;A\x1b\\";
        ghostty_terminal_vt_write(term, osc133.as_ptr(), osc133.len());
        assert!(
            PROMPT_CALLS.load(Ordering::SeqCst) >= 1,
            "OSC 133;A must fire semantic prompt callback"
        );
        assert_eq!(
            LAST_PROMPT_KIND.load(Ordering::SeqCst),
            GHOSTTY_SEMANTIC_PROMPT_PROMPT_START
        );

        // Size callback: OPT_SIZE -> GhosttyTerminalSizeFn returning bool and filling GhosttySizeReportSize.
        static SIZE_CALLS: AtomicUsize = AtomicUsize::new(0);
        unsafe extern "C" fn on_size(
            _term: GhosttyTerminal,
            _userdata: *mut c_void,
            out_size: *mut GhosttySizeReportSize,
        ) -> bool {
            if out_size.is_null() {
                return false;
            }
            (*out_size).rows = 24;
            (*out_size).columns = 80;
            (*out_size).cell_width = 8;
            (*out_size).cell_height = 16;
            SIZE_CALLS.fetch_add(1, Ordering::SeqCst);
            true
        }
        SIZE_CALLS.store(0, Ordering::SeqCst);
        assert_eq!(
            ghostty_terminal_set(term, OPT_SIZE, (on_size as *const ()).cast()),
            GHOSTTY_SUCCESS
        );
        let csi_18t = b"\x1b[18t";
        ghostty_terminal_vt_write(term, csi_18t.as_ptr(), csi_18t.len());
        assert!(
            SIZE_CALLS.load(Ordering::SeqCst) >= 1,
            "CSI 18 t must invoke OPT_SIZE callback"
        );

        // Key encoder + key event setters (all return GhosttyResult in 1.0.2).
        let mut enc: GhosttyKeyEncoder = ptr::null_mut();
        let mut ev: GhosttyKeyEvent = ptr::null_mut();
        assert_eq!(
            ghostty_key_encoder_new(ptr::null(), &mut enc),
            GHOSTTY_SUCCESS
        );
        assert_eq!(ghostty_key_event_new(ptr::null(), &mut ev), GHOSTTY_SUCCESS);
        assert_eq!(
            ghostty_key_encoder_set_from_terminal(enc, term),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            ghostty_key_event_set_action(ev, KEY_ACTION_PRESS),
            GHOSTTY_SUCCESS
        );
        assert_eq!(
            ghostty_key_event_set_key(ev, GHOSTTY_KEY_A),
            GHOSTTY_SUCCESS
        );
        assert_eq!(ghostty_key_event_set_mods(ev, MODS_SHIFT), GHOSTTY_SUCCESS);
        assert_eq!(
            ghostty_key_event_set_unshifted_codepoint(ev, b'a' as u32),
            GHOSTTY_SUCCESS
        );
        let utf8 = b"A";
        assert_eq!(
            ghostty_key_event_set_utf8(
                ev,
                GhosttyString {
                    ptr: utf8.as_ptr(),
                    len: utf8.len() as u64
                }
            ),
            GHOSTTY_SUCCESS
        );
        let mut kbuf = [0u8; 64];
        let mut kwritten: usize = 0;
        assert_eq!(
            ghostty_key_encoder_encode(enc, ev, kbuf.as_mut_ptr(), kbuf.len(), &mut kwritten),
            GHOSTTY_SUCCESS
        );
        assert_eq!(&kbuf[..kwritten], b"A", "Shift+A must encode to 'A'");
        ghostty_key_event_free(ev);
        ghostty_key_encoder_free(enc);

        // Paste encoder: data is mutable char* in C, bracketed wrap is exact VT protocol.
        let mut paste_data = b"hi\n".to_vec();
        let mut out_buf = [0u8; 64];
        let mut out_written: usize = 0;
        assert_eq!(
            ghostty_paste_encode(
                paste_data.as_mut_ptr() as *mut std::ffi::c_char,
                paste_data.len(),
                true,
                out_buf.as_mut_ptr(),
                out_buf.len(),
                &mut out_written,
            ),
            GHOSTTY_SUCCESS
        );
        assert_eq!(&out_buf[..out_written], b"\x1b[200~hi\n\x1b[201~");
        assert!(ghostty_paste_is_safe(
            b"plain".as_ptr() as *const std::ffi::c_char,
            5
        ));

        // Snapshot encode_alloc / free + decoder roundtrip.
        ghostty_terminal_vt_write(term, b"snapshot line\r\n".as_ptr(), 15);
        let mut snap_ptr: *mut u8 = ptr::null_mut();
        let mut snap_len: usize = 0;
        assert_eq!(
            ghostty_snapshot_encode_alloc(term, ptr::null(), &mut snap_ptr, &mut snap_len),
            GHOSTTY_SUCCESS
        );
        assert!(!snap_ptr.is_null() && snap_len > 0);
        let mut decoder: GhosttySnapshotDecoder = ptr::null_mut();
        assert_eq!(
            ghostty_snapshot_decoder_new_buf(ptr::null(), &mut decoder, snap_ptr, snap_len),
            GHOSTTY_SUCCESS
        );
        let mut restored: GhosttyTerminal = ptr::null_mut();
        assert_eq!(
            ghostty_snapshot_decoder_decode(decoder, &mut restored),
            GHOSTTY_SUCCESS
        );
        assert!(!restored.is_null());
        ghostty_terminal_free(restored);
        ghostty_snapshot_decoder_free(decoder);
        ghostty_free(ptr::null(), snap_ptr, snap_len);

        ghostty_terminal_free(term);
    }
}
