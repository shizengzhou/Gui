// Local color externs and bindings.rs use ABI-equivalent opaque pointers.
#![allow(clashing_extern_declarations)]

pub mod clipboard;
pub mod color;
pub mod color_report;
pub mod config_syntax;
pub mod font_feature_tag;
pub mod key_remap;
pub mod kitty_image_fit;
pub mod launch_arguments;
pub mod link_path;
pub mod modifier_keys;
pub mod palette_search;
pub mod pending_output;
pub mod restore_text;
pub mod shell_plan;
pub mod theme;

#[cfg(feature = "vt")]
pub mod sys;
#[cfg(feature = "vt")]
pub mod vt;

pub mod keys;
pub mod mac;
pub mod pty;
pub mod text_theme;
