//! Interaction rules (`Gui.Core/Interaction`): selection expansion, cursor
//! overlay, palette/tab/theme-window stepping and the pointer gesture — the
//! pure rules the frontends apply on top of the frame, kept out of the UI so
//! they are unit-testable without a window.
//!
//! `LinkMatcher` is not ported yet: its grammar is one .NET regex with a
//! timeout, and the Rust port needs a regex-engine decision (the `regex`
//! crate has no lookbehind, `fancy-regex` has no match timeout) before the
//! parity-sensitive grammar moves.

pub mod cursor_overlay;
pub mod pointer_gesture;
pub mod selection;
pub mod tabs;
pub mod lists;
