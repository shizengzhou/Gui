//! Session-level contracts: clipboard transforms and host-provided
//! callback plumbing (PNG decoder registration, panic guards).

pub mod clipboard;

#[cfg(feature = "vt")]
pub mod sys;
