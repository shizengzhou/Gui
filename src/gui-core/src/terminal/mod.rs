//! Terminal surface: VT wrapping, frames, search, selection, snapshots and
//! the frame-adjacent pure helpers (image fitting, link paths, output
//! buffering, restore banners).

pub mod kitty_image_fit;
pub mod link_path;
pub mod pending_output;
pub mod restore_text;

#[cfg(feature = "vt")]
pub mod vt;
