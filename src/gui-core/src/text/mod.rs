//! Text shaping support: font feature tags, text rules and theme text
//! rules.

pub mod block_elements;
pub mod box_drawing;
pub mod builtin_glyphs;
pub mod builtin_glyphs_table;
pub mod font_feature_tag;
pub mod text_rules;
pub mod theme_rules;

pub use text_rules::{
    asks_emoji_presentation, asks_emoji_presentation_utf16, font_locale_for_fallback, is_wide,
    is_wide_utf16, join_surrogates, join_surrogates_utf16, parse_font_style, span_of, step,
    FaceStyle, FontFamilyChoice, WIDE_NARROW, WIDE_SPACER_HEAD, WIDE_SPACER_TAIL, WIDE_WIDE,
};
pub use theme_rules::{
    ordinal_ignore_case_eq, resolve_backdrop, theme_names_equal, BackdropKind, DARK_THEME_NAME,
    LIGHT_THEME_NAME,
};
