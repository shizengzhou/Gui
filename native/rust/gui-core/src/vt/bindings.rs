//! libghostty-vt 1.0.2 C ABI bindings.
//!
//! Raw `extern "C"` declarations matching `src/Gui.macOS/Vendor/ghostty-vt.xcframework/.../Headers/ghostty/vt/*.h`
//! (and the Windows 1.0.2 headers). Linkage is supplied by `build.rs`, so there are
//! deliberately no `#[link(...)]` attributes here.
//!
//! Every struct/union size, alignment and field offset, and every manifest enum
//! constant, is checked dynamically against `ghostty_type_json()` by
//! `tests/abi_manifest.rs` via [`LAYOUT_CHECKS`], [`layout_entries`] and
//! [`constant_checks`].

#![allow(non_camel_case_types, non_snake_case, dead_code)]

use std::ffi::{c_char, c_int, c_void};

// ---------------------------------------------------------------------------
// Opaque handle types (`*mut c_void` aliases; pass by value or `&mut` for out).
// ---------------------------------------------------------------------------
pub type GhosttyTerminal = *mut c_void;
pub type GhosttyRenderState = *mut c_void;
pub type GhosttyRenderStateRowIterator = *mut c_void;
pub type GhosttyRenderStateRowCells = *mut c_void;
pub type GhosttyRenderStateImageIterator = *mut c_void;
pub type GhosttyKeyEncoder = *mut c_void;
pub type GhosttyKeyEvent = *mut c_void;
pub type GhosttyMouseEncoder = *mut c_void;
pub type GhosttyMouseEvent = *mut c_void;
pub type GhosttySearch = *mut c_void;
pub type GhosttyFormatter = *mut c_void;
pub type GhosttyKittyGraphics = *mut c_void;
pub type GhosttyKittyGraphicsImage = *mut c_void;
pub type GhosttyKittyGraphicsPlacementIterator = *mut c_void;
pub type GhosttyOscCommand = *mut c_void;
pub type GhosttyOscParser = *mut c_void;
pub type GhosttySelectionGesture = *mut c_void;
pub type GhosttySelectionGestureEvent = *mut c_void;
pub type GhosttySgrParser = *mut c_void;
pub type GhosttySnapshotDecoder = *mut c_void;
pub type GhosttyTrackedGridRef = *mut c_void;

// ---------------------------------------------------------------------------
// Integer / scalar aliases (widths verified against the manifest).
// ---------------------------------------------------------------------------
pub type GhosttyColorPaletteIndex = u8;
pub type GhosttyFormatterExtras = u32;
pub type GhosttyKittyKeyFlags = u8;
pub type GhosttyMode = u16;
pub type GhosttyMods = u16;
pub type GhosttyRow = u64;
pub type GhosttyStyleId = u16;
pub type GhosttyCell = u64;
pub type GhosttyStyleFlags = u16;
pub type GhosttyResult = c_int;
pub type GhosttyBuildInfo = c_int;
pub type GhosttyCellContentTag = c_int;
pub type GhosttyCellData = c_int;
pub type GhosttyCellSemanticContent = c_int;
pub type GhosttyCellWide = c_int;
pub type GhosttyClipboardLocation = c_int;
pub type GhosttyClipboardReadResult = c_int;
pub type GhosttyClipboardWriteResult = c_int;
pub type GhosttyColorScheme = c_int;
pub type GhosttyCursorStyle = c_int;
pub type GhosttyFocusEvent = c_int;
pub type GhosttyFormatterFormat = c_int;
pub type GhosttyFormatterOption = c_int;
pub type GhosttyImageLayer = c_int;
pub type GhosttyImageProtocol = c_int;
pub type GhosttyKey = c_int;
pub type GhosttyKeyAction = c_int;
pub type GhosttyKeyEncoderOption = c_int;
pub type GhosttyKittyGraphicsData = c_int;
pub type GhosttyKittyGraphicsImageData = c_int;
pub type GhosttyKittyGraphicsPlacementData = c_int;
pub type GhosttyKittyGraphicsPlacementIteratorOption = c_int;
pub type GhosttyKittyImageCompression = c_int;
pub type GhosttyKittyImageFormat = c_int;
pub type GhosttyModeReportState = c_int;
pub type GhosttyMouseAction = c_int;
pub type GhosttyMouseButton = c_int;
pub type GhosttyMouseEncoderOption = c_int;
pub type GhosttyMouseFormat = c_int;
pub type GhosttyMouseShape = c_int;
pub type GhosttyMouseTrackingMode = c_int;
pub type GhosttyOptimizeMode = c_int;
pub type GhosttyOptionAsAlt = c_int;
pub type GhosttyOscCommandData = c_int;
pub type GhosttyOscCommandType = c_int;
pub type GhosttyOscOption = c_int;
pub type GhosttyOscTerminator = c_int;
pub type GhosttyPasteSource = c_int;
pub type GhosttyPointTag = c_int;
pub type GhosttyProgramStatusKind = c_int;
pub type GhosttyProgramStatusState = c_int;
pub type GhosttyRenderStateData = c_int;
pub type GhosttyRenderStateDirty = c_int;
pub type GhosttyRenderStateImageData = c_int;
pub type GhosttyRenderStateKittyPlacementKind = c_int;
pub type GhosttyRenderStateOption = c_int;
pub type GhosttyRenderStateRowCellsData = c_int;
pub type GhosttyRenderStateRowData = c_int;
pub type GhosttyRenderStateRowOption = c_int;
pub type GhosttyRowData = c_int;
pub type GhosttyRowSemanticPrompt = c_int;
pub type GhosttySearchData = c_int;
pub type GhosttySearchOption = c_int;
pub type GhosttySearchScroll = c_int;
pub type GhosttySearchStatus = c_int;
pub type GhosttySelectionAdjust = c_int;
pub type GhosttySelectionGestureAutoscroll = c_int;
pub type GhosttySelectionGestureBehavior = c_int;
pub type GhosttySelectionGestureData = c_int;
pub type GhosttySelectionGestureEventOption = c_int;
pub type GhosttySelectionGestureEventType = c_int;
pub type GhosttySelectionOrder = c_int;
pub type GhosttySemanticPromptKind = c_int;
pub type GhosttySemanticPromptPromptKind = c_int;
pub type GhosttySgrAttributeTag = c_int;
pub type GhosttySgrUnderline = c_int;
pub type GhosttySizeReportStyle = c_int;
pub type GhosttySnapshotDecoderData = c_int;
pub type GhosttySnapshotDecoderOption = c_int;
pub type GhosttySnapshotDecoderProgressKind = c_int;
pub type GhosttyStyleColorTag = c_int;
pub type GhosttySysLogLevel = c_int;
pub type GhosttySysOption = c_int;
pub type GhosttyTerminalBoundary = c_int;
pub type GhosttyTerminalCompressionMode = c_int;
pub type GhosttyTerminalCompressionResult = c_int;
pub type GhosttyTerminalData = c_int;
pub type GhosttyTerminalOption = c_int;
pub type GhosttyTerminalProgressState = c_int;
pub type GhosttyTerminalResizeWindowTag = c_int;
pub type GhosttyTerminalScreen = c_int;
pub type GhosttyTerminalScrollViewportTag = c_int;
pub type GhosttyTerminalStringEnd = c_int;
pub type GhosttyTerminalStringIntroducer = c_int;
pub type GhosttyTerminalStringKind = c_int;
pub type GhosttyTerminalUnknownSequenceTag = c_int;

// ---------------------------------------------------------------------------
// Callback function pointer types.
// ---------------------------------------------------------------------------
pub type GhosttyAllocatorAllocFn =
    unsafe extern "C" fn(*mut c_void, usize, u8, usize) -> *mut c_void;
pub type GhosttyAllocatorFreeFn = unsafe extern "C" fn(*mut c_void, *mut c_void, usize, u8, usize);
pub type GhosttyAllocatorRemapFn =
    unsafe extern "C" fn(*mut c_void, *mut c_void, usize, u8, usize, usize) -> *mut c_void;
pub type GhosttyAllocatorResizeFn =
    unsafe extern "C" fn(*mut c_void, *mut c_void, usize, u8, usize, usize) -> bool;
pub type GhosttyClipboardReadReplyFn =
    unsafe extern "C" fn(*const GhosttyClipboardRead, *const GhosttyClipboardReadReply);
pub type GhosttyClipboardWriteReplyFn =
    unsafe extern "C" fn(*const GhosttyClipboardWrite, *const GhosttyClipboardWriteReply);
pub type GhosttyMimeReaderFn =
    unsafe extern "C" fn(*mut c_void, GhosttyString, GhosttyWriter) -> bool;
pub type GhosttyReaderFn = unsafe extern "C" fn(*mut c_void, *mut u8, usize, *mut u64) -> bool;
pub type GhosttySysDecodePngFn = unsafe extern "C" fn(
    *mut c_void,
    *const GhosttyAllocator,
    *const u8,
    usize,
    *mut GhosttySysImage,
) -> bool;
pub type GhosttySysLogFn =
    unsafe extern "C" fn(*mut c_void, GhosttySysLogLevel, *const u8, usize, *const u8, usize);
pub type GhosttySysRandomSecureFn = unsafe extern "C" fn(*mut c_void, *mut u8, usize) -> bool;
pub type GhosttyTerminalBellFn = unsafe extern "C" fn(GhosttyTerminal, *mut c_void);
pub type GhosttyTerminalClipboardReadFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyClipboardRead);
pub type GhosttyTerminalClipboardWriteFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyClipboardWrite);
pub type GhosttyTerminalColorSchemeFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *mut GhosttyColorScheme) -> bool;
pub type GhosttyTerminalDesktopNotificationFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyTerminalDesktopNotification);
pub type GhosttyTerminalDeviceAttributesFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *mut GhosttyDeviceAttributes) -> bool;
pub type GhosttyTerminalEnquiryFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void) -> GhosttyString;
pub type GhosttyTerminalProgramStatusFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyTerminalProgramStatus);
pub type GhosttyTerminalProgressReportFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyTerminalProgressReport);
pub type GhosttyTerminalPwdChangedFn = unsafe extern "C" fn(GhosttyTerminal, *mut c_void);
pub type GhosttyTerminalRenderHoldFn = unsafe extern "C" fn(GhosttyTerminal, *mut c_void, bool);
pub type GhosttyTerminalResetFn = unsafe extern "C" fn(GhosttyTerminal, *mut c_void);
pub type GhosttyTerminalResizeWindowFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyTerminalResizeWindow);
pub type GhosttyTerminalSemanticPromptFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyTerminalSemanticPrompt);
pub type GhosttyTerminalSizeFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *mut GhosttySizeReportSize) -> bool;
pub type GhosttyTerminalTitleChangedFn = unsafe extern "C" fn(GhosttyTerminal, *mut c_void);
pub type GhosttyTerminalUnknownSequenceFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const GhosttyTerminalUnknownSequence);
pub type GhosttyTerminalWritePtyFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void, *const u8, usize);
/// C#-style short alias for [`GhosttyTerminalWritePtyFn`].
pub type WritePtyFn = GhosttyTerminalWritePtyFn;
/// Short alias for terminal notification callbacks (bell, title-changed, pwd-changed,
/// reset all share `fn(GhosttyTerminal, *mut c_void)`).
pub type NotifyFn = GhosttyTerminalBellFn;
pub type GhosttyTerminalXtversionFn =
    unsafe extern "C" fn(GhosttyTerminal, *mut c_void) -> GhosttyString;
pub type GhosttyWriterFn = unsafe extern "C" fn(*mut c_void, *const u8, usize) -> bool;

// ---------------------------------------------------------------------------
// C structs and unions.
// ---------------------------------------------------------------------------
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyAllocator {
    pub ctx: *mut c_void,
    pub vtable: *const GhosttyAllocatorVtable,
}
impl Default for GhosttyAllocator {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyAllocatorVtable {
    pub alloc: GhosttyAllocatorAllocFn,
    pub resize: Option<GhosttyAllocatorResizeFn>,
    pub remap: Option<GhosttyAllocatorRemapFn>,
    pub free: GhosttyAllocatorFreeFn,
    pub reserved: [*mut c_void; 4],
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyBuffer {
    pub ptr: *mut u8,
    pub cap: u64,
    pub len: u64,
}
impl Default for GhosttyBuffer {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyCellsView {
    pub ptr: *const GhosttyCell,
    pub len: u64,
}
impl Default for GhosttyCellsView {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyClipboardContent {
    pub mime: GhosttyString,
    pub data: GhosttyString,
}
impl Default for GhosttyClipboardContent {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyClipboardRead {
    pub location: GhosttyClipboardLocation,
    pub mimes: *const GhosttyString,
    pub mimes_len: u64,
    pub list: bool,
    pub name: GhosttyString,
    pub granted: bool,
    pub can_remember: bool,
    pub ctx: *const c_void,
    pub reply: Option<GhosttyClipboardReadReplyFn>,
}
impl Default for GhosttyClipboardRead {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyClipboardReadReply {
    pub size: u64,
    pub result: GhosttyClipboardReadResult,
    pub contents: *const GhosttyClipboardContent,
    pub contents_len: u64,
    pub available: *const GhosttyString,
    pub available_len: u64,
    pub remember: bool,
}
impl Default for GhosttyClipboardReadReply {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyClipboardWrite {
    pub location: GhosttyClipboardLocation,
    pub contents: *const GhosttyClipboardContent,
    pub contents_len: u64,
    pub name: GhosttyString,
    pub granted: bool,
    pub can_remember: bool,
    pub ctx: *const c_void,
    pub reply: Option<GhosttyClipboardWriteReplyFn>,
}
impl Default for GhosttyClipboardWrite {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyClipboardWriteReply {
    pub size: u64,
    pub result: GhosttyClipboardWriteResult,
    pub remember: bool,
}
impl Default for GhosttyClipboardWriteReply {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyCodepointBuffer {
    pub ptr: *mut u32,
    pub cap: u64,
    pub len: u64,
}
impl Default for GhosttyCodepointBuffer {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyCodepoints {
    pub ptr: *const u32,
    pub len: u64,
}
impl Default for GhosttyCodepoints {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyColorPaletteMask {
    pub bits: [u64; 4],
}
impl Default for GhosttyColorPaletteMask {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyColorRgb {
    pub r: u8,
    pub g: u8,
    pub b: u8,
}
impl Default for GhosttyColorRgb {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyColorX11Entry {
    pub name: *const u8,
    pub color: GhosttyColorRgb,
}
impl Default for GhosttyColorX11Entry {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyDeviceAttributes {
    pub primary: GhosttyDeviceAttributesPrimary,
    pub secondary: GhosttyDeviceAttributesSecondary,
    pub tertiary: GhosttyDeviceAttributesTertiary,
}
impl Default for GhosttyDeviceAttributes {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyDeviceAttributesPrimary {
    pub conformance_level: u16,
    pub features: [u16; 64],
    pub num_features: u64,
}
impl Default for GhosttyDeviceAttributesPrimary {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyDeviceAttributesSecondary {
    pub device_type: u16,
    pub firmware_version: u16,
    pub rom_cartridge: u16,
}
impl Default for GhosttyDeviceAttributesSecondary {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyDeviceAttributesTertiary {
    pub unit_id: u32,
}
impl Default for GhosttyDeviceAttributesTertiary {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyGridRef {
    pub node: *mut c_void,
    pub x: u16,
    pub y: u16,
}
impl Default for GhosttyGridRef {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyKittyGraphicsPlacementRenderInfo {
    pub size: u64,
    pub pixel_width: u32,
    pub pixel_height: u32,
    pub grid_cols: u32,
    pub grid_rows: u32,
    pub viewport_col: i32,
    pub viewport_row: i32,
    pub viewport_visible: bool,
    pub source_x: u32,
    pub source_y: u32,
    pub source_width: u32,
    pub source_height: u32,
}
impl Default for GhosttyKittyGraphicsPlacementRenderInfo {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyMimeReader {
    pub read: Option<GhosttyMimeReaderFn>,
    pub userdata: *mut c_void,
}
impl Default for GhosttyMimeReader {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyMouseEncoderSize {
    pub size: u64,
    pub screen_width: u32,
    pub screen_height: u32,
    pub cell_width: u32,
    pub cell_height: u32,
    pub padding_top: u32,
    pub padding_bottom: u32,
    pub padding_right: u32,
    pub padding_left: u32,
}
impl Default for GhosttyMouseEncoderSize {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyMousePosition {
    pub x: f32,
    pub y: f32,
}
impl Default for GhosttyMousePosition {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyPaste {
    pub size: u64,
    pub location: GhosttyClipboardLocation,
    pub source: GhosttyPasteSource,
    pub mimes: *const GhosttyString,
    pub mimes_len: u64,
    pub reader: GhosttyMimeReader,
    pub allow_unsafe: bool,
}
impl Default for GhosttyPaste {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyPoint {
    pub tag: GhosttyPointTag,
    pub value: GhosttyPointValue,
}
impl Default for GhosttyPoint {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyPointCoordinate {
    pub x: u16,
    pub y: u32,
}
impl Default for GhosttyPointCoordinate {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub union GhosttyPointValue {
    pub coordinate: GhosttyPointCoordinate,
    pub _padding: [u64; 2],
}
impl Default for GhosttyPointValue {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyReader {
    pub read: Option<GhosttyReaderFn>,
    pub userdata: *mut c_void,
}
impl Default for GhosttyReader {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyRenderStateColors {
    pub size: u64,
    pub background: GhosttyColorRgb,
    pub foreground: GhosttyColorRgb,
    pub cursor: GhosttyColorRgb,
    pub cursor_has_value: bool,
    pub palette: [GhosttyColorRgb; 256],
}
impl Default for GhosttyRenderStateColors {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyRenderStateCursor {
    pub size: u64,
    pub viewport_has_value: bool,
    pub viewport_x: u16,
    pub viewport_y: u16,
    pub wide_tail: bool,
    pub visible: bool,
    pub blinking: bool,
    pub password_input: bool,
    pub visual_style: GhosttyCursorStyle,
}
impl Default for GhosttyRenderStateCursor {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyRenderStateOverscan {
    pub above: u16,
    pub below: u16,
}
impl Default for GhosttyRenderStateOverscan {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyRenderStateRowId {
    pub bits: [u64; 2],
}
impl Default for GhosttyRenderStateRowId {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyRenderStateRowSelection {
    pub size: u64,
    pub start_x: u16,
    pub end_x: u16,
}
impl Default for GhosttyRenderStateRowSelection {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySelection {
    pub start: GhosttyGridRef,
    pub end: GhosttyGridRef,
    pub rectangle: bool,
}
impl Default for GhosttySelection {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySelectionBuffer {
    pub ptr: *mut GhosttySelection,
    pub cap: u64,
    pub len: u64,
}
impl Default for GhosttySelectionBuffer {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySelectionGestureBehaviors {
    pub single_click: GhosttySelectionGestureBehavior,
    pub double_click: GhosttySelectionGestureBehavior,
    pub triple_click: GhosttySelectionGestureBehavior,
}
impl Default for GhosttySelectionGestureBehaviors {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySelectionGestureGeometry {
    pub columns: u32,
    pub cell_width: u32,
    pub padding_left: u32,
    pub screen_height: u32,
}
impl Default for GhosttySelectionGestureGeometry {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySgrAttribute {
    pub tag: GhosttySgrAttributeTag,
    pub value: GhosttySgrAttributeValue,
}
impl Default for GhosttySgrAttribute {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub union GhosttySgrAttributeValue {
    pub unknown: GhosttySgrUnknown,
    pub underline: GhosttySgrUnderline,
    pub underline_color: GhosttyColorRgb,
    pub underline_color_256: GhosttyColorPaletteIndex,
    pub direct_color_fg: GhosttyColorRgb,
    pub direct_color_bg: GhosttyColorRgb,
    pub bg_8: GhosttyColorPaletteIndex,
    pub fg_8: GhosttyColorPaletteIndex,
    pub bright_bg_8: GhosttyColorPaletteIndex,
    pub bright_fg_8: GhosttyColorPaletteIndex,
    pub bg_256: GhosttyColorPaletteIndex,
    pub fg_256: GhosttyColorPaletteIndex,
    pub _padding: [u64; 8],
}
impl Default for GhosttySgrAttributeValue {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySgrUnknown {
    pub full_ptr: *const u16,
    pub full_len: u64,
    pub partial_ptr: *const u16,
    pub partial_len: u64,
}
impl Default for GhosttySgrUnknown {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySizeReportSize {
    pub rows: u16,
    pub columns: u16,
    pub cell_width: u32,
    pub cell_height: u32,
}
impl Default for GhosttySizeReportSize {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyString {
    pub ptr: *const u8,
    pub len: u64,
}
impl Default for GhosttyString {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyStyle {
    pub fg_color: GhosttyStyleColor,
    pub bg_color: GhosttyStyleColor,
    pub underline_color: GhosttyStyleColor,
    pub flags: GhosttyStyleFlags,
    pub reserved: u16,
}
impl Default for GhosttyStyle {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyStyleColor {
    pub tag: u8,
    pub value: GhosttyStyleColorValue,
}
impl Default for GhosttyStyleColor {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub union GhosttyStyleColorValue {
    pub palette: GhosttyColorPaletteIndex,
    pub rgb: GhosttyColorRgb,
}
impl Default for GhosttyStyleColorValue {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySurfacePosition {
    pub x: f64,
    pub y: f64,
}
impl Default for GhosttySurfacePosition {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttySysImage {
    pub width: u32,
    pub height: u32,
    pub data: *mut u8,
    pub data_len: u64,
}
impl Default for GhosttySysImage {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalDesktopNotification {
    pub title: GhosttyString,
    pub body: GhosttyString,
}
impl Default for GhosttyTerminalDesktopNotification {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalMemoryUsage {
    pub size: u64,
    pub compression_supported: bool,
    pub primary_pages: u64,
    pub primary_virtual_bytes: u64,
    pub primary_resident_bytes: u64,
    pub primary_compressed_pages: u64,
    pub primary_compressed_bytes: u64,
    pub primary_image_bytes: u64,
    pub alternate_pages: u64,
    pub alternate_virtual_bytes: u64,
    pub alternate_resident_bytes: u64,
    pub alternate_compressed_pages: u64,
    pub alternate_compressed_bytes: u64,
    pub alternate_image_bytes: u64,
}
impl Default for GhosttyTerminalMemoryUsage {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalModeConfig {
    pub mode: GhosttyMode,
    pub value: bool,
}
impl Default for GhosttyTerminalModeConfig {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalProgramStatus {
    pub state: GhosttyProgramStatusState,
    pub kind: GhosttyProgramStatusKind,
    pub progress: i8,
    pub id: GhosttyString,
    pub app: GhosttyString,
    pub title: GhosttyString,
    pub message: GhosttyString,
}
impl Default for GhosttyTerminalProgramStatus {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalProgressReport {
    pub state: GhosttyTerminalProgressState,
    pub progress: i8,
}
impl Default for GhosttyTerminalProgressReport {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalResizeWindow {
    pub tag: GhosttyTerminalResizeWindowTag,
    pub value: GhosttyTerminalResizeWindowValue,
}
impl Default for GhosttyTerminalResizeWindow {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalResizeWindowGrid {
    pub rows: u16,
    pub columns: u16,
}
impl Default for GhosttyTerminalResizeWindowGrid {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub union GhosttyTerminalResizeWindowValue {
    pub grid: GhosttyTerminalResizeWindowGrid,
    pub _padding: [u64; 2],
}
impl Default for GhosttyTerminalResizeWindowValue {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalScrollViewport {
    pub tag: GhosttyTerminalScrollViewportTag,
    pub value: GhosttyTerminalScrollViewportValue,
}
impl Default for GhosttyTerminalScrollViewport {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub union GhosttyTerminalScrollViewportValue {
    pub delta: i64,
    pub row: u64,
    pub delta_prompt: i64,
    pub _padding: [u64; 2],
}
impl Default for GhosttyTerminalScrollViewportValue {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalScrollbar {
    pub total: u64,
    pub offset: u64,
    pub len: u64,
}
impl Default for GhosttyTerminalScrollbar {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalSelectLineOptions {
    pub size: u64,
    pub ref_: GhosttyGridRef,
    pub whitespace: *const u32,
    pub whitespace_len: u64,
    pub semantic_prompt_boundary: bool,
}
impl Default for GhosttyTerminalSelectLineOptions {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalSelectWordBetweenOptions {
    pub size: u64,
    pub start: GhosttyGridRef,
    pub end: GhosttyGridRef,
    pub boundary_codepoints: *const u32,
    pub boundary_codepoints_len: u64,
}
impl Default for GhosttyTerminalSelectWordBetweenOptions {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalSelectWordOptions {
    pub size: u64,
    pub ref_: GhosttyGridRef,
    pub boundary_codepoints: *const u32,
    pub boundary_codepoints_len: u64,
}
impl Default for GhosttyTerminalSelectWordOptions {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalSemanticPrompt {
    pub kind: GhosttySemanticPromptKind,
    pub prompt_kind: GhosttySemanticPromptPromptKind,
    pub has_exit_code: bool,
    pub exit_code: i32,
    pub command: GhosttyString,
    pub error: GhosttyString,
}
impl Default for GhosttyTerminalSemanticPrompt {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalUnknownOscSequence {
    pub truncated: bool,
    pub content: GhosttyString,
    pub terminator: GhosttyOscTerminator,
}
impl Default for GhosttyTerminalUnknownOscSequence {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalUnknownSequence {
    pub tag: GhosttyTerminalUnknownSequenceTag,
    pub value: GhosttyTerminalUnknownSequenceValue,
}
impl Default for GhosttyTerminalUnknownSequence {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub union GhosttyTerminalUnknownSequenceValue {
    pub apc: GhosttyTerminalUnknownStringSequence,
    pub osc: GhosttyTerminalUnknownOscSequence,
    pub _padding: [u64; 16],
}
impl Default for GhosttyTerminalUnknownSequenceValue {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalUnknownStringSequence {
    pub truncated: bool,
    pub content: GhosttyString,
}
impl Default for GhosttyTerminalUnknownStringSequence {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyTerminalWriteStop {
    pub size: u64,
    pub consumed: u64,
    pub reached: u32,
    pub kind: GhosttyTerminalStringKind,
    pub introducer: GhosttyTerminalStringIntroducer,
    pub end: GhosttyTerminalStringEnd,
    pub byte: u8,
}
impl Default for GhosttyTerminalWriteStop {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}
#[repr(C)]
#[derive(Copy, Clone)]
pub struct GhosttyWriter {
    pub write: Option<GhosttyWriterFn>,
    pub userdata: *mut c_void,
}
impl Default for GhosttyWriter {
    fn default() -> Self {
        unsafe { core::mem::zeroed() }
    }
}

// ---------------------------------------------------------------------------
// Constants (all manifest enum values plus C header macros).
// ---------------------------------------------------------------------------
// GhosttyBuildInfo (C prefix GHOSTTY_BUILD_INFO_)
pub const GHOSTTY_BUILD_INFO_INVALID: GhosttyBuildInfo = 0;
pub const BUILD_INFO_INVALID: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_INVALID;
pub const GHOSTTY_BUILD_INFO_SIMD: GhosttyBuildInfo = 1;
pub const BUILD_INFO_SIMD: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_SIMD;
pub const GHOSTTY_BUILD_INFO_KITTY_GRAPHICS: GhosttyBuildInfo = 2;
pub const BUILD_INFO_KITTY_GRAPHICS: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_KITTY_GRAPHICS;
pub const GHOSTTY_BUILD_INFO_TMUX_CONTROL_MODE: GhosttyBuildInfo = 3;
pub const BUILD_INFO_TMUX_CONTROL_MODE: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_TMUX_CONTROL_MODE;
pub const GHOSTTY_BUILD_INFO_OPTIMIZE: GhosttyBuildInfo = 4;
pub const BUILD_INFO_OPTIMIZE: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_OPTIMIZE;
pub const GHOSTTY_BUILD_INFO_VERSION_STRING: GhosttyBuildInfo = 5;
pub const BUILD_INFO_VERSION_STRING: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_VERSION_STRING;
pub const GHOSTTY_BUILD_INFO_VERSION_MAJOR: GhosttyBuildInfo = 6;
pub const BUILD_INFO_VERSION_MAJOR: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_VERSION_MAJOR;
pub const GHOSTTY_BUILD_INFO_VERSION_MINOR: GhosttyBuildInfo = 7;
pub const BUILD_INFO_VERSION_MINOR: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_VERSION_MINOR;
pub const GHOSTTY_BUILD_INFO_VERSION_PATCH: GhosttyBuildInfo = 8;
pub const BUILD_INFO_VERSION_PATCH: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_VERSION_PATCH;
pub const GHOSTTY_BUILD_INFO_VERSION_PRE: GhosttyBuildInfo = 9;
pub const BUILD_INFO_VERSION_PRE: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_VERSION_PRE;
pub const GHOSTTY_BUILD_INFO_VERSION_BUILD: GhosttyBuildInfo = 10;
pub const BUILD_INFO_VERSION_BUILD: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_VERSION_BUILD;
pub const GHOSTTY_BUILD_INFO_FEATURE_SNAPSHOT: GhosttyBuildInfo = 11;
pub const BUILD_INFO_FEATURE_SNAPSHOT: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_FEATURE_SNAPSHOT;
pub const GHOSTTY_BUILD_INFO_FEATURE_FORMATTER: GhosttyBuildInfo = 12;
pub const BUILD_INFO_FEATURE_FORMATTER: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_FEATURE_FORMATTER;
pub const GHOSTTY_BUILD_INFO_FEATURE_SELECTION: GhosttyBuildInfo = 13;
pub const BUILD_INFO_FEATURE_SELECTION: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_FEATURE_SELECTION;
pub const GHOSTTY_BUILD_INFO_FEATURE_SEARCH: GhosttyBuildInfo = 14;
pub const BUILD_INFO_FEATURE_SEARCH: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_FEATURE_SEARCH;
pub const GHOSTTY_BUILD_INFO_FEATURE_RENDER_STATE: GhosttyBuildInfo = 15;
pub const BUILD_INFO_FEATURE_RENDER_STATE: GhosttyBuildInfo =
    GHOSTTY_BUILD_INFO_FEATURE_RENDER_STATE;
pub const GHOSTTY_BUILD_INFO_FEATURE_INPUT_ENCODE: GhosttyBuildInfo = 16;
pub const BUILD_INFO_FEATURE_INPUT_ENCODE: GhosttyBuildInfo =
    GHOSTTY_BUILD_INFO_FEATURE_INPUT_ENCODE;
pub const GHOSTTY_BUILD_INFO_FEATURE_COLOR: GhosttyBuildInfo = 17;
pub const BUILD_INFO_FEATURE_COLOR: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_FEATURE_COLOR;
pub const GHOSTTY_BUILD_INFO_FEATURE_GRID_INTROSPECTION: GhosttyBuildInfo = 18;
pub const BUILD_INFO_FEATURE_GRID_INTROSPECTION: GhosttyBuildInfo =
    GHOSTTY_BUILD_INFO_FEATURE_GRID_INTROSPECTION;
pub const GHOSTTY_BUILD_INFO_FEATURE_GLYPH_PROTOCOL: GhosttyBuildInfo = 19;
pub const BUILD_INFO_FEATURE_GLYPH_PROTOCOL: GhosttyBuildInfo =
    GHOSTTY_BUILD_INFO_FEATURE_GLYPH_PROTOCOL;
pub const GHOSTTY_BUILD_INFO_MAX_VALUE: GhosttyBuildInfo = 2147483647;
pub const BUILD_INFO_MAX_VALUE: GhosttyBuildInfo = GHOSTTY_BUILD_INFO_MAX_VALUE;

// GhosttyCellContentTag (C prefix GHOSTTY_CELL_CONTENT_)
pub const GHOSTTY_CELL_CONTENT_CODEPOINT: GhosttyCellContentTag = 0;
pub const CELL_CONTENT_CODEPOINT: GhosttyCellContentTag = GHOSTTY_CELL_CONTENT_CODEPOINT;
pub const GHOSTTY_CELL_CONTENT_CODEPOINT_GRAPHEME: GhosttyCellContentTag = 1;
pub const CELL_CONTENT_CODEPOINT_GRAPHEME: GhosttyCellContentTag =
    GHOSTTY_CELL_CONTENT_CODEPOINT_GRAPHEME;
pub const GHOSTTY_CELL_CONTENT_BG_COLOR_PALETTE: GhosttyCellContentTag = 2;
pub const CELL_CONTENT_BG_COLOR_PALETTE: GhosttyCellContentTag =
    GHOSTTY_CELL_CONTENT_BG_COLOR_PALETTE;
pub const GHOSTTY_CELL_CONTENT_BG_COLOR_RGB: GhosttyCellContentTag = 3;
pub const CELL_CONTENT_BG_COLOR_RGB: GhosttyCellContentTag = GHOSTTY_CELL_CONTENT_BG_COLOR_RGB;
pub const GHOSTTY_CELL_CONTENT_TAG_MAX_VALUE: GhosttyCellContentTag = 2147483647;
pub const CELL_CONTENT_TAG_MAX_VALUE: GhosttyCellContentTag = GHOSTTY_CELL_CONTENT_TAG_MAX_VALUE;

// GhosttyCellData (C prefix GHOSTTY_CELL_DATA_)
pub const GHOSTTY_CELL_DATA_INVALID: GhosttyCellData = 0;
pub const CD_INVALID: GhosttyCellData = GHOSTTY_CELL_DATA_INVALID;
pub const GHOSTTY_CELL_DATA_CODEPOINT: GhosttyCellData = 1;
pub const CD_CODEPOINT: GhosttyCellData = GHOSTTY_CELL_DATA_CODEPOINT;
pub const GHOSTTY_CELL_DATA_CONTENT_TAG: GhosttyCellData = 2;
pub const CD_CONTENT_TAG: GhosttyCellData = GHOSTTY_CELL_DATA_CONTENT_TAG;
pub const GHOSTTY_CELL_DATA_WIDE: GhosttyCellData = 3;
pub const CD_WIDE: GhosttyCellData = GHOSTTY_CELL_DATA_WIDE;
pub const GHOSTTY_CELL_DATA_HAS_TEXT: GhosttyCellData = 4;
pub const CD_HAS_TEXT: GhosttyCellData = GHOSTTY_CELL_DATA_HAS_TEXT;
pub const GHOSTTY_CELL_DATA_HAS_STYLING: GhosttyCellData = 5;
pub const CD_HAS_STYLING: GhosttyCellData = GHOSTTY_CELL_DATA_HAS_STYLING;
pub const GHOSTTY_CELL_DATA_STYLE_ID: GhosttyCellData = 6;
pub const CD_STYLE_ID: GhosttyCellData = GHOSTTY_CELL_DATA_STYLE_ID;
pub const GHOSTTY_CELL_DATA_HAS_HYPERLINK: GhosttyCellData = 7;
pub const CD_HAS_HYPERLINK: GhosttyCellData = GHOSTTY_CELL_DATA_HAS_HYPERLINK;
pub const GHOSTTY_CELL_DATA_PROTECTED: GhosttyCellData = 8;
pub const CD_PROTECTED: GhosttyCellData = GHOSTTY_CELL_DATA_PROTECTED;
pub const GHOSTTY_CELL_DATA_SEMANTIC_CONTENT: GhosttyCellData = 9;
pub const CD_SEMANTIC_CONTENT: GhosttyCellData = GHOSTTY_CELL_DATA_SEMANTIC_CONTENT;
pub const GHOSTTY_CELL_DATA_COLOR_PALETTE: GhosttyCellData = 10;
pub const CD_COLOR_PALETTE: GhosttyCellData = GHOSTTY_CELL_DATA_COLOR_PALETTE;
pub const GHOSTTY_CELL_DATA_COLOR_RGB: GhosttyCellData = 11;
pub const CD_COLOR_RGB: GhosttyCellData = GHOSTTY_CELL_DATA_COLOR_RGB;
pub const GHOSTTY_CELL_DATA_MAX_VALUE: GhosttyCellData = 2147483647;
pub const CD_MAX_VALUE: GhosttyCellData = GHOSTTY_CELL_DATA_MAX_VALUE;

// GhosttyCellSemanticContent (C prefix GHOSTTY_CELL_SEMANTIC_)
pub const GHOSTTY_CELL_SEMANTIC_OUTPUT: GhosttyCellSemanticContent = 0;
pub const CELL_SEMANTIC_OUTPUT: GhosttyCellSemanticContent = GHOSTTY_CELL_SEMANTIC_OUTPUT;
pub const GHOSTTY_CELL_SEMANTIC_INPUT: GhosttyCellSemanticContent = 1;
pub const CELL_SEMANTIC_INPUT: GhosttyCellSemanticContent = GHOSTTY_CELL_SEMANTIC_INPUT;
pub const GHOSTTY_CELL_SEMANTIC_PROMPT: GhosttyCellSemanticContent = 2;
pub const CELL_SEMANTIC_PROMPT: GhosttyCellSemanticContent = GHOSTTY_CELL_SEMANTIC_PROMPT;
pub const GHOSTTY_CELL_SEMANTIC_MAX_VALUE: GhosttyCellSemanticContent = 2147483647;
pub const CELL_SEMANTIC_MAX_VALUE: GhosttyCellSemanticContent = GHOSTTY_CELL_SEMANTIC_MAX_VALUE;

// GhosttyCellWide (C prefix GHOSTTY_CELL_WIDE_)
pub const GHOSTTY_CELL_WIDE_NARROW: GhosttyCellWide = 0;
pub const WIDE_NARROW: GhosttyCellWide = GHOSTTY_CELL_WIDE_NARROW;
pub const GHOSTTY_CELL_WIDE_WIDE: GhosttyCellWide = 1;
pub const WIDE_WIDE: GhosttyCellWide = GHOSTTY_CELL_WIDE_WIDE;
pub const GHOSTTY_CELL_WIDE_SPACER_TAIL: GhosttyCellWide = 2;
pub const WIDE_SPACER_TAIL: GhosttyCellWide = GHOSTTY_CELL_WIDE_SPACER_TAIL;
pub const GHOSTTY_CELL_WIDE_SPACER_HEAD: GhosttyCellWide = 3;
pub const WIDE_SPACER_HEAD: GhosttyCellWide = GHOSTTY_CELL_WIDE_SPACER_HEAD;
pub const GHOSTTY_CELL_WIDE_MAX_VALUE: GhosttyCellWide = 2147483647;
pub const WIDE_MAX_VALUE: GhosttyCellWide = GHOSTTY_CELL_WIDE_MAX_VALUE;

// GhosttyClipboardLocation (C prefix GHOSTTY_CLIPBOARD_LOCATION_)
pub const GHOSTTY_CLIPBOARD_LOCATION_STANDARD: GhosttyClipboardLocation = 0;
pub const CLIPBOARD_LOCATION_STANDARD: GhosttyClipboardLocation =
    GHOSTTY_CLIPBOARD_LOCATION_STANDARD;
pub const GHOSTTY_CLIPBOARD_LOCATION_SELECTION: GhosttyClipboardLocation = 1;
pub const CLIPBOARD_LOCATION_SELECTION: GhosttyClipboardLocation =
    GHOSTTY_CLIPBOARD_LOCATION_SELECTION;
pub const GHOSTTY_CLIPBOARD_LOCATION_PRIMARY: GhosttyClipboardLocation = 2;
pub const CLIPBOARD_LOCATION_PRIMARY: GhosttyClipboardLocation = GHOSTTY_CLIPBOARD_LOCATION_PRIMARY;
pub const GHOSTTY_CLIPBOARD_LOCATION_MAX_VALUE: GhosttyClipboardLocation = 2147483647;
pub const CLIPBOARD_LOCATION_MAX_VALUE: GhosttyClipboardLocation =
    GHOSTTY_CLIPBOARD_LOCATION_MAX_VALUE;

// GhosttyClipboardReadResult (C prefix GHOSTTY_CLIPBOARD_READ_RESULT_)
pub const GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS: GhosttyClipboardReadResult = 0;
pub const CLIPBOARD_READ_SUCCESS: GhosttyClipboardReadResult =
    GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS;
pub const GHOSTTY_CLIPBOARD_READ_RESULT_DENIED: GhosttyClipboardReadResult = 1;
pub const CLIPBOARD_READ_DENIED: GhosttyClipboardReadResult = GHOSTTY_CLIPBOARD_READ_RESULT_DENIED;
pub const GHOSTTY_CLIPBOARD_READ_RESULT_UNSUPPORTED: GhosttyClipboardReadResult = 2;
pub const CLIPBOARD_READ_UNSUPPORTED: GhosttyClipboardReadResult =
    GHOSTTY_CLIPBOARD_READ_RESULT_UNSUPPORTED;
pub const GHOSTTY_CLIPBOARD_READ_RESULT_BUSY: GhosttyClipboardReadResult = 3;
pub const CLIPBOARD_READ_BUSY: GhosttyClipboardReadResult = GHOSTTY_CLIPBOARD_READ_RESULT_BUSY;
pub const GHOSTTY_CLIPBOARD_READ_RESULT_IO_ERROR: GhosttyClipboardReadResult = 4;
pub const CLIPBOARD_READ_IO_ERROR: GhosttyClipboardReadResult =
    GHOSTTY_CLIPBOARD_READ_RESULT_IO_ERROR;
pub const GHOSTTY_CLIPBOARD_READ_RESULT_MAX_VALUE: GhosttyClipboardReadResult = 2147483647;
pub const CLIPBOARD_READ_MAX_VALUE: GhosttyClipboardReadResult =
    GHOSTTY_CLIPBOARD_READ_RESULT_MAX_VALUE;

// GhosttyClipboardWriteResult (C prefix GHOSTTY_CLIPBOARD_WRITE_RESULT_)
pub const GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS: GhosttyClipboardWriteResult = 0;
pub const CLIPBOARD_WRITE_SUCCESS: GhosttyClipboardWriteResult =
    GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS;
pub const GHOSTTY_CLIPBOARD_WRITE_RESULT_DENIED: GhosttyClipboardWriteResult = 1;
pub const CLIPBOARD_WRITE_DENIED: GhosttyClipboardWriteResult =
    GHOSTTY_CLIPBOARD_WRITE_RESULT_DENIED;
pub const GHOSTTY_CLIPBOARD_WRITE_RESULT_UNSUPPORTED: GhosttyClipboardWriteResult = 2;
pub const CLIPBOARD_WRITE_UNSUPPORTED: GhosttyClipboardWriteResult =
    GHOSTTY_CLIPBOARD_WRITE_RESULT_UNSUPPORTED;
pub const GHOSTTY_CLIPBOARD_WRITE_RESULT_BUSY: GhosttyClipboardWriteResult = 3;
pub const CLIPBOARD_WRITE_BUSY: GhosttyClipboardWriteResult = GHOSTTY_CLIPBOARD_WRITE_RESULT_BUSY;
pub const GHOSTTY_CLIPBOARD_WRITE_RESULT_INVALID_DATA: GhosttyClipboardWriteResult = 4;
pub const CLIPBOARD_WRITE_INVALID_DATA: GhosttyClipboardWriteResult =
    GHOSTTY_CLIPBOARD_WRITE_RESULT_INVALID_DATA;
pub const GHOSTTY_CLIPBOARD_WRITE_RESULT_IO_ERROR: GhosttyClipboardWriteResult = 5;
pub const CLIPBOARD_WRITE_IO_ERROR: GhosttyClipboardWriteResult =
    GHOSTTY_CLIPBOARD_WRITE_RESULT_IO_ERROR;
pub const GHOSTTY_CLIPBOARD_WRITE_RESULT_MAX_VALUE: GhosttyClipboardWriteResult = 2147483647;
pub const CLIPBOARD_WRITE_MAX_VALUE: GhosttyClipboardWriteResult =
    GHOSTTY_CLIPBOARD_WRITE_RESULT_MAX_VALUE;

// GhosttyColorScheme (C prefix GHOSTTY_COLOR_SCHEME_)
pub const GHOSTTY_COLOR_SCHEME_LIGHT: GhosttyColorScheme = 0;
pub const COLOR_SCHEME_LIGHT: GhosttyColorScheme = GHOSTTY_COLOR_SCHEME_LIGHT;
pub const GHOSTTY_COLOR_SCHEME_DARK: GhosttyColorScheme = 1;
pub const COLOR_SCHEME_DARK: GhosttyColorScheme = GHOSTTY_COLOR_SCHEME_DARK;
pub const GHOSTTY_COLOR_SCHEME_MAX_VALUE: GhosttyColorScheme = 2147483647;
pub const COLOR_SCHEME_MAX_VALUE: GhosttyColorScheme = GHOSTTY_COLOR_SCHEME_MAX_VALUE;

// GhosttyCursorStyle (C prefix GHOSTTY_CURSOR_STYLE_)
pub const GHOSTTY_CURSOR_STYLE_BAR: GhosttyCursorStyle = 0;
pub const CURSOR_BAR: GhosttyCursorStyle = GHOSTTY_CURSOR_STYLE_BAR;
pub const GHOSTTY_CURSOR_STYLE_BLOCK: GhosttyCursorStyle = 1;
pub const CURSOR_BLOCK: GhosttyCursorStyle = GHOSTTY_CURSOR_STYLE_BLOCK;
pub const GHOSTTY_CURSOR_STYLE_UNDERLINE: GhosttyCursorStyle = 2;
pub const CURSOR_UNDERLINE: GhosttyCursorStyle = GHOSTTY_CURSOR_STYLE_UNDERLINE;
pub const GHOSTTY_CURSOR_STYLE_BLOCK_HOLLOW: GhosttyCursorStyle = 3;
pub const CURSOR_BLOCK_HOLLOW: GhosttyCursorStyle = GHOSTTY_CURSOR_STYLE_BLOCK_HOLLOW;
pub const GHOSTTY_CURSOR_STYLE_MAX_VALUE: GhosttyCursorStyle = 2147483647;
pub const CURSOR_MAX_VALUE: GhosttyCursorStyle = GHOSTTY_CURSOR_STYLE_MAX_VALUE;

// GhosttyFocusEvent (C prefix GHOSTTY_FOCUS_)
pub const GHOSTTY_FOCUS_GAINED: GhosttyFocusEvent = 0;
pub const FOCUS_GAINED: GhosttyFocusEvent = GHOSTTY_FOCUS_GAINED;
pub const GHOSTTY_FOCUS_LOST: GhosttyFocusEvent = 1;
pub const FOCUS_LOST: GhosttyFocusEvent = GHOSTTY_FOCUS_LOST;
pub const GHOSTTY_FOCUS_MAX_VALUE: GhosttyFocusEvent = 2147483647;
pub const FOCUS_MAX_VALUE: GhosttyFocusEvent = GHOSTTY_FOCUS_MAX_VALUE;

// GhosttyFormatterFormat (C prefix GHOSTTY_FORMATTER_FORMAT_)
pub const GHOSTTY_FORMATTER_FORMAT_PLAIN: GhosttyFormatterFormat = 0;
pub const FORMAT_PLAIN: GhosttyFormatterFormat = GHOSTTY_FORMATTER_FORMAT_PLAIN;
pub const GHOSTTY_FORMATTER_FORMAT_VT: GhosttyFormatterFormat = 1;
pub const FORMAT_VT: GhosttyFormatterFormat = GHOSTTY_FORMATTER_FORMAT_VT;
pub const GHOSTTY_FORMATTER_FORMAT_HTML: GhosttyFormatterFormat = 2;
pub const FORMAT_HTML: GhosttyFormatterFormat = GHOSTTY_FORMATTER_FORMAT_HTML;
pub const GHOSTTY_FORMATTER_FORMAT_MAX_VALUE: GhosttyFormatterFormat = 2147483647;
pub const FORMAT_MAX_VALUE: GhosttyFormatterFormat = GHOSTTY_FORMATTER_FORMAT_MAX_VALUE;

// GhosttyFormatterOption (C prefix GHOSTTY_FORMATTER_OPT_)
pub const GHOSTTY_FORMATTER_OPT_INVALID: GhosttyFormatterOption = 0;
pub const FMT_OPT_INVALID: GhosttyFormatterOption = GHOSTTY_FORMATTER_OPT_INVALID;
pub const GHOSTTY_FORMATTER_OPT_EMIT: GhosttyFormatterOption = 1;
pub const FMT_OPT_EMIT: GhosttyFormatterOption = GHOSTTY_FORMATTER_OPT_EMIT;
pub const GHOSTTY_FORMATTER_OPT_UNWRAP: GhosttyFormatterOption = 2;
pub const FMT_OPT_UNWRAP: GhosttyFormatterOption = GHOSTTY_FORMATTER_OPT_UNWRAP;
pub const GHOSTTY_FORMATTER_OPT_TRIM: GhosttyFormatterOption = 3;
pub const FMT_OPT_TRIM: GhosttyFormatterOption = GHOSTTY_FORMATTER_OPT_TRIM;
pub const GHOSTTY_FORMATTER_OPT_SELECTION: GhosttyFormatterOption = 4;
pub const FMT_OPT_SELECTION: GhosttyFormatterOption = GHOSTTY_FORMATTER_OPT_SELECTION;
pub const GHOSTTY_FORMATTER_OPT_EXTRAS: GhosttyFormatterOption = 5;
pub const FMT_OPT_EXTRAS: GhosttyFormatterOption = GHOSTTY_FORMATTER_OPT_EXTRAS;
pub const GHOSTTY_FORMATTER_OPT_MAX_VALUE: GhosttyFormatterOption = 2147483647;
pub const FMT_OPT_MAX_VALUE: GhosttyFormatterOption = GHOSTTY_FORMATTER_OPT_MAX_VALUE;

// GhosttyImageLayer (C prefix GHOSTTY_IMAGE_LAYER_)
pub const GHOSTTY_IMAGE_LAYER_BELOW_BACKGROUND: GhosttyImageLayer = 0;
pub const IMAGE_LAYER_BELOW_BACKGROUND: GhosttyImageLayer = GHOSTTY_IMAGE_LAYER_BELOW_BACKGROUND;
pub const GHOSTTY_IMAGE_LAYER_BELOW_TEXT: GhosttyImageLayer = 1;
pub const IMAGE_LAYER_BELOW_TEXT: GhosttyImageLayer = GHOSTTY_IMAGE_LAYER_BELOW_TEXT;
pub const GHOSTTY_IMAGE_LAYER_ABOVE_TEXT: GhosttyImageLayer = 2;
pub const IMAGE_LAYER_ABOVE_TEXT: GhosttyImageLayer = GHOSTTY_IMAGE_LAYER_ABOVE_TEXT;
pub const GHOSTTY_IMAGE_LAYER_MAX_VALUE: GhosttyImageLayer = 2147483647;
pub const IMAGE_LAYER_MAX_VALUE: GhosttyImageLayer = GHOSTTY_IMAGE_LAYER_MAX_VALUE;

// GhosttyImageProtocol (C prefix GHOSTTY_IMAGE_PROTOCOL_)
pub const GHOSTTY_IMAGE_PROTOCOL_KITTY: GhosttyImageProtocol = 0;
pub const IMAGE_PROTOCOL_KITTY: GhosttyImageProtocol = GHOSTTY_IMAGE_PROTOCOL_KITTY;
pub const GHOSTTY_IMAGE_PROTOCOL_MAX_VALUE: GhosttyImageProtocol = 2147483647;
pub const IMAGE_PROTOCOL_MAX_VALUE: GhosttyImageProtocol = GHOSTTY_IMAGE_PROTOCOL_MAX_VALUE;

// GhosttyKey (C prefix GHOSTTY_KEY_)
pub const GHOSTTY_KEY_UNIDENTIFIED: GhosttyKey = 0;
pub const KEY_UNIDENTIFIED: GhosttyKey = GHOSTTY_KEY_UNIDENTIFIED;
pub const GHOSTTY_KEY_BACKQUOTE: GhosttyKey = 1;
pub const KEY_BACKQUOTE: GhosttyKey = GHOSTTY_KEY_BACKQUOTE;
pub const GHOSTTY_KEY_BACKSLASH: GhosttyKey = 2;
pub const KEY_BACKSLASH: GhosttyKey = GHOSTTY_KEY_BACKSLASH;
pub const GHOSTTY_KEY_BRACKET_LEFT: GhosttyKey = 3;
pub const KEY_BRACKET_LEFT: GhosttyKey = GHOSTTY_KEY_BRACKET_LEFT;
pub const GHOSTTY_KEY_BRACKET_RIGHT: GhosttyKey = 4;
pub const KEY_BRACKET_RIGHT: GhosttyKey = GHOSTTY_KEY_BRACKET_RIGHT;
pub const GHOSTTY_KEY_COMMA: GhosttyKey = 5;
pub const KEY_COMMA: GhosttyKey = GHOSTTY_KEY_COMMA;
pub const GHOSTTY_KEY_DIGIT_0: GhosttyKey = 6;
pub const KEY_DIGIT_0: GhosttyKey = GHOSTTY_KEY_DIGIT_0;
pub const GHOSTTY_KEY_DIGIT_1: GhosttyKey = 7;
pub const KEY_DIGIT_1: GhosttyKey = GHOSTTY_KEY_DIGIT_1;
pub const GHOSTTY_KEY_DIGIT_2: GhosttyKey = 8;
pub const KEY_DIGIT_2: GhosttyKey = GHOSTTY_KEY_DIGIT_2;
pub const GHOSTTY_KEY_DIGIT_3: GhosttyKey = 9;
pub const KEY_DIGIT_3: GhosttyKey = GHOSTTY_KEY_DIGIT_3;
pub const GHOSTTY_KEY_DIGIT_4: GhosttyKey = 10;
pub const KEY_DIGIT_4: GhosttyKey = GHOSTTY_KEY_DIGIT_4;
pub const GHOSTTY_KEY_DIGIT_5: GhosttyKey = 11;
pub const KEY_DIGIT_5: GhosttyKey = GHOSTTY_KEY_DIGIT_5;
pub const GHOSTTY_KEY_DIGIT_6: GhosttyKey = 12;
pub const KEY_DIGIT_6: GhosttyKey = GHOSTTY_KEY_DIGIT_6;
pub const GHOSTTY_KEY_DIGIT_7: GhosttyKey = 13;
pub const KEY_DIGIT_7: GhosttyKey = GHOSTTY_KEY_DIGIT_7;
pub const GHOSTTY_KEY_DIGIT_8: GhosttyKey = 14;
pub const KEY_DIGIT_8: GhosttyKey = GHOSTTY_KEY_DIGIT_8;
pub const GHOSTTY_KEY_DIGIT_9: GhosttyKey = 15;
pub const KEY_DIGIT_9: GhosttyKey = GHOSTTY_KEY_DIGIT_9;
pub const GHOSTTY_KEY_EQUAL: GhosttyKey = 16;
pub const KEY_EQUAL: GhosttyKey = GHOSTTY_KEY_EQUAL;
pub const GHOSTTY_KEY_INTL_BACKSLASH: GhosttyKey = 17;
pub const KEY_INTL_BACKSLASH: GhosttyKey = GHOSTTY_KEY_INTL_BACKSLASH;
pub const GHOSTTY_KEY_INTL_RO: GhosttyKey = 18;
pub const KEY_INTL_RO: GhosttyKey = GHOSTTY_KEY_INTL_RO;
pub const GHOSTTY_KEY_INTL_YEN: GhosttyKey = 19;
pub const KEY_INTL_YEN: GhosttyKey = GHOSTTY_KEY_INTL_YEN;
pub const GHOSTTY_KEY_A: GhosttyKey = 20;
pub const KEY_A: GhosttyKey = GHOSTTY_KEY_A;
pub const GHOSTTY_KEY_B: GhosttyKey = 21;
pub const KEY_B: GhosttyKey = GHOSTTY_KEY_B;
pub const GHOSTTY_KEY_C: GhosttyKey = 22;
pub const KEY_C: GhosttyKey = GHOSTTY_KEY_C;
pub const GHOSTTY_KEY_D: GhosttyKey = 23;
pub const KEY_D: GhosttyKey = GHOSTTY_KEY_D;
pub const GHOSTTY_KEY_E: GhosttyKey = 24;
pub const KEY_E: GhosttyKey = GHOSTTY_KEY_E;
pub const GHOSTTY_KEY_F: GhosttyKey = 25;
pub const KEY_F: GhosttyKey = GHOSTTY_KEY_F;
pub const GHOSTTY_KEY_G: GhosttyKey = 26;
pub const KEY_G: GhosttyKey = GHOSTTY_KEY_G;
pub const GHOSTTY_KEY_H: GhosttyKey = 27;
pub const KEY_H: GhosttyKey = GHOSTTY_KEY_H;
pub const GHOSTTY_KEY_I: GhosttyKey = 28;
pub const KEY_I: GhosttyKey = GHOSTTY_KEY_I;
pub const GHOSTTY_KEY_J: GhosttyKey = 29;
pub const KEY_J: GhosttyKey = GHOSTTY_KEY_J;
pub const GHOSTTY_KEY_K: GhosttyKey = 30;
pub const KEY_K: GhosttyKey = GHOSTTY_KEY_K;
pub const GHOSTTY_KEY_L: GhosttyKey = 31;
pub const KEY_L: GhosttyKey = GHOSTTY_KEY_L;
pub const GHOSTTY_KEY_M: GhosttyKey = 32;
pub const KEY_M: GhosttyKey = GHOSTTY_KEY_M;
pub const GHOSTTY_KEY_N: GhosttyKey = 33;
pub const KEY_N: GhosttyKey = GHOSTTY_KEY_N;
pub const GHOSTTY_KEY_O: GhosttyKey = 34;
pub const KEY_O: GhosttyKey = GHOSTTY_KEY_O;
pub const GHOSTTY_KEY_P: GhosttyKey = 35;
pub const KEY_P: GhosttyKey = GHOSTTY_KEY_P;
pub const GHOSTTY_KEY_Q: GhosttyKey = 36;
pub const KEY_Q: GhosttyKey = GHOSTTY_KEY_Q;
pub const GHOSTTY_KEY_R: GhosttyKey = 37;
pub const KEY_R: GhosttyKey = GHOSTTY_KEY_R;
pub const GHOSTTY_KEY_S: GhosttyKey = 38;
pub const KEY_S: GhosttyKey = GHOSTTY_KEY_S;
pub const GHOSTTY_KEY_T: GhosttyKey = 39;
pub const KEY_T: GhosttyKey = GHOSTTY_KEY_T;
pub const GHOSTTY_KEY_U: GhosttyKey = 40;
pub const KEY_U: GhosttyKey = GHOSTTY_KEY_U;
pub const GHOSTTY_KEY_V: GhosttyKey = 41;
pub const KEY_V: GhosttyKey = GHOSTTY_KEY_V;
pub const GHOSTTY_KEY_W: GhosttyKey = 42;
pub const KEY_W: GhosttyKey = GHOSTTY_KEY_W;
pub const GHOSTTY_KEY_X: GhosttyKey = 43;
pub const KEY_X: GhosttyKey = GHOSTTY_KEY_X;
pub const GHOSTTY_KEY_Y: GhosttyKey = 44;
pub const KEY_Y: GhosttyKey = GHOSTTY_KEY_Y;
pub const GHOSTTY_KEY_Z: GhosttyKey = 45;
pub const KEY_Z: GhosttyKey = GHOSTTY_KEY_Z;
pub const GHOSTTY_KEY_MINUS: GhosttyKey = 46;
pub const KEY_MINUS: GhosttyKey = GHOSTTY_KEY_MINUS;
pub const GHOSTTY_KEY_PERIOD: GhosttyKey = 47;
pub const KEY_PERIOD: GhosttyKey = GHOSTTY_KEY_PERIOD;
pub const GHOSTTY_KEY_QUOTE: GhosttyKey = 48;
pub const KEY_QUOTE: GhosttyKey = GHOSTTY_KEY_QUOTE;
pub const GHOSTTY_KEY_SEMICOLON: GhosttyKey = 49;
pub const KEY_SEMICOLON: GhosttyKey = GHOSTTY_KEY_SEMICOLON;
pub const GHOSTTY_KEY_SLASH: GhosttyKey = 50;
pub const KEY_SLASH: GhosttyKey = GHOSTTY_KEY_SLASH;
pub const GHOSTTY_KEY_ALT_LEFT: GhosttyKey = 51;
pub const KEY_ALT_LEFT: GhosttyKey = GHOSTTY_KEY_ALT_LEFT;
pub const GHOSTTY_KEY_ALT_RIGHT: GhosttyKey = 52;
pub const KEY_ALT_RIGHT: GhosttyKey = GHOSTTY_KEY_ALT_RIGHT;
pub const GHOSTTY_KEY_BACKSPACE: GhosttyKey = 53;
pub const KEY_BACKSPACE: GhosttyKey = GHOSTTY_KEY_BACKSPACE;
pub const GHOSTTY_KEY_CAPS_LOCK: GhosttyKey = 54;
pub const KEY_CAPS_LOCK: GhosttyKey = GHOSTTY_KEY_CAPS_LOCK;
pub const GHOSTTY_KEY_CONTEXT_MENU: GhosttyKey = 55;
pub const KEY_CONTEXT_MENU: GhosttyKey = GHOSTTY_KEY_CONTEXT_MENU;
pub const GHOSTTY_KEY_CONTROL_LEFT: GhosttyKey = 56;
pub const KEY_CONTROL_LEFT: GhosttyKey = GHOSTTY_KEY_CONTROL_LEFT;
pub const GHOSTTY_KEY_CONTROL_RIGHT: GhosttyKey = 57;
pub const KEY_CONTROL_RIGHT: GhosttyKey = GHOSTTY_KEY_CONTROL_RIGHT;
pub const GHOSTTY_KEY_ENTER: GhosttyKey = 58;
pub const KEY_ENTER: GhosttyKey = GHOSTTY_KEY_ENTER;
pub const GHOSTTY_KEY_META_LEFT: GhosttyKey = 59;
pub const KEY_META_LEFT: GhosttyKey = GHOSTTY_KEY_META_LEFT;
pub const GHOSTTY_KEY_META_RIGHT: GhosttyKey = 60;
pub const KEY_META_RIGHT: GhosttyKey = GHOSTTY_KEY_META_RIGHT;
pub const GHOSTTY_KEY_SHIFT_LEFT: GhosttyKey = 61;
pub const KEY_SHIFT_LEFT: GhosttyKey = GHOSTTY_KEY_SHIFT_LEFT;
pub const GHOSTTY_KEY_SHIFT_RIGHT: GhosttyKey = 62;
pub const KEY_SHIFT_RIGHT: GhosttyKey = GHOSTTY_KEY_SHIFT_RIGHT;
pub const GHOSTTY_KEY_SPACE: GhosttyKey = 63;
pub const KEY_SPACE: GhosttyKey = GHOSTTY_KEY_SPACE;
pub const GHOSTTY_KEY_TAB: GhosttyKey = 64;
pub const KEY_TAB: GhosttyKey = GHOSTTY_KEY_TAB;
pub const GHOSTTY_KEY_CONVERT: GhosttyKey = 65;
pub const KEY_CONVERT: GhosttyKey = GHOSTTY_KEY_CONVERT;
pub const GHOSTTY_KEY_KANA_MODE: GhosttyKey = 66;
pub const KEY_KANA_MODE: GhosttyKey = GHOSTTY_KEY_KANA_MODE;
pub const GHOSTTY_KEY_NON_CONVERT: GhosttyKey = 67;
pub const KEY_NON_CONVERT: GhosttyKey = GHOSTTY_KEY_NON_CONVERT;
pub const GHOSTTY_KEY_DELETE: GhosttyKey = 68;
pub const KEY_DELETE: GhosttyKey = GHOSTTY_KEY_DELETE;
pub const GHOSTTY_KEY_END: GhosttyKey = 69;
pub const KEY_END: GhosttyKey = GHOSTTY_KEY_END;
pub const GHOSTTY_KEY_HELP: GhosttyKey = 70;
pub const KEY_HELP: GhosttyKey = GHOSTTY_KEY_HELP;
pub const GHOSTTY_KEY_HOME: GhosttyKey = 71;
pub const KEY_HOME: GhosttyKey = GHOSTTY_KEY_HOME;
pub const GHOSTTY_KEY_INSERT: GhosttyKey = 72;
pub const KEY_INSERT: GhosttyKey = GHOSTTY_KEY_INSERT;
pub const GHOSTTY_KEY_PAGE_DOWN: GhosttyKey = 73;
pub const KEY_PAGE_DOWN: GhosttyKey = GHOSTTY_KEY_PAGE_DOWN;
pub const GHOSTTY_KEY_PAGE_UP: GhosttyKey = 74;
pub const KEY_PAGE_UP: GhosttyKey = GHOSTTY_KEY_PAGE_UP;
pub const GHOSTTY_KEY_ARROW_DOWN: GhosttyKey = 75;
pub const KEY_ARROW_DOWN: GhosttyKey = GHOSTTY_KEY_ARROW_DOWN;
pub const GHOSTTY_KEY_ARROW_LEFT: GhosttyKey = 76;
pub const KEY_ARROW_LEFT: GhosttyKey = GHOSTTY_KEY_ARROW_LEFT;
pub const GHOSTTY_KEY_ARROW_RIGHT: GhosttyKey = 77;
pub const KEY_ARROW_RIGHT: GhosttyKey = GHOSTTY_KEY_ARROW_RIGHT;
pub const GHOSTTY_KEY_ARROW_UP: GhosttyKey = 78;
pub const KEY_ARROW_UP: GhosttyKey = GHOSTTY_KEY_ARROW_UP;
pub const GHOSTTY_KEY_NUM_LOCK: GhosttyKey = 79;
pub const KEY_NUM_LOCK: GhosttyKey = GHOSTTY_KEY_NUM_LOCK;
pub const GHOSTTY_KEY_NUMPAD_0: GhosttyKey = 80;
pub const KEY_NUMPAD_0: GhosttyKey = GHOSTTY_KEY_NUMPAD_0;
pub const GHOSTTY_KEY_NUMPAD_1: GhosttyKey = 81;
pub const KEY_NUMPAD_1: GhosttyKey = GHOSTTY_KEY_NUMPAD_1;
pub const GHOSTTY_KEY_NUMPAD_2: GhosttyKey = 82;
pub const KEY_NUMPAD_2: GhosttyKey = GHOSTTY_KEY_NUMPAD_2;
pub const GHOSTTY_KEY_NUMPAD_3: GhosttyKey = 83;
pub const KEY_NUMPAD_3: GhosttyKey = GHOSTTY_KEY_NUMPAD_3;
pub const GHOSTTY_KEY_NUMPAD_4: GhosttyKey = 84;
pub const KEY_NUMPAD_4: GhosttyKey = GHOSTTY_KEY_NUMPAD_4;
pub const GHOSTTY_KEY_NUMPAD_5: GhosttyKey = 85;
pub const KEY_NUMPAD_5: GhosttyKey = GHOSTTY_KEY_NUMPAD_5;
pub const GHOSTTY_KEY_NUMPAD_6: GhosttyKey = 86;
pub const KEY_NUMPAD_6: GhosttyKey = GHOSTTY_KEY_NUMPAD_6;
pub const GHOSTTY_KEY_NUMPAD_7: GhosttyKey = 87;
pub const KEY_NUMPAD_7: GhosttyKey = GHOSTTY_KEY_NUMPAD_7;
pub const GHOSTTY_KEY_NUMPAD_8: GhosttyKey = 88;
pub const KEY_NUMPAD_8: GhosttyKey = GHOSTTY_KEY_NUMPAD_8;
pub const GHOSTTY_KEY_NUMPAD_9: GhosttyKey = 89;
pub const KEY_NUMPAD_9: GhosttyKey = GHOSTTY_KEY_NUMPAD_9;
pub const GHOSTTY_KEY_NUMPAD_ADD: GhosttyKey = 90;
pub const KEY_NUMPAD_ADD: GhosttyKey = GHOSTTY_KEY_NUMPAD_ADD;
pub const GHOSTTY_KEY_NUMPAD_BACKSPACE: GhosttyKey = 91;
pub const KEY_NUMPAD_BACKSPACE: GhosttyKey = GHOSTTY_KEY_NUMPAD_BACKSPACE;
pub const GHOSTTY_KEY_NUMPAD_CLEAR: GhosttyKey = 92;
pub const KEY_NUMPAD_CLEAR: GhosttyKey = GHOSTTY_KEY_NUMPAD_CLEAR;
pub const GHOSTTY_KEY_NUMPAD_CLEAR_ENTRY: GhosttyKey = 93;
pub const KEY_NUMPAD_CLEAR_ENTRY: GhosttyKey = GHOSTTY_KEY_NUMPAD_CLEAR_ENTRY;
pub const GHOSTTY_KEY_NUMPAD_COMMA: GhosttyKey = 94;
pub const KEY_NUMPAD_COMMA: GhosttyKey = GHOSTTY_KEY_NUMPAD_COMMA;
pub const GHOSTTY_KEY_NUMPAD_DECIMAL: GhosttyKey = 95;
pub const KEY_NUMPAD_DECIMAL: GhosttyKey = GHOSTTY_KEY_NUMPAD_DECIMAL;
pub const GHOSTTY_KEY_NUMPAD_DIVIDE: GhosttyKey = 96;
pub const KEY_NUMPAD_DIVIDE: GhosttyKey = GHOSTTY_KEY_NUMPAD_DIVIDE;
pub const GHOSTTY_KEY_NUMPAD_ENTER: GhosttyKey = 97;
pub const KEY_NUMPAD_ENTER: GhosttyKey = GHOSTTY_KEY_NUMPAD_ENTER;
pub const GHOSTTY_KEY_NUMPAD_EQUAL: GhosttyKey = 98;
pub const KEY_NUMPAD_EQUAL: GhosttyKey = GHOSTTY_KEY_NUMPAD_EQUAL;
pub const GHOSTTY_KEY_NUMPAD_MEMORY_ADD: GhosttyKey = 99;
pub const KEY_NUMPAD_MEMORY_ADD: GhosttyKey = GHOSTTY_KEY_NUMPAD_MEMORY_ADD;
pub const GHOSTTY_KEY_NUMPAD_MEMORY_CLEAR: GhosttyKey = 100;
pub const KEY_NUMPAD_MEMORY_CLEAR: GhosttyKey = GHOSTTY_KEY_NUMPAD_MEMORY_CLEAR;
pub const GHOSTTY_KEY_NUMPAD_MEMORY_RECALL: GhosttyKey = 101;
pub const KEY_NUMPAD_MEMORY_RECALL: GhosttyKey = GHOSTTY_KEY_NUMPAD_MEMORY_RECALL;
pub const GHOSTTY_KEY_NUMPAD_MEMORY_STORE: GhosttyKey = 102;
pub const KEY_NUMPAD_MEMORY_STORE: GhosttyKey = GHOSTTY_KEY_NUMPAD_MEMORY_STORE;
pub const GHOSTTY_KEY_NUMPAD_MEMORY_SUBTRACT: GhosttyKey = 103;
pub const KEY_NUMPAD_MEMORY_SUBTRACT: GhosttyKey = GHOSTTY_KEY_NUMPAD_MEMORY_SUBTRACT;
pub const GHOSTTY_KEY_NUMPAD_MULTIPLY: GhosttyKey = 104;
pub const KEY_NUMPAD_MULTIPLY: GhosttyKey = GHOSTTY_KEY_NUMPAD_MULTIPLY;
pub const GHOSTTY_KEY_NUMPAD_PAREN_LEFT: GhosttyKey = 105;
pub const KEY_NUMPAD_PAREN_LEFT: GhosttyKey = GHOSTTY_KEY_NUMPAD_PAREN_LEFT;
pub const GHOSTTY_KEY_NUMPAD_PAREN_RIGHT: GhosttyKey = 106;
pub const KEY_NUMPAD_PAREN_RIGHT: GhosttyKey = GHOSTTY_KEY_NUMPAD_PAREN_RIGHT;
pub const GHOSTTY_KEY_NUMPAD_SUBTRACT: GhosttyKey = 107;
pub const KEY_NUMPAD_SUBTRACT: GhosttyKey = GHOSTTY_KEY_NUMPAD_SUBTRACT;
pub const GHOSTTY_KEY_NUMPAD_SEPARATOR: GhosttyKey = 108;
pub const KEY_NUMPAD_SEPARATOR: GhosttyKey = GHOSTTY_KEY_NUMPAD_SEPARATOR;
pub const GHOSTTY_KEY_NUMPAD_UP: GhosttyKey = 109;
pub const KEY_NUMPAD_UP: GhosttyKey = GHOSTTY_KEY_NUMPAD_UP;
pub const GHOSTTY_KEY_NUMPAD_DOWN: GhosttyKey = 110;
pub const KEY_NUMPAD_DOWN: GhosttyKey = GHOSTTY_KEY_NUMPAD_DOWN;
pub const GHOSTTY_KEY_NUMPAD_RIGHT: GhosttyKey = 111;
pub const KEY_NUMPAD_RIGHT: GhosttyKey = GHOSTTY_KEY_NUMPAD_RIGHT;
pub const GHOSTTY_KEY_NUMPAD_LEFT: GhosttyKey = 112;
pub const KEY_NUMPAD_LEFT: GhosttyKey = GHOSTTY_KEY_NUMPAD_LEFT;
pub const GHOSTTY_KEY_NUMPAD_BEGIN: GhosttyKey = 113;
pub const KEY_NUMPAD_BEGIN: GhosttyKey = GHOSTTY_KEY_NUMPAD_BEGIN;
pub const GHOSTTY_KEY_NUMPAD_HOME: GhosttyKey = 114;
pub const KEY_NUMPAD_HOME: GhosttyKey = GHOSTTY_KEY_NUMPAD_HOME;
pub const GHOSTTY_KEY_NUMPAD_END: GhosttyKey = 115;
pub const KEY_NUMPAD_END: GhosttyKey = GHOSTTY_KEY_NUMPAD_END;
pub const GHOSTTY_KEY_NUMPAD_INSERT: GhosttyKey = 116;
pub const KEY_NUMPAD_INSERT: GhosttyKey = GHOSTTY_KEY_NUMPAD_INSERT;
pub const GHOSTTY_KEY_NUMPAD_DELETE: GhosttyKey = 117;
pub const KEY_NUMPAD_DELETE: GhosttyKey = GHOSTTY_KEY_NUMPAD_DELETE;
pub const GHOSTTY_KEY_NUMPAD_PAGE_UP: GhosttyKey = 118;
pub const KEY_NUMPAD_PAGE_UP: GhosttyKey = GHOSTTY_KEY_NUMPAD_PAGE_UP;
pub const GHOSTTY_KEY_NUMPAD_PAGE_DOWN: GhosttyKey = 119;
pub const KEY_NUMPAD_PAGE_DOWN: GhosttyKey = GHOSTTY_KEY_NUMPAD_PAGE_DOWN;
pub const GHOSTTY_KEY_ESCAPE: GhosttyKey = 120;
pub const KEY_ESCAPE: GhosttyKey = GHOSTTY_KEY_ESCAPE;
pub const GHOSTTY_KEY_F1: GhosttyKey = 121;
pub const KEY_F1: GhosttyKey = GHOSTTY_KEY_F1;
pub const GHOSTTY_KEY_F2: GhosttyKey = 122;
pub const KEY_F2: GhosttyKey = GHOSTTY_KEY_F2;
pub const GHOSTTY_KEY_F3: GhosttyKey = 123;
pub const KEY_F3: GhosttyKey = GHOSTTY_KEY_F3;
pub const GHOSTTY_KEY_F4: GhosttyKey = 124;
pub const KEY_F4: GhosttyKey = GHOSTTY_KEY_F4;
pub const GHOSTTY_KEY_F5: GhosttyKey = 125;
pub const KEY_F5: GhosttyKey = GHOSTTY_KEY_F5;
pub const GHOSTTY_KEY_F6: GhosttyKey = 126;
pub const KEY_F6: GhosttyKey = GHOSTTY_KEY_F6;
pub const GHOSTTY_KEY_F7: GhosttyKey = 127;
pub const KEY_F7: GhosttyKey = GHOSTTY_KEY_F7;
pub const GHOSTTY_KEY_F8: GhosttyKey = 128;
pub const KEY_F8: GhosttyKey = GHOSTTY_KEY_F8;
pub const GHOSTTY_KEY_F9: GhosttyKey = 129;
pub const KEY_F9: GhosttyKey = GHOSTTY_KEY_F9;
pub const GHOSTTY_KEY_F10: GhosttyKey = 130;
pub const KEY_F10: GhosttyKey = GHOSTTY_KEY_F10;
pub const GHOSTTY_KEY_F11: GhosttyKey = 131;
pub const KEY_F11: GhosttyKey = GHOSTTY_KEY_F11;
pub const GHOSTTY_KEY_F12: GhosttyKey = 132;
pub const KEY_F12: GhosttyKey = GHOSTTY_KEY_F12;
pub const GHOSTTY_KEY_F13: GhosttyKey = 133;
pub const KEY_F13: GhosttyKey = GHOSTTY_KEY_F13;
pub const GHOSTTY_KEY_F14: GhosttyKey = 134;
pub const KEY_F14: GhosttyKey = GHOSTTY_KEY_F14;
pub const GHOSTTY_KEY_F15: GhosttyKey = 135;
pub const KEY_F15: GhosttyKey = GHOSTTY_KEY_F15;
pub const GHOSTTY_KEY_F16: GhosttyKey = 136;
pub const KEY_F16: GhosttyKey = GHOSTTY_KEY_F16;
pub const GHOSTTY_KEY_F17: GhosttyKey = 137;
pub const KEY_F17: GhosttyKey = GHOSTTY_KEY_F17;
pub const GHOSTTY_KEY_F18: GhosttyKey = 138;
pub const KEY_F18: GhosttyKey = GHOSTTY_KEY_F18;
pub const GHOSTTY_KEY_F19: GhosttyKey = 139;
pub const KEY_F19: GhosttyKey = GHOSTTY_KEY_F19;
pub const GHOSTTY_KEY_F20: GhosttyKey = 140;
pub const KEY_F20: GhosttyKey = GHOSTTY_KEY_F20;
pub const GHOSTTY_KEY_F21: GhosttyKey = 141;
pub const KEY_F21: GhosttyKey = GHOSTTY_KEY_F21;
pub const GHOSTTY_KEY_F22: GhosttyKey = 142;
pub const KEY_F22: GhosttyKey = GHOSTTY_KEY_F22;
pub const GHOSTTY_KEY_F23: GhosttyKey = 143;
pub const KEY_F23: GhosttyKey = GHOSTTY_KEY_F23;
pub const GHOSTTY_KEY_F24: GhosttyKey = 144;
pub const KEY_F24: GhosttyKey = GHOSTTY_KEY_F24;
pub const GHOSTTY_KEY_F25: GhosttyKey = 145;
pub const KEY_F25: GhosttyKey = GHOSTTY_KEY_F25;
pub const GHOSTTY_KEY_FN: GhosttyKey = 146;
pub const KEY_FN: GhosttyKey = GHOSTTY_KEY_FN;
pub const GHOSTTY_KEY_FN_LOCK: GhosttyKey = 147;
pub const KEY_FN_LOCK: GhosttyKey = GHOSTTY_KEY_FN_LOCK;
pub const GHOSTTY_KEY_PRINT_SCREEN: GhosttyKey = 148;
pub const KEY_PRINT_SCREEN: GhosttyKey = GHOSTTY_KEY_PRINT_SCREEN;
pub const GHOSTTY_KEY_SCROLL_LOCK: GhosttyKey = 149;
pub const KEY_SCROLL_LOCK: GhosttyKey = GHOSTTY_KEY_SCROLL_LOCK;
pub const GHOSTTY_KEY_PAUSE: GhosttyKey = 150;
pub const KEY_PAUSE: GhosttyKey = GHOSTTY_KEY_PAUSE;
pub const GHOSTTY_KEY_BROWSER_BACK: GhosttyKey = 151;
pub const KEY_BROWSER_BACK: GhosttyKey = GHOSTTY_KEY_BROWSER_BACK;
pub const GHOSTTY_KEY_BROWSER_FAVORITES: GhosttyKey = 152;
pub const KEY_BROWSER_FAVORITES: GhosttyKey = GHOSTTY_KEY_BROWSER_FAVORITES;
pub const GHOSTTY_KEY_BROWSER_FORWARD: GhosttyKey = 153;
pub const KEY_BROWSER_FORWARD: GhosttyKey = GHOSTTY_KEY_BROWSER_FORWARD;
pub const GHOSTTY_KEY_BROWSER_HOME: GhosttyKey = 154;
pub const KEY_BROWSER_HOME: GhosttyKey = GHOSTTY_KEY_BROWSER_HOME;
pub const GHOSTTY_KEY_BROWSER_REFRESH: GhosttyKey = 155;
pub const KEY_BROWSER_REFRESH: GhosttyKey = GHOSTTY_KEY_BROWSER_REFRESH;
pub const GHOSTTY_KEY_BROWSER_SEARCH: GhosttyKey = 156;
pub const KEY_BROWSER_SEARCH: GhosttyKey = GHOSTTY_KEY_BROWSER_SEARCH;
pub const GHOSTTY_KEY_BROWSER_STOP: GhosttyKey = 157;
pub const KEY_BROWSER_STOP: GhosttyKey = GHOSTTY_KEY_BROWSER_STOP;
pub const GHOSTTY_KEY_EJECT: GhosttyKey = 158;
pub const KEY_EJECT: GhosttyKey = GHOSTTY_KEY_EJECT;
pub const GHOSTTY_KEY_LAUNCH_APP_1: GhosttyKey = 159;
pub const KEY_LAUNCH_APP_1: GhosttyKey = GHOSTTY_KEY_LAUNCH_APP_1;
pub const GHOSTTY_KEY_LAUNCH_APP_2: GhosttyKey = 160;
pub const KEY_LAUNCH_APP_2: GhosttyKey = GHOSTTY_KEY_LAUNCH_APP_2;
pub const GHOSTTY_KEY_LAUNCH_MAIL: GhosttyKey = 161;
pub const KEY_LAUNCH_MAIL: GhosttyKey = GHOSTTY_KEY_LAUNCH_MAIL;
pub const GHOSTTY_KEY_MEDIA_PLAY_PAUSE: GhosttyKey = 162;
pub const KEY_MEDIA_PLAY_PAUSE: GhosttyKey = GHOSTTY_KEY_MEDIA_PLAY_PAUSE;
pub const GHOSTTY_KEY_MEDIA_SELECT: GhosttyKey = 163;
pub const KEY_MEDIA_SELECT: GhosttyKey = GHOSTTY_KEY_MEDIA_SELECT;
pub const GHOSTTY_KEY_MEDIA_STOP: GhosttyKey = 164;
pub const KEY_MEDIA_STOP: GhosttyKey = GHOSTTY_KEY_MEDIA_STOP;
pub const GHOSTTY_KEY_MEDIA_TRACK_NEXT: GhosttyKey = 165;
pub const KEY_MEDIA_TRACK_NEXT: GhosttyKey = GHOSTTY_KEY_MEDIA_TRACK_NEXT;
pub const GHOSTTY_KEY_MEDIA_TRACK_PREVIOUS: GhosttyKey = 166;
pub const KEY_MEDIA_TRACK_PREVIOUS: GhosttyKey = GHOSTTY_KEY_MEDIA_TRACK_PREVIOUS;
pub const GHOSTTY_KEY_POWER: GhosttyKey = 167;
pub const KEY_POWER: GhosttyKey = GHOSTTY_KEY_POWER;
pub const GHOSTTY_KEY_SLEEP: GhosttyKey = 168;
pub const KEY_SLEEP: GhosttyKey = GHOSTTY_KEY_SLEEP;
pub const GHOSTTY_KEY_AUDIO_VOLUME_DOWN: GhosttyKey = 169;
pub const KEY_AUDIO_VOLUME_DOWN: GhosttyKey = GHOSTTY_KEY_AUDIO_VOLUME_DOWN;
pub const GHOSTTY_KEY_AUDIO_VOLUME_MUTE: GhosttyKey = 170;
pub const KEY_AUDIO_VOLUME_MUTE: GhosttyKey = GHOSTTY_KEY_AUDIO_VOLUME_MUTE;
pub const GHOSTTY_KEY_AUDIO_VOLUME_UP: GhosttyKey = 171;
pub const KEY_AUDIO_VOLUME_UP: GhosttyKey = GHOSTTY_KEY_AUDIO_VOLUME_UP;
pub const GHOSTTY_KEY_WAKE_UP: GhosttyKey = 172;
pub const KEY_WAKE_UP: GhosttyKey = GHOSTTY_KEY_WAKE_UP;
pub const GHOSTTY_KEY_COPY: GhosttyKey = 173;
pub const KEY_COPY: GhosttyKey = GHOSTTY_KEY_COPY;
pub const GHOSTTY_KEY_CUT: GhosttyKey = 174;
pub const KEY_CUT: GhosttyKey = GHOSTTY_KEY_CUT;
pub const GHOSTTY_KEY_PASTE: GhosttyKey = 175;
pub const KEY_PASTE: GhosttyKey = GHOSTTY_KEY_PASTE;
pub const GHOSTTY_KEY_MAX_VALUE: GhosttyKey = 2147483647;
pub const KEY_MAX_VALUE: GhosttyKey = GHOSTTY_KEY_MAX_VALUE;

// GhosttyKeyAction (C prefix GHOSTTY_KEY_ACTION_)
pub const GHOSTTY_KEY_ACTION_RELEASE: GhosttyKeyAction = 0;
pub const KEY_ACTION_RELEASE: GhosttyKeyAction = GHOSTTY_KEY_ACTION_RELEASE;
pub const GHOSTTY_KEY_ACTION_PRESS: GhosttyKeyAction = 1;
pub const KEY_ACTION_PRESS: GhosttyKeyAction = GHOSTTY_KEY_ACTION_PRESS;
pub const GHOSTTY_KEY_ACTION_REPEAT: GhosttyKeyAction = 2;
pub const KEY_ACTION_REPEAT: GhosttyKeyAction = GHOSTTY_KEY_ACTION_REPEAT;
pub const GHOSTTY_KEY_ACTION_MAX_VALUE: GhosttyKeyAction = 2147483647;
pub const KEY_ACTION_MAX_VALUE: GhosttyKeyAction = GHOSTTY_KEY_ACTION_MAX_VALUE;

// GhosttyKeyEncoderOption (C prefix GHOSTTY_KEY_ENCODER_OPT_)
pub const GHOSTTY_KEY_ENCODER_OPT_INVALID: GhosttyKeyEncoderOption = 0;
pub const KEY_ENCODER_OPT_INVALID: GhosttyKeyEncoderOption = GHOSTTY_KEY_ENCODER_OPT_INVALID;
pub const GHOSTTY_KEY_ENCODER_OPT_CURSOR_KEY_APPLICATION: GhosttyKeyEncoderOption = 1;
pub const KEY_ENCODER_OPT_CURSOR_KEY_APPLICATION: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_CURSOR_KEY_APPLICATION;
pub const GHOSTTY_KEY_ENCODER_OPT_KEYPAD_KEY_APPLICATION: GhosttyKeyEncoderOption = 2;
pub const KEY_ENCODER_OPT_KEYPAD_KEY_APPLICATION: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_KEYPAD_KEY_APPLICATION;
pub const GHOSTTY_KEY_ENCODER_OPT_IGNORE_KEYPAD_WITH_NUMLOCK: GhosttyKeyEncoderOption = 3;
pub const KEY_ENCODER_OPT_IGNORE_KEYPAD_WITH_NUMLOCK: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_IGNORE_KEYPAD_WITH_NUMLOCK;
pub const GHOSTTY_KEY_ENCODER_OPT_ALT_ESC_PREFIX: GhosttyKeyEncoderOption = 4;
pub const KEY_ENCODER_OPT_ALT_ESC_PREFIX: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_ALT_ESC_PREFIX;
pub const GHOSTTY_KEY_ENCODER_OPT_MODIFY_OTHER_KEYS_STATE_2: GhosttyKeyEncoderOption = 5;
pub const KEY_ENCODER_OPT_MODIFY_OTHER_KEYS_STATE_2: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_MODIFY_OTHER_KEYS_STATE_2;
pub const GHOSTTY_KEY_ENCODER_OPT_KITTY_FLAGS: GhosttyKeyEncoderOption = 6;
pub const KEY_ENCODER_OPT_KITTY_FLAGS: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_KITTY_FLAGS;
pub const GHOSTTY_KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT: GhosttyKeyEncoderOption = 7;
pub const KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT;
pub const GHOSTTY_KEY_ENCODER_OPT_BACKARROW_KEY_MODE: GhosttyKeyEncoderOption = 8;
pub const KEY_ENCODER_OPT_BACKARROW_KEY_MODE: GhosttyKeyEncoderOption =
    GHOSTTY_KEY_ENCODER_OPT_BACKARROW_KEY_MODE;
pub const GHOSTTY_KEY_ENCODER_OPT_MAX_VALUE: GhosttyKeyEncoderOption = 2147483647;
pub const KEY_ENCODER_OPT_MAX_VALUE: GhosttyKeyEncoderOption = GHOSTTY_KEY_ENCODER_OPT_MAX_VALUE;

// GhosttyKittyGraphicsData (C prefix GHOSTTY_KITTY_GRAPHICS_DATA_)
pub const GHOSTTY_KITTY_GRAPHICS_DATA_INVALID: GhosttyKittyGraphicsData = 0;
pub const KITTY_GRAPHICS_DATA_INVALID: GhosttyKittyGraphicsData =
    GHOSTTY_KITTY_GRAPHICS_DATA_INVALID;
pub const GHOSTTY_KITTY_GRAPHICS_DATA_PLACEMENT_ITERATOR: GhosttyKittyGraphicsData = 1;
pub const KITTY_GRAPHICS_DATA_PLACEMENT_ITERATOR: GhosttyKittyGraphicsData =
    GHOSTTY_KITTY_GRAPHICS_DATA_PLACEMENT_ITERATOR;
pub const GHOSTTY_KITTY_GRAPHICS_DATA_GENERATION: GhosttyKittyGraphicsData = 2;
pub const KITTY_GRAPHICS_DATA_GENERATION: GhosttyKittyGraphicsData =
    GHOSTTY_KITTY_GRAPHICS_DATA_GENERATION;
pub const GHOSTTY_KITTY_GRAPHICS_DATA_MAX_VALUE: GhosttyKittyGraphicsData = 2147483647;
pub const KITTY_GRAPHICS_DATA_MAX_VALUE: GhosttyKittyGraphicsData =
    GHOSTTY_KITTY_GRAPHICS_DATA_MAX_VALUE;

// GhosttyKittyGraphicsImageData (C prefix GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_)
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_INVALID: GhosttyKittyGraphicsImageData = 0;
pub const KITTY_IMAGE_DATA_INVALID: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_INVALID;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_ID: GhosttyKittyGraphicsImageData = 1;
pub const KITTY_IMAGE_DATA_ID: GhosttyKittyGraphicsImageData = GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_ID;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_NUMBER: GhosttyKittyGraphicsImageData = 2;
pub const KITTY_IMAGE_DATA_NUMBER: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_NUMBER;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_WIDTH: GhosttyKittyGraphicsImageData = 3;
pub const KITTY_IMAGE_DATA_WIDTH: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_WIDTH;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_HEIGHT: GhosttyKittyGraphicsImageData = 4;
pub const KITTY_IMAGE_DATA_HEIGHT: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_HEIGHT;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_FORMAT: GhosttyKittyGraphicsImageData = 5;
pub const KITTY_IMAGE_DATA_FORMAT: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_FORMAT;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_COMPRESSION: GhosttyKittyGraphicsImageData = 6;
pub const KITTY_IMAGE_DATA_COMPRESSION: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_COMPRESSION;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_PIXELS: GhosttyKittyGraphicsImageData = 7;
pub const KITTY_IMAGE_DATA_PIXELS: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_PIXELS;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_EXPECTED_LEN: GhosttyKittyGraphicsImageData = 8;
pub const KITTY_IMAGE_DATA_EXPECTED_LEN: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_EXPECTED_LEN;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_GENERATION: GhosttyKittyGraphicsImageData = 9;
pub const KITTY_IMAGE_DATA_GENERATION: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_GENERATION;
pub const GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_MAX_VALUE: GhosttyKittyGraphicsImageData = 2147483647;
pub const KITTY_IMAGE_DATA_MAX_VALUE: GhosttyKittyGraphicsImageData =
    GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_MAX_VALUE;

// GhosttyKittyGraphicsPlacementData (C prefix GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_)
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_INVALID: GhosttyKittyGraphicsPlacementData = 0;
pub const KITTY_PLACEMENT_DATA_INVALID: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_INVALID;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_IMAGE_ID: GhosttyKittyGraphicsPlacementData = 1;
pub const KITTY_PLACEMENT_DATA_IMAGE_ID: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_IMAGE_ID;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_PLACEMENT_ID: GhosttyKittyGraphicsPlacementData = 2;
pub const KITTY_PLACEMENT_DATA_PLACEMENT_ID: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_PLACEMENT_ID;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_IS_VIRTUAL: GhosttyKittyGraphicsPlacementData = 3;
pub const KITTY_PLACEMENT_DATA_IS_VIRTUAL: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_IS_VIRTUAL;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_X_OFFSET: GhosttyKittyGraphicsPlacementData = 4;
pub const KITTY_PLACEMENT_DATA_X_OFFSET: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_X_OFFSET;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_Y_OFFSET: GhosttyKittyGraphicsPlacementData = 5;
pub const KITTY_PLACEMENT_DATA_Y_OFFSET: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_Y_OFFSET;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_X: GhosttyKittyGraphicsPlacementData = 6;
pub const KITTY_PLACEMENT_DATA_SOURCE_X: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_X;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_Y: GhosttyKittyGraphicsPlacementData = 7;
pub const KITTY_PLACEMENT_DATA_SOURCE_Y: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_Y;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_WIDTH: GhosttyKittyGraphicsPlacementData = 8;
pub const KITTY_PLACEMENT_DATA_SOURCE_WIDTH: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_WIDTH;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_HEIGHT: GhosttyKittyGraphicsPlacementData =
    9;
pub const KITTY_PLACEMENT_DATA_SOURCE_HEIGHT: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_HEIGHT;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_COLUMNS: GhosttyKittyGraphicsPlacementData = 10;
pub const KITTY_PLACEMENT_DATA_COLUMNS: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_COLUMNS;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_ROWS: GhosttyKittyGraphicsPlacementData = 11;
pub const KITTY_PLACEMENT_DATA_ROWS: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_ROWS;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_Z: GhosttyKittyGraphicsPlacementData = 12;
pub const KITTY_PLACEMENT_DATA_Z: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_Z;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_MAX_VALUE: GhosttyKittyGraphicsPlacementData =
    2147483647;
pub const KITTY_PLACEMENT_DATA_MAX_VALUE: GhosttyKittyGraphicsPlacementData =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_MAX_VALUE;

// GhosttyKittyGraphicsPlacementIteratorOption (C prefix GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_)
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_INVALID:
    GhosttyKittyGraphicsPlacementIteratorOption = 0;
pub const KITTY_PLACEMENT_ITERATOR_OPT_INVALID: GhosttyKittyGraphicsPlacementIteratorOption =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_INVALID;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_LAYER:
    GhosttyKittyGraphicsPlacementIteratorOption = 1;
pub const KITTY_PLACEMENT_ITERATOR_OPT_LAYER: GhosttyKittyGraphicsPlacementIteratorOption =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_LAYER;
pub const GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_MAX_VALUE:
    GhosttyKittyGraphicsPlacementIteratorOption = 2147483647;
pub const KITTY_PLACEMENT_ITERATOR_OPT_MAX_VALUE: GhosttyKittyGraphicsPlacementIteratorOption =
    GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_MAX_VALUE;

// GhosttyKittyImageCompression (C prefix GHOSTTY_KITTY_IMAGE_COMPRESSION_)
pub const GHOSTTY_KITTY_IMAGE_COMPRESSION_NONE: GhosttyKittyImageCompression = 0;
pub const KITTY_IMAGE_COMPRESSION_NONE: GhosttyKittyImageCompression =
    GHOSTTY_KITTY_IMAGE_COMPRESSION_NONE;
pub const GHOSTTY_KITTY_IMAGE_COMPRESSION_ZLIB_DEFLATE: GhosttyKittyImageCompression = 1;
pub const KITTY_IMAGE_COMPRESSION_ZLIB_DEFLATE: GhosttyKittyImageCompression =
    GHOSTTY_KITTY_IMAGE_COMPRESSION_ZLIB_DEFLATE;
pub const GHOSTTY_KITTY_IMAGE_COMPRESSION_MAX_VALUE: GhosttyKittyImageCompression = 2147483647;
pub const KITTY_IMAGE_COMPRESSION_MAX_VALUE: GhosttyKittyImageCompression =
    GHOSTTY_KITTY_IMAGE_COMPRESSION_MAX_VALUE;

// GhosttyKittyImageFormat (C prefix GHOSTTY_KITTY_IMAGE_FORMAT_)
pub const GHOSTTY_KITTY_IMAGE_FORMAT_RGB: GhosttyKittyImageFormat = 0;
pub const KITTY_IMAGE_FORMAT_RGB: GhosttyKittyImageFormat = GHOSTTY_KITTY_IMAGE_FORMAT_RGB;
pub const GHOSTTY_KITTY_IMAGE_FORMAT_RGBA: GhosttyKittyImageFormat = 1;
pub const KITTY_IMAGE_FORMAT_RGBA: GhosttyKittyImageFormat = GHOSTTY_KITTY_IMAGE_FORMAT_RGBA;
pub const GHOSTTY_KITTY_IMAGE_FORMAT_PNG: GhosttyKittyImageFormat = 2;
pub const KITTY_IMAGE_FORMAT_PNG: GhosttyKittyImageFormat = GHOSTTY_KITTY_IMAGE_FORMAT_PNG;
pub const GHOSTTY_KITTY_IMAGE_FORMAT_GRAY_ALPHA: GhosttyKittyImageFormat = 3;
pub const KITTY_IMAGE_FORMAT_GRAY_ALPHA: GhosttyKittyImageFormat =
    GHOSTTY_KITTY_IMAGE_FORMAT_GRAY_ALPHA;
pub const GHOSTTY_KITTY_IMAGE_FORMAT_GRAY: GhosttyKittyImageFormat = 4;
pub const KITTY_IMAGE_FORMAT_GRAY: GhosttyKittyImageFormat = GHOSTTY_KITTY_IMAGE_FORMAT_GRAY;
pub const GHOSTTY_KITTY_IMAGE_FORMAT_MAX_VALUE: GhosttyKittyImageFormat = 2147483647;
pub const KITTY_IMAGE_FORMAT_MAX_VALUE: GhosttyKittyImageFormat =
    GHOSTTY_KITTY_IMAGE_FORMAT_MAX_VALUE;

// GhosttyModeReportState (C prefix GHOSTTY_MODE_REPORT_)
pub const GHOSTTY_MODE_REPORT_NOT_RECOGNIZED: GhosttyModeReportState = 0;
pub const MODE_REPORT_NOT_RECOGNIZED: GhosttyModeReportState = GHOSTTY_MODE_REPORT_NOT_RECOGNIZED;
pub const GHOSTTY_MODE_REPORT_SET: GhosttyModeReportState = 1;
pub const MODE_REPORT_SET: GhosttyModeReportState = GHOSTTY_MODE_REPORT_SET;
pub const GHOSTTY_MODE_REPORT_RESET: GhosttyModeReportState = 2;
pub const MODE_REPORT_RESET: GhosttyModeReportState = GHOSTTY_MODE_REPORT_RESET;
pub const GHOSTTY_MODE_REPORT_PERMANENTLY_SET: GhosttyModeReportState = 3;
pub const MODE_REPORT_PERMANENTLY_SET: GhosttyModeReportState = GHOSTTY_MODE_REPORT_PERMANENTLY_SET;
pub const GHOSTTY_MODE_REPORT_PERMANENTLY_RESET: GhosttyModeReportState = 4;
pub const MODE_REPORT_PERMANENTLY_RESET: GhosttyModeReportState =
    GHOSTTY_MODE_REPORT_PERMANENTLY_RESET;
pub const GHOSTTY_MODE_REPORT_MAX_VALUE: GhosttyModeReportState = 2147483647;
pub const MODE_REPORT_MAX_VALUE: GhosttyModeReportState = GHOSTTY_MODE_REPORT_MAX_VALUE;

// GhosttyMouseAction (C prefix GHOSTTY_MOUSE_ACTION_)
pub const GHOSTTY_MOUSE_ACTION_PRESS: GhosttyMouseAction = 0;
pub const MOUSE_ACTION_PRESS: GhosttyMouseAction = GHOSTTY_MOUSE_ACTION_PRESS;
pub const GHOSTTY_MOUSE_ACTION_RELEASE: GhosttyMouseAction = 1;
pub const MOUSE_ACTION_RELEASE: GhosttyMouseAction = GHOSTTY_MOUSE_ACTION_RELEASE;
pub const GHOSTTY_MOUSE_ACTION_MOTION: GhosttyMouseAction = 2;
pub const MOUSE_ACTION_MOTION: GhosttyMouseAction = GHOSTTY_MOUSE_ACTION_MOTION;
pub const GHOSTTY_MOUSE_ACTION_MAX_VALUE: GhosttyMouseAction = 2147483647;
pub const MOUSE_ACTION_MAX_VALUE: GhosttyMouseAction = GHOSTTY_MOUSE_ACTION_MAX_VALUE;

// GhosttyMouseButton (C prefix GHOSTTY_MOUSE_BUTTON_)
pub const GHOSTTY_MOUSE_BUTTON_UNKNOWN: GhosttyMouseButton = 0;
pub const MOUSE_BUTTON_UNKNOWN: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_UNKNOWN;
pub const GHOSTTY_MOUSE_BUTTON_LEFT: GhosttyMouseButton = 1;
pub const MOUSE_BUTTON_LEFT: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_LEFT;
pub const GHOSTTY_MOUSE_BUTTON_RIGHT: GhosttyMouseButton = 2;
pub const MOUSE_BUTTON_RIGHT: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_RIGHT;
pub const GHOSTTY_MOUSE_BUTTON_MIDDLE: GhosttyMouseButton = 3;
pub const MOUSE_BUTTON_MIDDLE: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_MIDDLE;
pub const GHOSTTY_MOUSE_BUTTON_FOUR: GhosttyMouseButton = 4;
pub const MOUSE_BUTTON_FOUR: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_FOUR;
pub const GHOSTTY_MOUSE_BUTTON_FIVE: GhosttyMouseButton = 5;
pub const MOUSE_BUTTON_FIVE: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_FIVE;
pub const GHOSTTY_MOUSE_BUTTON_SIX: GhosttyMouseButton = 6;
pub const MOUSE_BUTTON_SIX: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_SIX;
pub const GHOSTTY_MOUSE_BUTTON_SEVEN: GhosttyMouseButton = 7;
pub const MOUSE_BUTTON_SEVEN: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_SEVEN;
pub const GHOSTTY_MOUSE_BUTTON_EIGHT: GhosttyMouseButton = 8;
pub const MOUSE_BUTTON_EIGHT: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_EIGHT;
pub const GHOSTTY_MOUSE_BUTTON_NINE: GhosttyMouseButton = 9;
pub const MOUSE_BUTTON_NINE: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_NINE;
pub const GHOSTTY_MOUSE_BUTTON_TEN: GhosttyMouseButton = 10;
pub const MOUSE_BUTTON_TEN: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_TEN;
pub const GHOSTTY_MOUSE_BUTTON_ELEVEN: GhosttyMouseButton = 11;
pub const MOUSE_BUTTON_ELEVEN: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_ELEVEN;
pub const GHOSTTY_MOUSE_BUTTON_MAX_VALUE: GhosttyMouseButton = 2147483647;
pub const MOUSE_BUTTON_MAX_VALUE: GhosttyMouseButton = GHOSTTY_MOUSE_BUTTON_MAX_VALUE;

// GhosttyMouseEncoderOption (C prefix GHOSTTY_MOUSE_ENCODER_OPT_)
pub const GHOSTTY_MOUSE_ENCODER_OPT_INVALID: GhosttyMouseEncoderOption = 0;
pub const MOUSE_ENCODER_OPT_INVALID: GhosttyMouseEncoderOption = GHOSTTY_MOUSE_ENCODER_OPT_INVALID;
pub const GHOSTTY_MOUSE_ENCODER_OPT_EVENT: GhosttyMouseEncoderOption = 1;
pub const MOUSE_ENCODER_OPT_EVENT: GhosttyMouseEncoderOption = GHOSTTY_MOUSE_ENCODER_OPT_EVENT;
pub const GHOSTTY_MOUSE_ENCODER_OPT_FORMAT: GhosttyMouseEncoderOption = 2;
pub const MOUSE_ENCODER_OPT_FORMAT: GhosttyMouseEncoderOption = GHOSTTY_MOUSE_ENCODER_OPT_FORMAT;
pub const GHOSTTY_MOUSE_ENCODER_OPT_SIZE: GhosttyMouseEncoderOption = 3;
pub const MOUSE_ENCODER_OPT_SIZE: GhosttyMouseEncoderOption = GHOSTTY_MOUSE_ENCODER_OPT_SIZE;
pub const GHOSTTY_MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED: GhosttyMouseEncoderOption = 4;
pub const MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED: GhosttyMouseEncoderOption =
    GHOSTTY_MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED;
pub const GHOSTTY_MOUSE_ENCODER_OPT_TRACK_LAST_CELL: GhosttyMouseEncoderOption = 5;
pub const MOUSE_ENCODER_OPT_TRACK_LAST_CELL: GhosttyMouseEncoderOption =
    GHOSTTY_MOUSE_ENCODER_OPT_TRACK_LAST_CELL;
pub const GHOSTTY_MOUSE_ENCODER_OPT_MAX_VALUE: GhosttyMouseEncoderOption = 2147483647;
pub const MOUSE_ENCODER_OPT_MAX_VALUE: GhosttyMouseEncoderOption =
    GHOSTTY_MOUSE_ENCODER_OPT_MAX_VALUE;

// GhosttyMouseFormat (C prefix GHOSTTY_MOUSE_FORMAT_)
pub const GHOSTTY_MOUSE_FORMAT_X10: GhosttyMouseFormat = 0;
pub const MOUSE_FORMAT_X10: GhosttyMouseFormat = GHOSTTY_MOUSE_FORMAT_X10;
pub const GHOSTTY_MOUSE_FORMAT_UTF8: GhosttyMouseFormat = 1;
pub const MOUSE_FORMAT_UTF8: GhosttyMouseFormat = GHOSTTY_MOUSE_FORMAT_UTF8;
pub const GHOSTTY_MOUSE_FORMAT_SGR: GhosttyMouseFormat = 2;
pub const MOUSE_FORMAT_SGR: GhosttyMouseFormat = GHOSTTY_MOUSE_FORMAT_SGR;
pub const GHOSTTY_MOUSE_FORMAT_URXVT: GhosttyMouseFormat = 3;
pub const MOUSE_FORMAT_URXVT: GhosttyMouseFormat = GHOSTTY_MOUSE_FORMAT_URXVT;
pub const GHOSTTY_MOUSE_FORMAT_SGR_PIXELS: GhosttyMouseFormat = 4;
pub const MOUSE_FORMAT_SGR_PIXELS: GhosttyMouseFormat = GHOSTTY_MOUSE_FORMAT_SGR_PIXELS;
pub const GHOSTTY_MOUSE_FORMAT_MAX_VALUE: GhosttyMouseFormat = 2147483647;
pub const MOUSE_FORMAT_MAX_VALUE: GhosttyMouseFormat = GHOSTTY_MOUSE_FORMAT_MAX_VALUE;

// GhosttyMouseShape (C prefix GHOSTTY_MOUSE_SHAPE_)
pub const GHOSTTY_MOUSE_SHAPE_DEFAULT: GhosttyMouseShape = 0;
pub const MOUSE_SHAPE_DEFAULT: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_DEFAULT;
pub const GHOSTTY_MOUSE_SHAPE_CONTEXT_MENU: GhosttyMouseShape = 1;
pub const MOUSE_SHAPE_CONTEXT_MENU: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_CONTEXT_MENU;
pub const GHOSTTY_MOUSE_SHAPE_HELP: GhosttyMouseShape = 2;
pub const MOUSE_SHAPE_HELP: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_HELP;
pub const GHOSTTY_MOUSE_SHAPE_POINTER: GhosttyMouseShape = 3;
pub const MOUSE_SHAPE_POINTER: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_POINTER;
pub const GHOSTTY_MOUSE_SHAPE_PROGRESS: GhosttyMouseShape = 4;
pub const MOUSE_SHAPE_PROGRESS: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_PROGRESS;
pub const GHOSTTY_MOUSE_SHAPE_WAIT: GhosttyMouseShape = 5;
pub const MOUSE_SHAPE_WAIT: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_WAIT;
pub const GHOSTTY_MOUSE_SHAPE_CELL: GhosttyMouseShape = 6;
pub const MOUSE_SHAPE_CELL: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_CELL;
pub const GHOSTTY_MOUSE_SHAPE_CROSSHAIR: GhosttyMouseShape = 7;
pub const MOUSE_SHAPE_CROSSHAIR: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_CROSSHAIR;
pub const GHOSTTY_MOUSE_SHAPE_TEXT: GhosttyMouseShape = 8;
pub const MOUSE_SHAPE_TEXT: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_TEXT;
pub const GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT: GhosttyMouseShape = 9;
pub const MOUSE_SHAPE_VERTICAL_TEXT: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT;
pub const GHOSTTY_MOUSE_SHAPE_ALIAS: GhosttyMouseShape = 10;
pub const MOUSE_SHAPE_ALIAS: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_ALIAS;
pub const GHOSTTY_MOUSE_SHAPE_COPY: GhosttyMouseShape = 11;
pub const MOUSE_SHAPE_COPY: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_COPY;
pub const GHOSTTY_MOUSE_SHAPE_MOVE: GhosttyMouseShape = 12;
pub const MOUSE_SHAPE_MOVE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_MOVE;
pub const GHOSTTY_MOUSE_SHAPE_NO_DROP: GhosttyMouseShape = 13;
pub const MOUSE_SHAPE_NO_DROP: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_NO_DROP;
pub const GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED: GhosttyMouseShape = 14;
pub const MOUSE_SHAPE_NOT_ALLOWED: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED;
pub const GHOSTTY_MOUSE_SHAPE_GRAB: GhosttyMouseShape = 15;
pub const MOUSE_SHAPE_GRAB: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_GRAB;
pub const GHOSTTY_MOUSE_SHAPE_GRABBING: GhosttyMouseShape = 16;
pub const MOUSE_SHAPE_GRABBING: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_GRABBING;
pub const GHOSTTY_MOUSE_SHAPE_ALL_SCROLL: GhosttyMouseShape = 17;
pub const MOUSE_SHAPE_ALL_SCROLL: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_ALL_SCROLL;
pub const GHOSTTY_MOUSE_SHAPE_COL_RESIZE: GhosttyMouseShape = 18;
pub const MOUSE_SHAPE_COL_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_COL_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_ROW_RESIZE: GhosttyMouseShape = 19;
pub const MOUSE_SHAPE_ROW_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_ROW_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_N_RESIZE: GhosttyMouseShape = 20;
pub const MOUSE_SHAPE_N_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_N_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_E_RESIZE: GhosttyMouseShape = 21;
pub const MOUSE_SHAPE_E_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_E_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_S_RESIZE: GhosttyMouseShape = 22;
pub const MOUSE_SHAPE_S_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_S_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_W_RESIZE: GhosttyMouseShape = 23;
pub const MOUSE_SHAPE_W_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_W_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_NE_RESIZE: GhosttyMouseShape = 24;
pub const MOUSE_SHAPE_NE_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_NE_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_NW_RESIZE: GhosttyMouseShape = 25;
pub const MOUSE_SHAPE_NW_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_NW_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_SE_RESIZE: GhosttyMouseShape = 26;
pub const MOUSE_SHAPE_SE_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_SE_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_SW_RESIZE: GhosttyMouseShape = 27;
pub const MOUSE_SHAPE_SW_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_SW_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_EW_RESIZE: GhosttyMouseShape = 28;
pub const MOUSE_SHAPE_EW_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_EW_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_NS_RESIZE: GhosttyMouseShape = 29;
pub const MOUSE_SHAPE_NS_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_NS_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_NESW_RESIZE: GhosttyMouseShape = 30;
pub const MOUSE_SHAPE_NESW_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_NESW_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE: GhosttyMouseShape = 31;
pub const MOUSE_SHAPE_NWSE_RESIZE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE;
pub const GHOSTTY_MOUSE_SHAPE_ZOOM_IN: GhosttyMouseShape = 32;
pub const MOUSE_SHAPE_ZOOM_IN: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_ZOOM_IN;
pub const GHOSTTY_MOUSE_SHAPE_ZOOM_OUT: GhosttyMouseShape = 33;
pub const MOUSE_SHAPE_ZOOM_OUT: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_ZOOM_OUT;
pub const GHOSTTY_MOUSE_SHAPE_MAX_VALUE: GhosttyMouseShape = 2147483647;
pub const MOUSE_SHAPE_MAX_VALUE: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_MAX_VALUE;

// GhosttyMouseTrackingMode (C prefix GHOSTTY_MOUSE_TRACKING_)
pub const GHOSTTY_MOUSE_TRACKING_NONE: GhosttyMouseTrackingMode = 0;
pub const MOUSE_TRACKING_NONE: GhosttyMouseTrackingMode = GHOSTTY_MOUSE_TRACKING_NONE;
pub const GHOSTTY_MOUSE_TRACKING_X10: GhosttyMouseTrackingMode = 1;
pub const MOUSE_TRACKING_X10: GhosttyMouseTrackingMode = GHOSTTY_MOUSE_TRACKING_X10;
pub const GHOSTTY_MOUSE_TRACKING_NORMAL: GhosttyMouseTrackingMode = 2;
pub const MOUSE_TRACKING_NORMAL: GhosttyMouseTrackingMode = GHOSTTY_MOUSE_TRACKING_NORMAL;
pub const GHOSTTY_MOUSE_TRACKING_BUTTON: GhosttyMouseTrackingMode = 3;
pub const MOUSE_TRACKING_BUTTON: GhosttyMouseTrackingMode = GHOSTTY_MOUSE_TRACKING_BUTTON;
pub const GHOSTTY_MOUSE_TRACKING_ANY: GhosttyMouseTrackingMode = 4;
pub const MOUSE_TRACKING_ANY: GhosttyMouseTrackingMode = GHOSTTY_MOUSE_TRACKING_ANY;
pub const GHOSTTY_MOUSE_TRACKING_MAX_VALUE: GhosttyMouseTrackingMode = 2147483647;
pub const MOUSE_TRACKING_MAX_VALUE: GhosttyMouseTrackingMode = GHOSTTY_MOUSE_TRACKING_MAX_VALUE;

// GhosttyOptimizeMode (C prefix GHOSTTY_OPTIMIZE_)
pub const GHOSTTY_OPTIMIZE_DEBUG: GhosttyOptimizeMode = 0;
pub const GHOSTTY_OPTIMIZE_RELEASE_SAFE: GhosttyOptimizeMode = 1;
pub const GHOSTTY_OPTIMIZE_RELEASE_SMALL: GhosttyOptimizeMode = 2;
pub const GHOSTTY_OPTIMIZE_RELEASE_FAST: GhosttyOptimizeMode = 3;
pub const GHOSTTY_OPTIMIZE_MODE_MAX_VALUE: GhosttyOptimizeMode = 2147483647;

// GhosttyOptionAsAlt (C prefix GHOSTTY_OPTION_AS_ALT_)
pub const GHOSTTY_OPTION_AS_ALT_FALSE: GhosttyOptionAsAlt = 0;
pub const OPTION_AS_ALT_FALSE: GhosttyOptionAsAlt = GHOSTTY_OPTION_AS_ALT_FALSE;
pub const GHOSTTY_OPTION_AS_ALT_TRUE: GhosttyOptionAsAlt = 1;
pub const OPTION_AS_ALT_TRUE: GhosttyOptionAsAlt = GHOSTTY_OPTION_AS_ALT_TRUE;
pub const GHOSTTY_OPTION_AS_ALT_LEFT: GhosttyOptionAsAlt = 2;
pub const OPTION_AS_ALT_LEFT: GhosttyOptionAsAlt = GHOSTTY_OPTION_AS_ALT_LEFT;
pub const GHOSTTY_OPTION_AS_ALT_RIGHT: GhosttyOptionAsAlt = 3;
pub const OPTION_AS_ALT_RIGHT: GhosttyOptionAsAlt = GHOSTTY_OPTION_AS_ALT_RIGHT;
pub const GHOSTTY_OPTION_AS_ALT_MAX_VALUE: GhosttyOptionAsAlt = 2147483647;
pub const OPTION_AS_ALT_MAX_VALUE: GhosttyOptionAsAlt = GHOSTTY_OPTION_AS_ALT_MAX_VALUE;

// GhosttyOscCommandData (C prefix GHOSTTY_OSC_DATA_)
pub const GHOSTTY_OSC_DATA_INVALID: GhosttyOscCommandData = 0;
pub const OSC_DATA_INVALID: GhosttyOscCommandData = GHOSTTY_OSC_DATA_INVALID;
pub const GHOSTTY_OSC_DATA_CHANGE_WINDOW_TITLE_STR: GhosttyOscCommandData = 1;
pub const OSC_DATA_CHANGE_WINDOW_TITLE_STR: GhosttyOscCommandData =
    GHOSTTY_OSC_DATA_CHANGE_WINDOW_TITLE_STR;
pub const GHOSTTY_OSC_DATA_UNKNOWN_CONTENT: GhosttyOscCommandData = 2;
pub const OSC_DATA_UNKNOWN_CONTENT: GhosttyOscCommandData = GHOSTTY_OSC_DATA_UNKNOWN_CONTENT;
pub const GHOSTTY_OSC_DATA_UNKNOWN_TRUNCATED: GhosttyOscCommandData = 3;
pub const OSC_DATA_UNKNOWN_TRUNCATED: GhosttyOscCommandData = GHOSTTY_OSC_DATA_UNKNOWN_TRUNCATED;
pub const GHOSTTY_OSC_DATA_UNKNOWN_TERMINATOR: GhosttyOscCommandData = 4;
pub const OSC_DATA_UNKNOWN_TERMINATOR: GhosttyOscCommandData = GHOSTTY_OSC_DATA_UNKNOWN_TERMINATOR;
pub const GHOSTTY_OSC_DATA_MAX_VALUE: GhosttyOscCommandData = 2147483647;
pub const OSC_DATA_MAX_VALUE: GhosttyOscCommandData = GHOSTTY_OSC_DATA_MAX_VALUE;

// GhosttyOscCommandType (C prefix GHOSTTY_OSC_COMMAND_)
pub const GHOSTTY_OSC_COMMAND_INVALID: GhosttyOscCommandType = 0;
pub const OSC_COMMAND_INVALID: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_INVALID;
pub const GHOSTTY_OSC_COMMAND_CHANGE_WINDOW_TITLE: GhosttyOscCommandType = 1;
pub const OSC_COMMAND_CHANGE_WINDOW_TITLE: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CHANGE_WINDOW_TITLE;
pub const GHOSTTY_OSC_COMMAND_CHANGE_WINDOW_ICON: GhosttyOscCommandType = 2;
pub const OSC_COMMAND_CHANGE_WINDOW_ICON: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CHANGE_WINDOW_ICON;
pub const GHOSTTY_OSC_COMMAND_SEMANTIC_PROMPT: GhosttyOscCommandType = 3;
pub const OSC_COMMAND_SEMANTIC_PROMPT: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_SEMANTIC_PROMPT;
pub const GHOSTTY_OSC_COMMAND_CLIPBOARD_CONTENTS: GhosttyOscCommandType = 4;
pub const OSC_COMMAND_CLIPBOARD_CONTENTS: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CLIPBOARD_CONTENTS;
pub const GHOSTTY_OSC_COMMAND_REPORT_PWD: GhosttyOscCommandType = 5;
pub const OSC_COMMAND_REPORT_PWD: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_REPORT_PWD;
pub const GHOSTTY_OSC_COMMAND_MOUSE_SHAPE: GhosttyOscCommandType = 6;
pub const OSC_COMMAND_MOUSE_SHAPE: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_MOUSE_SHAPE;
pub const GHOSTTY_OSC_COMMAND_COLOR_OPERATION: GhosttyOscCommandType = 7;
pub const OSC_COMMAND_COLOR_OPERATION: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_COLOR_OPERATION;
pub const GHOSTTY_OSC_COMMAND_KITTY_COLOR_PROTOCOL: GhosttyOscCommandType = 8;
pub const OSC_COMMAND_KITTY_COLOR_PROTOCOL: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_KITTY_COLOR_PROTOCOL;
pub const GHOSTTY_OSC_COMMAND_SHOW_DESKTOP_NOTIFICATION: GhosttyOscCommandType = 9;
pub const OSC_COMMAND_SHOW_DESKTOP_NOTIFICATION: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_SHOW_DESKTOP_NOTIFICATION;
pub const GHOSTTY_OSC_COMMAND_HYPERLINK_START: GhosttyOscCommandType = 10;
pub const OSC_COMMAND_HYPERLINK_START: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_HYPERLINK_START;
pub const GHOSTTY_OSC_COMMAND_HYPERLINK_END: GhosttyOscCommandType = 11;
pub const OSC_COMMAND_HYPERLINK_END: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_HYPERLINK_END;
pub const GHOSTTY_OSC_COMMAND_CONEMU_SLEEP: GhosttyOscCommandType = 12;
pub const OSC_COMMAND_CONEMU_SLEEP: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_CONEMU_SLEEP;
pub const GHOSTTY_OSC_COMMAND_CONEMU_SHOW_MESSAGE_BOX: GhosttyOscCommandType = 13;
pub const OSC_COMMAND_CONEMU_SHOW_MESSAGE_BOX: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CONEMU_SHOW_MESSAGE_BOX;
pub const GHOSTTY_OSC_COMMAND_CONEMU_CHANGE_TAB_TITLE: GhosttyOscCommandType = 14;
pub const OSC_COMMAND_CONEMU_CHANGE_TAB_TITLE: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CONEMU_CHANGE_TAB_TITLE;
pub const GHOSTTY_OSC_COMMAND_CONEMU_PROGRESS_REPORT: GhosttyOscCommandType = 15;
pub const OSC_COMMAND_CONEMU_PROGRESS_REPORT: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CONEMU_PROGRESS_REPORT;
pub const GHOSTTY_OSC_COMMAND_CONEMU_WAIT_INPUT: GhosttyOscCommandType = 16;
pub const OSC_COMMAND_CONEMU_WAIT_INPUT: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CONEMU_WAIT_INPUT;
pub const GHOSTTY_OSC_COMMAND_CONEMU_GUIMACRO: GhosttyOscCommandType = 17;
pub const OSC_COMMAND_CONEMU_GUIMACRO: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_CONEMU_GUIMACRO;
pub const GHOSTTY_OSC_COMMAND_CONEMU_RUN_PROCESS: GhosttyOscCommandType = 18;
pub const OSC_COMMAND_CONEMU_RUN_PROCESS: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CONEMU_RUN_PROCESS;
pub const GHOSTTY_OSC_COMMAND_CONEMU_OUTPUT_ENVIRONMENT_VARIABLE: GhosttyOscCommandType = 19;
pub const OSC_COMMAND_CONEMU_OUTPUT_ENVIRONMENT_VARIABLE: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CONEMU_OUTPUT_ENVIRONMENT_VARIABLE;
pub const GHOSTTY_OSC_COMMAND_CONEMU_XTERM_EMULATION: GhosttyOscCommandType = 20;
pub const OSC_COMMAND_CONEMU_XTERM_EMULATION: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_CONEMU_XTERM_EMULATION;
pub const GHOSTTY_OSC_COMMAND_CONEMU_COMMENT: GhosttyOscCommandType = 21;
pub const OSC_COMMAND_CONEMU_COMMENT: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_CONEMU_COMMENT;
pub const GHOSTTY_OSC_COMMAND_KITTY_TEXT_SIZING: GhosttyOscCommandType = 22;
pub const OSC_COMMAND_KITTY_TEXT_SIZING: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_KITTY_TEXT_SIZING;
pub const GHOSTTY_OSC_COMMAND_KITTY_CLIPBOARD_PROTOCOL: GhosttyOscCommandType = 23;
pub const OSC_COMMAND_KITTY_CLIPBOARD_PROTOCOL: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_KITTY_CLIPBOARD_PROTOCOL;
pub const GHOSTTY_OSC_COMMAND_KITTY_DND_PROTOCOL: GhosttyOscCommandType = 24;
pub const OSC_COMMAND_KITTY_DND_PROTOCOL: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_KITTY_DND_PROTOCOL;
pub const GHOSTTY_OSC_COMMAND_HIERARCHICAL_CONTEXT: GhosttyOscCommandType = 25;
pub const OSC_COMMAND_HIERARCHICAL_CONTEXT: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_HIERARCHICAL_CONTEXT;
pub const GHOSTTY_OSC_COMMAND_KITTY_DESKTOP_NOTIFICATION: GhosttyOscCommandType = 26;
pub const OSC_COMMAND_KITTY_DESKTOP_NOTIFICATION: GhosttyOscCommandType =
    GHOSTTY_OSC_COMMAND_KITTY_DESKTOP_NOTIFICATION;
pub const GHOSTTY_OSC_COMMAND_UNKNOWN: GhosttyOscCommandType = 27;
pub const OSC_COMMAND_UNKNOWN: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_UNKNOWN;
pub const GHOSTTY_OSC_COMMAND_PROGRAM_STATUS: GhosttyOscCommandType = 28;
pub const OSC_COMMAND_PROGRAM_STATUS: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_PROGRAM_STATUS;
pub const GHOSTTY_OSC_COMMAND_TYPE_MAX_VALUE: GhosttyOscCommandType = 2147483647;
pub const OSC_COMMAND_TYPE_MAX_VALUE: GhosttyOscCommandType = GHOSTTY_OSC_COMMAND_TYPE_MAX_VALUE;

// GhosttyOscOption (C prefix GHOSTTY_OSC_OPT_)
pub const GHOSTTY_OSC_OPT_INVALID: GhosttyOscOption = 0;
pub const OSC_OPT_INVALID: GhosttyOscOption = GHOSTTY_OSC_OPT_INVALID;
pub const GHOSTTY_OSC_OPT_UNKNOWN_MAX_BYTES: GhosttyOscOption = 1;
pub const OSC_OPT_UNKNOWN_MAX_BYTES: GhosttyOscOption = GHOSTTY_OSC_OPT_UNKNOWN_MAX_BYTES;
pub const GHOSTTY_OSC_OPT_MAX_VALUE: GhosttyOscOption = 2147483647;
pub const OSC_OPT_MAX_VALUE: GhosttyOscOption = GHOSTTY_OSC_OPT_MAX_VALUE;

// GhosttyOscTerminator (C prefix GHOSTTY_OSC_TERMINATOR_)
pub const GHOSTTY_OSC_TERMINATOR_ST: GhosttyOscTerminator = 0;
pub const OSC_TERMINATOR_ST: GhosttyOscTerminator = GHOSTTY_OSC_TERMINATOR_ST;
pub const GHOSTTY_OSC_TERMINATOR_BEL: GhosttyOscTerminator = 1;
pub const OSC_TERMINATOR_BEL: GhosttyOscTerminator = GHOSTTY_OSC_TERMINATOR_BEL;
pub const GHOSTTY_OSC_TERMINATOR_MAX_VALUE: GhosttyOscTerminator = 2147483647;
pub const OSC_TERMINATOR_MAX_VALUE: GhosttyOscTerminator = GHOSTTY_OSC_TERMINATOR_MAX_VALUE;

// GhosttyPasteSource (C prefix GHOSTTY_PASTE_SOURCE_)
pub const GHOSTTY_PASTE_SOURCE_CLIPBOARD: GhosttyPasteSource = 0;
pub const PASTE_SOURCE_CLIPBOARD: GhosttyPasteSource = GHOSTTY_PASTE_SOURCE_CLIPBOARD;
pub const GHOSTTY_PASTE_SOURCE_TEXT: GhosttyPasteSource = 1;
pub const PASTE_SOURCE_TEXT: GhosttyPasteSource = GHOSTTY_PASTE_SOURCE_TEXT;
pub const GHOSTTY_PASTE_SOURCE_MAX_VALUE: GhosttyPasteSource = 2147483647;
pub const PASTE_SOURCE_MAX_VALUE: GhosttyPasteSource = GHOSTTY_PASTE_SOURCE_MAX_VALUE;

// GhosttyPointTag (C prefix GHOSTTY_POINT_TAG_)
pub const GHOSTTY_POINT_TAG_ACTIVE: GhosttyPointTag = 0;
pub const POINT_ACTIVE: GhosttyPointTag = GHOSTTY_POINT_TAG_ACTIVE;
pub const GHOSTTY_POINT_TAG_VIEWPORT: GhosttyPointTag = 1;
pub const POINT_VIEWPORT: GhosttyPointTag = GHOSTTY_POINT_TAG_VIEWPORT;
pub const GHOSTTY_POINT_TAG_SCREEN: GhosttyPointTag = 2;
pub const POINT_SCREEN: GhosttyPointTag = GHOSTTY_POINT_TAG_SCREEN;
pub const GHOSTTY_POINT_TAG_HISTORY: GhosttyPointTag = 3;
pub const POINT_HISTORY: GhosttyPointTag = GHOSTTY_POINT_TAG_HISTORY;
pub const GHOSTTY_POINT_TAG_MAX_VALUE: GhosttyPointTag = 2147483647;
pub const POINT_MAX_VALUE: GhosttyPointTag = GHOSTTY_POINT_TAG_MAX_VALUE;

// GhosttyProgramStatusKind (C prefix GHOSTTY_PROGRAM_STATUS_KIND_)
pub const GHOSTTY_PROGRAM_STATUS_KIND_NONE: GhosttyProgramStatusKind = 0;
pub const PROGRAM_STATUS_KIND_NONE: GhosttyProgramStatusKind = GHOSTTY_PROGRAM_STATUS_KIND_NONE;
pub const GHOSTTY_PROGRAM_STATUS_KIND_PERMISSION: GhosttyProgramStatusKind = 1;
pub const PROGRAM_STATUS_KIND_PERMISSION: GhosttyProgramStatusKind =
    GHOSTTY_PROGRAM_STATUS_KIND_PERMISSION;
pub const GHOSTTY_PROGRAM_STATUS_KIND_QUESTION: GhosttyProgramStatusKind = 2;
pub const PROGRAM_STATUS_KIND_QUESTION: GhosttyProgramStatusKind =
    GHOSTTY_PROGRAM_STATUS_KIND_QUESTION;
pub const GHOSTTY_PROGRAM_STATUS_KIND_AUTH: GhosttyProgramStatusKind = 3;
pub const PROGRAM_STATUS_KIND_AUTH: GhosttyProgramStatusKind = GHOSTTY_PROGRAM_STATUS_KIND_AUTH;
pub const GHOSTTY_PROGRAM_STATUS_KIND_MAX_VALUE: GhosttyProgramStatusKind = 2147483647;
pub const PROGRAM_STATUS_KIND_MAX_VALUE: GhosttyProgramStatusKind =
    GHOSTTY_PROGRAM_STATUS_KIND_MAX_VALUE;

// GhosttyProgramStatusState (C prefix GHOSTTY_PROGRAM_STATUS_STATE_)
pub const GHOSTTY_PROGRAM_STATUS_STATE_IDLE: GhosttyProgramStatusState = 0;
pub const PROGRAM_STATUS_IDLE: GhosttyProgramStatusState = GHOSTTY_PROGRAM_STATUS_STATE_IDLE;
pub const GHOSTTY_PROGRAM_STATUS_STATE_WORKING: GhosttyProgramStatusState = 1;
pub const PROGRAM_STATUS_WORKING: GhosttyProgramStatusState = GHOSTTY_PROGRAM_STATUS_STATE_WORKING;
pub const GHOSTTY_PROGRAM_STATUS_STATE_DONE: GhosttyProgramStatusState = 2;
pub const PROGRAM_STATUS_DONE: GhosttyProgramStatusState = GHOSTTY_PROGRAM_STATUS_STATE_DONE;
pub const GHOSTTY_PROGRAM_STATUS_STATE_BLOCKED: GhosttyProgramStatusState = 3;
pub const PROGRAM_STATUS_BLOCKED: GhosttyProgramStatusState = GHOSTTY_PROGRAM_STATUS_STATE_BLOCKED;
pub const GHOSTTY_PROGRAM_STATUS_STATE_ERROR: GhosttyProgramStatusState = 4;
pub const PROGRAM_STATUS_ERROR: GhosttyProgramStatusState = GHOSTTY_PROGRAM_STATUS_STATE_ERROR;
pub const GHOSTTY_PROGRAM_STATUS_STATE_CLEAR: GhosttyProgramStatusState = 5;
pub const PROGRAM_STATUS_CLEAR: GhosttyProgramStatusState = GHOSTTY_PROGRAM_STATUS_STATE_CLEAR;
pub const GHOSTTY_PROGRAM_STATUS_STATE_MAX_VALUE: GhosttyProgramStatusState = 2147483647;
pub const PROGRAM_STATUS_MAX_VALUE: GhosttyProgramStatusState =
    GHOSTTY_PROGRAM_STATUS_STATE_MAX_VALUE;

// GhosttyRenderStateData (C prefix GHOSTTY_RENDER_STATE_DATA_)
pub const GHOSTTY_RENDER_STATE_DATA_INVALID: GhosttyRenderStateData = 0;
pub const RS_INVALID: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_INVALID;
pub const GHOSTTY_RENDER_STATE_DATA_COLS: GhosttyRenderStateData = 1;
pub const RS_COLS: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_COLS;
pub const GHOSTTY_RENDER_STATE_DATA_ROWS: GhosttyRenderStateData = 2;
pub const RS_ROWS: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_ROWS;
pub const GHOSTTY_RENDER_STATE_DATA_DIRTY: GhosttyRenderStateData = 3;
pub const RS_DIRTY: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_DIRTY;
pub const GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR: GhosttyRenderStateData = 4;
pub const RS_ROW_ITERATOR: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR;
pub const GHOSTTY_RENDER_STATE_DATA_COLOR_BACKGROUND: GhosttyRenderStateData = 5;
pub const RS_COLOR_BACKGROUND: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_COLOR_BACKGROUND;
pub const GHOSTTY_RENDER_STATE_DATA_COLOR_FOREGROUND: GhosttyRenderStateData = 6;
pub const RS_COLOR_FOREGROUND: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_COLOR_FOREGROUND;
pub const GHOSTTY_RENDER_STATE_DATA_COLOR_CURSOR: GhosttyRenderStateData = 7;
pub const RS_COLOR_CURSOR: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_COLOR_CURSOR;
pub const GHOSTTY_RENDER_STATE_DATA_COLOR_CURSOR_HAS_VALUE: GhosttyRenderStateData = 8;
pub const RS_COLOR_CURSOR_HAS_VALUE: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_COLOR_CURSOR_HAS_VALUE;
pub const GHOSTTY_RENDER_STATE_DATA_COLOR_PALETTE: GhosttyRenderStateData = 9;
pub const RS_COLOR_PALETTE: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_COLOR_PALETTE;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_VISUAL_STYLE: GhosttyRenderStateData = 10;
pub const RS_CURSOR_VISUAL_STYLE: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_CURSOR_VISUAL_STYLE;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_VISIBLE: GhosttyRenderStateData = 11;
pub const RS_CURSOR_VISIBLE: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_CURSOR_VISIBLE;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_BLINKING: GhosttyRenderStateData = 12;
pub const RS_CURSOR_BLINKING: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_CURSOR_BLINKING;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_PASSWORD_INPUT: GhosttyRenderStateData = 13;
pub const RS_CURSOR_PASSWORD_INPUT: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_CURSOR_PASSWORD_INPUT;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_HAS_VALUE: GhosttyRenderStateData = 14;
pub const RS_CURSOR_VIEWPORT_HAS_VALUE: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_HAS_VALUE;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_X: GhosttyRenderStateData = 15;
pub const RS_CURSOR_VIEWPORT_X: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_X;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_Y: GhosttyRenderStateData = 16;
pub const RS_CURSOR_VIEWPORT_Y: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_Y;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_WIDE_TAIL: GhosttyRenderStateData = 17;
pub const RS_CURSOR_VIEWPORT_WIDE_TAIL: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_WIDE_TAIL;
pub const GHOSTTY_RENDER_STATE_DATA_CURSOR: GhosttyRenderStateData = 18;
pub const RS_CURSOR: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_CURSOR;
pub const GHOSTTY_RENDER_STATE_DATA_COLORS: GhosttyRenderStateData = 19;
pub const RS_COLORS: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_COLORS;
pub const GHOSTTY_RENDER_STATE_DATA_OVERSCAN: GhosttyRenderStateData = 20;
pub const RS_OVERSCAN: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_OVERSCAN;
pub const GHOSTTY_RENDER_STATE_DATA_OVERSCAN_REQUEST: GhosttyRenderStateData = 21;
pub const RS_OVERSCAN_REQUEST: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_OVERSCAN_REQUEST;
pub const GHOSTTY_RENDER_STATE_DATA_IMAGE_ITERATOR: GhosttyRenderStateData = 22;
pub const RS_IMAGE_ITERATOR: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_IMAGE_ITERATOR;
pub const GHOSTTY_RENDER_STATE_DATA_IMAGE_PLACEMENTS_GENERATION: GhosttyRenderStateData = 23;
pub const RS_IMAGE_PLACEMENTS_GENERATION: GhosttyRenderStateData =
    GHOSTTY_RENDER_STATE_DATA_IMAGE_PLACEMENTS_GENERATION;
pub const GHOSTTY_RENDER_STATE_DATA_MAX_VALUE: GhosttyRenderStateData = 2147483647;
pub const RS_MAX_VALUE: GhosttyRenderStateData = GHOSTTY_RENDER_STATE_DATA_MAX_VALUE;

// GhosttyRenderStateDirty (C prefix GHOSTTY_RENDER_STATE_DIRTY_)
pub const GHOSTTY_RENDER_STATE_DIRTY_FALSE: GhosttyRenderStateDirty = 0;
pub const RS_DIRTY_FALSE: GhosttyRenderStateDirty = GHOSTTY_RENDER_STATE_DIRTY_FALSE;
pub const GHOSTTY_RENDER_STATE_DIRTY_PARTIAL: GhosttyRenderStateDirty = 1;
pub const RS_DIRTY_PARTIAL: GhosttyRenderStateDirty = GHOSTTY_RENDER_STATE_DIRTY_PARTIAL;
pub const GHOSTTY_RENDER_STATE_DIRTY_FULL: GhosttyRenderStateDirty = 2;
pub const RS_DIRTY_FULL: GhosttyRenderStateDirty = GHOSTTY_RENDER_STATE_DIRTY_FULL;
pub const GHOSTTY_RENDER_STATE_DIRTY_MAX_VALUE: GhosttyRenderStateDirty = 2147483647;
pub const RS_DIRTY_MAX_VALUE: GhosttyRenderStateDirty = GHOSTTY_RENDER_STATE_DIRTY_MAX_VALUE;

// GhosttyRenderStateImageData (C prefix GHOSTTY_RENDER_STATE_IMAGE_DATA_)
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_INVALID: GhosttyRenderStateImageData = 0;
pub const RENDER_IMAGE_INVALID: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_INVALID;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_PROTOCOL: GhosttyRenderStateImageData = 1;
pub const RENDER_IMAGE_PROTOCOL: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_PROTOCOL;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_ID: GhosttyRenderStateImageData = 2;
pub const RENDER_IMAGE_IMAGE_ID: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_ID;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_GENERATION: GhosttyRenderStateImageData = 3;
pub const RENDER_IMAGE_IMAGE_GENERATION: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_GENERATION;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_LAYER: GhosttyRenderStateImageData = 4;
pub const RENDER_IMAGE_LAYER: GhosttyRenderStateImageData = GHOSTTY_RENDER_STATE_IMAGE_DATA_LAYER;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_Z: GhosttyRenderStateImageData = 5;
pub const RENDER_IMAGE_Z: GhosttyRenderStateImageData = GHOSTTY_RENDER_STATE_IMAGE_DATA_Z;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_COL: GhosttyRenderStateImageData = 6;
pub const RENDER_IMAGE_VIEWPORT_COL: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_COL;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_ROW: GhosttyRenderStateImageData = 7;
pub const RENDER_IMAGE_VIEWPORT_ROW: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_ROW;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_COLS: GhosttyRenderStateImageData = 8;
pub const RENDER_IMAGE_GRID_COLS: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_COLS;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_ROWS: GhosttyRenderStateImageData = 9;
pub const RENDER_IMAGE_GRID_ROWS: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_ROWS;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_X: GhosttyRenderStateImageData = 10;
pub const RENDER_IMAGE_CELL_OFFSET_X: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_X;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_Y: GhosttyRenderStateImageData = 11;
pub const RENDER_IMAGE_CELL_OFFSET_Y: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_Y;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_WIDTH: GhosttyRenderStateImageData = 12;
pub const RENDER_IMAGE_PIXEL_WIDTH: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_WIDTH;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_HEIGHT: GhosttyRenderStateImageData = 13;
pub const RENDER_IMAGE_PIXEL_HEIGHT: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_HEIGHT;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_X: GhosttyRenderStateImageData = 14;
pub const RENDER_IMAGE_SOURCE_X: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_X;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_Y: GhosttyRenderStateImageData = 15;
pub const RENDER_IMAGE_SOURCE_Y: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_Y;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_WIDTH: GhosttyRenderStateImageData = 16;
pub const RENDER_IMAGE_SOURCE_WIDTH: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_WIDTH;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_HEIGHT: GhosttyRenderStateImageData = 17;
pub const RENDER_IMAGE_SOURCE_HEIGHT: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_HEIGHT;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_PLACEMENT_ID: GhosttyRenderStateImageData = 18;
pub const RENDER_IMAGE_KITTY_PLACEMENT_ID: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_PLACEMENT_ID;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_KIND: GhosttyRenderStateImageData = 19;
pub const RENDER_IMAGE_KITTY_KIND: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_KIND;
pub const GHOSTTY_RENDER_STATE_IMAGE_DATA_MAX_VALUE: GhosttyRenderStateImageData = 2147483647;
pub const RENDER_IMAGE_MAX_VALUE: GhosttyRenderStateImageData =
    GHOSTTY_RENDER_STATE_IMAGE_DATA_MAX_VALUE;

// GhosttyRenderStateKittyPlacementKind (C prefix GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_)
pub const GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_VIRTUAL: GhosttyRenderStateKittyPlacementKind =
    0;
pub const KITTY_PLACEMENT_KIND_VIRTUAL: GhosttyRenderStateKittyPlacementKind =
    GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_VIRTUAL;
pub const GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_RELATIVE: GhosttyRenderStateKittyPlacementKind =
    1;
pub const KITTY_PLACEMENT_KIND_RELATIVE: GhosttyRenderStateKittyPlacementKind =
    GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_RELATIVE;
pub const GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_FIXED: GhosttyRenderStateKittyPlacementKind = 2;
pub const KITTY_PLACEMENT_KIND_FIXED: GhosttyRenderStateKittyPlacementKind =
    GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_FIXED;
pub const GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_MAX_VALUE:
    GhosttyRenderStateKittyPlacementKind = 2147483647;
pub const KITTY_PLACEMENT_KIND_MAX_VALUE: GhosttyRenderStateKittyPlacementKind =
    GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_MAX_VALUE;

// GhosttyRenderStateOption (C prefix GHOSTTY_RENDER_STATE_OPT_)
pub const GHOSTTY_RENDER_STATE_OPT_INVALID: GhosttyRenderStateOption = 0;
pub const RS_OPT_INVALID: GhosttyRenderStateOption = GHOSTTY_RENDER_STATE_OPT_INVALID;
pub const GHOSTTY_RENDER_STATE_OPT_DIRTY: GhosttyRenderStateOption = 1;
pub const RS_OPT_DIRTY: GhosttyRenderStateOption = GHOSTTY_RENDER_STATE_OPT_DIRTY;
pub const GHOSTTY_RENDER_STATE_OPT_OVERSCAN: GhosttyRenderStateOption = 2;
pub const RS_OPT_OVERSCAN: GhosttyRenderStateOption = GHOSTTY_RENDER_STATE_OPT_OVERSCAN;
pub const GHOSTTY_RENDER_STATE_OPT_MAX_VALUE: GhosttyRenderStateOption = 2147483647;
pub const RS_OPT_MAX_VALUE: GhosttyRenderStateOption = GHOSTTY_RENDER_STATE_OPT_MAX_VALUE;

// GhosttyRenderStateRowCellsData (C prefix GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_)
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_INVALID: GhosttyRenderStateRowCellsData = 0;
pub const CELL_INVALID: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_INVALID;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_RAW: GhosttyRenderStateRowCellsData = 1;
pub const CELL_RAW: GhosttyRenderStateRowCellsData = GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_RAW;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_STYLE: GhosttyRenderStateRowCellsData = 2;
pub const CELL_STYLE: GhosttyRenderStateRowCellsData = GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_STYLE;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_LEN: GhosttyRenderStateRowCellsData = 3;
pub const CELL_GRAPHEMES_LEN: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_LEN;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_BUF: GhosttyRenderStateRowCellsData = 4;
pub const CELL_GRAPHEMES_BUF: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_BUF;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_BG_COLOR: GhosttyRenderStateRowCellsData = 5;
pub const CELL_BG_COLOR: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_BG_COLOR;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_FG_COLOR: GhosttyRenderStateRowCellsData = 6;
pub const CELL_FG_COLOR: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_FG_COLOR;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_SELECTED: GhosttyRenderStateRowCellsData = 7;
pub const CELL_SELECTED: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_SELECTED;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_HAS_STYLING: GhosttyRenderStateRowCellsData = 8;
pub const CELL_HAS_STYLING: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_HAS_STYLING;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_UTF8: GhosttyRenderStateRowCellsData = 9;
pub const CELL_GRAPHEMES_UTF8: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_UTF8;
pub const GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_MAX_VALUE: GhosttyRenderStateRowCellsData =
    2147483647;
pub const CELL_MAX_VALUE: GhosttyRenderStateRowCellsData =
    GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_MAX_VALUE;

// GhosttyRenderStateRowData (C prefix GHOSTTY_RENDER_STATE_ROW_DATA_)
pub const GHOSTTY_RENDER_STATE_ROW_DATA_INVALID: GhosttyRenderStateRowData = 0;
pub const ROW_DATA_INVALID: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_INVALID;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_DIRTY: GhosttyRenderStateRowData = 1;
pub const ROW_DATA_DIRTY: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_DIRTY;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_RAW: GhosttyRenderStateRowData = 2;
pub const ROW_DATA_RAW: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_RAW;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_CELLS: GhosttyRenderStateRowData = 3;
pub const ROW_DATA_CELLS: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_CELLS;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_SELECTION: GhosttyRenderStateRowData = 4;
pub const ROW_DATA_SELECTION: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_SELECTION;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_CELLS_RAW: GhosttyRenderStateRowData = 5;
pub const ROW_DATA_CELLS_RAW: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_CELLS_RAW;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_VIEWPORT_Y: GhosttyRenderStateRowData = 6;
pub const ROW_DATA_VIEWPORT_Y: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_VIEWPORT_Y;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_ID: GhosttyRenderStateRowData = 7;
pub const ROW_DATA_ID: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_ID;
pub const GHOSTTY_RENDER_STATE_ROW_DATA_MAX_VALUE: GhosttyRenderStateRowData = 2147483647;
pub const ROW_DATA_MAX_VALUE: GhosttyRenderStateRowData = GHOSTTY_RENDER_STATE_ROW_DATA_MAX_VALUE;

// GhosttyRenderStateRowOption (C prefix GHOSTTY_RENDER_STATE_ROW_OPT_)
pub const GHOSTTY_RENDER_STATE_ROW_OPT_INVALID: GhosttyRenderStateRowOption = 0;
pub const ROW_OPT_INVALID: GhosttyRenderStateRowOption = GHOSTTY_RENDER_STATE_ROW_OPT_INVALID;
pub const GHOSTTY_RENDER_STATE_ROW_OPT_DIRTY: GhosttyRenderStateRowOption = 1;
pub const ROW_OPT_DIRTY: GhosttyRenderStateRowOption = GHOSTTY_RENDER_STATE_ROW_OPT_DIRTY;
pub const GHOSTTY_RENDER_STATE_ROW_OPT_MAX_VALUE: GhosttyRenderStateRowOption = 2147483647;
pub const ROW_OPT_MAX_VALUE: GhosttyRenderStateRowOption = GHOSTTY_RENDER_STATE_ROW_OPT_MAX_VALUE;

// GhosttyResult (C prefix GHOSTTY_)
pub const GHOSTTY_SUCCESS: GhosttyResult = 0;
pub const SUCCESS: GhosttyResult = GHOSTTY_SUCCESS;
pub const GHOSTTY_OUT_OF_MEMORY: GhosttyResult = -1;
pub const OUT_OF_MEMORY: GhosttyResult = GHOSTTY_OUT_OF_MEMORY;
pub const GHOSTTY_INVALID_VALUE: GhosttyResult = -2;
pub const INVALID_VALUE: GhosttyResult = GHOSTTY_INVALID_VALUE;
pub const GHOSTTY_OUT_OF_SPACE: GhosttyResult = -3;
pub const OUT_OF_SPACE: GhosttyResult = GHOSTTY_OUT_OF_SPACE;
pub const GHOSTTY_NO_VALUE: GhosttyResult = -4;
pub const NO_VALUE: GhosttyResult = GHOSTTY_NO_VALUE;
pub const GHOSTTY_IO_ERROR: GhosttyResult = -5;
pub const IO_ERROR: GhosttyResult = GHOSTTY_IO_ERROR;
pub const GHOSTTY_LIMIT_EXCEEDED: GhosttyResult = -6;
pub const LIMIT_EXCEEDED: GhosttyResult = GHOSTTY_LIMIT_EXCEEDED;
pub const GHOSTTY_REJECTED: GhosttyResult = -7;
pub const REJECTED: GhosttyResult = GHOSTTY_REJECTED;
pub const GHOSTTY_UNSUPPORTED: GhosttyResult = -8;
pub const UNSUPPORTED: GhosttyResult = GHOSTTY_UNSUPPORTED;
pub const GHOSTTY_RESULT_MAX_VALUE: GhosttyResult = 2147483647;

// GhosttyRowData (C prefix GHOSTTY_ROW_DATA_)
pub const GHOSTTY_ROW_DATA_INVALID: GhosttyRowData = 0;
pub const ROW_GET_INVALID: GhosttyRowData = GHOSTTY_ROW_DATA_INVALID;
pub const GHOSTTY_ROW_DATA_WRAP: GhosttyRowData = 1;
pub const ROW_GET_WRAP: GhosttyRowData = GHOSTTY_ROW_DATA_WRAP;
pub const GHOSTTY_ROW_DATA_WRAP_CONTINUATION: GhosttyRowData = 2;
pub const ROW_GET_WRAP_CONTINUATION: GhosttyRowData = GHOSTTY_ROW_DATA_WRAP_CONTINUATION;
pub const GHOSTTY_ROW_DATA_GRAPHEME: GhosttyRowData = 3;
pub const ROW_GET_GRAPHEME: GhosttyRowData = GHOSTTY_ROW_DATA_GRAPHEME;
pub const GHOSTTY_ROW_DATA_STYLED: GhosttyRowData = 4;
pub const ROW_GET_STYLED: GhosttyRowData = GHOSTTY_ROW_DATA_STYLED;
pub const GHOSTTY_ROW_DATA_HYPERLINK: GhosttyRowData = 5;
pub const ROW_GET_HYPERLINK: GhosttyRowData = GHOSTTY_ROW_DATA_HYPERLINK;
pub const GHOSTTY_ROW_DATA_SEMANTIC_PROMPT: GhosttyRowData = 6;
pub const ROW_GET_SEMANTIC_PROMPT: GhosttyRowData = GHOSTTY_ROW_DATA_SEMANTIC_PROMPT;
pub const GHOSTTY_ROW_DATA_KITTY_VIRTUAL_PLACEHOLDER: GhosttyRowData = 7;
pub const ROW_GET_KITTY_VIRTUAL_PLACEHOLDER: GhosttyRowData =
    GHOSTTY_ROW_DATA_KITTY_VIRTUAL_PLACEHOLDER;
pub const GHOSTTY_ROW_DATA_DIRTY: GhosttyRowData = 8;
pub const ROW_GET_DIRTY: GhosttyRowData = GHOSTTY_ROW_DATA_DIRTY;
pub const GHOSTTY_ROW_DATA_MAX_VALUE: GhosttyRowData = 2147483647;
pub const ROW_GET_MAX_VALUE: GhosttyRowData = GHOSTTY_ROW_DATA_MAX_VALUE;

// GhosttyRowSemanticPrompt (C prefix GHOSTTY_ROW_SEMANTIC_)
pub const GHOSTTY_ROW_SEMANTIC_NONE: GhosttyRowSemanticPrompt = 0;
pub const GHOSTTY_ROW_SEMANTIC_PROMPT: GhosttyRowSemanticPrompt = 1;
pub const GHOSTTY_ROW_SEMANTIC_PROMPT_CONTINUATION: GhosttyRowSemanticPrompt = 2;
pub const GHOSTTY_ROW_SEMANTIC_MAX_VALUE: GhosttyRowSemanticPrompt = 2147483647;

// GhosttySearchData (C prefix GHOSTTY_SEARCH_DATA_)
pub const GHOSTTY_SEARCH_DATA_INVALID: GhosttySearchData = 0;
pub const SEARCH_DATA_INVALID: GhosttySearchData = GHOSTTY_SEARCH_DATA_INVALID;
pub const GHOSTTY_SEARCH_DATA_STATUS: GhosttySearchData = 1;
pub const SEARCH_DATA_STATUS: GhosttySearchData = GHOSTTY_SEARCH_DATA_STATUS;
pub const GHOSTTY_SEARCH_DATA_NEEDLE: GhosttySearchData = 2;
pub const SEARCH_DATA_NEEDLE: GhosttySearchData = GHOSTTY_SEARCH_DATA_NEEDLE;
pub const GHOSTTY_SEARCH_DATA_TOTAL_MATCHES: GhosttySearchData = 3;
pub const SEARCH_DATA_TOTAL_MATCHES: GhosttySearchData = GHOSTTY_SEARCH_DATA_TOTAL_MATCHES;
pub const GHOSTTY_SEARCH_DATA_SELECTED_INDEX: GhosttySearchData = 4;
pub const SEARCH_DATA_SELECTED_INDEX: GhosttySearchData = GHOSTTY_SEARCH_DATA_SELECTED_INDEX;
pub const GHOSTTY_SEARCH_DATA_SELECTED_MATCH: GhosttySearchData = 5;
pub const SEARCH_DATA_SELECTED_MATCH: GhosttySearchData = GHOSTTY_SEARCH_DATA_SELECTED_MATCH;
pub const GHOSTTY_SEARCH_DATA_MATCHES: GhosttySearchData = 6;
pub const SEARCH_DATA_MATCHES: GhosttySearchData = GHOSTTY_SEARCH_DATA_MATCHES;
pub const GHOSTTY_SEARCH_DATA_VIEWPORT_MATCHES: GhosttySearchData = 7;
pub const SEARCH_DATA_VIEWPORT_MATCHES: GhosttySearchData = GHOSTTY_SEARCH_DATA_VIEWPORT_MATCHES;
pub const GHOSTTY_SEARCH_DATA_SELECT_SCROLL: GhosttySearchData = 8;
pub const SEARCH_DATA_SELECT_SCROLL: GhosttySearchData = GHOSTTY_SEARCH_DATA_SELECT_SCROLL;
pub const GHOSTTY_SEARCH_DATA_MAX_VALUE: GhosttySearchData = 2147483647;
pub const SEARCH_DATA_MAX_VALUE: GhosttySearchData = GHOSTTY_SEARCH_DATA_MAX_VALUE;

// GhosttySearchOption (C prefix GHOSTTY_SEARCH_OPT_)
pub const GHOSTTY_SEARCH_OPT_INVALID: GhosttySearchOption = 0;
pub const SEARCH_OPT_INVALID: GhosttySearchOption = GHOSTTY_SEARCH_OPT_INVALID;
pub const GHOSTTY_SEARCH_OPT_NEEDLE: GhosttySearchOption = 1;
pub const SEARCH_OPT_NEEDLE: GhosttySearchOption = GHOSTTY_SEARCH_OPT_NEEDLE;
pub const GHOSTTY_SEARCH_OPT_SELECT_SCROLL: GhosttySearchOption = 4;
pub const SEARCH_OPT_SELECT_SCROLL: GhosttySearchOption = GHOSTTY_SEARCH_OPT_SELECT_SCROLL;
pub const GHOSTTY_SEARCH_OPT_MAX_VALUE: GhosttySearchOption = 2147483647;
pub const SEARCH_OPT_MAX_VALUE: GhosttySearchOption = GHOSTTY_SEARCH_OPT_MAX_VALUE;

// GhosttySearchScroll (C prefix GHOSTTY_SEARCH_SCROLL_)
pub const GHOSTTY_SEARCH_SCROLL_IF_NEEDED: GhosttySearchScroll = 0;
pub const SEARCH_SCROLL_IF_NEEDED: GhosttySearchScroll = GHOSTTY_SEARCH_SCROLL_IF_NEEDED;
pub const GHOSTTY_SEARCH_SCROLL_NONE: GhosttySearchScroll = 1;
pub const SEARCH_SCROLL_NONE: GhosttySearchScroll = GHOSTTY_SEARCH_SCROLL_NONE;
pub const GHOSTTY_SEARCH_SCROLL_MAX_VALUE: GhosttySearchScroll = 2147483647;
pub const SEARCH_SCROLL_MAX_VALUE: GhosttySearchScroll = GHOSTTY_SEARCH_SCROLL_MAX_VALUE;

// GhosttySearchStatus (C prefix GHOSTTY_SEARCH_STATUS_)
pub const GHOSTTY_SEARCH_STATUS_RUNNING: GhosttySearchStatus = 0;
pub const SEARCH_STATUS_RUNNING: GhosttySearchStatus = GHOSTTY_SEARCH_STATUS_RUNNING;
pub const GHOSTTY_SEARCH_STATUS_FEED_REQUIRED: GhosttySearchStatus = 1;
pub const SEARCH_STATUS_FEED_REQUIRED: GhosttySearchStatus = GHOSTTY_SEARCH_STATUS_FEED_REQUIRED;
pub const GHOSTTY_SEARCH_STATUS_COMPLETE: GhosttySearchStatus = 2;
pub const SEARCH_STATUS_COMPLETE: GhosttySearchStatus = GHOSTTY_SEARCH_STATUS_COMPLETE;
pub const GHOSTTY_SEARCH_STATUS_MAX_VALUE: GhosttySearchStatus = 2147483647;
pub const SEARCH_STATUS_MAX_VALUE: GhosttySearchStatus = GHOSTTY_SEARCH_STATUS_MAX_VALUE;

// GhosttySelectionAdjust (C prefix GHOSTTY_SELECTION_ADJUST_)
pub const GHOSTTY_SELECTION_ADJUST_LEFT: GhosttySelectionAdjust = 0;
pub const SELECTION_ADJUST_LEFT: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_LEFT;
pub const GHOSTTY_SELECTION_ADJUST_RIGHT: GhosttySelectionAdjust = 1;
pub const SELECTION_ADJUST_RIGHT: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_RIGHT;
pub const GHOSTTY_SELECTION_ADJUST_UP: GhosttySelectionAdjust = 2;
pub const SELECTION_ADJUST_UP: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_UP;
pub const GHOSTTY_SELECTION_ADJUST_DOWN: GhosttySelectionAdjust = 3;
pub const SELECTION_ADJUST_DOWN: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_DOWN;
pub const GHOSTTY_SELECTION_ADJUST_HOME: GhosttySelectionAdjust = 4;
pub const SELECTION_ADJUST_HOME: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_HOME;
pub const GHOSTTY_SELECTION_ADJUST_END: GhosttySelectionAdjust = 5;
pub const SELECTION_ADJUST_END: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_END;
pub const GHOSTTY_SELECTION_ADJUST_PAGE_UP: GhosttySelectionAdjust = 6;
pub const SELECTION_ADJUST_PAGE_UP: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_PAGE_UP;
pub const GHOSTTY_SELECTION_ADJUST_PAGE_DOWN: GhosttySelectionAdjust = 7;
pub const SELECTION_ADJUST_PAGE_DOWN: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_PAGE_DOWN;
pub const GHOSTTY_SELECTION_ADJUST_BEGINNING_OF_LINE: GhosttySelectionAdjust = 8;
pub const SELECTION_ADJUST_BEGINNING_OF_LINE: GhosttySelectionAdjust =
    GHOSTTY_SELECTION_ADJUST_BEGINNING_OF_LINE;
pub const GHOSTTY_SELECTION_ADJUST_END_OF_LINE: GhosttySelectionAdjust = 9;
pub const SELECTION_ADJUST_END_OF_LINE: GhosttySelectionAdjust =
    GHOSTTY_SELECTION_ADJUST_END_OF_LINE;
pub const GHOSTTY_SELECTION_ADJUST_MAX_VALUE: GhosttySelectionAdjust = 2147483647;
pub const SELECTION_ADJUST_MAX_VALUE: GhosttySelectionAdjust = GHOSTTY_SELECTION_ADJUST_MAX_VALUE;

// GhosttySelectionGestureAutoscroll (C prefix GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_)
pub const GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE: GhosttySelectionGestureAutoscroll = 0;
pub const GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_UP: GhosttySelectionGestureAutoscroll = 1;
pub const GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_DOWN: GhosttySelectionGestureAutoscroll = 2;
pub const GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_MAX_VALUE: GhosttySelectionGestureAutoscroll =
    2147483647;

// GhosttySelectionGestureBehavior (C prefix GHOSTTY_SELECTION_GESTURE_BEHAVIOR_)
pub const GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL: GhosttySelectionGestureBehavior = 0;
pub const GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD: GhosttySelectionGestureBehavior = 1;
pub const GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE: GhosttySelectionGestureBehavior = 2;
pub const GHOSTTY_SELECTION_GESTURE_BEHAVIOR_OUTPUT: GhosttySelectionGestureBehavior = 3;
pub const GHOSTTY_SELECTION_GESTURE_BEHAVIOR_MAX_VALUE: GhosttySelectionGestureBehavior =
    2147483647;

// GhosttySelectionGestureData (C prefix GHOSTTY_SELECTION_GESTURE_DATA_)
pub const GHOSTTY_SELECTION_GESTURE_DATA_INVALID: GhosttySelectionGestureData = 0;
pub const GHOSTTY_SELECTION_GESTURE_DATA_CLICK_COUNT: GhosttySelectionGestureData = 1;
pub const GHOSTTY_SELECTION_GESTURE_DATA_DRAGGED: GhosttySelectionGestureData = 2;
pub const GHOSTTY_SELECTION_GESTURE_DATA_AUTOSCROLL: GhosttySelectionGestureData = 3;
pub const GHOSTTY_SELECTION_GESTURE_DATA_BEHAVIOR: GhosttySelectionGestureData = 4;
pub const GHOSTTY_SELECTION_GESTURE_DATA_ANCHOR: GhosttySelectionGestureData = 5;
pub const GHOSTTY_SELECTION_GESTURE_DATA_MAX_VALUE: GhosttySelectionGestureData = 2147483647;

// GhosttySelectionGestureEventOption (C prefix GHOSTTY_SELECTION_GESTURE_EVENT_OPT_)
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_INVALID: GhosttySelectionGestureEventOption = 0;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF: GhosttySelectionGestureEventOption = 1;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION: GhosttySelectionGestureEventOption = 2;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_DISTANCE: GhosttySelectionGestureEventOption =
    3;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_TIME_NS: GhosttySelectionGestureEventOption = 4;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_INTERVAL_NS:
    GhosttySelectionGestureEventOption = 5;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS:
    GhosttySelectionGestureEventOption = 6;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_BEHAVIORS: GhosttySelectionGestureEventOption = 7;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE: GhosttySelectionGestureEventOption = 8;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY: GhosttySelectionGestureEventOption = 9;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_VIEWPORT: GhosttySelectionGestureEventOption = 10;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_OPT_MAX_VALUE: GhosttySelectionGestureEventOption =
    2147483647;

// GhosttySelectionGestureEventType (C prefix GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_)
pub const GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS: GhosttySelectionGestureEventType = 0;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE: GhosttySelectionGestureEventType = 1;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG: GhosttySelectionGestureEventType = 2;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_AUTOSCROLL_TICK: GhosttySelectionGestureEventType =
    3;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DEEP_PRESS: GhosttySelectionGestureEventType = 4;
pub const GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_MAX_VALUE: GhosttySelectionGestureEventType =
    2147483647;

// GhosttySelectionOrder (C prefix GHOSTTY_SELECTION_ORDER_)
pub const GHOSTTY_SELECTION_ORDER_FORWARD: GhosttySelectionOrder = 0;
pub const SELECTION_ORDER_FORWARD: GhosttySelectionOrder = GHOSTTY_SELECTION_ORDER_FORWARD;
pub const GHOSTTY_SELECTION_ORDER_REVERSE: GhosttySelectionOrder = 1;
pub const SELECTION_ORDER_REVERSE: GhosttySelectionOrder = GHOSTTY_SELECTION_ORDER_REVERSE;
pub const GHOSTTY_SELECTION_ORDER_MIRRORED_FORWARD: GhosttySelectionOrder = 2;
pub const SELECTION_ORDER_MIRRORED_FORWARD: GhosttySelectionOrder =
    GHOSTTY_SELECTION_ORDER_MIRRORED_FORWARD;
pub const GHOSTTY_SELECTION_ORDER_MIRRORED_REVERSE: GhosttySelectionOrder = 3;
pub const SELECTION_ORDER_MIRRORED_REVERSE: GhosttySelectionOrder =
    GHOSTTY_SELECTION_ORDER_MIRRORED_REVERSE;
pub const GHOSTTY_SELECTION_ORDER_MAX_VALUE: GhosttySelectionOrder = 2147483647;
pub const SELECTION_ORDER_MAX_VALUE: GhosttySelectionOrder = GHOSTTY_SELECTION_ORDER_MAX_VALUE;

// GhosttySemanticPromptKind (C prefix GHOSTTY_SEMANTIC_PROMPT_)
pub const GHOSTTY_SEMANTIC_PROMPT_INVALID: GhosttySemanticPromptKind = 0;
pub const SEMANTIC_PROMPT_INVALID: GhosttySemanticPromptKind = GHOSTTY_SEMANTIC_PROMPT_INVALID;
pub const GHOSTTY_SEMANTIC_PROMPT_PROMPT_START: GhosttySemanticPromptKind = 1;
pub const SEMANTIC_PROMPT_PROMPT_START: GhosttySemanticPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_PROMPT_START;
pub const GHOSTTY_SEMANTIC_PROMPT_INPUT_START: GhosttySemanticPromptKind = 2;
pub const SEMANTIC_PROMPT_INPUT_START: GhosttySemanticPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_INPUT_START;
pub const GHOSTTY_SEMANTIC_PROMPT_OUTPUT_START: GhosttySemanticPromptKind = 3;
pub const SEMANTIC_PROMPT_OUTPUT_START: GhosttySemanticPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_OUTPUT_START;
pub const GHOSTTY_SEMANTIC_PROMPT_COMMAND_END: GhosttySemanticPromptKind = 4;
pub const SEMANTIC_PROMPT_COMMAND_END: GhosttySemanticPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_COMMAND_END;
pub const GHOSTTY_SEMANTIC_PROMPT_MAX_VALUE: GhosttySemanticPromptKind = 2147483647;
pub const SEMANTIC_PROMPT_MAX_VALUE: GhosttySemanticPromptKind = GHOSTTY_SEMANTIC_PROMPT_MAX_VALUE;

// GhosttySemanticPromptPromptKind (C prefix GHOSTTY_SEMANTIC_PROMPT_PROMPT_)
pub const GHOSTTY_SEMANTIC_PROMPT_PROMPT_PRIMARY: GhosttySemanticPromptPromptKind = 0;
pub const SEMANTIC_PROMPT_PROMPT_PRIMARY: GhosttySemanticPromptPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_PROMPT_PRIMARY;
pub const GHOSTTY_SEMANTIC_PROMPT_PROMPT_RIGHT: GhosttySemanticPromptPromptKind = 1;
pub const SEMANTIC_PROMPT_PROMPT_RIGHT: GhosttySemanticPromptPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_PROMPT_RIGHT;
pub const GHOSTTY_SEMANTIC_PROMPT_PROMPT_CONTINUATION: GhosttySemanticPromptPromptKind = 2;
pub const SEMANTIC_PROMPT_PROMPT_CONTINUATION: GhosttySemanticPromptPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_PROMPT_CONTINUATION;
pub const GHOSTTY_SEMANTIC_PROMPT_PROMPT_SECONDARY: GhosttySemanticPromptPromptKind = 3;
pub const SEMANTIC_PROMPT_PROMPT_SECONDARY: GhosttySemanticPromptPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_PROMPT_SECONDARY;
pub const GHOSTTY_SEMANTIC_PROMPT_PROMPT_MAX_VALUE: GhosttySemanticPromptPromptKind = 2147483647;
pub const SEMANTIC_PROMPT_PROMPT_MAX_VALUE: GhosttySemanticPromptPromptKind =
    GHOSTTY_SEMANTIC_PROMPT_PROMPT_MAX_VALUE;

// GhosttySgrAttributeTag (C prefix GHOSTTY_SGR_ATTR_)
pub const GHOSTTY_SGR_ATTR_UNSET: GhosttySgrAttributeTag = 0;
pub const SGR_ATTR_UNSET: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_UNSET;
pub const GHOSTTY_SGR_ATTR_UNKNOWN: GhosttySgrAttributeTag = 1;
pub const SGR_ATTR_UNKNOWN: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_UNKNOWN;
pub const GHOSTTY_SGR_ATTR_BOLD: GhosttySgrAttributeTag = 2;
pub const SGR_ATTR_BOLD: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_BOLD;
pub const GHOSTTY_SGR_ATTR_RESET_BOLD: GhosttySgrAttributeTag = 3;
pub const SGR_ATTR_RESET_BOLD: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_BOLD;
pub const GHOSTTY_SGR_ATTR_ITALIC: GhosttySgrAttributeTag = 4;
pub const SGR_ATTR_ITALIC: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_ITALIC;
pub const GHOSTTY_SGR_ATTR_RESET_ITALIC: GhosttySgrAttributeTag = 5;
pub const SGR_ATTR_RESET_ITALIC: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_ITALIC;
pub const GHOSTTY_SGR_ATTR_FAINT: GhosttySgrAttributeTag = 6;
pub const SGR_ATTR_FAINT: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_FAINT;
pub const GHOSTTY_SGR_ATTR_UNDERLINE: GhosttySgrAttributeTag = 7;
pub const SGR_ATTR_UNDERLINE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_UNDERLINE;
pub const GHOSTTY_SGR_ATTR_UNDERLINE_COLOR: GhosttySgrAttributeTag = 8;
pub const SGR_ATTR_UNDERLINE_COLOR: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_UNDERLINE_COLOR;
pub const GHOSTTY_SGR_ATTR_UNDERLINE_COLOR_256: GhosttySgrAttributeTag = 9;
pub const SGR_ATTR_UNDERLINE_COLOR_256: GhosttySgrAttributeTag =
    GHOSTTY_SGR_ATTR_UNDERLINE_COLOR_256;
pub const GHOSTTY_SGR_ATTR_RESET_UNDERLINE_COLOR: GhosttySgrAttributeTag = 10;
pub const SGR_ATTR_RESET_UNDERLINE_COLOR: GhosttySgrAttributeTag =
    GHOSTTY_SGR_ATTR_RESET_UNDERLINE_COLOR;
pub const GHOSTTY_SGR_ATTR_OVERLINE: GhosttySgrAttributeTag = 11;
pub const SGR_ATTR_OVERLINE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_OVERLINE;
pub const GHOSTTY_SGR_ATTR_RESET_OVERLINE: GhosttySgrAttributeTag = 12;
pub const SGR_ATTR_RESET_OVERLINE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_OVERLINE;
pub const GHOSTTY_SGR_ATTR_BLINK: GhosttySgrAttributeTag = 13;
pub const SGR_ATTR_BLINK: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_BLINK;
pub const GHOSTTY_SGR_ATTR_RESET_BLINK: GhosttySgrAttributeTag = 14;
pub const SGR_ATTR_RESET_BLINK: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_BLINK;
pub const GHOSTTY_SGR_ATTR_INVERSE: GhosttySgrAttributeTag = 15;
pub const SGR_ATTR_INVERSE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_INVERSE;
pub const GHOSTTY_SGR_ATTR_RESET_INVERSE: GhosttySgrAttributeTag = 16;
pub const SGR_ATTR_RESET_INVERSE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_INVERSE;
pub const GHOSTTY_SGR_ATTR_INVISIBLE: GhosttySgrAttributeTag = 17;
pub const SGR_ATTR_INVISIBLE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_INVISIBLE;
pub const GHOSTTY_SGR_ATTR_RESET_INVISIBLE: GhosttySgrAttributeTag = 18;
pub const SGR_ATTR_RESET_INVISIBLE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_INVISIBLE;
pub const GHOSTTY_SGR_ATTR_STRIKETHROUGH: GhosttySgrAttributeTag = 19;
pub const SGR_ATTR_STRIKETHROUGH: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_STRIKETHROUGH;
pub const GHOSTTY_SGR_ATTR_RESET_STRIKETHROUGH: GhosttySgrAttributeTag = 20;
pub const SGR_ATTR_RESET_STRIKETHROUGH: GhosttySgrAttributeTag =
    GHOSTTY_SGR_ATTR_RESET_STRIKETHROUGH;
pub const GHOSTTY_SGR_ATTR_DIRECT_COLOR_FG: GhosttySgrAttributeTag = 21;
pub const SGR_ATTR_DIRECT_COLOR_FG: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_DIRECT_COLOR_FG;
pub const GHOSTTY_SGR_ATTR_DIRECT_COLOR_BG: GhosttySgrAttributeTag = 22;
pub const SGR_ATTR_DIRECT_COLOR_BG: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_DIRECT_COLOR_BG;
pub const GHOSTTY_SGR_ATTR_BG_8: GhosttySgrAttributeTag = 23;
pub const SGR_ATTR_BG_8: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_BG_8;
pub const GHOSTTY_SGR_ATTR_FG_8: GhosttySgrAttributeTag = 24;
pub const SGR_ATTR_FG_8: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_FG_8;
pub const GHOSTTY_SGR_ATTR_RESET_FG: GhosttySgrAttributeTag = 25;
pub const SGR_ATTR_RESET_FG: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_FG;
pub const GHOSTTY_SGR_ATTR_RESET_BG: GhosttySgrAttributeTag = 26;
pub const SGR_ATTR_RESET_BG: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_RESET_BG;
pub const GHOSTTY_SGR_ATTR_BRIGHT_BG_8: GhosttySgrAttributeTag = 27;
pub const SGR_ATTR_BRIGHT_BG_8: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_BRIGHT_BG_8;
pub const GHOSTTY_SGR_ATTR_BRIGHT_FG_8: GhosttySgrAttributeTag = 28;
pub const SGR_ATTR_BRIGHT_FG_8: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_BRIGHT_FG_8;
pub const GHOSTTY_SGR_ATTR_BG_256: GhosttySgrAttributeTag = 29;
pub const SGR_ATTR_BG_256: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_BG_256;
pub const GHOSTTY_SGR_ATTR_FG_256: GhosttySgrAttributeTag = 30;
pub const SGR_ATTR_FG_256: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_FG_256;
pub const GHOSTTY_SGR_ATTR_MAX_VALUE: GhosttySgrAttributeTag = 2147483647;
pub const SGR_ATTR_MAX_VALUE: GhosttySgrAttributeTag = GHOSTTY_SGR_ATTR_MAX_VALUE;

// GhosttySgrUnderline (C prefix GHOSTTY_SGR_UNDERLINE_)
pub const GHOSTTY_SGR_UNDERLINE_NONE: GhosttySgrUnderline = 0;
pub const SGR_UNDERLINE_NONE: GhosttySgrUnderline = GHOSTTY_SGR_UNDERLINE_NONE;
pub const GHOSTTY_SGR_UNDERLINE_SINGLE: GhosttySgrUnderline = 1;
pub const SGR_UNDERLINE_SINGLE: GhosttySgrUnderline = GHOSTTY_SGR_UNDERLINE_SINGLE;
pub const GHOSTTY_SGR_UNDERLINE_DOUBLE: GhosttySgrUnderline = 2;
pub const SGR_UNDERLINE_DOUBLE: GhosttySgrUnderline = GHOSTTY_SGR_UNDERLINE_DOUBLE;
pub const GHOSTTY_SGR_UNDERLINE_CURLY: GhosttySgrUnderline = 3;
pub const SGR_UNDERLINE_CURLY: GhosttySgrUnderline = GHOSTTY_SGR_UNDERLINE_CURLY;
pub const GHOSTTY_SGR_UNDERLINE_DOTTED: GhosttySgrUnderline = 4;
pub const SGR_UNDERLINE_DOTTED: GhosttySgrUnderline = GHOSTTY_SGR_UNDERLINE_DOTTED;
pub const GHOSTTY_SGR_UNDERLINE_DASHED: GhosttySgrUnderline = 5;
pub const SGR_UNDERLINE_DASHED: GhosttySgrUnderline = GHOSTTY_SGR_UNDERLINE_DASHED;
pub const GHOSTTY_SGR_UNDERLINE_MAX_VALUE: GhosttySgrUnderline = 2147483647;
pub const SGR_UNDERLINE_MAX_VALUE: GhosttySgrUnderline = GHOSTTY_SGR_UNDERLINE_MAX_VALUE;

// GhosttySizeReportStyle (C prefix GHOSTTY_SIZE_REPORT_)
pub const GHOSTTY_SIZE_REPORT_MODE_2048: GhosttySizeReportStyle = 0;
pub const SIZE_REPORT_MODE_2048: GhosttySizeReportStyle = GHOSTTY_SIZE_REPORT_MODE_2048;
pub const GHOSTTY_SIZE_REPORT_CSI_14_T: GhosttySizeReportStyle = 1;
pub const SIZE_REPORT_CSI_14_T: GhosttySizeReportStyle = GHOSTTY_SIZE_REPORT_CSI_14_T;
pub const GHOSTTY_SIZE_REPORT_CSI_16_T: GhosttySizeReportStyle = 2;
pub const SIZE_REPORT_CSI_16_T: GhosttySizeReportStyle = GHOSTTY_SIZE_REPORT_CSI_16_T;
pub const GHOSTTY_SIZE_REPORT_CSI_18_T: GhosttySizeReportStyle = 3;
pub const SIZE_REPORT_CSI_18_T: GhosttySizeReportStyle = GHOSTTY_SIZE_REPORT_CSI_18_T;
pub const GHOSTTY_SIZE_REPORT_CSI_19_T: GhosttySizeReportStyle = 4;
pub const SIZE_REPORT_CSI_19_T: GhosttySizeReportStyle = GHOSTTY_SIZE_REPORT_CSI_19_T;
pub const GHOSTTY_SIZE_REPORT_STYLE_MAX_VALUE: GhosttySizeReportStyle = 2147483647;
pub const SIZE_REPORT_STYLE_MAX_VALUE: GhosttySizeReportStyle = GHOSTTY_SIZE_REPORT_STYLE_MAX_VALUE;

// GhosttySnapshotDecoderData (C prefix GHOSTTY_SNAPSHOT_DECODER_DATA_)
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_INVALID: GhosttySnapshotDecoderData = 0;
pub const SNAPSHOT_DECODER_DATA_INVALID: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_INVALID;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_MAX_CONTINUATION_BYTES: GhosttySnapshotDecoderData = 1;
pub const SNAPSHOT_DECODER_DATA_MAX_CONTINUATION_BYTES: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_MAX_CONTINUATION_BYTES;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_SOURCE_OFFSET: GhosttySnapshotDecoderData = 2;
pub const SNAPSHOT_DECODER_DATA_SOURCE_OFFSET: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_SOURCE_OFFSET;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_HISTORY_ROWS_PRIMARY: GhosttySnapshotDecoderData = 3;
pub const SNAPSHOT_DECODER_DATA_HISTORY_ROWS_PRIMARY: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_HISTORY_ROWS_PRIMARY;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_HISTORY_ROWS_ALTERNATE: GhosttySnapshotDecoderData = 4;
pub const SNAPSHOT_DECODER_DATA_HISTORY_ROWS_ALTERNATE: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_HISTORY_ROWS_ALTERNATE;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_SCREEN: GhosttySnapshotDecoderData = 5;
pub const SNAPSHOT_DECODER_DATA_PROGRESS_SCREEN: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_SCREEN;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_ROWS: GhosttySnapshotDecoderData = 6;
pub const SNAPSHOT_DECODER_DATA_PROGRESS_ROWS: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_ROWS;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_REMAINING: GhosttySnapshotDecoderData = 7;
pub const SNAPSHOT_DECODER_DATA_PROGRESS_REMAINING: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_REMAINING;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_RETAIN_CONTINUATION: GhosttySnapshotDecoderData = 8;
pub const SNAPSHOT_DECODER_DATA_RETAIN_CONTINUATION: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_RETAIN_CONTINUATION;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_COMPRESS_HISTORY: GhosttySnapshotDecoderData = 9;
pub const SNAPSHOT_DECODER_DATA_COMPRESS_HISTORY: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_COMPRESS_HISTORY;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGE_STORAGE_LIMIT: GhosttySnapshotDecoderData = 10;
pub const SNAPSHOT_DECODER_DATA_KITTY_IMAGE_STORAGE_LIMIT: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGE_STORAGE_LIMIT;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_KIND: GhosttySnapshotDecoderData = 11;
pub const SNAPSHOT_DECODER_DATA_PROGRESS_KIND: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_KIND;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_ID: GhosttySnapshotDecoderData = 12;
pub const SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_ID: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_ID;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_FRAME: GhosttySnapshotDecoderData = 13;
pub const SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_FRAME: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_FRAME;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_BYTES: GhosttySnapshotDecoderData = 14;
pub const SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_BYTES: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_BYTES;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGES_PRIMARY: GhosttySnapshotDecoderData = 15;
pub const SNAPSHOT_DECODER_DATA_KITTY_IMAGES_PRIMARY: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGES_PRIMARY;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGES_ALTERNATE: GhosttySnapshotDecoderData = 16;
pub const SNAPSHOT_DECODER_DATA_KITTY_IMAGES_ALTERNATE: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGES_ALTERNATE;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_PRIMARY: GhosttySnapshotDecoderData =
    17;
pub const SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_PRIMARY: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_PRIMARY;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_ALTERNATE: GhosttySnapshotDecoderData =
    18;
pub const SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_ALTERNATE: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_ALTERNATE;
pub const GHOSTTY_SNAPSHOT_DECODER_DATA_MAX_VALUE: GhosttySnapshotDecoderData = 2147483647;
pub const SNAPSHOT_DECODER_DATA_MAX_VALUE: GhosttySnapshotDecoderData =
    GHOSTTY_SNAPSHOT_DECODER_DATA_MAX_VALUE;

// GhosttySnapshotDecoderOption (C prefix GHOSTTY_SNAPSHOT_DECODER_OPT_)
pub const GHOSTTY_SNAPSHOT_DECODER_OPT_INVALID: GhosttySnapshotDecoderOption = 0;
pub const SNAPSHOT_DECODER_OPT_INVALID: GhosttySnapshotDecoderOption =
    GHOSTTY_SNAPSHOT_DECODER_OPT_INVALID;
pub const GHOSTTY_SNAPSHOT_DECODER_OPT_MAX_CONTINUATION_BYTES: GhosttySnapshotDecoderOption = 1;
pub const SNAPSHOT_DECODER_OPT_MAX_CONTINUATION_BYTES: GhosttySnapshotDecoderOption =
    GHOSTTY_SNAPSHOT_DECODER_OPT_MAX_CONTINUATION_BYTES;
pub const GHOSTTY_SNAPSHOT_DECODER_OPT_RETAIN_CONTINUATION: GhosttySnapshotDecoderOption = 2;
pub const SNAPSHOT_DECODER_OPT_RETAIN_CONTINUATION: GhosttySnapshotDecoderOption =
    GHOSTTY_SNAPSHOT_DECODER_OPT_RETAIN_CONTINUATION;
pub const GHOSTTY_SNAPSHOT_DECODER_OPT_COMPRESS_HISTORY: GhosttySnapshotDecoderOption = 3;
pub const SNAPSHOT_DECODER_OPT_COMPRESS_HISTORY: GhosttySnapshotDecoderOption =
    GHOSTTY_SNAPSHOT_DECODER_OPT_COMPRESS_HISTORY;
pub const GHOSTTY_SNAPSHOT_DECODER_OPT_KITTY_IMAGE_STORAGE_LIMIT: GhosttySnapshotDecoderOption = 4;
pub const SNAPSHOT_DECODER_OPT_KITTY_IMAGE_STORAGE_LIMIT: GhosttySnapshotDecoderOption =
    GHOSTTY_SNAPSHOT_DECODER_OPT_KITTY_IMAGE_STORAGE_LIMIT;
pub const GHOSTTY_SNAPSHOT_DECODER_OPT_MAX_VALUE: GhosttySnapshotDecoderOption = 2147483647;
pub const SNAPSHOT_DECODER_OPT_MAX_VALUE: GhosttySnapshotDecoderOption =
    GHOSTTY_SNAPSHOT_DECODER_OPT_MAX_VALUE;

// GhosttySnapshotDecoderProgressKind (C prefix GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_)
pub const GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_PAGE: GhosttySnapshotDecoderProgressKind = 0;
pub const SNAPSHOT_DECODER_PROGRESS_KIND_PAGE: GhosttySnapshotDecoderProgressKind =
    GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_PAGE;
pub const GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_IMAGE: GhosttySnapshotDecoderProgressKind = 1;
pub const SNAPSHOT_DECODER_PROGRESS_KIND_IMAGE: GhosttySnapshotDecoderProgressKind =
    GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_IMAGE;
pub const GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_MAX_VALUE: GhosttySnapshotDecoderProgressKind =
    2147483647;
pub const SNAPSHOT_DECODER_PROGRESS_KIND_MAX_VALUE: GhosttySnapshotDecoderProgressKind =
    GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_MAX_VALUE;

// GhosttyStyleColorTag (C prefix GHOSTTY_STYLE_COLOR_)
pub const GHOSTTY_STYLE_COLOR_NONE: GhosttyStyleColorTag = 0;
pub const STYLE_COLOR_NONE: GhosttyStyleColorTag = GHOSTTY_STYLE_COLOR_NONE;
pub const GHOSTTY_STYLE_COLOR_PALETTE: GhosttyStyleColorTag = 1;
pub const STYLE_COLOR_PALETTE: GhosttyStyleColorTag = GHOSTTY_STYLE_COLOR_PALETTE;
pub const GHOSTTY_STYLE_COLOR_RGB: GhosttyStyleColorTag = 2;
pub const STYLE_COLOR_RGB: GhosttyStyleColorTag = GHOSTTY_STYLE_COLOR_RGB;
pub const GHOSTTY_STYLE_COLOR_TAG_MAX_VALUE: GhosttyStyleColorTag = 2147483647;
pub const STYLE_COLOR_TAG_MAX_VALUE: GhosttyStyleColorTag = GHOSTTY_STYLE_COLOR_TAG_MAX_VALUE;

// GhosttySysLogLevel (C prefix GHOSTTY_SYS_LOG_LEVEL_)
pub const GHOSTTY_SYS_LOG_LEVEL_ERROR: GhosttySysLogLevel = 0;
pub const GHOSTTY_SYS_LOG_LEVEL_WARNING: GhosttySysLogLevel = 1;
pub const GHOSTTY_SYS_LOG_LEVEL_INFO: GhosttySysLogLevel = 2;
pub const GHOSTTY_SYS_LOG_LEVEL_DEBUG: GhosttySysLogLevel = 3;
pub const GHOSTTY_SYS_LOG_LEVEL_MAX_VALUE: GhosttySysLogLevel = 2147483647;

// GhosttySysOption (C prefix GHOSTTY_SYS_OPT_)
pub const GHOSTTY_SYS_OPT_INVALID: GhosttySysOption = 0;
pub const SYS_OPT_INVALID: GhosttySysOption = GHOSTTY_SYS_OPT_INVALID;
pub const GHOSTTY_SYS_OPT_USERDATA: GhosttySysOption = 1;
pub const SYS_OPT_USERDATA: GhosttySysOption = GHOSTTY_SYS_OPT_USERDATA;
pub const GHOSTTY_SYS_OPT_DECODE_PNG: GhosttySysOption = 2;
pub const SYS_OPT_DECODE_PNG: GhosttySysOption = GHOSTTY_SYS_OPT_DECODE_PNG;
pub const GHOSTTY_SYS_OPT_LOG: GhosttySysOption = 3;
pub const SYS_OPT_LOG: GhosttySysOption = GHOSTTY_SYS_OPT_LOG;
pub const GHOSTTY_SYS_OPT_RANDOM_SECURE: GhosttySysOption = 4;
pub const SYS_OPT_RANDOM_SECURE: GhosttySysOption = GHOSTTY_SYS_OPT_RANDOM_SECURE;
pub const GHOSTTY_SYS_OPT_MAX_VALUE: GhosttySysOption = 2147483647;
pub const SYS_OPT_MAX_VALUE: GhosttySysOption = GHOSTTY_SYS_OPT_MAX_VALUE;

// GhosttyTerminalBoundary (C prefix GHOSTTY_TERMINAL_BOUNDARY_)
pub const GHOSTTY_TERMINAL_BOUNDARY_GROUND: GhosttyTerminalBoundary = 1;
pub const BOUNDARY_GROUND: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_GROUND;
pub const GHOSTTY_TERMINAL_BOUNDARY_APC_START: GhosttyTerminalBoundary = 2;
pub const BOUNDARY_APC_START: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_APC_START;
pub const GHOSTTY_TERMINAL_BOUNDARY_APC_END: GhosttyTerminalBoundary = 4;
pub const BOUNDARY_APC_END: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_APC_END;
pub const GHOSTTY_TERMINAL_BOUNDARY_DCS_START: GhosttyTerminalBoundary = 8;
pub const BOUNDARY_DCS_START: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_DCS_START;
pub const GHOSTTY_TERMINAL_BOUNDARY_DCS_END: GhosttyTerminalBoundary = 16;
pub const BOUNDARY_DCS_END: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_DCS_END;
pub const GHOSTTY_TERMINAL_BOUNDARY_OSC_START: GhosttyTerminalBoundary = 32;
pub const BOUNDARY_OSC_START: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_OSC_START;
pub const GHOSTTY_TERMINAL_BOUNDARY_OSC_END: GhosttyTerminalBoundary = 64;
pub const BOUNDARY_OSC_END: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_OSC_END;
pub const GHOSTTY_TERMINAL_BOUNDARY_MAX_VALUE: GhosttyTerminalBoundary = 2147483647;
pub const BOUNDARY_MAX_VALUE: GhosttyTerminalBoundary = GHOSTTY_TERMINAL_BOUNDARY_MAX_VALUE;

// GhosttyTerminalCompressionMode (C prefix GHOSTTY_TERMINAL_COMPRESSION_MODE_)
pub const GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL: GhosttyTerminalCompressionMode = 0;
pub const COMPRESSION_MODE_INCREMENTAL: GhosttyTerminalCompressionMode =
    GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL;
pub const GHOSTTY_TERMINAL_COMPRESSION_MODE_FULL: GhosttyTerminalCompressionMode = 1;
pub const COMPRESSION_MODE_FULL: GhosttyTerminalCompressionMode =
    GHOSTTY_TERMINAL_COMPRESSION_MODE_FULL;
pub const GHOSTTY_TERMINAL_COMPRESSION_MODE_MAX_VALUE: GhosttyTerminalCompressionMode = 2147483647;
pub const COMPRESSION_MODE_MAX_VALUE: GhosttyTerminalCompressionMode =
    GHOSTTY_TERMINAL_COMPRESSION_MODE_MAX_VALUE;

// GhosttyTerminalCompressionResult (C prefix GHOSTTY_TERMINAL_COMPRESSION_RESULT_)
pub const GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED: GhosttyTerminalCompressionResult = 0;
pub const COMPRESSION_RESULT_UNSUPPORTED: GhosttyTerminalCompressionResult =
    GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED;
pub const GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING: GhosttyTerminalCompressionResult = 1;
pub const COMPRESSION_RESULT_PENDING: GhosttyTerminalCompressionResult =
    GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING;
pub const GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE: GhosttyTerminalCompressionResult = 2;
pub const COMPRESSION_RESULT_COMPLETE: GhosttyTerminalCompressionResult =
    GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE;
pub const GHOSTTY_TERMINAL_COMPRESSION_RESULT_MAX_VALUE: GhosttyTerminalCompressionResult =
    2147483647;
pub const COMPRESSION_RESULT_MAX_VALUE: GhosttyTerminalCompressionResult =
    GHOSTTY_TERMINAL_COMPRESSION_RESULT_MAX_VALUE;

// GhosttyTerminalData (C prefix GHOSTTY_TERMINAL_DATA_)
pub const GHOSTTY_TERMINAL_DATA_INVALID: GhosttyTerminalData = 0;
pub const TDATA_INVALID: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_INVALID;
pub const GHOSTTY_TERMINAL_DATA_COLS: GhosttyTerminalData = 1;
pub const TDATA_COLS: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_COLS;
pub const GHOSTTY_TERMINAL_DATA_ROWS: GhosttyTerminalData = 2;
pub const TDATA_ROWS: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_ROWS;
pub const GHOSTTY_TERMINAL_DATA_CURSOR_X: GhosttyTerminalData = 3;
pub const TDATA_CURSOR_X: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_CURSOR_X;
pub const GHOSTTY_TERMINAL_DATA_CURSOR_Y: GhosttyTerminalData = 4;
pub const TDATA_CURSOR_Y: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_CURSOR_Y;
pub const GHOSTTY_TERMINAL_DATA_CURSOR_PENDING_WRAP: GhosttyTerminalData = 5;
pub const TDATA_CURSOR_PENDING_WRAP: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_CURSOR_PENDING_WRAP;
pub const GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN: GhosttyTerminalData = 6;
pub const TDATA_ACTIVE_SCREEN: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN;
pub const GHOSTTY_TERMINAL_DATA_CURSOR_VISIBLE: GhosttyTerminalData = 7;
pub const TDATA_CURSOR_VISIBLE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_CURSOR_VISIBLE;
pub const GHOSTTY_TERMINAL_DATA_KITTY_KEYBOARD_FLAGS: GhosttyTerminalData = 8;
pub const TDATA_KITTY_KEYBOARD_FLAGS: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_KITTY_KEYBOARD_FLAGS;
pub const GHOSTTY_TERMINAL_DATA_SCROLLBAR: GhosttyTerminalData = 9;
pub const TDATA_SCROLLBAR: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_SCROLLBAR;
pub const GHOSTTY_TERMINAL_DATA_CURSOR_SGR_STYLE: GhosttyTerminalData = 10;
pub const TDATA_CURSOR_SGR_STYLE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_CURSOR_SGR_STYLE;
pub const GHOSTTY_TERMINAL_DATA_MOUSE_TRACKING: GhosttyTerminalData = 11;
pub const TDATA_MOUSE_TRACKING: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_MOUSE_TRACKING;
pub const GHOSTTY_TERMINAL_DATA_TITLE: GhosttyTerminalData = 12;
pub const TDATA_TITLE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_TITLE;
pub const GHOSTTY_TERMINAL_DATA_PWD: GhosttyTerminalData = 13;
pub const TDATA_PWD: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_PWD;
pub const GHOSTTY_TERMINAL_DATA_TOTAL_ROWS: GhosttyTerminalData = 14;
pub const TDATA_TOTAL_ROWS: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_TOTAL_ROWS;
pub const GHOSTTY_TERMINAL_DATA_SCROLLBACK_ROWS: GhosttyTerminalData = 15;
pub const TDATA_SCROLLBACK_ROWS: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_SCROLLBACK_ROWS;
pub const GHOSTTY_TERMINAL_DATA_WIDTH_PX: GhosttyTerminalData = 16;
pub const TDATA_WIDTH_PX: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_WIDTH_PX;
pub const GHOSTTY_TERMINAL_DATA_HEIGHT_PX: GhosttyTerminalData = 17;
pub const TDATA_HEIGHT_PX: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_HEIGHT_PX;
pub const GHOSTTY_TERMINAL_DATA_COLOR_FOREGROUND: GhosttyTerminalData = 18;
pub const TDATA_COLOR_FOREGROUND: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_COLOR_FOREGROUND;
pub const GHOSTTY_TERMINAL_DATA_COLOR_BACKGROUND: GhosttyTerminalData = 19;
pub const TDATA_COLOR_BACKGROUND: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_COLOR_BACKGROUND;
pub const GHOSTTY_TERMINAL_DATA_COLOR_CURSOR: GhosttyTerminalData = 20;
pub const TDATA_COLOR_CURSOR: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_COLOR_CURSOR;
pub const GHOSTTY_TERMINAL_DATA_COLOR_PALETTE: GhosttyTerminalData = 21;
pub const TDATA_COLOR_PALETTE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_COLOR_PALETTE;
pub const GHOSTTY_TERMINAL_DATA_COLOR_FOREGROUND_DEFAULT: GhosttyTerminalData = 22;
pub const TDATA_COLOR_FOREGROUND_DEFAULT: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_COLOR_FOREGROUND_DEFAULT;
pub const GHOSTTY_TERMINAL_DATA_COLOR_BACKGROUND_DEFAULT: GhosttyTerminalData = 23;
pub const TDATA_COLOR_BACKGROUND_DEFAULT: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_COLOR_BACKGROUND_DEFAULT;
pub const GHOSTTY_TERMINAL_DATA_COLOR_CURSOR_DEFAULT: GhosttyTerminalData = 24;
pub const TDATA_COLOR_CURSOR_DEFAULT: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_COLOR_CURSOR_DEFAULT;
pub const GHOSTTY_TERMINAL_DATA_COLOR_PALETTE_DEFAULT: GhosttyTerminalData = 25;
pub const TDATA_COLOR_PALETTE_DEFAULT: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_COLOR_PALETTE_DEFAULT;
pub const GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_STORAGE_LIMIT: GhosttyTerminalData = 26;
pub const TDATA_KITTY_IMAGE_STORAGE_LIMIT: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_STORAGE_LIMIT;
pub const GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_FILE: GhosttyTerminalData = 27;
pub const TDATA_KITTY_IMAGE_MEDIUM_FILE: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_FILE;
pub const GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_TEMP_FILE: GhosttyTerminalData = 28;
pub const TDATA_KITTY_IMAGE_MEDIUM_TEMP_FILE: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_TEMP_FILE;
pub const GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_SHARED_MEM: GhosttyTerminalData = 29;
pub const TDATA_KITTY_IMAGE_MEDIUM_SHARED_MEM: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_SHARED_MEM;
pub const GHOSTTY_TERMINAL_DATA_KITTY_GRAPHICS: GhosttyTerminalData = 30;
pub const TDATA_KITTY_GRAPHICS: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_KITTY_GRAPHICS;
pub const GHOSTTY_TERMINAL_DATA_SELECTION: GhosttyTerminalData = 31;
pub const TDATA_SELECTION: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_SELECTION;
pub const GHOSTTY_TERMINAL_DATA_VIEWPORT_ACTIVE: GhosttyTerminalData = 32;
pub const TDATA_VIEWPORT_ACTIVE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_VIEWPORT_ACTIVE;
pub const GHOSTTY_TERMINAL_DATA_VT_PROCESSING_ERROR: GhosttyTerminalData = 33;
pub const TDATA_VT_PROCESSING_ERROR: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_VT_PROCESSING_ERROR;
pub const GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_BYTES: GhosttyTerminalData = 34;
pub const TDATA_SCROLLBACK_MAX_BYTES: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_BYTES;
pub const GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_LINES: GhosttyTerminalData = 35;
pub const TDATA_SCROLLBACK_MAX_LINES: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_LINES;
pub const GHOSTTY_TERMINAL_DATA_CONTINUATION_MAX_BYTES: GhosttyTerminalData = 36;
pub const TDATA_CONTINUATION_MAX_BYTES: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_CONTINUATION_MAX_BYTES;
pub const GHOSTTY_TERMINAL_DATA_MODE: GhosttyTerminalData = 37;
pub const TDATA_MODE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_MODE;
pub const GHOSTTY_TERMINAL_DATA_VT_GROUND: GhosttyTerminalData = 38;
pub const TDATA_VT_GROUND: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_VT_GROUND;
pub const GHOSTTY_TERMINAL_DATA_CURSOR_AT_PROMPT: GhosttyTerminalData = 39;
pub const TDATA_CURSOR_AT_PROMPT: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_CURSOR_AT_PROMPT;
pub const GHOSTTY_TERMINAL_DATA_CLIPBOARD_WRITE_MAX_BYTES: GhosttyTerminalData = 40;
pub const TDATA_CLIPBOARD_WRITE_MAX_BYTES: GhosttyTerminalData =
    GHOSTTY_TERMINAL_DATA_CLIPBOARD_WRITE_MAX_BYTES;
pub const GHOSTTY_TERMINAL_DATA_MOUSE_SHAPE: GhosttyTerminalData = 41;
pub const TDATA_MOUSE_SHAPE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_MOUSE_SHAPE;
pub const GHOSTTY_TERMINAL_DATA_MEMORY_USAGE: GhosttyTerminalData = 42;
pub const TDATA_MEMORY_USAGE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_MEMORY_USAGE;
pub const GHOSTTY_TERMINAL_DATA_MAX_VALUE: GhosttyTerminalData = 2147483647;
pub const TDATA_MAX_VALUE: GhosttyTerminalData = GHOSTTY_TERMINAL_DATA_MAX_VALUE;

// GhosttyTerminalOption (C prefix GHOSTTY_TERMINAL_OPT_)
pub const GHOSTTY_TERMINAL_OPT_INVALID: GhosttyTerminalOption = 0;
pub const OPT_INVALID: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_INVALID;
pub const GHOSTTY_TERMINAL_OPT_USERDATA: GhosttyTerminalOption = 1;
pub const OPT_USERDATA: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_USERDATA;
pub const GHOSTTY_TERMINAL_OPT_WRITE_PTY: GhosttyTerminalOption = 2;
pub const OPT_WRITE_PTY: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_WRITE_PTY;
pub const GHOSTTY_TERMINAL_OPT_BELL: GhosttyTerminalOption = 3;
pub const OPT_BELL: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_BELL;
pub const GHOSTTY_TERMINAL_OPT_ENQUIRY: GhosttyTerminalOption = 4;
pub const OPT_ENQUIRY: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_ENQUIRY;
pub const GHOSTTY_TERMINAL_OPT_XTVERSION: GhosttyTerminalOption = 5;
pub const OPT_XTVERSION: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_XTVERSION;
pub const GHOSTTY_TERMINAL_OPT_TITLE_CHANGED: GhosttyTerminalOption = 6;
pub const OPT_TITLE_CHANGED: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_TITLE_CHANGED;
pub const GHOSTTY_TERMINAL_OPT_SIZE: GhosttyTerminalOption = 7;
pub const OPT_SIZE: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_SIZE;
pub const GHOSTTY_TERMINAL_OPT_COLOR_SCHEME: GhosttyTerminalOption = 8;
pub const OPT_COLOR_SCHEME: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_COLOR_SCHEME;
pub const GHOSTTY_TERMINAL_OPT_DEVICE_ATTRIBUTES: GhosttyTerminalOption = 9;
pub const OPT_DEVICE_ATTRIBUTES: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_DEVICE_ATTRIBUTES;
pub const GHOSTTY_TERMINAL_OPT_TITLE: GhosttyTerminalOption = 10;
pub const OPT_TITLE: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_TITLE;
pub const GHOSTTY_TERMINAL_OPT_PWD: GhosttyTerminalOption = 11;
pub const OPT_PWD: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_PWD;
pub const GHOSTTY_TERMINAL_OPT_COLOR_FOREGROUND: GhosttyTerminalOption = 12;
pub const OPT_COLOR_FOREGROUND: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_COLOR_FOREGROUND;
pub const GHOSTTY_TERMINAL_OPT_COLOR_BACKGROUND: GhosttyTerminalOption = 13;
pub const OPT_COLOR_BACKGROUND: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_COLOR_BACKGROUND;
pub const GHOSTTY_TERMINAL_OPT_COLOR_CURSOR: GhosttyTerminalOption = 14;
pub const OPT_COLOR_CURSOR: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_COLOR_CURSOR;
pub const GHOSTTY_TERMINAL_OPT_COLOR_PALETTE: GhosttyTerminalOption = 15;
pub const OPT_COLOR_PALETTE: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_COLOR_PALETTE;
pub const GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_STORAGE_LIMIT: GhosttyTerminalOption = 16;
pub const OPT_KITTY_IMAGE_STORAGE_LIMIT: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_STORAGE_LIMIT;
pub const GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_FILE: GhosttyTerminalOption = 17;
pub const OPT_KITTY_IMAGE_MEDIUM_FILE: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_FILE;
pub const GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE: GhosttyTerminalOption = 18;
pub const OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE;
pub const GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM: GhosttyTerminalOption = 19;
pub const OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM;
pub const GHOSTTY_TERMINAL_OPT_APC_MAX_BYTES: GhosttyTerminalOption = 20;
pub const OPT_APC_MAX_BYTES: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_APC_MAX_BYTES;
pub const GHOSTTY_TERMINAL_OPT_APC_MAX_BYTES_KITTY: GhosttyTerminalOption = 21;
pub const OPT_APC_MAX_BYTES_KITTY: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_APC_MAX_BYTES_KITTY;
pub const GHOSTTY_TERMINAL_OPT_SELECTION: GhosttyTerminalOption = 22;
pub const OPT_SELECTION: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_SELECTION;
pub const GHOSTTY_TERMINAL_OPT_DEFAULT_CURSOR_STYLE: GhosttyTerminalOption = 23;
pub const OPT_DEFAULT_CURSOR_STYLE: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_DEFAULT_CURSOR_STYLE;
pub const GHOSTTY_TERMINAL_OPT_DEFAULT_CURSOR_BLINK: GhosttyTerminalOption = 24;
pub const OPT_DEFAULT_CURSOR_BLINK: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_DEFAULT_CURSOR_BLINK;
pub const GHOSTTY_TERMINAL_OPT_GLYPH_PROTOCOL: GhosttyTerminalOption = 25;
pub const OPT_GLYPH_PROTOCOL: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_GLYPH_PROTOCOL;
pub const GHOSTTY_TERMINAL_OPT_PWD_CHANGED: GhosttyTerminalOption = 26;
pub const OPT_PWD_CHANGED: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_PWD_CHANGED;
pub const GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE: GhosttyTerminalOption = 27;
pub const OPT_CLIPBOARD_WRITE: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE;
pub const GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_BYTES: GhosttyTerminalOption = 28;
pub const OPT_SCROLLBACK_MAX_BYTES: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_BYTES;
pub const GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES: GhosttyTerminalOption = 29;
pub const OPT_SCROLLBACK_MAX_LINES: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES;
pub const GHOSTTY_TERMINAL_OPT_DESKTOP_NOTIFICATION: GhosttyTerminalOption = 30;
pub const OPT_DESKTOP_NOTIFICATION: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_DESKTOP_NOTIFICATION;
pub const GHOSTTY_TERMINAL_OPT_PROGRESS_REPORT: GhosttyTerminalOption = 31;
pub const OPT_PROGRESS_REPORT: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_PROGRESS_REPORT;
pub const GHOSTTY_TERMINAL_OPT_CONTINUATION_MAX_BYTES: GhosttyTerminalOption = 32;
pub const OPT_CONTINUATION_MAX_BYTES: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_CONTINUATION_MAX_BYTES;
pub const GHOSTTY_TERMINAL_OPT_TITLE_REPORT: GhosttyTerminalOption = 33;
pub const OPT_TITLE_REPORT: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_TITLE_REPORT;
pub const GHOSTTY_TERMINAL_OPT_MODE_DEFAULT: GhosttyTerminalOption = 34;
pub const OPT_MODE_DEFAULT: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_MODE_DEFAULT;
pub const GHOSTTY_TERMINAL_OPT_MODE: GhosttyTerminalOption = 35;
pub const OPT_MODE: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_MODE;
pub const GHOSTTY_TERMINAL_OPT_UNKNOWN_SEQUENCE: GhosttyTerminalOption = 36;
pub const OPT_UNKNOWN_SEQUENCE: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_UNKNOWN_SEQUENCE;
pub const GHOSTTY_TERMINAL_OPT_UNKNOWN_MAX_BYTES: GhosttyTerminalOption = 37;
pub const OPT_UNKNOWN_MAX_BYTES: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_UNKNOWN_MAX_BYTES;
pub const GHOSTTY_TERMINAL_OPT_TERMINFO_NAME: GhosttyTerminalOption = 38;
pub const OPT_TERMINFO_NAME: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_TERMINFO_NAME;
pub const GHOSTTY_TERMINAL_OPT_CLIPBOARD_READ: GhosttyTerminalOption = 39;
pub const OPT_CLIPBOARD_READ: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_CLIPBOARD_READ;
pub const GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE_MAX_BYTES: GhosttyTerminalOption = 40;
pub const OPT_CLIPBOARD_WRITE_MAX_BYTES: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE_MAX_BYTES;
pub const GHOSTTY_TERMINAL_OPT_RESIZE_PULL_SCROLLBACK: GhosttyTerminalOption = 41;
pub const OPT_RESIZE_PULL_SCROLLBACK: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_RESIZE_PULL_SCROLLBACK;
pub const GHOSTTY_TERMINAL_OPT_RENDER_HOLD: GhosttyTerminalOption = 42;
pub const OPT_RENDER_HOLD: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_RENDER_HOLD;
pub const GHOSTTY_TERMINAL_OPT_SEMANTIC_PROMPT: GhosttyTerminalOption = 43;
pub const OPT_SEMANTIC_PROMPT: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_SEMANTIC_PROMPT;
pub const GHOSTTY_TERMINAL_OPT_RESET: GhosttyTerminalOption = 44;
pub const OPT_RESET: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_RESET;
pub const GHOSTTY_TERMINAL_OPT_XT_CHECKSUM_REPORT: GhosttyTerminalOption = 45;
pub const OPT_XT_CHECKSUM_REPORT: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_XT_CHECKSUM_REPORT;
pub const GHOSTTY_TERMINAL_OPT_XT_CHECKSUM_EXTENSION: GhosttyTerminalOption = 46;
pub const OPT_XT_CHECKSUM_EXTENSION: GhosttyTerminalOption =
    GHOSTTY_TERMINAL_OPT_XT_CHECKSUM_EXTENSION;
pub const GHOSTTY_TERMINAL_OPT_PROGRAM_STATUS: GhosttyTerminalOption = 47;
pub const OPT_PROGRAM_STATUS: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_PROGRAM_STATUS;
pub const GHOSTTY_TERMINAL_OPT_RESIZE_WINDOW: GhosttyTerminalOption = 48;
pub const OPT_RESIZE_WINDOW: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_RESIZE_WINDOW;
pub const GHOSTTY_TERMINAL_OPT_MAX_VALUE: GhosttyTerminalOption = 2147483647;
pub const OPT_MAX_VALUE: GhosttyTerminalOption = GHOSTTY_TERMINAL_OPT_MAX_VALUE;

// GhosttyTerminalProgressState (C prefix GHOSTTY_TERMINAL_PROGRESS_STATE_)
pub const GHOSTTY_TERMINAL_PROGRESS_STATE_REMOVE: GhosttyTerminalProgressState = 0;
pub const PROGRESS_STATE_REMOVE: GhosttyTerminalProgressState =
    GHOSTTY_TERMINAL_PROGRESS_STATE_REMOVE;
pub const GHOSTTY_TERMINAL_PROGRESS_STATE_SET: GhosttyTerminalProgressState = 1;
pub const PROGRESS_STATE_SET: GhosttyTerminalProgressState = GHOSTTY_TERMINAL_PROGRESS_STATE_SET;
pub const GHOSTTY_TERMINAL_PROGRESS_STATE_ERROR: GhosttyTerminalProgressState = 2;
pub const PROGRESS_STATE_ERROR: GhosttyTerminalProgressState =
    GHOSTTY_TERMINAL_PROGRESS_STATE_ERROR;
pub const GHOSTTY_TERMINAL_PROGRESS_STATE_INDETERMINATE: GhosttyTerminalProgressState = 3;
pub const PROGRESS_STATE_INDETERMINATE: GhosttyTerminalProgressState =
    GHOSTTY_TERMINAL_PROGRESS_STATE_INDETERMINATE;
pub const GHOSTTY_TERMINAL_PROGRESS_STATE_PAUSE: GhosttyTerminalProgressState = 4;
pub const PROGRESS_STATE_PAUSE: GhosttyTerminalProgressState =
    GHOSTTY_TERMINAL_PROGRESS_STATE_PAUSE;
pub const GHOSTTY_TERMINAL_PROGRESS_STATE_MAX_VALUE: GhosttyTerminalProgressState = 2147483647;
pub const PROGRESS_STATE_MAX_VALUE: GhosttyTerminalProgressState =
    GHOSTTY_TERMINAL_PROGRESS_STATE_MAX_VALUE;

// GhosttyTerminalResizeWindowTag (C prefix GHOSTTY_TERMINAL_RESIZE_WINDOW_)
pub const GHOSTTY_TERMINAL_RESIZE_WINDOW_GRID: GhosttyTerminalResizeWindowTag = 0;
pub const RESIZE_WINDOW_GRID: GhosttyTerminalResizeWindowTag = GHOSTTY_TERMINAL_RESIZE_WINDOW_GRID;
pub const GHOSTTY_TERMINAL_RESIZE_WINDOW_MAX_VALUE: GhosttyTerminalResizeWindowTag = 2147483647;
pub const RESIZE_WINDOW_MAX_VALUE: GhosttyTerminalResizeWindowTag =
    GHOSTTY_TERMINAL_RESIZE_WINDOW_MAX_VALUE;

// GhosttyTerminalScreen (C prefix GHOSTTY_TERMINAL_SCREEN_)
pub const GHOSTTY_TERMINAL_SCREEN_PRIMARY: GhosttyTerminalScreen = 0;
pub const SCREEN_PRIMARY: GhosttyTerminalScreen = GHOSTTY_TERMINAL_SCREEN_PRIMARY;
pub const GHOSTTY_TERMINAL_SCREEN_ALTERNATE: GhosttyTerminalScreen = 1;
pub const SCREEN_ALTERNATE: GhosttyTerminalScreen = GHOSTTY_TERMINAL_SCREEN_ALTERNATE;
pub const GHOSTTY_TERMINAL_SCREEN_MAX_VALUE: GhosttyTerminalScreen = 2147483647;
pub const SCREEN_MAX_VALUE: GhosttyTerminalScreen = GHOSTTY_TERMINAL_SCREEN_MAX_VALUE;

// GhosttyTerminalScrollViewportTag (C prefix GHOSTTY_TERMINAL_SCROLL_VIEWPORT_)
pub const GHOSTTY_TERMINAL_SCROLL_VIEWPORT_TOP: GhosttyTerminalScrollViewportTag = 0;
pub const SCROLL_TOP: GhosttyTerminalScrollViewportTag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_TOP;
pub const GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM: GhosttyTerminalScrollViewportTag = 1;
pub const SCROLL_BOTTOM: GhosttyTerminalScrollViewportTag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM;
pub const GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA: GhosttyTerminalScrollViewportTag = 2;
pub const SCROLL_DELTA: GhosttyTerminalScrollViewportTag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA;
pub const GHOSTTY_TERMINAL_SCROLL_VIEWPORT_ROW: GhosttyTerminalScrollViewportTag = 3;
pub const SCROLL_ROW: GhosttyTerminalScrollViewportTag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_ROW;
pub const GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA_PROMPT: GhosttyTerminalScrollViewportTag = 4;
pub const SCROLL_DELTA_PROMPT: GhosttyTerminalScrollViewportTag =
    GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA_PROMPT;
pub const GHOSTTY_TERMINAL_SCROLL_VIEWPORT_MAX_VALUE: GhosttyTerminalScrollViewportTag = 2147483647;
pub const SCROLL_MAX_VALUE: GhosttyTerminalScrollViewportTag =
    GHOSTTY_TERMINAL_SCROLL_VIEWPORT_MAX_VALUE;

// GhosttyTerminalStringEnd (C prefix GHOSTTY_TERMINAL_STRING_END_)
pub const GHOSTTY_TERMINAL_STRING_END_ST_ESC: GhosttyTerminalStringEnd = 0;
pub const STRING_END_ST_ESC: GhosttyTerminalStringEnd = GHOSTTY_TERMINAL_STRING_END_ST_ESC;
pub const GHOSTTY_TERMINAL_STRING_END_ST_C1: GhosttyTerminalStringEnd = 1;
pub const STRING_END_ST_C1: GhosttyTerminalStringEnd = GHOSTTY_TERMINAL_STRING_END_ST_C1;
pub const GHOSTTY_TERMINAL_STRING_END_CANCELLED: GhosttyTerminalStringEnd = 2;
pub const STRING_END_CANCELLED: GhosttyTerminalStringEnd = GHOSTTY_TERMINAL_STRING_END_CANCELLED;
pub const GHOSTTY_TERMINAL_STRING_END_ABORTED: GhosttyTerminalStringEnd = 3;
pub const STRING_END_ABORTED: GhosttyTerminalStringEnd = GHOSTTY_TERMINAL_STRING_END_ABORTED;
pub const GHOSTTY_TERMINAL_STRING_END_BEL: GhosttyTerminalStringEnd = 4;
pub const STRING_END_BEL: GhosttyTerminalStringEnd = GHOSTTY_TERMINAL_STRING_END_BEL;
pub const GHOSTTY_TERMINAL_STRING_END_MAX_VALUE: GhosttyTerminalStringEnd = 2147483647;
pub const STRING_END_MAX_VALUE: GhosttyTerminalStringEnd = GHOSTTY_TERMINAL_STRING_END_MAX_VALUE;

// GhosttyTerminalStringIntroducer (C prefix GHOSTTY_TERMINAL_STRING_INTRODUCER_)
pub const GHOSTTY_TERMINAL_STRING_INTRODUCER_ESC: GhosttyTerminalStringIntroducer = 0;
pub const STRING_INTRODUCER_ESC: GhosttyTerminalStringIntroducer =
    GHOSTTY_TERMINAL_STRING_INTRODUCER_ESC;
pub const GHOSTTY_TERMINAL_STRING_INTRODUCER_C1: GhosttyTerminalStringIntroducer = 1;
pub const STRING_INTRODUCER_C1: GhosttyTerminalStringIntroducer =
    GHOSTTY_TERMINAL_STRING_INTRODUCER_C1;
pub const GHOSTTY_TERMINAL_STRING_INTRODUCER_MAX_VALUE: GhosttyTerminalStringIntroducer =
    2147483647;
pub const STRING_INTRODUCER_MAX_VALUE: GhosttyTerminalStringIntroducer =
    GHOSTTY_TERMINAL_STRING_INTRODUCER_MAX_VALUE;

// GhosttyTerminalStringKind (C prefix GHOSTTY_TERMINAL_STRING_KIND_)
pub const GHOSTTY_TERMINAL_STRING_KIND_APC: GhosttyTerminalStringKind = 0;
pub const STRING_KIND_APC: GhosttyTerminalStringKind = GHOSTTY_TERMINAL_STRING_KIND_APC;
pub const GHOSTTY_TERMINAL_STRING_KIND_DCS: GhosttyTerminalStringKind = 1;
pub const STRING_KIND_DCS: GhosttyTerminalStringKind = GHOSTTY_TERMINAL_STRING_KIND_DCS;
pub const GHOSTTY_TERMINAL_STRING_KIND_OSC: GhosttyTerminalStringKind = 2;
pub const STRING_KIND_OSC: GhosttyTerminalStringKind = GHOSTTY_TERMINAL_STRING_KIND_OSC;
pub const GHOSTTY_TERMINAL_STRING_KIND_MAX_VALUE: GhosttyTerminalStringKind = 2147483647;
pub const STRING_KIND_MAX_VALUE: GhosttyTerminalStringKind = GHOSTTY_TERMINAL_STRING_KIND_MAX_VALUE;

// GhosttyTerminalUnknownSequenceTag (C prefix GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_)
pub const GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_APC: GhosttyTerminalUnknownSequenceTag = 0;
pub const UNKNOWN_SEQUENCE_APC: GhosttyTerminalUnknownSequenceTag =
    GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_APC;
pub const GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_OSC: GhosttyTerminalUnknownSequenceTag = 1;
pub const UNKNOWN_SEQUENCE_OSC: GhosttyTerminalUnknownSequenceTag =
    GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_OSC;
pub const GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_MAX_VALUE: GhosttyTerminalUnknownSequenceTag =
    2147483647;
pub const UNKNOWN_SEQUENCE_MAX_VALUE: GhosttyTerminalUnknownSequenceTag =
    GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_MAX_VALUE;

pub const ROW_VIEWPORT_Y: c_int = GHOSTTY_RENDER_STATE_ROW_DATA_VIEWPORT_Y;
pub const ROW_DATA_WRAP: c_int = GHOSTTY_ROW_DATA_WRAP;
pub const ROW_DATA_WRAP_CONTINUATION: c_int = GHOSTTY_ROW_DATA_WRAP_CONTINUATION;
pub const ROW_DATA_GRAPHEME: c_int = GHOSTTY_ROW_DATA_GRAPHEME;
pub const ROW_DATA_STYLED: c_int = GHOSTTY_ROW_DATA_STYLED;
pub const ROW_DATA_HYPERLINK: c_int = GHOSTTY_ROW_DATA_HYPERLINK;
pub const ROW_DATA_SEMANTIC_PROMPT: c_int = GHOSTTY_ROW_DATA_SEMANTIC_PROMPT;
pub const OPT_MACOS_OPTION_AS_ALT: c_int = GHOSTTY_KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT;
// Macro constants (values verified against C preprocessor expansion).
pub const GHOSTTY_COLOR_NAMED_BLACK: u32 = 0;
pub const GHOSTTY_COLOR_NAMED_BLUE: u32 = 4;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_BLACK: u32 = 8;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_BLUE: u32 = 12;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_CYAN: u32 = 14;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_GREEN: u32 = 10;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_MAGENTA: u32 = 13;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_RED: u32 = 9;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_WHITE: u32 = 15;
pub const GHOSTTY_COLOR_NAMED_BRIGHT_YELLOW: u32 = 11;
pub const GHOSTTY_COLOR_NAMED_CYAN: u32 = 6;
pub const GHOSTTY_COLOR_NAMED_GREEN: u32 = 2;
pub const GHOSTTY_COLOR_NAMED_MAGENTA: u32 = 5;
pub const GHOSTTY_COLOR_NAMED_RED: u32 = 1;
pub const GHOSTTY_COLOR_NAMED_WHITE: u32 = 7;
pub const GHOSTTY_COLOR_NAMED_YELLOW: u32 = 3;
pub const GHOSTTY_DA_CONFORMANCE_LEVEL_2: u32 = 62;
pub const GHOSTTY_DA_CONFORMANCE_LEVEL_3: u32 = 63;
pub const GHOSTTY_DA_CONFORMANCE_LEVEL_4: u32 = 64;
pub const GHOSTTY_DA_CONFORMANCE_LEVEL_5: u32 = 65;
pub const GHOSTTY_DA_CONFORMANCE_VT100: u32 = 1;
pub const GHOSTTY_DA_CONFORMANCE_VT101: u32 = 1;
pub const GHOSTTY_DA_CONFORMANCE_VT102: u32 = 6;
pub const GHOSTTY_DA_CONFORMANCE_VT125: u32 = 12;
pub const GHOSTTY_DA_CONFORMANCE_VT131: u32 = 7;
pub const GHOSTTY_DA_CONFORMANCE_VT132: u32 = 4;
pub const GHOSTTY_DA_CONFORMANCE_VT220: u32 = 62;
pub const GHOSTTY_DA_CONFORMANCE_VT240: u32 = 62;
pub const GHOSTTY_DA_CONFORMANCE_VT320: u32 = 63;
pub const GHOSTTY_DA_CONFORMANCE_VT340: u32 = 63;
pub const GHOSTTY_DA_CONFORMANCE_VT420: u32 = 64;
pub const GHOSTTY_DA_CONFORMANCE_VT510: u32 = 65;
pub const GHOSTTY_DA_CONFORMANCE_VT520: u32 = 65;
pub const GHOSTTY_DA_CONFORMANCE_VT525: u32 = 65;
pub const GHOSTTY_DA_DEVICE_TYPE_VT100: u32 = 0;
pub const GHOSTTY_DA_DEVICE_TYPE_VT220: u32 = 1;
pub const GHOSTTY_DA_DEVICE_TYPE_VT240: u32 = 2;
pub const GHOSTTY_DA_DEVICE_TYPE_VT320: u32 = 24;
pub const GHOSTTY_DA_DEVICE_TYPE_VT330: u32 = 18;
pub const GHOSTTY_DA_DEVICE_TYPE_VT340: u32 = 19;
pub const GHOSTTY_DA_DEVICE_TYPE_VT382: u32 = 32;
pub const GHOSTTY_DA_DEVICE_TYPE_VT420: u32 = 41;
pub const GHOSTTY_DA_DEVICE_TYPE_VT510: u32 = 61;
pub const GHOSTTY_DA_DEVICE_TYPE_VT520: u32 = 64;
pub const GHOSTTY_DA_DEVICE_TYPE_VT525: u32 = 65;
pub const GHOSTTY_DA_FEATURE_ANSI_COLOR: u32 = 22;
pub const GHOSTTY_DA_FEATURE_ANSI_TEXT_LOCATOR: u32 = 29;
pub const GHOSTTY_DA_FEATURE_CLIPBOARD: u32 = 52;
pub const GHOSTTY_DA_FEATURE_COLUMNS_132: u32 = 1;
pub const GHOSTTY_DA_FEATURE_HORIZONTAL_SCROLLING: u32 = 21;
pub const GHOSTTY_DA_FEATURE_LOCATOR: u32 = 16;
pub const GHOSTTY_DA_FEATURE_NATIONAL_REPLACEMENT: u32 = 9;
pub const GHOSTTY_DA_FEATURE_PRINTER: u32 = 2;
pub const GHOSTTY_DA_FEATURE_RECTANGULAR_EDITING: u32 = 28;
pub const GHOSTTY_DA_FEATURE_REGIS: u32 = 3;
pub const GHOSTTY_DA_FEATURE_SELECTIVE_ERASE: u32 = 6;
pub const GHOSTTY_DA_FEATURE_SIXEL: u32 = 4;
pub const GHOSTTY_DA_FEATURE_TECHNICAL_CHARACTERS: u32 = 15;
pub const GHOSTTY_DA_FEATURE_TERMINAL_STATE: u32 = 17;
pub const GHOSTTY_DA_FEATURE_USER_DEFINED_KEYS: u32 = 8;
pub const GHOSTTY_DA_FEATURE_WINDOWING: u32 = 18;
pub const GHOSTTY_FORMATTER_EXTRAS_ALL: u32 = 4095;
pub const FMT_EXTRAS_ALL: u32 = GHOSTTY_FORMATTER_EXTRAS_ALL;
pub const GHOSTTY_FORMATTER_EXTRAS_DEFAULT: u32 = 385;
pub const FMT_EXTRAS_DEFAULT: u32 = GHOSTTY_FORMATTER_EXTRAS_DEFAULT;
pub const GHOSTTY_FORMATTER_EXTRAS_NONE: u32 = 0;
pub const FMT_EXTRAS_NONE: u32 = GHOSTTY_FORMATTER_EXTRAS_NONE;
pub const GHOSTTY_FORMATTER_EXTRA_CHARSETS: u32 = 2048;
pub const FMT_EXTRA_CHARSETS: u32 = GHOSTTY_FORMATTER_EXTRA_CHARSETS;
pub const GHOSTTY_FORMATTER_EXTRA_CURSOR: u32 = 64;
pub const FMT_EXTRA_CURSOR: u32 = GHOSTTY_FORMATTER_EXTRA_CURSOR;
pub const GHOSTTY_FORMATTER_EXTRA_HYPERLINK: u32 = 256;
pub const FMT_EXTRA_HYPERLINK: u32 = GHOSTTY_FORMATTER_EXTRA_HYPERLINK;
pub const GHOSTTY_FORMATTER_EXTRA_KEYBOARD: u32 = 32;
pub const FMT_EXTRA_KEYBOARD: u32 = GHOSTTY_FORMATTER_EXTRA_KEYBOARD;
pub const GHOSTTY_FORMATTER_EXTRA_KITTY_KEYBOARD: u32 = 1024;
pub const FMT_EXTRA_KITTY_KEYBOARD: u32 = GHOSTTY_FORMATTER_EXTRA_KITTY_KEYBOARD;
pub const GHOSTTY_FORMATTER_EXTRA_MODES: u32 = 2;
pub const FMT_EXTRA_MODES: u32 = GHOSTTY_FORMATTER_EXTRA_MODES;
pub const GHOSTTY_FORMATTER_EXTRA_PALETTE: u32 = 1;
pub const FMT_EXTRA_PALETTE: u32 = GHOSTTY_FORMATTER_EXTRA_PALETTE;
pub const GHOSTTY_FORMATTER_EXTRA_PROTECTION: u32 = 512;
pub const FMT_EXTRA_PROTECTION: u32 = GHOSTTY_FORMATTER_EXTRA_PROTECTION;
pub const GHOSTTY_FORMATTER_EXTRA_PWD: u32 = 16;
pub const FMT_EXTRA_PWD: u32 = GHOSTTY_FORMATTER_EXTRA_PWD;
pub const GHOSTTY_FORMATTER_EXTRA_SCROLLING_REGION: u32 = 4;
pub const FMT_EXTRA_SCROLLING_REGION: u32 = GHOSTTY_FORMATTER_EXTRA_SCROLLING_REGION;
pub const GHOSTTY_FORMATTER_EXTRA_STYLE: u32 = 128;
pub const FMT_EXTRA_STYLE: u32 = GHOSTTY_FORMATTER_EXTRA_STYLE;
pub const GHOSTTY_FORMATTER_EXTRA_TABSTOPS: u32 = 8;
pub const FMT_EXTRA_TABSTOPS: u32 = GHOSTTY_FORMATTER_EXTRA_TABSTOPS;
pub const GHOSTTY_IMAGE_LAYER_MASK_ABOVE_TEXT: u32 = 4;
pub const IMAGE_LAYER_MASK_ABOVE_TEXT: u32 = GHOSTTY_IMAGE_LAYER_MASK_ABOVE_TEXT;
pub const GHOSTTY_IMAGE_LAYER_MASK_BELOW_BACKGROUND: u32 = 1;
pub const IMAGE_LAYER_MASK_BELOW_BACKGROUND: u32 = GHOSTTY_IMAGE_LAYER_MASK_BELOW_BACKGROUND;
pub const GHOSTTY_IMAGE_LAYER_MASK_BELOW_TEXT: u32 = 2;
pub const IMAGE_LAYER_MASK_BELOW_TEXT: u32 = GHOSTTY_IMAGE_LAYER_MASK_BELOW_TEXT;
pub const GHOSTTY_KITTY_KEY_ALL: u8 = 31;
pub const KITTY_KEY_ALL: u8 = GHOSTTY_KITTY_KEY_ALL;
pub const GHOSTTY_KITTY_KEY_DISABLED: u8 = 0;
pub const KITTY_KEY_DISABLED: u8 = GHOSTTY_KITTY_KEY_DISABLED;
pub const GHOSTTY_KITTY_KEY_DISAMBIGUATE: u8 = 1;
pub const KITTY_KEY_DISAMBIGUATE: u8 = GHOSTTY_KITTY_KEY_DISAMBIGUATE;
pub const GHOSTTY_KITTY_KEY_REPORT_ALL: u8 = 8;
pub const KITTY_KEY_REPORT_ALL: u8 = GHOSTTY_KITTY_KEY_REPORT_ALL;
pub const GHOSTTY_KITTY_KEY_REPORT_ALTERNATES: u8 = 4;
pub const KITTY_KEY_REPORT_ALTERNATES: u8 = GHOSTTY_KITTY_KEY_REPORT_ALTERNATES;
pub const GHOSTTY_KITTY_KEY_REPORT_ASSOCIATED: u8 = 16;
pub const KITTY_KEY_REPORT_ASSOCIATED: u8 = GHOSTTY_KITTY_KEY_REPORT_ASSOCIATED;
pub const GHOSTTY_KITTY_KEY_REPORT_EVENTS: u8 = 2;
pub const KITTY_KEY_REPORT_EVENTS: u8 = GHOSTTY_KITTY_KEY_REPORT_EVENTS;
pub const GHOSTTY_MODE_132_COLUMN: GhosttyMode = 3;
pub const MODE_132_COLUMN: GhosttyMode = GHOSTTY_MODE_132_COLUMN;
pub const GHOSTTY_MODE_ALT_ESC_PREFIX: GhosttyMode = 1036;
pub const MODE_ALT_ESC_PREFIX: GhosttyMode = GHOSTTY_MODE_ALT_ESC_PREFIX;
pub const GHOSTTY_MODE_ALT_SCREEN: GhosttyMode = 1047;
pub const MODE_ALT_SCREEN: GhosttyMode = GHOSTTY_MODE_ALT_SCREEN;
pub const GHOSTTY_MODE_ALT_SCREEN_LEGACY: GhosttyMode = 47;
pub const MODE_ALT_SCREEN_LEGACY: GhosttyMode = GHOSTTY_MODE_ALT_SCREEN_LEGACY;
pub const GHOSTTY_MODE_ALT_SCREEN_SAVE_CURSOR_CLEAR_ENTER: GhosttyMode = 1049;
pub const MODE_ALT_SCREEN_SAVE_CURSOR_CLEAR_ENTER: GhosttyMode =
    GHOSTTY_MODE_ALT_SCREEN_SAVE_CURSOR_CLEAR_ENTER;
pub const GHOSTTY_MODE_ALT_SENDS_ESCAPE: GhosttyMode = 1039;
pub const MODE_ALT_SENDS_ESCAPE: GhosttyMode = GHOSTTY_MODE_ALT_SENDS_ESCAPE;
pub const GHOSTTY_MODE_AUTOREPEAT: GhosttyMode = 8;
pub const MODE_AUTOREPEAT: GhosttyMode = GHOSTTY_MODE_AUTOREPEAT;
pub const GHOSTTY_MODE_BACKARROW_KEY_MODE: GhosttyMode = 67;
pub const MODE_BACKARROW_KEY_MODE: GhosttyMode = GHOSTTY_MODE_BACKARROW_KEY_MODE;
pub const GHOSTTY_MODE_BRACKETED_PASTE: GhosttyMode = 2004;
pub const MODE_BRACKETED_PASTE: GhosttyMode = GHOSTTY_MODE_BRACKETED_PASTE;
pub const GHOSTTY_MODE_CURSOR_BLINKING: GhosttyMode = 12;
pub const MODE_CURSOR_BLINKING: GhosttyMode = GHOSTTY_MODE_CURSOR_BLINKING;
pub const GHOSTTY_MODE_CURSOR_KEYS: GhosttyMode = 1;
pub const MODE_CURSOR_KEYS: GhosttyMode = GHOSTTY_MODE_CURSOR_KEYS;
pub const GHOSTTY_MODE_CURSOR_VISIBLE: GhosttyMode = 25;
pub const MODE_CURSOR_VISIBLE: GhosttyMode = GHOSTTY_MODE_CURSOR_VISIBLE;
pub const GHOSTTY_MODE_DISABLE_KEYBOARD: GhosttyMode = 32770;
pub const MODE_DISABLE_KEYBOARD: GhosttyMode = GHOSTTY_MODE_DISABLE_KEYBOARD;
pub const GHOSTTY_MODE_ENABLE_LEFT_AND_RIGHT_MARGIN: GhosttyMode = 69;
pub const MODE_ENABLE_LEFT_AND_RIGHT_MARGIN: GhosttyMode =
    GHOSTTY_MODE_ENABLE_LEFT_AND_RIGHT_MARGIN;
pub const GHOSTTY_MODE_ENABLE_MODE_3: GhosttyMode = 40;
pub const MODE_ENABLE_MODE_3: GhosttyMode = GHOSTTY_MODE_ENABLE_MODE_3;
pub const GHOSTTY_MODE_FOCUS_EVENT: GhosttyMode = 1004;
pub const MODE_FOCUS_EVENT: GhosttyMode = GHOSTTY_MODE_FOCUS_EVENT;
pub const GHOSTTY_MODE_GRAPHEME_CLUSTER: GhosttyMode = 2027;
pub const MODE_GRAPHEME_CLUSTER: GhosttyMode = GHOSTTY_MODE_GRAPHEME_CLUSTER;
pub const GHOSTTY_MODE_IGNORE_KEYPAD_WITH_NUMLOCK: GhosttyMode = 1035;
pub const MODE_IGNORE_KEYPAD_WITH_NUMLOCK: GhosttyMode = GHOSTTY_MODE_IGNORE_KEYPAD_WITH_NUMLOCK;
pub const GHOSTTY_MODE_INSERT: GhosttyMode = 32772;
pub const MODE_INSERT: GhosttyMode = GHOSTTY_MODE_INSERT;
pub const GHOSTTY_MODE_IN_BAND_SIZE_REPORTS: GhosttyMode = 2048;
pub const MODE_IN_BAND_SIZE_REPORTS: GhosttyMode = GHOSTTY_MODE_IN_BAND_SIZE_REPORTS;
pub const GHOSTTY_MODE_KEYPAD_KEYS: GhosttyMode = 66;
pub const MODE_KEYPAD_KEYS: GhosttyMode = GHOSTTY_MODE_KEYPAD_KEYS;
pub const GHOSTTY_MODE_KITTY_PASTE_EVENTS: GhosttyMode = 5522;
pub const MODE_KITTY_PASTE_EVENTS: GhosttyMode = GHOSTTY_MODE_KITTY_PASTE_EVENTS;
pub const GHOSTTY_MODE_LINEFEED: GhosttyMode = 32788;
pub const MODE_LINEFEED: GhosttyMode = GHOSTTY_MODE_LINEFEED;
pub const GHOSTTY_MODE_MOUSE_ALTERNATE_SCROLL: GhosttyMode = 1007;
pub const MODE_MOUSE_ALTERNATE_SCROLL: GhosttyMode = GHOSTTY_MODE_MOUSE_ALTERNATE_SCROLL;
pub const GHOSTTY_MODE_MOUSE_EVENT_ANY: GhosttyMode = 1003;
pub const MODE_MOUSE_EVENT_ANY: GhosttyMode = GHOSTTY_MODE_MOUSE_EVENT_ANY;
pub const GHOSTTY_MODE_MOUSE_EVENT_BUTTON: GhosttyMode = 1002;
pub const MODE_MOUSE_EVENT_BUTTON: GhosttyMode = GHOSTTY_MODE_MOUSE_EVENT_BUTTON;
pub const GHOSTTY_MODE_MOUSE_EVENT_NORMAL: GhosttyMode = 1000;
pub const MODE_MOUSE_EVENT_NORMAL: GhosttyMode = GHOSTTY_MODE_MOUSE_EVENT_NORMAL;
pub const GHOSTTY_MODE_MOUSE_EVENT_X10: GhosttyMode = 9;
pub const MODE_MOUSE_EVENT_X10: GhosttyMode = GHOSTTY_MODE_MOUSE_EVENT_X10;
pub const GHOSTTY_MODE_MOUSE_FORMAT_SGR: GhosttyMode = 1006;
pub const MODE_MOUSE_FORMAT_SGR: GhosttyMode = GHOSTTY_MODE_MOUSE_FORMAT_SGR;
pub const GHOSTTY_MODE_MOUSE_FORMAT_SGR_PIXELS: GhosttyMode = 1016;
pub const MODE_MOUSE_FORMAT_SGR_PIXELS: GhosttyMode = GHOSTTY_MODE_MOUSE_FORMAT_SGR_PIXELS;
pub const GHOSTTY_MODE_MOUSE_FORMAT_URXVT: GhosttyMode = 1015;
pub const MODE_MOUSE_FORMAT_URXVT: GhosttyMode = GHOSTTY_MODE_MOUSE_FORMAT_URXVT;
pub const GHOSTTY_MODE_MOUSE_FORMAT_UTF8: GhosttyMode = 1005;
pub const MODE_MOUSE_FORMAT_UTF8: GhosttyMode = GHOSTTY_MODE_MOUSE_FORMAT_UTF8;
pub const GHOSTTY_MODE_ORIGIN: GhosttyMode = 6;
pub const MODE_ORIGIN: GhosttyMode = GHOSTTY_MODE_ORIGIN;
pub const GHOSTTY_MODE_REPORT_COLOR_SCHEME: GhosttyMode = 2031;
pub const MODE_REPORT_COLOR_SCHEME: GhosttyMode = GHOSTTY_MODE_REPORT_COLOR_SCHEME;
pub const GHOSTTY_MODE_REPORT_VISIBILITY: GhosttyMode = 2033;
pub const MODE_REPORT_VISIBILITY: GhosttyMode = GHOSTTY_MODE_REPORT_VISIBILITY;
pub const GHOSTTY_MODE_REVERSE_COLORS: GhosttyMode = 5;
pub const MODE_REVERSE_COLORS: GhosttyMode = GHOSTTY_MODE_REVERSE_COLORS;
pub const GHOSTTY_MODE_REVERSE_WRAP: GhosttyMode = 45;
pub const MODE_REVERSE_WRAP: GhosttyMode = GHOSTTY_MODE_REVERSE_WRAP;
pub const GHOSTTY_MODE_REVERSE_WRAP_EXTENDED: GhosttyMode = 1045;
pub const MODE_REVERSE_WRAP_EXTENDED: GhosttyMode = GHOSTTY_MODE_REVERSE_WRAP_EXTENDED;
pub const GHOSTTY_MODE_SAVE_CURSOR: GhosttyMode = 1048;
pub const MODE_SAVE_CURSOR: GhosttyMode = GHOSTTY_MODE_SAVE_CURSOR;
pub const GHOSTTY_MODE_SEND_RECEIVE_MODE: GhosttyMode = 32780;
pub const MODE_SEND_RECEIVE_MODE: GhosttyMode = GHOSTTY_MODE_SEND_RECEIVE_MODE;
pub const GHOSTTY_MODE_SLOW_SCROLL: GhosttyMode = 4;
pub const MODE_SLOW_SCROLL: GhosttyMode = GHOSTTY_MODE_SLOW_SCROLL;
pub const GHOSTTY_MODE_SYNCHRONIZED_OUTPUT: GhosttyMode = 2026;
pub const MODE_SYNCHRONIZED_OUTPUT: GhosttyMode = GHOSTTY_MODE_SYNCHRONIZED_OUTPUT;
pub const GHOSTTY_MODE_WRAPAROUND: GhosttyMode = 7;
pub const MODE_WRAPAROUND: GhosttyMode = GHOSTTY_MODE_WRAPAROUND;
pub const GHOSTTY_MODS_ALT: u16 = 4;
pub const MODS_ALT: u16 = GHOSTTY_MODS_ALT;
pub const KEY_MODS_ALT: u16 = GHOSTTY_MODS_ALT;
pub const GHOSTTY_MODS_ALT_SIDE: u16 = 256;
pub const MODS_ALT_SIDE: u16 = GHOSTTY_MODS_ALT_SIDE;
pub const KEY_MODS_ALT_SIDE: u16 = GHOSTTY_MODS_ALT_SIDE;
pub const GHOSTTY_MODS_CAPS_LOCK: u16 = 16;
pub const MODS_CAPS_LOCK: u16 = GHOSTTY_MODS_CAPS_LOCK;
pub const KEY_MODS_CAPS_LOCK: u16 = GHOSTTY_MODS_CAPS_LOCK;
pub const GHOSTTY_MODS_CTRL: u16 = 2;
pub const MODS_CTRL: u16 = GHOSTTY_MODS_CTRL;
pub const KEY_MODS_CTRL: u16 = GHOSTTY_MODS_CTRL;
pub const GHOSTTY_MODS_CTRL_SIDE: u16 = 128;
pub const MODS_CTRL_SIDE: u16 = GHOSTTY_MODS_CTRL_SIDE;
pub const KEY_MODS_CTRL_SIDE: u16 = GHOSTTY_MODS_CTRL_SIDE;
pub const GHOSTTY_MODS_NUM_LOCK: u16 = 32;
pub const MODS_NUM_LOCK: u16 = GHOSTTY_MODS_NUM_LOCK;
pub const KEY_MODS_NUM_LOCK: u16 = GHOSTTY_MODS_NUM_LOCK;
pub const GHOSTTY_MODS_SHIFT: u16 = 1;
pub const MODS_SHIFT: u16 = GHOSTTY_MODS_SHIFT;
pub const KEY_MODS_SHIFT: u16 = GHOSTTY_MODS_SHIFT;
pub const GHOSTTY_MODS_SHIFT_SIDE: u16 = 64;
pub const MODS_SHIFT_SIDE: u16 = GHOSTTY_MODS_SHIFT_SIDE;
pub const KEY_MODS_SHIFT_SIDE: u16 = GHOSTTY_MODS_SHIFT_SIDE;
pub const GHOSTTY_MODS_SUPER: u16 = 8;
pub const MODS_SUPER: u16 = GHOSTTY_MODS_SUPER;
pub const KEY_MODS_SUPER: u16 = GHOSTTY_MODS_SUPER;
pub const GHOSTTY_MODS_SUPER_SIDE: u16 = 512;
pub const MODS_SUPER_SIDE: u16 = GHOSTTY_MODS_SUPER_SIDE;
pub const KEY_MODS_SUPER_SIDE: u16 = GHOSTTY_MODS_SUPER_SIDE;
pub const GHOSTTY_STYLE_FLAG_BLINK: u16 = 8;
pub const STYLE_FLAG_BLINK: u16 = GHOSTTY_STYLE_FLAG_BLINK;
pub const GHOSTTY_STYLE_FLAG_BOLD: u16 = 1;
pub const STYLE_FLAG_BOLD: u16 = GHOSTTY_STYLE_FLAG_BOLD;
pub const GHOSTTY_STYLE_FLAG_FAINT: u16 = 4;
pub const STYLE_FLAG_FAINT: u16 = GHOSTTY_STYLE_FLAG_FAINT;
pub const GHOSTTY_STYLE_FLAG_INVERSE: u16 = 16;
pub const STYLE_FLAG_INVERSE: u16 = GHOSTTY_STYLE_FLAG_INVERSE;
pub const GHOSTTY_STYLE_FLAG_INVISIBLE: u16 = 32;
pub const STYLE_FLAG_INVISIBLE: u16 = GHOSTTY_STYLE_FLAG_INVISIBLE;
pub const GHOSTTY_STYLE_FLAG_ITALIC: u16 = 2;
pub const STYLE_FLAG_ITALIC: u16 = GHOSTTY_STYLE_FLAG_ITALIC;
pub const GHOSTTY_STYLE_FLAG_OVERLINE: u16 = 128;
pub const STYLE_FLAG_OVERLINE: u16 = GHOSTTY_STYLE_FLAG_OVERLINE;
pub const GHOSTTY_STYLE_FLAG_STRIKETHROUGH: u16 = 64;
pub const STYLE_FLAG_STRIKETHROUGH: u16 = GHOSTTY_STYLE_FLAG_STRIKETHROUGH;
pub const GHOSTTY_STYLE_UNDERLINE_MASK: u16 = 1792;
pub const STYLE_UNDERLINE_MASK: u16 = GHOSTTY_STYLE_UNDERLINE_MASK;
pub const GHOSTTY_STYLE_UNDERLINE_SHIFT: c_int = 8;
pub const STYLE_UNDERLINE_SHIFT: c_int = GHOSTTY_STYLE_UNDERLINE_SHIFT;
pub const GHOSTTY_VT_VERSION_MAJOR: u32 = 1;
pub const GHOSTTY_VT_VERSION_MINOR: u32 = 0;
pub const GHOSTTY_VT_VERSION_PATCH: u32 = 2;
pub const FMT_EXTRAS_RESTORE: u32 = GHOSTTY_FORMATTER_EXTRAS_NONE;

/// Header-only `static inline GhosttyMode ghostty_mode_new(uint16_t value, bool ansi)`
/// from `modes.h` (not an exported library symbol).
pub const fn ghostty_mode_new(value: u16, ansi: bool) -> GhosttyMode {
    (value & 0x7FFF) | ((ansi as u16) << 15)
}

/// Header-only `static inline uint16_t ghostty_mode_value(GhosttyMode mode)`.
pub const fn ghostty_mode_value(mode: GhosttyMode) -> u16 {
    mode & 0x7FFF
}

/// Header-only `static inline bool ghostty_mode_ansi(GhosttyMode mode)`.
pub const fn ghostty_mode_ansi(mode: GhosttyMode) -> bool {
    (mode & 0x8000) != 0
}

/// Reads underline style bits out of `GhosttyStyleFlags` (C `GHOSTTY_STYLE_UNDERLINE`).
pub const fn ghostty_style_underline(flags: GhosttyStyleFlags) -> c_int {
    ((flags & GHOSTTY_STYLE_UNDERLINE_MASK) >> GHOSTTY_STYLE_UNDERLINE_SHIFT) as c_int
}

/// Returns a zero-initialized struct whose leading `size` field (where the C type has
/// one) is filled in by the library's `ghostty_sized_init` (equivalent to `GHOSTTY_INIT_SIZED`).
pub fn init_sized<T: Default>() -> T {
    let mut value = T::default();
    unsafe {
        ghostty_sized_init(
            (&mut value as *mut T).cast::<c_void>(),
            core::mem::size_of::<T>(),
        );
    }
    value
}

/// Typed wrapper around `ghostty_terminal_set` for options taking a pointer to a value.
///
/// # Safety
/// `option` must expect a `&T` value (`manifest` `direction == "in"` non-callback), and
/// `value` must point to a valid `T` of that type. Callback options take a function
/// pointer instead; pass `ptr` via `ghostty_terminal_set(term, opt, fn_ptr as *const c_void)`.
pub unsafe fn terminal_set_ref<T>(
    term: GhosttyTerminal,
    option: GhosttyTerminalOption,
    value: &T,
) -> GhosttyResult {
    unsafe { ghostty_terminal_set(term, option, (value as *const T).cast::<c_void>()) }
}

// ---------------------------------------------------------------------------
// Layout and constant oracle tables (consumed by tests/abi_manifest.rs).
// ---------------------------------------------------------------------------

/// One bound struct/union/type entry in `LAYOUT_CHECKS`:
/// `(manifest type name, Rust size, Rust align, &[(field path, Rust offset, Rust field width)])`.
pub type LayoutCheckTuple = (
    &'static str,
    usize,
    usize,
    &'static [(&'static str, usize, usize)],
);

pub static LAYOUT_CHECKS: &[LayoutCheckTuple] = &[
    (
        "GhosttyAllocator",
        std::mem::size_of::<GhosttyAllocator>(),
        std::mem::align_of::<GhosttyAllocator>(),
        &[
            (
                "ctx",
                std::mem::offset_of!(GhosttyAllocator, ctx),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "vtable",
                std::mem::offset_of!(GhosttyAllocator, vtable),
                std::mem::size_of::<*const GhosttyAllocatorVtable>(),
            ),
        ],
    ),
    (
        "GhosttyAllocatorVtable",
        std::mem::size_of::<GhosttyAllocatorVtable>(),
        std::mem::align_of::<GhosttyAllocatorVtable>(),
        &[
            (
                "alloc",
                std::mem::offset_of!(GhosttyAllocatorVtable, alloc),
                std::mem::size_of::<GhosttyAllocatorAllocFn>(),
            ),
            (
                "resize",
                std::mem::offset_of!(GhosttyAllocatorVtable, resize),
                std::mem::size_of::<Option<GhosttyAllocatorResizeFn>>(),
            ),
            (
                "remap",
                std::mem::offset_of!(GhosttyAllocatorVtable, remap),
                std::mem::size_of::<Option<GhosttyAllocatorRemapFn>>(),
            ),
            (
                "free",
                std::mem::offset_of!(GhosttyAllocatorVtable, free),
                std::mem::size_of::<GhosttyAllocatorFreeFn>(),
            ),
            (
                "reserved",
                std::mem::offset_of!(GhosttyAllocatorVtable, reserved),
                std::mem::size_of::<[*mut c_void; 4]>(),
            ),
        ],
    ),
    (
        "GhosttyBuffer",
        std::mem::size_of::<GhosttyBuffer>(),
        std::mem::align_of::<GhosttyBuffer>(),
        &[
            (
                "ptr",
                std::mem::offset_of!(GhosttyBuffer, ptr),
                std::mem::size_of::<*mut u8>(),
            ),
            (
                "cap",
                std::mem::offset_of!(GhosttyBuffer, cap),
                std::mem::size_of::<u64>(),
            ),
            (
                "len",
                std::mem::offset_of!(GhosttyBuffer, len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyCell",
        std::mem::size_of::<u64>(),
        std::mem::align_of::<u64>(),
        &[],
    ),
    (
        "GhosttyCellsView",
        std::mem::size_of::<GhosttyCellsView>(),
        std::mem::align_of::<GhosttyCellsView>(),
        &[
            (
                "ptr",
                std::mem::offset_of!(GhosttyCellsView, ptr),
                std::mem::size_of::<*const GhosttyCell>(),
            ),
            (
                "len",
                std::mem::offset_of!(GhosttyCellsView, len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyClipboardContent",
        std::mem::size_of::<GhosttyClipboardContent>(),
        std::mem::align_of::<GhosttyClipboardContent>(),
        &[
            (
                "mime",
                std::mem::offset_of!(GhosttyClipboardContent, mime),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "mime.ptr",
                std::mem::offset_of!(GhosttyClipboardContent, mime.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "mime.len",
                std::mem::offset_of!(GhosttyClipboardContent, mime.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "data",
                std::mem::offset_of!(GhosttyClipboardContent, data),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "data.ptr",
                std::mem::offset_of!(GhosttyClipboardContent, data.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "data.len",
                std::mem::offset_of!(GhosttyClipboardContent, data.len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyClipboardRead",
        std::mem::size_of::<GhosttyClipboardRead>(),
        std::mem::align_of::<GhosttyClipboardRead>(),
        &[
            (
                "location",
                std::mem::offset_of!(GhosttyClipboardRead, location),
                std::mem::size_of::<GhosttyClipboardLocation>(),
            ),
            (
                "mimes",
                std::mem::offset_of!(GhosttyClipboardRead, mimes),
                std::mem::size_of::<*const GhosttyString>(),
            ),
            (
                "mimes_len",
                std::mem::offset_of!(GhosttyClipboardRead, mimes_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "list",
                std::mem::offset_of!(GhosttyClipboardRead, list),
                std::mem::size_of::<bool>(),
            ),
            (
                "name",
                std::mem::offset_of!(GhosttyClipboardRead, name),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "name.ptr",
                std::mem::offset_of!(GhosttyClipboardRead, name.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "name.len",
                std::mem::offset_of!(GhosttyClipboardRead, name.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "granted",
                std::mem::offset_of!(GhosttyClipboardRead, granted),
                std::mem::size_of::<bool>(),
            ),
            (
                "can_remember",
                std::mem::offset_of!(GhosttyClipboardRead, can_remember),
                std::mem::size_of::<bool>(),
            ),
            (
                "ctx",
                std::mem::offset_of!(GhosttyClipboardRead, ctx),
                std::mem::size_of::<*const c_void>(),
            ),
            (
                "reply",
                std::mem::offset_of!(GhosttyClipboardRead, reply),
                std::mem::size_of::<Option<GhosttyClipboardReadReplyFn>>(),
            ),
        ],
    ),
    (
        "GhosttyClipboardReadReply",
        std::mem::size_of::<GhosttyClipboardReadReply>(),
        std::mem::align_of::<GhosttyClipboardReadReply>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyClipboardReadReply, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "result",
                std::mem::offset_of!(GhosttyClipboardReadReply, result),
                std::mem::size_of::<GhosttyClipboardReadResult>(),
            ),
            (
                "contents",
                std::mem::offset_of!(GhosttyClipboardReadReply, contents),
                std::mem::size_of::<*const GhosttyClipboardContent>(),
            ),
            (
                "contents_len",
                std::mem::offset_of!(GhosttyClipboardReadReply, contents_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "available",
                std::mem::offset_of!(GhosttyClipboardReadReply, available),
                std::mem::size_of::<*const GhosttyString>(),
            ),
            (
                "available_len",
                std::mem::offset_of!(GhosttyClipboardReadReply, available_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "remember",
                std::mem::offset_of!(GhosttyClipboardReadReply, remember),
                std::mem::size_of::<bool>(),
            ),
        ],
    ),
    (
        "GhosttyClipboardWrite",
        std::mem::size_of::<GhosttyClipboardWrite>(),
        std::mem::align_of::<GhosttyClipboardWrite>(),
        &[
            (
                "location",
                std::mem::offset_of!(GhosttyClipboardWrite, location),
                std::mem::size_of::<GhosttyClipboardLocation>(),
            ),
            (
                "contents",
                std::mem::offset_of!(GhosttyClipboardWrite, contents),
                std::mem::size_of::<*const GhosttyClipboardContent>(),
            ),
            (
                "contents_len",
                std::mem::offset_of!(GhosttyClipboardWrite, contents_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "name",
                std::mem::offset_of!(GhosttyClipboardWrite, name),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "name.ptr",
                std::mem::offset_of!(GhosttyClipboardWrite, name.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "name.len",
                std::mem::offset_of!(GhosttyClipboardWrite, name.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "granted",
                std::mem::offset_of!(GhosttyClipboardWrite, granted),
                std::mem::size_of::<bool>(),
            ),
            (
                "can_remember",
                std::mem::offset_of!(GhosttyClipboardWrite, can_remember),
                std::mem::size_of::<bool>(),
            ),
            (
                "ctx",
                std::mem::offset_of!(GhosttyClipboardWrite, ctx),
                std::mem::size_of::<*const c_void>(),
            ),
            (
                "reply",
                std::mem::offset_of!(GhosttyClipboardWrite, reply),
                std::mem::size_of::<Option<GhosttyClipboardWriteReplyFn>>(),
            ),
        ],
    ),
    (
        "GhosttyClipboardWriteReply",
        std::mem::size_of::<GhosttyClipboardWriteReply>(),
        std::mem::align_of::<GhosttyClipboardWriteReply>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyClipboardWriteReply, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "result",
                std::mem::offset_of!(GhosttyClipboardWriteReply, result),
                std::mem::size_of::<GhosttyClipboardWriteResult>(),
            ),
            (
                "remember",
                std::mem::offset_of!(GhosttyClipboardWriteReply, remember),
                std::mem::size_of::<bool>(),
            ),
        ],
    ),
    (
        "GhosttyCodepointBuffer",
        std::mem::size_of::<GhosttyCodepointBuffer>(),
        std::mem::align_of::<GhosttyCodepointBuffer>(),
        &[
            (
                "ptr",
                std::mem::offset_of!(GhosttyCodepointBuffer, ptr),
                std::mem::size_of::<*mut u32>(),
            ),
            (
                "cap",
                std::mem::offset_of!(GhosttyCodepointBuffer, cap),
                std::mem::size_of::<u64>(),
            ),
            (
                "len",
                std::mem::offset_of!(GhosttyCodepointBuffer, len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyCodepoints",
        std::mem::size_of::<GhosttyCodepoints>(),
        std::mem::align_of::<GhosttyCodepoints>(),
        &[
            (
                "ptr",
                std::mem::offset_of!(GhosttyCodepoints, ptr),
                std::mem::size_of::<*const u32>(),
            ),
            (
                "len",
                std::mem::offset_of!(GhosttyCodepoints, len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyColorPaletteIndex",
        std::mem::size_of::<u8>(),
        std::mem::align_of::<u8>(),
        &[],
    ),
    (
        "GhosttyColorPaletteMask",
        std::mem::size_of::<GhosttyColorPaletteMask>(),
        std::mem::align_of::<GhosttyColorPaletteMask>(),
        &[(
            "bits",
            std::mem::offset_of!(GhosttyColorPaletteMask, bits),
            std::mem::size_of::<[u64; 4]>(),
        )],
    ),
    (
        "GhosttyColorRgb",
        std::mem::size_of::<GhosttyColorRgb>(),
        std::mem::align_of::<GhosttyColorRgb>(),
        &[
            (
                "r",
                std::mem::offset_of!(GhosttyColorRgb, r),
                std::mem::size_of::<u8>(),
            ),
            (
                "g",
                std::mem::offset_of!(GhosttyColorRgb, g),
                std::mem::size_of::<u8>(),
            ),
            (
                "b",
                std::mem::offset_of!(GhosttyColorRgb, b),
                std::mem::size_of::<u8>(),
            ),
        ],
    ),
    (
        "GhosttyColorX11Entry",
        std::mem::size_of::<GhosttyColorX11Entry>(),
        std::mem::align_of::<GhosttyColorX11Entry>(),
        &[
            (
                "name",
                std::mem::offset_of!(GhosttyColorX11Entry, name),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "color",
                std::mem::offset_of!(GhosttyColorX11Entry, color),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "color.r",
                std::mem::offset_of!(GhosttyColorX11Entry, color.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "color.g",
                std::mem::offset_of!(GhosttyColorX11Entry, color.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "color.b",
                std::mem::offset_of!(GhosttyColorX11Entry, color.b),
                std::mem::size_of::<u8>(),
            ),
        ],
    ),
    (
        "GhosttyDeviceAttributes",
        std::mem::size_of::<GhosttyDeviceAttributes>(),
        std::mem::align_of::<GhosttyDeviceAttributes>(),
        &[
            (
                "primary",
                std::mem::offset_of!(GhosttyDeviceAttributes, primary),
                std::mem::size_of::<GhosttyDeviceAttributesPrimary>(),
            ),
            (
                "primary.conformance_level",
                std::mem::offset_of!(GhosttyDeviceAttributes, primary.conformance_level),
                std::mem::size_of::<u16>(),
            ),
            (
                "primary.features",
                std::mem::offset_of!(GhosttyDeviceAttributes, primary.features),
                std::mem::size_of::<[u16; 64]>(),
            ),
            (
                "primary.num_features",
                std::mem::offset_of!(GhosttyDeviceAttributes, primary.num_features),
                std::mem::size_of::<u64>(),
            ),
            (
                "secondary",
                std::mem::offset_of!(GhosttyDeviceAttributes, secondary),
                std::mem::size_of::<GhosttyDeviceAttributesSecondary>(),
            ),
            (
                "secondary.device_type",
                std::mem::offset_of!(GhosttyDeviceAttributes, secondary.device_type),
                std::mem::size_of::<u16>(),
            ),
            (
                "secondary.firmware_version",
                std::mem::offset_of!(GhosttyDeviceAttributes, secondary.firmware_version),
                std::mem::size_of::<u16>(),
            ),
            (
                "secondary.rom_cartridge",
                std::mem::offset_of!(GhosttyDeviceAttributes, secondary.rom_cartridge),
                std::mem::size_of::<u16>(),
            ),
            (
                "tertiary",
                std::mem::offset_of!(GhosttyDeviceAttributes, tertiary),
                std::mem::size_of::<GhosttyDeviceAttributesTertiary>(),
            ),
            (
                "tertiary.unit_id",
                std::mem::offset_of!(GhosttyDeviceAttributes, tertiary.unit_id),
                std::mem::size_of::<u32>(),
            ),
        ],
    ),
    (
        "GhosttyDeviceAttributesPrimary",
        std::mem::size_of::<GhosttyDeviceAttributesPrimary>(),
        std::mem::align_of::<GhosttyDeviceAttributesPrimary>(),
        &[
            (
                "conformance_level",
                std::mem::offset_of!(GhosttyDeviceAttributesPrimary, conformance_level),
                std::mem::size_of::<u16>(),
            ),
            (
                "features",
                std::mem::offset_of!(GhosttyDeviceAttributesPrimary, features),
                std::mem::size_of::<[u16; 64]>(),
            ),
            (
                "num_features",
                std::mem::offset_of!(GhosttyDeviceAttributesPrimary, num_features),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyDeviceAttributesSecondary",
        std::mem::size_of::<GhosttyDeviceAttributesSecondary>(),
        std::mem::align_of::<GhosttyDeviceAttributesSecondary>(),
        &[
            (
                "device_type",
                std::mem::offset_of!(GhosttyDeviceAttributesSecondary, device_type),
                std::mem::size_of::<u16>(),
            ),
            (
                "firmware_version",
                std::mem::offset_of!(GhosttyDeviceAttributesSecondary, firmware_version),
                std::mem::size_of::<u16>(),
            ),
            (
                "rom_cartridge",
                std::mem::offset_of!(GhosttyDeviceAttributesSecondary, rom_cartridge),
                std::mem::size_of::<u16>(),
            ),
        ],
    ),
    (
        "GhosttyDeviceAttributesTertiary",
        std::mem::size_of::<GhosttyDeviceAttributesTertiary>(),
        std::mem::align_of::<GhosttyDeviceAttributesTertiary>(),
        &[(
            "unit_id",
            std::mem::offset_of!(GhosttyDeviceAttributesTertiary, unit_id),
            std::mem::size_of::<u32>(),
        )],
    ),
    (
        "GhosttyFormatter",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyFormatterExtras",
        std::mem::size_of::<u32>(),
        std::mem::align_of::<u32>(),
        &[],
    ),
    (
        "GhosttyGridRef",
        std::mem::size_of::<GhosttyGridRef>(),
        std::mem::align_of::<GhosttyGridRef>(),
        &[
            (
                "node",
                std::mem::offset_of!(GhosttyGridRef, node),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "x",
                std::mem::offset_of!(GhosttyGridRef, x),
                std::mem::size_of::<u16>(),
            ),
            (
                "y",
                std::mem::offset_of!(GhosttyGridRef, y),
                std::mem::size_of::<u16>(),
            ),
        ],
    ),
    (
        "GhosttyKeyEncoder",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyKeyEvent",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyKittyGraphics",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyKittyGraphicsImage",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyKittyGraphicsPlacementIterator",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyKittyGraphicsPlacementRenderInfo",
        std::mem::size_of::<GhosttyKittyGraphicsPlacementRenderInfo>(),
        std::mem::align_of::<GhosttyKittyGraphicsPlacementRenderInfo>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "pixel_width",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, pixel_width),
                std::mem::size_of::<u32>(),
            ),
            (
                "pixel_height",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, pixel_height),
                std::mem::size_of::<u32>(),
            ),
            (
                "grid_cols",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, grid_cols),
                std::mem::size_of::<u32>(),
            ),
            (
                "grid_rows",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, grid_rows),
                std::mem::size_of::<u32>(),
            ),
            (
                "viewport_col",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, viewport_col),
                std::mem::size_of::<i32>(),
            ),
            (
                "viewport_row",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, viewport_row),
                std::mem::size_of::<i32>(),
            ),
            (
                "viewport_visible",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, viewport_visible),
                std::mem::size_of::<bool>(),
            ),
            (
                "source_x",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, source_x),
                std::mem::size_of::<u32>(),
            ),
            (
                "source_y",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, source_y),
                std::mem::size_of::<u32>(),
            ),
            (
                "source_width",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, source_width),
                std::mem::size_of::<u32>(),
            ),
            (
                "source_height",
                std::mem::offset_of!(GhosttyKittyGraphicsPlacementRenderInfo, source_height),
                std::mem::size_of::<u32>(),
            ),
        ],
    ),
    (
        "GhosttyKittyKeyFlags",
        std::mem::size_of::<u8>(),
        std::mem::align_of::<u8>(),
        &[],
    ),
    (
        "GhosttyMimeReader",
        std::mem::size_of::<GhosttyMimeReader>(),
        std::mem::align_of::<GhosttyMimeReader>(),
        &[
            (
                "read",
                std::mem::offset_of!(GhosttyMimeReader, read),
                std::mem::size_of::<Option<GhosttyMimeReaderFn>>(),
            ),
            (
                "userdata",
                std::mem::offset_of!(GhosttyMimeReader, userdata),
                std::mem::size_of::<*mut c_void>(),
            ),
        ],
    ),
    (
        "GhosttyMode",
        std::mem::size_of::<u16>(),
        std::mem::align_of::<u16>(),
        &[],
    ),
    (
        "GhosttyMods",
        std::mem::size_of::<u16>(),
        std::mem::align_of::<u16>(),
        &[],
    ),
    (
        "GhosttyMouseEncoder",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyMouseEncoderSize",
        std::mem::size_of::<GhosttyMouseEncoderSize>(),
        std::mem::align_of::<GhosttyMouseEncoderSize>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyMouseEncoderSize, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "screen_width",
                std::mem::offset_of!(GhosttyMouseEncoderSize, screen_width),
                std::mem::size_of::<u32>(),
            ),
            (
                "screen_height",
                std::mem::offset_of!(GhosttyMouseEncoderSize, screen_height),
                std::mem::size_of::<u32>(),
            ),
            (
                "cell_width",
                std::mem::offset_of!(GhosttyMouseEncoderSize, cell_width),
                std::mem::size_of::<u32>(),
            ),
            (
                "cell_height",
                std::mem::offset_of!(GhosttyMouseEncoderSize, cell_height),
                std::mem::size_of::<u32>(),
            ),
            (
                "padding_top",
                std::mem::offset_of!(GhosttyMouseEncoderSize, padding_top),
                std::mem::size_of::<u32>(),
            ),
            (
                "padding_bottom",
                std::mem::offset_of!(GhosttyMouseEncoderSize, padding_bottom),
                std::mem::size_of::<u32>(),
            ),
            (
                "padding_right",
                std::mem::offset_of!(GhosttyMouseEncoderSize, padding_right),
                std::mem::size_of::<u32>(),
            ),
            (
                "padding_left",
                std::mem::offset_of!(GhosttyMouseEncoderSize, padding_left),
                std::mem::size_of::<u32>(),
            ),
        ],
    ),
    (
        "GhosttyMouseEvent",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyMousePosition",
        std::mem::size_of::<GhosttyMousePosition>(),
        std::mem::align_of::<GhosttyMousePosition>(),
        &[
            (
                "x",
                std::mem::offset_of!(GhosttyMousePosition, x),
                std::mem::size_of::<f32>(),
            ),
            (
                "y",
                std::mem::offset_of!(GhosttyMousePosition, y),
                std::mem::size_of::<f32>(),
            ),
        ],
    ),
    (
        "GhosttyOscCommand",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyOscParser",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyPaste",
        std::mem::size_of::<GhosttyPaste>(),
        std::mem::align_of::<GhosttyPaste>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyPaste, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "location",
                std::mem::offset_of!(GhosttyPaste, location),
                std::mem::size_of::<GhosttyClipboardLocation>(),
            ),
            (
                "source",
                std::mem::offset_of!(GhosttyPaste, source),
                std::mem::size_of::<GhosttyPasteSource>(),
            ),
            (
                "mimes",
                std::mem::offset_of!(GhosttyPaste, mimes),
                std::mem::size_of::<*const GhosttyString>(),
            ),
            (
                "mimes_len",
                std::mem::offset_of!(GhosttyPaste, mimes_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "reader",
                std::mem::offset_of!(GhosttyPaste, reader),
                std::mem::size_of::<GhosttyMimeReader>(),
            ),
            (
                "reader.read",
                std::mem::offset_of!(GhosttyPaste, reader.read),
                std::mem::size_of::<Option<GhosttyMimeReaderFn>>(),
            ),
            (
                "reader.userdata",
                std::mem::offset_of!(GhosttyPaste, reader.userdata),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "allow_unsafe",
                std::mem::offset_of!(GhosttyPaste, allow_unsafe),
                std::mem::size_of::<bool>(),
            ),
        ],
    ),
    (
        "GhosttyPoint",
        std::mem::size_of::<GhosttyPoint>(),
        std::mem::align_of::<GhosttyPoint>(),
        &[
            (
                "tag",
                std::mem::offset_of!(GhosttyPoint, tag),
                std::mem::size_of::<GhosttyPointTag>(),
            ),
            (
                "value",
                std::mem::offset_of!(GhosttyPoint, value),
                std::mem::size_of::<GhosttyPointValue>(),
            ),
            (
                "value.coordinate",
                std::mem::offset_of!(GhosttyPoint, value.coordinate),
                std::mem::size_of::<GhosttyPointCoordinate>(),
            ),
            (
                "value._padding",
                std::mem::offset_of!(GhosttyPoint, value._padding),
                std::mem::size_of::<[u64; 2]>(),
            ),
        ],
    ),
    (
        "GhosttyPointCoordinate",
        std::mem::size_of::<GhosttyPointCoordinate>(),
        std::mem::align_of::<GhosttyPointCoordinate>(),
        &[
            (
                "x",
                std::mem::offset_of!(GhosttyPointCoordinate, x),
                std::mem::size_of::<u16>(),
            ),
            (
                "y",
                std::mem::offset_of!(GhosttyPointCoordinate, y),
                std::mem::size_of::<u32>(),
            ),
        ],
    ),
    (
        "GhosttyPointValue",
        std::mem::size_of::<GhosttyPointValue>(),
        std::mem::align_of::<GhosttyPointValue>(),
        &[
            (
                "coordinate",
                std::mem::offset_of!(GhosttyPointValue, coordinate),
                std::mem::size_of::<GhosttyPointCoordinate>(),
            ),
            (
                "coordinate.x",
                std::mem::offset_of!(GhosttyPointValue, coordinate.x),
                std::mem::size_of::<u16>(),
            ),
            (
                "coordinate.y",
                std::mem::offset_of!(GhosttyPointValue, coordinate.y),
                std::mem::size_of::<u32>(),
            ),
            (
                "_padding",
                std::mem::offset_of!(GhosttyPointValue, _padding),
                std::mem::size_of::<[u64; 2]>(),
            ),
        ],
    ),
    (
        "GhosttyReader",
        std::mem::size_of::<GhosttyReader>(),
        std::mem::align_of::<GhosttyReader>(),
        &[
            (
                "read",
                std::mem::offset_of!(GhosttyReader, read),
                std::mem::size_of::<Option<GhosttyReaderFn>>(),
            ),
            (
                "userdata",
                std::mem::offset_of!(GhosttyReader, userdata),
                std::mem::size_of::<*mut c_void>(),
            ),
        ],
    ),
    (
        "GhosttyRenderState",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyRenderStateColors",
        std::mem::size_of::<GhosttyRenderStateColors>(),
        std::mem::align_of::<GhosttyRenderStateColors>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyRenderStateColors, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "background",
                std::mem::offset_of!(GhosttyRenderStateColors, background),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "background.r",
                std::mem::offset_of!(GhosttyRenderStateColors, background.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "background.g",
                std::mem::offset_of!(GhosttyRenderStateColors, background.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "background.b",
                std::mem::offset_of!(GhosttyRenderStateColors, background.b),
                std::mem::size_of::<u8>(),
            ),
            (
                "foreground",
                std::mem::offset_of!(GhosttyRenderStateColors, foreground),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "foreground.r",
                std::mem::offset_of!(GhosttyRenderStateColors, foreground.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "foreground.g",
                std::mem::offset_of!(GhosttyRenderStateColors, foreground.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "foreground.b",
                std::mem::offset_of!(GhosttyRenderStateColors, foreground.b),
                std::mem::size_of::<u8>(),
            ),
            (
                "cursor",
                std::mem::offset_of!(GhosttyRenderStateColors, cursor),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "cursor.r",
                std::mem::offset_of!(GhosttyRenderStateColors, cursor.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "cursor.g",
                std::mem::offset_of!(GhosttyRenderStateColors, cursor.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "cursor.b",
                std::mem::offset_of!(GhosttyRenderStateColors, cursor.b),
                std::mem::size_of::<u8>(),
            ),
            (
                "cursor_has_value",
                std::mem::offset_of!(GhosttyRenderStateColors, cursor_has_value),
                std::mem::size_of::<bool>(),
            ),
            (
                "palette",
                std::mem::offset_of!(GhosttyRenderStateColors, palette),
                std::mem::size_of::<[GhosttyColorRgb; 256]>(),
            ),
        ],
    ),
    (
        "GhosttyRenderStateCursor",
        std::mem::size_of::<GhosttyRenderStateCursor>(),
        std::mem::align_of::<GhosttyRenderStateCursor>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyRenderStateCursor, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "viewport_has_value",
                std::mem::offset_of!(GhosttyRenderStateCursor, viewport_has_value),
                std::mem::size_of::<bool>(),
            ),
            (
                "viewport_x",
                std::mem::offset_of!(GhosttyRenderStateCursor, viewport_x),
                std::mem::size_of::<u16>(),
            ),
            (
                "viewport_y",
                std::mem::offset_of!(GhosttyRenderStateCursor, viewport_y),
                std::mem::size_of::<u16>(),
            ),
            (
                "wide_tail",
                std::mem::offset_of!(GhosttyRenderStateCursor, wide_tail),
                std::mem::size_of::<bool>(),
            ),
            (
                "visible",
                std::mem::offset_of!(GhosttyRenderStateCursor, visible),
                std::mem::size_of::<bool>(),
            ),
            (
                "blinking",
                std::mem::offset_of!(GhosttyRenderStateCursor, blinking),
                std::mem::size_of::<bool>(),
            ),
            (
                "password_input",
                std::mem::offset_of!(GhosttyRenderStateCursor, password_input),
                std::mem::size_of::<bool>(),
            ),
            (
                "visual_style",
                std::mem::offset_of!(GhosttyRenderStateCursor, visual_style),
                std::mem::size_of::<GhosttyCursorStyle>(),
            ),
        ],
    ),
    (
        "GhosttyRenderStateImageIterator",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyRenderStateOverscan",
        std::mem::size_of::<GhosttyRenderStateOverscan>(),
        std::mem::align_of::<GhosttyRenderStateOverscan>(),
        &[
            (
                "above",
                std::mem::offset_of!(GhosttyRenderStateOverscan, above),
                std::mem::size_of::<u16>(),
            ),
            (
                "below",
                std::mem::offset_of!(GhosttyRenderStateOverscan, below),
                std::mem::size_of::<u16>(),
            ),
        ],
    ),
    (
        "GhosttyRenderStateRowCells",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyRenderStateRowId",
        std::mem::size_of::<GhosttyRenderStateRowId>(),
        std::mem::align_of::<GhosttyRenderStateRowId>(),
        &[(
            "bits",
            std::mem::offset_of!(GhosttyRenderStateRowId, bits),
            std::mem::size_of::<[u64; 2]>(),
        )],
    ),
    (
        "GhosttyRenderStateRowIterator",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyRenderStateRowSelection",
        std::mem::size_of::<GhosttyRenderStateRowSelection>(),
        std::mem::align_of::<GhosttyRenderStateRowSelection>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyRenderStateRowSelection, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "start_x",
                std::mem::offset_of!(GhosttyRenderStateRowSelection, start_x),
                std::mem::size_of::<u16>(),
            ),
            (
                "end_x",
                std::mem::offset_of!(GhosttyRenderStateRowSelection, end_x),
                std::mem::size_of::<u16>(),
            ),
        ],
    ),
    (
        "GhosttyRow",
        std::mem::size_of::<u64>(),
        std::mem::align_of::<u64>(),
        &[],
    ),
    (
        "GhosttySearch",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttySelection",
        std::mem::size_of::<GhosttySelection>(),
        std::mem::align_of::<GhosttySelection>(),
        &[
            (
                "start",
                std::mem::offset_of!(GhosttySelection, start),
                std::mem::size_of::<GhosttyGridRef>(),
            ),
            (
                "start.node",
                std::mem::offset_of!(GhosttySelection, start.node),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "start.x",
                std::mem::offset_of!(GhosttySelection, start.x),
                std::mem::size_of::<u16>(),
            ),
            (
                "start.y",
                std::mem::offset_of!(GhosttySelection, start.y),
                std::mem::size_of::<u16>(),
            ),
            (
                "end",
                std::mem::offset_of!(GhosttySelection, end),
                std::mem::size_of::<GhosttyGridRef>(),
            ),
            (
                "end.node",
                std::mem::offset_of!(GhosttySelection, end.node),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "end.x",
                std::mem::offset_of!(GhosttySelection, end.x),
                std::mem::size_of::<u16>(),
            ),
            (
                "end.y",
                std::mem::offset_of!(GhosttySelection, end.y),
                std::mem::size_of::<u16>(),
            ),
            (
                "rectangle",
                std::mem::offset_of!(GhosttySelection, rectangle),
                std::mem::size_of::<bool>(),
            ),
        ],
    ),
    (
        "GhosttySelectionBuffer",
        std::mem::size_of::<GhosttySelectionBuffer>(),
        std::mem::align_of::<GhosttySelectionBuffer>(),
        &[
            (
                "ptr",
                std::mem::offset_of!(GhosttySelectionBuffer, ptr),
                std::mem::size_of::<*mut GhosttySelection>(),
            ),
            (
                "cap",
                std::mem::offset_of!(GhosttySelectionBuffer, cap),
                std::mem::size_of::<u64>(),
            ),
            (
                "len",
                std::mem::offset_of!(GhosttySelectionBuffer, len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttySelectionGesture",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttySelectionGestureBehaviors",
        std::mem::size_of::<GhosttySelectionGestureBehaviors>(),
        std::mem::align_of::<GhosttySelectionGestureBehaviors>(),
        &[
            (
                "single_click",
                std::mem::offset_of!(GhosttySelectionGestureBehaviors, single_click),
                std::mem::size_of::<GhosttySelectionGestureBehavior>(),
            ),
            (
                "double_click",
                std::mem::offset_of!(GhosttySelectionGestureBehaviors, double_click),
                std::mem::size_of::<GhosttySelectionGestureBehavior>(),
            ),
            (
                "triple_click",
                std::mem::offset_of!(GhosttySelectionGestureBehaviors, triple_click),
                std::mem::size_of::<GhosttySelectionGestureBehavior>(),
            ),
        ],
    ),
    (
        "GhosttySelectionGestureEvent",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttySelectionGestureGeometry",
        std::mem::size_of::<GhosttySelectionGestureGeometry>(),
        std::mem::align_of::<GhosttySelectionGestureGeometry>(),
        &[
            (
                "columns",
                std::mem::offset_of!(GhosttySelectionGestureGeometry, columns),
                std::mem::size_of::<u32>(),
            ),
            (
                "cell_width",
                std::mem::offset_of!(GhosttySelectionGestureGeometry, cell_width),
                std::mem::size_of::<u32>(),
            ),
            (
                "padding_left",
                std::mem::offset_of!(GhosttySelectionGestureGeometry, padding_left),
                std::mem::size_of::<u32>(),
            ),
            (
                "screen_height",
                std::mem::offset_of!(GhosttySelectionGestureGeometry, screen_height),
                std::mem::size_of::<u32>(),
            ),
        ],
    ),
    (
        "GhosttySgrAttribute",
        std::mem::size_of::<GhosttySgrAttribute>(),
        std::mem::align_of::<GhosttySgrAttribute>(),
        &[
            (
                "tag",
                std::mem::offset_of!(GhosttySgrAttribute, tag),
                std::mem::size_of::<GhosttySgrAttributeTag>(),
            ),
            (
                "value",
                std::mem::offset_of!(GhosttySgrAttribute, value),
                std::mem::size_of::<GhosttySgrAttributeValue>(),
            ),
            (
                "value.unknown",
                std::mem::offset_of!(GhosttySgrAttribute, value.unknown),
                std::mem::size_of::<GhosttySgrUnknown>(),
            ),
            (
                "value.underline",
                std::mem::offset_of!(GhosttySgrAttribute, value.underline),
                std::mem::size_of::<GhosttySgrUnderline>(),
            ),
            (
                "value.underline_color",
                std::mem::offset_of!(GhosttySgrAttribute, value.underline_color),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "value.underline_color_256",
                std::mem::offset_of!(GhosttySgrAttribute, value.underline_color_256),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value.direct_color_fg",
                std::mem::offset_of!(GhosttySgrAttribute, value.direct_color_fg),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "value.direct_color_bg",
                std::mem::offset_of!(GhosttySgrAttribute, value.direct_color_bg),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "value.bg_8",
                std::mem::offset_of!(GhosttySgrAttribute, value.bg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value.fg_8",
                std::mem::offset_of!(GhosttySgrAttribute, value.fg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value.bright_bg_8",
                std::mem::offset_of!(GhosttySgrAttribute, value.bright_bg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value.bright_fg_8",
                std::mem::offset_of!(GhosttySgrAttribute, value.bright_fg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value.bg_256",
                std::mem::offset_of!(GhosttySgrAttribute, value.bg_256),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value.fg_256",
                std::mem::offset_of!(GhosttySgrAttribute, value.fg_256),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value._padding",
                std::mem::offset_of!(GhosttySgrAttribute, value._padding),
                std::mem::size_of::<[u64; 8]>(),
            ),
        ],
    ),
    (
        "GhosttySgrAttributeValue",
        std::mem::size_of::<GhosttySgrAttributeValue>(),
        std::mem::align_of::<GhosttySgrAttributeValue>(),
        &[
            (
                "unknown",
                std::mem::offset_of!(GhosttySgrAttributeValue, unknown),
                std::mem::size_of::<GhosttySgrUnknown>(),
            ),
            (
                "unknown.full_ptr",
                std::mem::offset_of!(GhosttySgrAttributeValue, unknown.full_ptr),
                std::mem::size_of::<*const u16>(),
            ),
            (
                "unknown.full_len",
                std::mem::offset_of!(GhosttySgrAttributeValue, unknown.full_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "unknown.partial_ptr",
                std::mem::offset_of!(GhosttySgrAttributeValue, unknown.partial_ptr),
                std::mem::size_of::<*const u16>(),
            ),
            (
                "unknown.partial_len",
                std::mem::offset_of!(GhosttySgrAttributeValue, unknown.partial_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "underline",
                std::mem::offset_of!(GhosttySgrAttributeValue, underline),
                std::mem::size_of::<GhosttySgrUnderline>(),
            ),
            (
                "underline_color",
                std::mem::offset_of!(GhosttySgrAttributeValue, underline_color),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "underline_color.r",
                std::mem::offset_of!(GhosttySgrAttributeValue, underline_color.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "underline_color.g",
                std::mem::offset_of!(GhosttySgrAttributeValue, underline_color.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "underline_color.b",
                std::mem::offset_of!(GhosttySgrAttributeValue, underline_color.b),
                std::mem::size_of::<u8>(),
            ),
            (
                "underline_color_256",
                std::mem::offset_of!(GhosttySgrAttributeValue, underline_color_256),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "direct_color_fg",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_fg),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "direct_color_fg.r",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_fg.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "direct_color_fg.g",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_fg.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "direct_color_fg.b",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_fg.b),
                std::mem::size_of::<u8>(),
            ),
            (
                "direct_color_bg",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_bg),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "direct_color_bg.r",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_bg.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "direct_color_bg.g",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_bg.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "direct_color_bg.b",
                std::mem::offset_of!(GhosttySgrAttributeValue, direct_color_bg.b),
                std::mem::size_of::<u8>(),
            ),
            (
                "bg_8",
                std::mem::offset_of!(GhosttySgrAttributeValue, bg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "fg_8",
                std::mem::offset_of!(GhosttySgrAttributeValue, fg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "bright_bg_8",
                std::mem::offset_of!(GhosttySgrAttributeValue, bright_bg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "bright_fg_8",
                std::mem::offset_of!(GhosttySgrAttributeValue, bright_fg_8),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "bg_256",
                std::mem::offset_of!(GhosttySgrAttributeValue, bg_256),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "fg_256",
                std::mem::offset_of!(GhosttySgrAttributeValue, fg_256),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "_padding",
                std::mem::offset_of!(GhosttySgrAttributeValue, _padding),
                std::mem::size_of::<[u64; 8]>(),
            ),
        ],
    ),
    (
        "GhosttySgrParser",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttySgrUnknown",
        std::mem::size_of::<GhosttySgrUnknown>(),
        std::mem::align_of::<GhosttySgrUnknown>(),
        &[
            (
                "full_ptr",
                std::mem::offset_of!(GhosttySgrUnknown, full_ptr),
                std::mem::size_of::<*const u16>(),
            ),
            (
                "full_len",
                std::mem::offset_of!(GhosttySgrUnknown, full_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "partial_ptr",
                std::mem::offset_of!(GhosttySgrUnknown, partial_ptr),
                std::mem::size_of::<*const u16>(),
            ),
            (
                "partial_len",
                std::mem::offset_of!(GhosttySgrUnknown, partial_len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttySizeReportSize",
        std::mem::size_of::<GhosttySizeReportSize>(),
        std::mem::align_of::<GhosttySizeReportSize>(),
        &[
            (
                "rows",
                std::mem::offset_of!(GhosttySizeReportSize, rows),
                std::mem::size_of::<u16>(),
            ),
            (
                "columns",
                std::mem::offset_of!(GhosttySizeReportSize, columns),
                std::mem::size_of::<u16>(),
            ),
            (
                "cell_width",
                std::mem::offset_of!(GhosttySizeReportSize, cell_width),
                std::mem::size_of::<u32>(),
            ),
            (
                "cell_height",
                std::mem::offset_of!(GhosttySizeReportSize, cell_height),
                std::mem::size_of::<u32>(),
            ),
        ],
    ),
    (
        "GhosttySnapshotDecoder",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyString",
        std::mem::size_of::<GhosttyString>(),
        std::mem::align_of::<GhosttyString>(),
        &[
            (
                "ptr",
                std::mem::offset_of!(GhosttyString, ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "len",
                std::mem::offset_of!(GhosttyString, len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyStyle",
        std::mem::size_of::<GhosttyStyle>(),
        std::mem::align_of::<GhosttyStyle>(),
        &[
            (
                "fg_color",
                std::mem::offset_of!(GhosttyStyle, fg_color),
                std::mem::size_of::<GhosttyStyleColor>(),
            ),
            (
                "fg_color.tag",
                std::mem::offset_of!(GhosttyStyle, fg_color.tag),
                std::mem::size_of::<u8>(),
            ),
            (
                "fg_color.value",
                std::mem::offset_of!(GhosttyStyle, fg_color.value),
                std::mem::size_of::<GhosttyStyleColorValue>(),
            ),
            (
                "bg_color",
                std::mem::offset_of!(GhosttyStyle, bg_color),
                std::mem::size_of::<GhosttyStyleColor>(),
            ),
            (
                "bg_color.tag",
                std::mem::offset_of!(GhosttyStyle, bg_color.tag),
                std::mem::size_of::<u8>(),
            ),
            (
                "bg_color.value",
                std::mem::offset_of!(GhosttyStyle, bg_color.value),
                std::mem::size_of::<GhosttyStyleColorValue>(),
            ),
            (
                "underline_color",
                std::mem::offset_of!(GhosttyStyle, underline_color),
                std::mem::size_of::<GhosttyStyleColor>(),
            ),
            (
                "underline_color.tag",
                std::mem::offset_of!(GhosttyStyle, underline_color.tag),
                std::mem::size_of::<u8>(),
            ),
            (
                "underline_color.value",
                std::mem::offset_of!(GhosttyStyle, underline_color.value),
                std::mem::size_of::<GhosttyStyleColorValue>(),
            ),
            (
                "flags",
                std::mem::offset_of!(GhosttyStyle, flags),
                std::mem::size_of::<GhosttyStyleFlags>(),
            ),
            (
                "reserved",
                std::mem::offset_of!(GhosttyStyle, reserved),
                std::mem::size_of::<u16>(),
            ),
        ],
    ),
    (
        "GhosttyStyleColor",
        std::mem::size_of::<GhosttyStyleColor>(),
        std::mem::align_of::<GhosttyStyleColor>(),
        &[
            (
                "tag",
                std::mem::offset_of!(GhosttyStyleColor, tag),
                std::mem::size_of::<u8>(),
            ),
            (
                "value",
                std::mem::offset_of!(GhosttyStyleColor, value),
                std::mem::size_of::<GhosttyStyleColorValue>(),
            ),
            (
                "value.palette",
                std::mem::offset_of!(GhosttyStyleColor, value.palette),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "value.rgb",
                std::mem::offset_of!(GhosttyStyleColor, value.rgb),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
        ],
    ),
    (
        "GhosttyStyleColorValue",
        std::mem::size_of::<GhosttyStyleColorValue>(),
        std::mem::align_of::<GhosttyStyleColorValue>(),
        &[
            (
                "palette",
                std::mem::offset_of!(GhosttyStyleColorValue, palette),
                std::mem::size_of::<GhosttyColorPaletteIndex>(),
            ),
            (
                "rgb",
                std::mem::offset_of!(GhosttyStyleColorValue, rgb),
                std::mem::size_of::<GhosttyColorRgb>(),
            ),
            (
                "rgb.r",
                std::mem::offset_of!(GhosttyStyleColorValue, rgb.r),
                std::mem::size_of::<u8>(),
            ),
            (
                "rgb.g",
                std::mem::offset_of!(GhosttyStyleColorValue, rgb.g),
                std::mem::size_of::<u8>(),
            ),
            (
                "rgb.b",
                std::mem::offset_of!(GhosttyStyleColorValue, rgb.b),
                std::mem::size_of::<u8>(),
            ),
        ],
    ),
    (
        "GhosttyStyleFlags",
        std::mem::size_of::<u16>(),
        std::mem::align_of::<u16>(),
        &[],
    ),
    (
        "GhosttyStyleId",
        std::mem::size_of::<u16>(),
        std::mem::align_of::<u16>(),
        &[],
    ),
    (
        "GhosttySurfacePosition",
        std::mem::size_of::<GhosttySurfacePosition>(),
        std::mem::align_of::<GhosttySurfacePosition>(),
        &[
            (
                "x",
                std::mem::offset_of!(GhosttySurfacePosition, x),
                std::mem::size_of::<f64>(),
            ),
            (
                "y",
                std::mem::offset_of!(GhosttySurfacePosition, y),
                std::mem::size_of::<f64>(),
            ),
        ],
    ),
    (
        "GhosttySysImage",
        std::mem::size_of::<GhosttySysImage>(),
        std::mem::align_of::<GhosttySysImage>(),
        &[
            (
                "width",
                std::mem::offset_of!(GhosttySysImage, width),
                std::mem::size_of::<u32>(),
            ),
            (
                "height",
                std::mem::offset_of!(GhosttySysImage, height),
                std::mem::size_of::<u32>(),
            ),
            (
                "data",
                std::mem::offset_of!(GhosttySysImage, data),
                std::mem::size_of::<*mut u8>(),
            ),
            (
                "data_len",
                std::mem::offset_of!(GhosttySysImage, data_len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminal",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyTerminalDesktopNotification",
        std::mem::size_of::<GhosttyTerminalDesktopNotification>(),
        std::mem::align_of::<GhosttyTerminalDesktopNotification>(),
        &[
            (
                "title",
                std::mem::offset_of!(GhosttyTerminalDesktopNotification, title),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "title.ptr",
                std::mem::offset_of!(GhosttyTerminalDesktopNotification, title.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "title.len",
                std::mem::offset_of!(GhosttyTerminalDesktopNotification, title.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "body",
                std::mem::offset_of!(GhosttyTerminalDesktopNotification, body),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "body.ptr",
                std::mem::offset_of!(GhosttyTerminalDesktopNotification, body.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "body.len",
                std::mem::offset_of!(GhosttyTerminalDesktopNotification, body.len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalMemoryUsage",
        std::mem::size_of::<GhosttyTerminalMemoryUsage>(),
        std::mem::align_of::<GhosttyTerminalMemoryUsage>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "compression_supported",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, compression_supported),
                std::mem::size_of::<bool>(),
            ),
            (
                "primary_pages",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, primary_pages),
                std::mem::size_of::<u64>(),
            ),
            (
                "primary_virtual_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, primary_virtual_bytes),
                std::mem::size_of::<u64>(),
            ),
            (
                "primary_resident_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, primary_resident_bytes),
                std::mem::size_of::<u64>(),
            ),
            (
                "primary_compressed_pages",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, primary_compressed_pages),
                std::mem::size_of::<u64>(),
            ),
            (
                "primary_compressed_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, primary_compressed_bytes),
                std::mem::size_of::<u64>(),
            ),
            (
                "primary_image_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, primary_image_bytes),
                std::mem::size_of::<u64>(),
            ),
            (
                "alternate_pages",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, alternate_pages),
                std::mem::size_of::<u64>(),
            ),
            (
                "alternate_virtual_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, alternate_virtual_bytes),
                std::mem::size_of::<u64>(),
            ),
            (
                "alternate_resident_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, alternate_resident_bytes),
                std::mem::size_of::<u64>(),
            ),
            (
                "alternate_compressed_pages",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, alternate_compressed_pages),
                std::mem::size_of::<u64>(),
            ),
            (
                "alternate_compressed_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, alternate_compressed_bytes),
                std::mem::size_of::<u64>(),
            ),
            (
                "alternate_image_bytes",
                std::mem::offset_of!(GhosttyTerminalMemoryUsage, alternate_image_bytes),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalModeConfig",
        std::mem::size_of::<GhosttyTerminalModeConfig>(),
        std::mem::align_of::<GhosttyTerminalModeConfig>(),
        &[
            (
                "mode",
                std::mem::offset_of!(GhosttyTerminalModeConfig, mode),
                std::mem::size_of::<GhosttyMode>(),
            ),
            (
                "value",
                std::mem::offset_of!(GhosttyTerminalModeConfig, value),
                std::mem::size_of::<bool>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalProgramStatus",
        std::mem::size_of::<GhosttyTerminalProgramStatus>(),
        std::mem::align_of::<GhosttyTerminalProgramStatus>(),
        &[
            (
                "state",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, state),
                std::mem::size_of::<GhosttyProgramStatusState>(),
            ),
            (
                "kind",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, kind),
                std::mem::size_of::<GhosttyProgramStatusKind>(),
            ),
            (
                "progress",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, progress),
                std::mem::size_of::<i8>(),
            ),
            (
                "id",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, id),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "id.ptr",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, id.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "id.len",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, id.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "app",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, app),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "app.ptr",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, app.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "app.len",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, app.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "title",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, title),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "title.ptr",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, title.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "title.len",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, title.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "message",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, message),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "message.ptr",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, message.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "message.len",
                std::mem::offset_of!(GhosttyTerminalProgramStatus, message.len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalProgressReport",
        std::mem::size_of::<GhosttyTerminalProgressReport>(),
        std::mem::align_of::<GhosttyTerminalProgressReport>(),
        &[
            (
                "state",
                std::mem::offset_of!(GhosttyTerminalProgressReport, state),
                std::mem::size_of::<GhosttyTerminalProgressState>(),
            ),
            (
                "progress",
                std::mem::offset_of!(GhosttyTerminalProgressReport, progress),
                std::mem::size_of::<i8>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalResizeWindow",
        std::mem::size_of::<GhosttyTerminalResizeWindow>(),
        std::mem::align_of::<GhosttyTerminalResizeWindow>(),
        &[
            (
                "tag",
                std::mem::offset_of!(GhosttyTerminalResizeWindow, tag),
                std::mem::size_of::<GhosttyTerminalResizeWindowTag>(),
            ),
            (
                "value",
                std::mem::offset_of!(GhosttyTerminalResizeWindow, value),
                std::mem::size_of::<GhosttyTerminalResizeWindowValue>(),
            ),
            (
                "value.grid",
                std::mem::offset_of!(GhosttyTerminalResizeWindow, value.grid),
                std::mem::size_of::<GhosttyTerminalResizeWindowGrid>(),
            ),
            (
                "value._padding",
                std::mem::offset_of!(GhosttyTerminalResizeWindow, value._padding),
                std::mem::size_of::<[u64; 2]>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalResizeWindowGrid",
        std::mem::size_of::<GhosttyTerminalResizeWindowGrid>(),
        std::mem::align_of::<GhosttyTerminalResizeWindowGrid>(),
        &[
            (
                "rows",
                std::mem::offset_of!(GhosttyTerminalResizeWindowGrid, rows),
                std::mem::size_of::<u16>(),
            ),
            (
                "columns",
                std::mem::offset_of!(GhosttyTerminalResizeWindowGrid, columns),
                std::mem::size_of::<u16>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalResizeWindowValue",
        std::mem::size_of::<GhosttyTerminalResizeWindowValue>(),
        std::mem::align_of::<GhosttyTerminalResizeWindowValue>(),
        &[
            (
                "grid",
                std::mem::offset_of!(GhosttyTerminalResizeWindowValue, grid),
                std::mem::size_of::<GhosttyTerminalResizeWindowGrid>(),
            ),
            (
                "grid.rows",
                std::mem::offset_of!(GhosttyTerminalResizeWindowValue, grid.rows),
                std::mem::size_of::<u16>(),
            ),
            (
                "grid.columns",
                std::mem::offset_of!(GhosttyTerminalResizeWindowValue, grid.columns),
                std::mem::size_of::<u16>(),
            ),
            (
                "_padding",
                std::mem::offset_of!(GhosttyTerminalResizeWindowValue, _padding),
                std::mem::size_of::<[u64; 2]>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalScrollViewport",
        std::mem::size_of::<GhosttyTerminalScrollViewport>(),
        std::mem::align_of::<GhosttyTerminalScrollViewport>(),
        &[
            (
                "tag",
                std::mem::offset_of!(GhosttyTerminalScrollViewport, tag),
                std::mem::size_of::<GhosttyTerminalScrollViewportTag>(),
            ),
            (
                "value",
                std::mem::offset_of!(GhosttyTerminalScrollViewport, value),
                std::mem::size_of::<GhosttyTerminalScrollViewportValue>(),
            ),
            (
                "value.delta",
                std::mem::offset_of!(GhosttyTerminalScrollViewport, value.delta),
                std::mem::size_of::<i64>(),
            ),
            (
                "value.row",
                std::mem::offset_of!(GhosttyTerminalScrollViewport, value.row),
                std::mem::size_of::<u64>(),
            ),
            (
                "value.delta_prompt",
                std::mem::offset_of!(GhosttyTerminalScrollViewport, value.delta_prompt),
                std::mem::size_of::<i64>(),
            ),
            (
                "value._padding",
                std::mem::offset_of!(GhosttyTerminalScrollViewport, value._padding),
                std::mem::size_of::<[u64; 2]>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalScrollViewportValue",
        std::mem::size_of::<GhosttyTerminalScrollViewportValue>(),
        std::mem::align_of::<GhosttyTerminalScrollViewportValue>(),
        &[
            (
                "delta",
                std::mem::offset_of!(GhosttyTerminalScrollViewportValue, delta),
                std::mem::size_of::<i64>(),
            ),
            (
                "row",
                std::mem::offset_of!(GhosttyTerminalScrollViewportValue, row),
                std::mem::size_of::<u64>(),
            ),
            (
                "delta_prompt",
                std::mem::offset_of!(GhosttyTerminalScrollViewportValue, delta_prompt),
                std::mem::size_of::<i64>(),
            ),
            (
                "_padding",
                std::mem::offset_of!(GhosttyTerminalScrollViewportValue, _padding),
                std::mem::size_of::<[u64; 2]>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalScrollbar",
        std::mem::size_of::<GhosttyTerminalScrollbar>(),
        std::mem::align_of::<GhosttyTerminalScrollbar>(),
        &[
            (
                "total",
                std::mem::offset_of!(GhosttyTerminalScrollbar, total),
                std::mem::size_of::<u64>(),
            ),
            (
                "offset",
                std::mem::offset_of!(GhosttyTerminalScrollbar, offset),
                std::mem::size_of::<u64>(),
            ),
            (
                "len",
                std::mem::offset_of!(GhosttyTerminalScrollbar, len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalSelectLineOptions",
        std::mem::size_of::<GhosttyTerminalSelectLineOptions>(),
        std::mem::align_of::<GhosttyTerminalSelectLineOptions>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "ref",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, ref_),
                std::mem::size_of::<GhosttyGridRef>(),
            ),
            (
                "ref.node",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, ref_.node),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "ref.x",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, ref_.x),
                std::mem::size_of::<u16>(),
            ),
            (
                "ref.y",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, ref_.y),
                std::mem::size_of::<u16>(),
            ),
            (
                "whitespace",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, whitespace),
                std::mem::size_of::<*const u32>(),
            ),
            (
                "whitespace_len",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, whitespace_len),
                std::mem::size_of::<u64>(),
            ),
            (
                "semantic_prompt_boundary",
                std::mem::offset_of!(GhosttyTerminalSelectLineOptions, semantic_prompt_boundary),
                std::mem::size_of::<bool>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalSelectWordBetweenOptions",
        std::mem::size_of::<GhosttyTerminalSelectWordBetweenOptions>(),
        std::mem::align_of::<GhosttyTerminalSelectWordBetweenOptions>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "start",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, start),
                std::mem::size_of::<GhosttyGridRef>(),
            ),
            (
                "start.node",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, start.node),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "start.x",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, start.x),
                std::mem::size_of::<u16>(),
            ),
            (
                "start.y",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, start.y),
                std::mem::size_of::<u16>(),
            ),
            (
                "end",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, end),
                std::mem::size_of::<GhosttyGridRef>(),
            ),
            (
                "end.node",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, end.node),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "end.x",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, end.x),
                std::mem::size_of::<u16>(),
            ),
            (
                "end.y",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, end.y),
                std::mem::size_of::<u16>(),
            ),
            (
                "boundary_codepoints",
                std::mem::offset_of!(GhosttyTerminalSelectWordBetweenOptions, boundary_codepoints),
                std::mem::size_of::<*const u32>(),
            ),
            (
                "boundary_codepoints_len",
                std::mem::offset_of!(
                    GhosttyTerminalSelectWordBetweenOptions,
                    boundary_codepoints_len
                ),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalSelectWordOptions",
        std::mem::size_of::<GhosttyTerminalSelectWordOptions>(),
        std::mem::align_of::<GhosttyTerminalSelectWordOptions>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyTerminalSelectWordOptions, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "ref",
                std::mem::offset_of!(GhosttyTerminalSelectWordOptions, ref_),
                std::mem::size_of::<GhosttyGridRef>(),
            ),
            (
                "ref.node",
                std::mem::offset_of!(GhosttyTerminalSelectWordOptions, ref_.node),
                std::mem::size_of::<*mut c_void>(),
            ),
            (
                "ref.x",
                std::mem::offset_of!(GhosttyTerminalSelectWordOptions, ref_.x),
                std::mem::size_of::<u16>(),
            ),
            (
                "ref.y",
                std::mem::offset_of!(GhosttyTerminalSelectWordOptions, ref_.y),
                std::mem::size_of::<u16>(),
            ),
            (
                "boundary_codepoints",
                std::mem::offset_of!(GhosttyTerminalSelectWordOptions, boundary_codepoints),
                std::mem::size_of::<*const u32>(),
            ),
            (
                "boundary_codepoints_len",
                std::mem::offset_of!(GhosttyTerminalSelectWordOptions, boundary_codepoints_len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalSemanticPrompt",
        std::mem::size_of::<GhosttyTerminalSemanticPrompt>(),
        std::mem::align_of::<GhosttyTerminalSemanticPrompt>(),
        &[
            (
                "kind",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, kind),
                std::mem::size_of::<GhosttySemanticPromptKind>(),
            ),
            (
                "prompt_kind",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, prompt_kind),
                std::mem::size_of::<GhosttySemanticPromptPromptKind>(),
            ),
            (
                "has_exit_code",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, has_exit_code),
                std::mem::size_of::<bool>(),
            ),
            (
                "exit_code",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, exit_code),
                std::mem::size_of::<i32>(),
            ),
            (
                "command",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, command),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "command.ptr",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, command.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "command.len",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, command.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "error",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, error),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "error.ptr",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, error.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "error.len",
                std::mem::offset_of!(GhosttyTerminalSemanticPrompt, error.len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalUnknownOscSequence",
        std::mem::size_of::<GhosttyTerminalUnknownOscSequence>(),
        std::mem::align_of::<GhosttyTerminalUnknownOscSequence>(),
        &[
            (
                "truncated",
                std::mem::offset_of!(GhosttyTerminalUnknownOscSequence, truncated),
                std::mem::size_of::<bool>(),
            ),
            (
                "content",
                std::mem::offset_of!(GhosttyTerminalUnknownOscSequence, content),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "content.ptr",
                std::mem::offset_of!(GhosttyTerminalUnknownOscSequence, content.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "content.len",
                std::mem::offset_of!(GhosttyTerminalUnknownOscSequence, content.len),
                std::mem::size_of::<u64>(),
            ),
            (
                "terminator",
                std::mem::offset_of!(GhosttyTerminalUnknownOscSequence, terminator),
                std::mem::size_of::<GhosttyOscTerminator>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalUnknownSequence",
        std::mem::size_of::<GhosttyTerminalUnknownSequence>(),
        std::mem::align_of::<GhosttyTerminalUnknownSequence>(),
        &[
            (
                "tag",
                std::mem::offset_of!(GhosttyTerminalUnknownSequence, tag),
                std::mem::size_of::<GhosttyTerminalUnknownSequenceTag>(),
            ),
            (
                "value",
                std::mem::offset_of!(GhosttyTerminalUnknownSequence, value),
                std::mem::size_of::<GhosttyTerminalUnknownSequenceValue>(),
            ),
            (
                "value.apc",
                std::mem::offset_of!(GhosttyTerminalUnknownSequence, value.apc),
                std::mem::size_of::<GhosttyTerminalUnknownStringSequence>(),
            ),
            (
                "value.osc",
                std::mem::offset_of!(GhosttyTerminalUnknownSequence, value.osc),
                std::mem::size_of::<GhosttyTerminalUnknownOscSequence>(),
            ),
            (
                "value._padding",
                std::mem::offset_of!(GhosttyTerminalUnknownSequence, value._padding),
                std::mem::size_of::<[u64; 16]>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalUnknownSequenceValue",
        std::mem::size_of::<GhosttyTerminalUnknownSequenceValue>(),
        std::mem::align_of::<GhosttyTerminalUnknownSequenceValue>(),
        &[
            (
                "apc",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, apc),
                std::mem::size_of::<GhosttyTerminalUnknownStringSequence>(),
            ),
            (
                "apc.truncated",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, apc.truncated),
                std::mem::size_of::<bool>(),
            ),
            (
                "apc.content",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, apc.content),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "osc",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, osc),
                std::mem::size_of::<GhosttyTerminalUnknownOscSequence>(),
            ),
            (
                "osc.truncated",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, osc.truncated),
                std::mem::size_of::<bool>(),
            ),
            (
                "osc.content",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, osc.content),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "osc.terminator",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, osc.terminator),
                std::mem::size_of::<GhosttyOscTerminator>(),
            ),
            (
                "_padding",
                std::mem::offset_of!(GhosttyTerminalUnknownSequenceValue, _padding),
                std::mem::size_of::<[u64; 16]>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalUnknownStringSequence",
        std::mem::size_of::<GhosttyTerminalUnknownStringSequence>(),
        std::mem::align_of::<GhosttyTerminalUnknownStringSequence>(),
        &[
            (
                "truncated",
                std::mem::offset_of!(GhosttyTerminalUnknownStringSequence, truncated),
                std::mem::size_of::<bool>(),
            ),
            (
                "content",
                std::mem::offset_of!(GhosttyTerminalUnknownStringSequence, content),
                std::mem::size_of::<GhosttyString>(),
            ),
            (
                "content.ptr",
                std::mem::offset_of!(GhosttyTerminalUnknownStringSequence, content.ptr),
                std::mem::size_of::<*const u8>(),
            ),
            (
                "content.len",
                std::mem::offset_of!(GhosttyTerminalUnknownStringSequence, content.len),
                std::mem::size_of::<u64>(),
            ),
        ],
    ),
    (
        "GhosttyTerminalWriteStop",
        std::mem::size_of::<GhosttyTerminalWriteStop>(),
        std::mem::align_of::<GhosttyTerminalWriteStop>(),
        &[
            (
                "size",
                std::mem::offset_of!(GhosttyTerminalWriteStop, size),
                std::mem::size_of::<u64>(),
            ),
            (
                "consumed",
                std::mem::offset_of!(GhosttyTerminalWriteStop, consumed),
                std::mem::size_of::<u64>(),
            ),
            (
                "reached",
                std::mem::offset_of!(GhosttyTerminalWriteStop, reached),
                std::mem::size_of::<u32>(),
            ),
            (
                "kind",
                std::mem::offset_of!(GhosttyTerminalWriteStop, kind),
                std::mem::size_of::<GhosttyTerminalStringKind>(),
            ),
            (
                "introducer",
                std::mem::offset_of!(GhosttyTerminalWriteStop, introducer),
                std::mem::size_of::<GhosttyTerminalStringIntroducer>(),
            ),
            (
                "end",
                std::mem::offset_of!(GhosttyTerminalWriteStop, end),
                std::mem::size_of::<GhosttyTerminalStringEnd>(),
            ),
            (
                "byte",
                std::mem::offset_of!(GhosttyTerminalWriteStop, byte),
                std::mem::size_of::<u8>(),
            ),
        ],
    ),
    (
        "GhosttyTrackedGridRef",
        std::mem::size_of::<*mut c_void>(),
        std::mem::align_of::<*mut c_void>(),
        &[],
    ),
    (
        "GhosttyWriter",
        std::mem::size_of::<GhosttyWriter>(),
        std::mem::align_of::<GhosttyWriter>(),
        &[
            (
                "write",
                std::mem::offset_of!(GhosttyWriter, write),
                std::mem::size_of::<Option<GhosttyWriterFn>>(),
            ),
            (
                "userdata",
                std::mem::offset_of!(GhosttyWriter, userdata),
                std::mem::size_of::<*mut c_void>(),
            ),
        ],
    ),
];

pub struct FieldCheck {
    pub path: &'static str,
    pub offset: usize,
    pub size: usize,
}

pub struct LayoutEntry {
    pub manifest_name: &'static str,
    pub size: usize,
    pub align: usize,
    pub fields: Vec<FieldCheck>,
}

pub fn layout_entries() -> Vec<LayoutEntry> {
    LAYOUT_CHECKS
        .iter()
        .map(|(name, size, align, fields)| LayoutEntry {
            manifest_name: name,
            size: *size,
            align: *align,
            fields: fields
                .iter()
                .map(|(path, offset, size)| FieldCheck {
                    path,
                    offset: *offset,
                    size: *size,
                })
                .collect(),
        })
        .collect()
}

/// Maps exact manifest enum constant names (`prefix + value key`, e.g.
/// `GHOSTTY_TERMINAL_OPT_SIZE`) to the corresponding Rust constant's value.
/// Covers 100% of the enum constants exported by `ghostty_type_json()`.
pub fn constant_checks() -> Vec<(&'static str, i64)> {
    vec![
        (
            "GHOSTTY_BUILD_INFO_FEATURE_COLOR",
            BUILD_INFO_FEATURE_COLOR as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_FORMATTER",
            BUILD_INFO_FEATURE_FORMATTER as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_GLYPH_PROTOCOL",
            BUILD_INFO_FEATURE_GLYPH_PROTOCOL as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_GRID_INTROSPECTION",
            BUILD_INFO_FEATURE_GRID_INTROSPECTION as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_INPUT_ENCODE",
            BUILD_INFO_FEATURE_INPUT_ENCODE as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_RENDER_STATE",
            BUILD_INFO_FEATURE_RENDER_STATE as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_SEARCH",
            BUILD_INFO_FEATURE_SEARCH as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_SELECTION",
            BUILD_INFO_FEATURE_SELECTION as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_FEATURE_SNAPSHOT",
            BUILD_INFO_FEATURE_SNAPSHOT as i64,
        ),
        ("GHOSTTY_BUILD_INFO_INVALID", BUILD_INFO_INVALID as i64),
        (
            "GHOSTTY_BUILD_INFO_KITTY_GRAPHICS",
            BUILD_INFO_KITTY_GRAPHICS as i64,
        ),
        ("GHOSTTY_BUILD_INFO_MAX_VALUE", BUILD_INFO_MAX_VALUE as i64),
        ("GHOSTTY_BUILD_INFO_OPTIMIZE", BUILD_INFO_OPTIMIZE as i64),
        ("GHOSTTY_BUILD_INFO_SIMD", BUILD_INFO_SIMD as i64),
        (
            "GHOSTTY_BUILD_INFO_TMUX_CONTROL_MODE",
            BUILD_INFO_TMUX_CONTROL_MODE as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_VERSION_BUILD",
            BUILD_INFO_VERSION_BUILD as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_VERSION_MAJOR",
            BUILD_INFO_VERSION_MAJOR as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_VERSION_MINOR",
            BUILD_INFO_VERSION_MINOR as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_VERSION_PATCH",
            BUILD_INFO_VERSION_PATCH as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_VERSION_PRE",
            BUILD_INFO_VERSION_PRE as i64,
        ),
        (
            "GHOSTTY_BUILD_INFO_VERSION_STRING",
            BUILD_INFO_VERSION_STRING as i64,
        ),
        (
            "GHOSTTY_CELL_CONTENT_BG_COLOR_PALETTE",
            CELL_CONTENT_BG_COLOR_PALETTE as i64,
        ),
        (
            "GHOSTTY_CELL_CONTENT_BG_COLOR_RGB",
            CELL_CONTENT_BG_COLOR_RGB as i64,
        ),
        (
            "GHOSTTY_CELL_CONTENT_CODEPOINT",
            CELL_CONTENT_CODEPOINT as i64,
        ),
        (
            "GHOSTTY_CELL_CONTENT_CODEPOINT_GRAPHEME",
            CELL_CONTENT_CODEPOINT_GRAPHEME as i64,
        ),
        (
            "GHOSTTY_CELL_CONTENT_TAG_MAX_VALUE",
            CELL_CONTENT_TAG_MAX_VALUE as i64,
        ),
        ("GHOSTTY_CELL_DATA_CODEPOINT", CD_CODEPOINT as i64),
        ("GHOSTTY_CELL_DATA_COLOR_PALETTE", CD_COLOR_PALETTE as i64),
        ("GHOSTTY_CELL_DATA_COLOR_RGB", CD_COLOR_RGB as i64),
        ("GHOSTTY_CELL_DATA_CONTENT_TAG", CD_CONTENT_TAG as i64),
        ("GHOSTTY_CELL_DATA_HAS_HYPERLINK", CD_HAS_HYPERLINK as i64),
        ("GHOSTTY_CELL_DATA_HAS_STYLING", CD_HAS_STYLING as i64),
        ("GHOSTTY_CELL_DATA_HAS_TEXT", CD_HAS_TEXT as i64),
        ("GHOSTTY_CELL_DATA_INVALID", CD_INVALID as i64),
        ("GHOSTTY_CELL_DATA_MAX_VALUE", CD_MAX_VALUE as i64),
        ("GHOSTTY_CELL_DATA_PROTECTED", CD_PROTECTED as i64),
        (
            "GHOSTTY_CELL_DATA_SEMANTIC_CONTENT",
            CD_SEMANTIC_CONTENT as i64,
        ),
        ("GHOSTTY_CELL_DATA_STYLE_ID", CD_STYLE_ID as i64),
        ("GHOSTTY_CELL_DATA_WIDE", CD_WIDE as i64),
        ("GHOSTTY_CELL_SEMANTIC_INPUT", CELL_SEMANTIC_INPUT as i64),
        (
            "GHOSTTY_CELL_SEMANTIC_MAX_VALUE",
            CELL_SEMANTIC_MAX_VALUE as i64,
        ),
        ("GHOSTTY_CELL_SEMANTIC_OUTPUT", CELL_SEMANTIC_OUTPUT as i64),
        ("GHOSTTY_CELL_SEMANTIC_PROMPT", CELL_SEMANTIC_PROMPT as i64),
        ("GHOSTTY_CELL_WIDE_MAX_VALUE", WIDE_MAX_VALUE as i64),
        ("GHOSTTY_CELL_WIDE_NARROW", WIDE_NARROW as i64),
        ("GHOSTTY_CELL_WIDE_SPACER_HEAD", WIDE_SPACER_HEAD as i64),
        ("GHOSTTY_CELL_WIDE_SPACER_TAIL", WIDE_SPACER_TAIL as i64),
        ("GHOSTTY_CELL_WIDE_WIDE", WIDE_WIDE as i64),
        (
            "GHOSTTY_CLIPBOARD_LOCATION_MAX_VALUE",
            CLIPBOARD_LOCATION_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_LOCATION_PRIMARY",
            CLIPBOARD_LOCATION_PRIMARY as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_LOCATION_SELECTION",
            CLIPBOARD_LOCATION_SELECTION as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_LOCATION_STANDARD",
            CLIPBOARD_LOCATION_STANDARD as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_READ_RESULT_BUSY",
            CLIPBOARD_READ_BUSY as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_READ_RESULT_DENIED",
            CLIPBOARD_READ_DENIED as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_READ_RESULT_IO_ERROR",
            CLIPBOARD_READ_IO_ERROR as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_READ_RESULT_MAX_VALUE",
            CLIPBOARD_READ_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS",
            CLIPBOARD_READ_SUCCESS as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_READ_RESULT_UNSUPPORTED",
            CLIPBOARD_READ_UNSUPPORTED as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_WRITE_RESULT_BUSY",
            CLIPBOARD_WRITE_BUSY as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_WRITE_RESULT_DENIED",
            CLIPBOARD_WRITE_DENIED as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_WRITE_RESULT_INVALID_DATA",
            CLIPBOARD_WRITE_INVALID_DATA as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_WRITE_RESULT_IO_ERROR",
            CLIPBOARD_WRITE_IO_ERROR as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_WRITE_RESULT_MAX_VALUE",
            CLIPBOARD_WRITE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS",
            CLIPBOARD_WRITE_SUCCESS as i64,
        ),
        (
            "GHOSTTY_CLIPBOARD_WRITE_RESULT_UNSUPPORTED",
            CLIPBOARD_WRITE_UNSUPPORTED as i64,
        ),
        ("GHOSTTY_COLOR_SCHEME_DARK", COLOR_SCHEME_DARK as i64),
        ("GHOSTTY_COLOR_SCHEME_LIGHT", COLOR_SCHEME_LIGHT as i64),
        (
            "GHOSTTY_COLOR_SCHEME_MAX_VALUE",
            COLOR_SCHEME_MAX_VALUE as i64,
        ),
        ("GHOSTTY_CURSOR_STYLE_BAR", CURSOR_BAR as i64),
        ("GHOSTTY_CURSOR_STYLE_BLOCK", CURSOR_BLOCK as i64),
        (
            "GHOSTTY_CURSOR_STYLE_BLOCK_HOLLOW",
            CURSOR_BLOCK_HOLLOW as i64,
        ),
        ("GHOSTTY_CURSOR_STYLE_MAX_VALUE", CURSOR_MAX_VALUE as i64),
        ("GHOSTTY_CURSOR_STYLE_UNDERLINE", CURSOR_UNDERLINE as i64),
        ("GHOSTTY_FOCUS_GAINED", FOCUS_GAINED as i64),
        ("GHOSTTY_FOCUS_LOST", FOCUS_LOST as i64),
        ("GHOSTTY_FOCUS_MAX_VALUE", FOCUS_MAX_VALUE as i64),
        ("GHOSTTY_FORMATTER_FORMAT_HTML", FORMAT_HTML as i64),
        (
            "GHOSTTY_FORMATTER_FORMAT_MAX_VALUE",
            FORMAT_MAX_VALUE as i64,
        ),
        ("GHOSTTY_FORMATTER_FORMAT_PLAIN", FORMAT_PLAIN as i64),
        ("GHOSTTY_FORMATTER_FORMAT_VT", FORMAT_VT as i64),
        ("GHOSTTY_FORMATTER_OPT_EMIT", FMT_OPT_EMIT as i64),
        ("GHOSTTY_FORMATTER_OPT_EXTRAS", FMT_OPT_EXTRAS as i64),
        ("GHOSTTY_FORMATTER_OPT_INVALID", FMT_OPT_INVALID as i64),
        ("GHOSTTY_FORMATTER_OPT_MAX_VALUE", FMT_OPT_MAX_VALUE as i64),
        ("GHOSTTY_FORMATTER_OPT_SELECTION", FMT_OPT_SELECTION as i64),
        ("GHOSTTY_FORMATTER_OPT_TRIM", FMT_OPT_TRIM as i64),
        ("GHOSTTY_FORMATTER_OPT_UNWRAP", FMT_OPT_UNWRAP as i64),
        (
            "GHOSTTY_IMAGE_LAYER_ABOVE_TEXT",
            IMAGE_LAYER_ABOVE_TEXT as i64,
        ),
        (
            "GHOSTTY_IMAGE_LAYER_BELOW_BACKGROUND",
            IMAGE_LAYER_BELOW_BACKGROUND as i64,
        ),
        (
            "GHOSTTY_IMAGE_LAYER_BELOW_TEXT",
            IMAGE_LAYER_BELOW_TEXT as i64,
        ),
        (
            "GHOSTTY_IMAGE_LAYER_MAX_VALUE",
            IMAGE_LAYER_MAX_VALUE as i64,
        ),
        ("GHOSTTY_IMAGE_PROTOCOL_KITTY", IMAGE_PROTOCOL_KITTY as i64),
        (
            "GHOSTTY_IMAGE_PROTOCOL_MAX_VALUE",
            IMAGE_PROTOCOL_MAX_VALUE as i64,
        ),
        ("GHOSTTY_INVALID_VALUE", INVALID_VALUE as i64),
        ("GHOSTTY_IO_ERROR", IO_ERROR as i64),
        ("GHOSTTY_KEY_A", KEY_A as i64),
        ("GHOSTTY_KEY_ACTION_MAX_VALUE", KEY_ACTION_MAX_VALUE as i64),
        ("GHOSTTY_KEY_ACTION_PRESS", KEY_ACTION_PRESS as i64),
        ("GHOSTTY_KEY_ACTION_RELEASE", KEY_ACTION_RELEASE as i64),
        ("GHOSTTY_KEY_ACTION_REPEAT", KEY_ACTION_REPEAT as i64),
        ("GHOSTTY_KEY_ALT_LEFT", KEY_ALT_LEFT as i64),
        ("GHOSTTY_KEY_ALT_RIGHT", KEY_ALT_RIGHT as i64),
        ("GHOSTTY_KEY_ARROW_DOWN", KEY_ARROW_DOWN as i64),
        ("GHOSTTY_KEY_ARROW_LEFT", KEY_ARROW_LEFT as i64),
        ("GHOSTTY_KEY_ARROW_RIGHT", KEY_ARROW_RIGHT as i64),
        ("GHOSTTY_KEY_ARROW_UP", KEY_ARROW_UP as i64),
        (
            "GHOSTTY_KEY_AUDIO_VOLUME_DOWN",
            KEY_AUDIO_VOLUME_DOWN as i64,
        ),
        (
            "GHOSTTY_KEY_AUDIO_VOLUME_MUTE",
            KEY_AUDIO_VOLUME_MUTE as i64,
        ),
        ("GHOSTTY_KEY_AUDIO_VOLUME_UP", KEY_AUDIO_VOLUME_UP as i64),
        ("GHOSTTY_KEY_B", KEY_B as i64),
        ("GHOSTTY_KEY_BACKQUOTE", KEY_BACKQUOTE as i64),
        ("GHOSTTY_KEY_BACKSLASH", KEY_BACKSLASH as i64),
        ("GHOSTTY_KEY_BACKSPACE", KEY_BACKSPACE as i64),
        ("GHOSTTY_KEY_BRACKET_LEFT", KEY_BRACKET_LEFT as i64),
        ("GHOSTTY_KEY_BRACKET_RIGHT", KEY_BRACKET_RIGHT as i64),
        ("GHOSTTY_KEY_BROWSER_BACK", KEY_BROWSER_BACK as i64),
        (
            "GHOSTTY_KEY_BROWSER_FAVORITES",
            KEY_BROWSER_FAVORITES as i64,
        ),
        ("GHOSTTY_KEY_BROWSER_FORWARD", KEY_BROWSER_FORWARD as i64),
        ("GHOSTTY_KEY_BROWSER_HOME", KEY_BROWSER_HOME as i64),
        ("GHOSTTY_KEY_BROWSER_REFRESH", KEY_BROWSER_REFRESH as i64),
        ("GHOSTTY_KEY_BROWSER_SEARCH", KEY_BROWSER_SEARCH as i64),
        ("GHOSTTY_KEY_BROWSER_STOP", KEY_BROWSER_STOP as i64),
        ("GHOSTTY_KEY_C", KEY_C as i64),
        ("GHOSTTY_KEY_CAPS_LOCK", KEY_CAPS_LOCK as i64),
        ("GHOSTTY_KEY_COMMA", KEY_COMMA as i64),
        ("GHOSTTY_KEY_CONTEXT_MENU", KEY_CONTEXT_MENU as i64),
        ("GHOSTTY_KEY_CONTROL_LEFT", KEY_CONTROL_LEFT as i64),
        ("GHOSTTY_KEY_CONTROL_RIGHT", KEY_CONTROL_RIGHT as i64),
        ("GHOSTTY_KEY_CONVERT", KEY_CONVERT as i64),
        ("GHOSTTY_KEY_COPY", KEY_COPY as i64),
        ("GHOSTTY_KEY_CUT", KEY_CUT as i64),
        ("GHOSTTY_KEY_D", KEY_D as i64),
        ("GHOSTTY_KEY_DELETE", KEY_DELETE as i64),
        ("GHOSTTY_KEY_DIGIT_0", KEY_DIGIT_0 as i64),
        ("GHOSTTY_KEY_DIGIT_1", KEY_DIGIT_1 as i64),
        ("GHOSTTY_KEY_DIGIT_2", KEY_DIGIT_2 as i64),
        ("GHOSTTY_KEY_DIGIT_3", KEY_DIGIT_3 as i64),
        ("GHOSTTY_KEY_DIGIT_4", KEY_DIGIT_4 as i64),
        ("GHOSTTY_KEY_DIGIT_5", KEY_DIGIT_5 as i64),
        ("GHOSTTY_KEY_DIGIT_6", KEY_DIGIT_6 as i64),
        ("GHOSTTY_KEY_DIGIT_7", KEY_DIGIT_7 as i64),
        ("GHOSTTY_KEY_DIGIT_8", KEY_DIGIT_8 as i64),
        ("GHOSTTY_KEY_DIGIT_9", KEY_DIGIT_9 as i64),
        ("GHOSTTY_KEY_E", KEY_E as i64),
        ("GHOSTTY_KEY_EJECT", KEY_EJECT as i64),
        (
            "GHOSTTY_KEY_ENCODER_OPT_ALT_ESC_PREFIX",
            KEY_ENCODER_OPT_ALT_ESC_PREFIX as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_BACKARROW_KEY_MODE",
            KEY_ENCODER_OPT_BACKARROW_KEY_MODE as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_CURSOR_KEY_APPLICATION",
            KEY_ENCODER_OPT_CURSOR_KEY_APPLICATION as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_IGNORE_KEYPAD_WITH_NUMLOCK",
            KEY_ENCODER_OPT_IGNORE_KEYPAD_WITH_NUMLOCK as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_INVALID",
            KEY_ENCODER_OPT_INVALID as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_KEYPAD_KEY_APPLICATION",
            KEY_ENCODER_OPT_KEYPAD_KEY_APPLICATION as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_KITTY_FLAGS",
            KEY_ENCODER_OPT_KITTY_FLAGS as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT",
            KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_MAX_VALUE",
            KEY_ENCODER_OPT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_KEY_ENCODER_OPT_MODIFY_OTHER_KEYS_STATE_2",
            KEY_ENCODER_OPT_MODIFY_OTHER_KEYS_STATE_2 as i64,
        ),
        ("GHOSTTY_KEY_END", KEY_END as i64),
        ("GHOSTTY_KEY_ENTER", KEY_ENTER as i64),
        ("GHOSTTY_KEY_EQUAL", KEY_EQUAL as i64),
        ("GHOSTTY_KEY_ESCAPE", KEY_ESCAPE as i64),
        ("GHOSTTY_KEY_F", KEY_F as i64),
        ("GHOSTTY_KEY_F1", KEY_F1 as i64),
        ("GHOSTTY_KEY_F10", KEY_F10 as i64),
        ("GHOSTTY_KEY_F11", KEY_F11 as i64),
        ("GHOSTTY_KEY_F12", KEY_F12 as i64),
        ("GHOSTTY_KEY_F13", KEY_F13 as i64),
        ("GHOSTTY_KEY_F14", KEY_F14 as i64),
        ("GHOSTTY_KEY_F15", KEY_F15 as i64),
        ("GHOSTTY_KEY_F16", KEY_F16 as i64),
        ("GHOSTTY_KEY_F17", KEY_F17 as i64),
        ("GHOSTTY_KEY_F18", KEY_F18 as i64),
        ("GHOSTTY_KEY_F19", KEY_F19 as i64),
        ("GHOSTTY_KEY_F2", KEY_F2 as i64),
        ("GHOSTTY_KEY_F20", KEY_F20 as i64),
        ("GHOSTTY_KEY_F21", KEY_F21 as i64),
        ("GHOSTTY_KEY_F22", KEY_F22 as i64),
        ("GHOSTTY_KEY_F23", KEY_F23 as i64),
        ("GHOSTTY_KEY_F24", KEY_F24 as i64),
        ("GHOSTTY_KEY_F25", KEY_F25 as i64),
        ("GHOSTTY_KEY_F3", KEY_F3 as i64),
        ("GHOSTTY_KEY_F4", KEY_F4 as i64),
        ("GHOSTTY_KEY_F5", KEY_F5 as i64),
        ("GHOSTTY_KEY_F6", KEY_F6 as i64),
        ("GHOSTTY_KEY_F7", KEY_F7 as i64),
        ("GHOSTTY_KEY_F8", KEY_F8 as i64),
        ("GHOSTTY_KEY_F9", KEY_F9 as i64),
        ("GHOSTTY_KEY_FN", KEY_FN as i64),
        ("GHOSTTY_KEY_FN_LOCK", KEY_FN_LOCK as i64),
        ("GHOSTTY_KEY_G", KEY_G as i64),
        ("GHOSTTY_KEY_H", KEY_H as i64),
        ("GHOSTTY_KEY_HELP", KEY_HELP as i64),
        ("GHOSTTY_KEY_HOME", KEY_HOME as i64),
        ("GHOSTTY_KEY_I", KEY_I as i64),
        ("GHOSTTY_KEY_INSERT", KEY_INSERT as i64),
        ("GHOSTTY_KEY_INTL_BACKSLASH", KEY_INTL_BACKSLASH as i64),
        ("GHOSTTY_KEY_INTL_RO", KEY_INTL_RO as i64),
        ("GHOSTTY_KEY_INTL_YEN", KEY_INTL_YEN as i64),
        ("GHOSTTY_KEY_J", KEY_J as i64),
        ("GHOSTTY_KEY_K", KEY_K as i64),
        ("GHOSTTY_KEY_KANA_MODE", KEY_KANA_MODE as i64),
        ("GHOSTTY_KEY_L", KEY_L as i64),
        ("GHOSTTY_KEY_LAUNCH_APP_1", KEY_LAUNCH_APP_1 as i64),
        ("GHOSTTY_KEY_LAUNCH_APP_2", KEY_LAUNCH_APP_2 as i64),
        ("GHOSTTY_KEY_LAUNCH_MAIL", KEY_LAUNCH_MAIL as i64),
        ("GHOSTTY_KEY_M", KEY_M as i64),
        ("GHOSTTY_KEY_MAX_VALUE", KEY_MAX_VALUE as i64),
        ("GHOSTTY_KEY_MEDIA_PLAY_PAUSE", KEY_MEDIA_PLAY_PAUSE as i64),
        ("GHOSTTY_KEY_MEDIA_SELECT", KEY_MEDIA_SELECT as i64),
        ("GHOSTTY_KEY_MEDIA_STOP", KEY_MEDIA_STOP as i64),
        ("GHOSTTY_KEY_MEDIA_TRACK_NEXT", KEY_MEDIA_TRACK_NEXT as i64),
        (
            "GHOSTTY_KEY_MEDIA_TRACK_PREVIOUS",
            KEY_MEDIA_TRACK_PREVIOUS as i64,
        ),
        ("GHOSTTY_KEY_META_LEFT", KEY_META_LEFT as i64),
        ("GHOSTTY_KEY_META_RIGHT", KEY_META_RIGHT as i64),
        ("GHOSTTY_KEY_MINUS", KEY_MINUS as i64),
        ("GHOSTTY_KEY_N", KEY_N as i64),
        ("GHOSTTY_KEY_NON_CONVERT", KEY_NON_CONVERT as i64),
        ("GHOSTTY_KEY_NUMPAD_0", KEY_NUMPAD_0 as i64),
        ("GHOSTTY_KEY_NUMPAD_1", KEY_NUMPAD_1 as i64),
        ("GHOSTTY_KEY_NUMPAD_2", KEY_NUMPAD_2 as i64),
        ("GHOSTTY_KEY_NUMPAD_3", KEY_NUMPAD_3 as i64),
        ("GHOSTTY_KEY_NUMPAD_4", KEY_NUMPAD_4 as i64),
        ("GHOSTTY_KEY_NUMPAD_5", KEY_NUMPAD_5 as i64),
        ("GHOSTTY_KEY_NUMPAD_6", KEY_NUMPAD_6 as i64),
        ("GHOSTTY_KEY_NUMPAD_7", KEY_NUMPAD_7 as i64),
        ("GHOSTTY_KEY_NUMPAD_8", KEY_NUMPAD_8 as i64),
        ("GHOSTTY_KEY_NUMPAD_9", KEY_NUMPAD_9 as i64),
        ("GHOSTTY_KEY_NUMPAD_ADD", KEY_NUMPAD_ADD as i64),
        ("GHOSTTY_KEY_NUMPAD_BACKSPACE", KEY_NUMPAD_BACKSPACE as i64),
        ("GHOSTTY_KEY_NUMPAD_BEGIN", KEY_NUMPAD_BEGIN as i64),
        ("GHOSTTY_KEY_NUMPAD_CLEAR", KEY_NUMPAD_CLEAR as i64),
        (
            "GHOSTTY_KEY_NUMPAD_CLEAR_ENTRY",
            KEY_NUMPAD_CLEAR_ENTRY as i64,
        ),
        ("GHOSTTY_KEY_NUMPAD_COMMA", KEY_NUMPAD_COMMA as i64),
        ("GHOSTTY_KEY_NUMPAD_DECIMAL", KEY_NUMPAD_DECIMAL as i64),
        ("GHOSTTY_KEY_NUMPAD_DELETE", KEY_NUMPAD_DELETE as i64),
        ("GHOSTTY_KEY_NUMPAD_DIVIDE", KEY_NUMPAD_DIVIDE as i64),
        ("GHOSTTY_KEY_NUMPAD_DOWN", KEY_NUMPAD_DOWN as i64),
        ("GHOSTTY_KEY_NUMPAD_END", KEY_NUMPAD_END as i64),
        ("GHOSTTY_KEY_NUMPAD_ENTER", KEY_NUMPAD_ENTER as i64),
        ("GHOSTTY_KEY_NUMPAD_EQUAL", KEY_NUMPAD_EQUAL as i64),
        ("GHOSTTY_KEY_NUMPAD_HOME", KEY_NUMPAD_HOME as i64),
        ("GHOSTTY_KEY_NUMPAD_INSERT", KEY_NUMPAD_INSERT as i64),
        ("GHOSTTY_KEY_NUMPAD_LEFT", KEY_NUMPAD_LEFT as i64),
        (
            "GHOSTTY_KEY_NUMPAD_MEMORY_ADD",
            KEY_NUMPAD_MEMORY_ADD as i64,
        ),
        (
            "GHOSTTY_KEY_NUMPAD_MEMORY_CLEAR",
            KEY_NUMPAD_MEMORY_CLEAR as i64,
        ),
        (
            "GHOSTTY_KEY_NUMPAD_MEMORY_RECALL",
            KEY_NUMPAD_MEMORY_RECALL as i64,
        ),
        (
            "GHOSTTY_KEY_NUMPAD_MEMORY_STORE",
            KEY_NUMPAD_MEMORY_STORE as i64,
        ),
        (
            "GHOSTTY_KEY_NUMPAD_MEMORY_SUBTRACT",
            KEY_NUMPAD_MEMORY_SUBTRACT as i64,
        ),
        ("GHOSTTY_KEY_NUMPAD_MULTIPLY", KEY_NUMPAD_MULTIPLY as i64),
        ("GHOSTTY_KEY_NUMPAD_PAGE_DOWN", KEY_NUMPAD_PAGE_DOWN as i64),
        ("GHOSTTY_KEY_NUMPAD_PAGE_UP", KEY_NUMPAD_PAGE_UP as i64),
        (
            "GHOSTTY_KEY_NUMPAD_PAREN_LEFT",
            KEY_NUMPAD_PAREN_LEFT as i64,
        ),
        (
            "GHOSTTY_KEY_NUMPAD_PAREN_RIGHT",
            KEY_NUMPAD_PAREN_RIGHT as i64,
        ),
        ("GHOSTTY_KEY_NUMPAD_RIGHT", KEY_NUMPAD_RIGHT as i64),
        ("GHOSTTY_KEY_NUMPAD_SEPARATOR", KEY_NUMPAD_SEPARATOR as i64),
        ("GHOSTTY_KEY_NUMPAD_SUBTRACT", KEY_NUMPAD_SUBTRACT as i64),
        ("GHOSTTY_KEY_NUMPAD_UP", KEY_NUMPAD_UP as i64),
        ("GHOSTTY_KEY_NUM_LOCK", KEY_NUM_LOCK as i64),
        ("GHOSTTY_KEY_O", KEY_O as i64),
        ("GHOSTTY_KEY_P", KEY_P as i64),
        ("GHOSTTY_KEY_PAGE_DOWN", KEY_PAGE_DOWN as i64),
        ("GHOSTTY_KEY_PAGE_UP", KEY_PAGE_UP as i64),
        ("GHOSTTY_KEY_PASTE", KEY_PASTE as i64),
        ("GHOSTTY_KEY_PAUSE", KEY_PAUSE as i64),
        ("GHOSTTY_KEY_PERIOD", KEY_PERIOD as i64),
        ("GHOSTTY_KEY_POWER", KEY_POWER as i64),
        ("GHOSTTY_KEY_PRINT_SCREEN", KEY_PRINT_SCREEN as i64),
        ("GHOSTTY_KEY_Q", KEY_Q as i64),
        ("GHOSTTY_KEY_QUOTE", KEY_QUOTE as i64),
        ("GHOSTTY_KEY_R", KEY_R as i64),
        ("GHOSTTY_KEY_S", KEY_S as i64),
        ("GHOSTTY_KEY_SCROLL_LOCK", KEY_SCROLL_LOCK as i64),
        ("GHOSTTY_KEY_SEMICOLON", KEY_SEMICOLON as i64),
        ("GHOSTTY_KEY_SHIFT_LEFT", KEY_SHIFT_LEFT as i64),
        ("GHOSTTY_KEY_SHIFT_RIGHT", KEY_SHIFT_RIGHT as i64),
        ("GHOSTTY_KEY_SLASH", KEY_SLASH as i64),
        ("GHOSTTY_KEY_SLEEP", KEY_SLEEP as i64),
        ("GHOSTTY_KEY_SPACE", KEY_SPACE as i64),
        ("GHOSTTY_KEY_T", KEY_T as i64),
        ("GHOSTTY_KEY_TAB", KEY_TAB as i64),
        ("GHOSTTY_KEY_U", KEY_U as i64),
        ("GHOSTTY_KEY_UNIDENTIFIED", KEY_UNIDENTIFIED as i64),
        ("GHOSTTY_KEY_V", KEY_V as i64),
        ("GHOSTTY_KEY_W", KEY_W as i64),
        ("GHOSTTY_KEY_WAKE_UP", KEY_WAKE_UP as i64),
        ("GHOSTTY_KEY_X", KEY_X as i64),
        ("GHOSTTY_KEY_Y", KEY_Y as i64),
        ("GHOSTTY_KEY_Z", KEY_Z as i64),
        (
            "GHOSTTY_KITTY_GRAPHICS_DATA_GENERATION",
            KITTY_GRAPHICS_DATA_GENERATION as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_DATA_INVALID",
            KITTY_GRAPHICS_DATA_INVALID as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_DATA_MAX_VALUE",
            KITTY_GRAPHICS_DATA_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_DATA_PLACEMENT_ITERATOR",
            KITTY_GRAPHICS_DATA_PLACEMENT_ITERATOR as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_COMPRESSION",
            KITTY_IMAGE_DATA_COMPRESSION as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_EXPECTED_LEN",
            KITTY_IMAGE_DATA_EXPECTED_LEN as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_FORMAT",
            KITTY_IMAGE_DATA_FORMAT as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_GENERATION",
            KITTY_IMAGE_DATA_GENERATION as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_HEIGHT",
            KITTY_IMAGE_DATA_HEIGHT as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_ID",
            KITTY_IMAGE_DATA_ID as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_INVALID",
            KITTY_IMAGE_DATA_INVALID as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_MAX_VALUE",
            KITTY_IMAGE_DATA_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_NUMBER",
            KITTY_IMAGE_DATA_NUMBER as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_PIXELS",
            KITTY_IMAGE_DATA_PIXELS as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_WIDTH",
            KITTY_IMAGE_DATA_WIDTH as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_COLUMNS",
            KITTY_PLACEMENT_DATA_COLUMNS as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_IMAGE_ID",
            KITTY_PLACEMENT_DATA_IMAGE_ID as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_INVALID",
            KITTY_PLACEMENT_DATA_INVALID as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_IS_VIRTUAL",
            KITTY_PLACEMENT_DATA_IS_VIRTUAL as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_MAX_VALUE",
            KITTY_PLACEMENT_DATA_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_PLACEMENT_ID",
            KITTY_PLACEMENT_DATA_PLACEMENT_ID as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_ROWS",
            KITTY_PLACEMENT_DATA_ROWS as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_HEIGHT",
            KITTY_PLACEMENT_DATA_SOURCE_HEIGHT as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_WIDTH",
            KITTY_PLACEMENT_DATA_SOURCE_WIDTH as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_X",
            KITTY_PLACEMENT_DATA_SOURCE_X as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_Y",
            KITTY_PLACEMENT_DATA_SOURCE_Y as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_X_OFFSET",
            KITTY_PLACEMENT_DATA_X_OFFSET as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_Y_OFFSET",
            KITTY_PLACEMENT_DATA_Y_OFFSET as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_Z",
            KITTY_PLACEMENT_DATA_Z as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_INVALID",
            KITTY_PLACEMENT_ITERATOR_OPT_INVALID as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_LAYER",
            KITTY_PLACEMENT_ITERATOR_OPT_LAYER as i64,
        ),
        (
            "GHOSTTY_KITTY_GRAPHICS_PLACEMENT_ITERATOR_OPT_MAX_VALUE",
            KITTY_PLACEMENT_ITERATOR_OPT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_COMPRESSION_MAX_VALUE",
            KITTY_IMAGE_COMPRESSION_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_COMPRESSION_NONE",
            KITTY_IMAGE_COMPRESSION_NONE as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_COMPRESSION_ZLIB_DEFLATE",
            KITTY_IMAGE_COMPRESSION_ZLIB_DEFLATE as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_FORMAT_GRAY",
            KITTY_IMAGE_FORMAT_GRAY as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_FORMAT_GRAY_ALPHA",
            KITTY_IMAGE_FORMAT_GRAY_ALPHA as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_FORMAT_MAX_VALUE",
            KITTY_IMAGE_FORMAT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_FORMAT_PNG",
            KITTY_IMAGE_FORMAT_PNG as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_FORMAT_RGB",
            KITTY_IMAGE_FORMAT_RGB as i64,
        ),
        (
            "GHOSTTY_KITTY_IMAGE_FORMAT_RGBA",
            KITTY_IMAGE_FORMAT_RGBA as i64,
        ),
        ("GHOSTTY_LIMIT_EXCEEDED", LIMIT_EXCEEDED as i64),
        (
            "GHOSTTY_MODE_REPORT_MAX_VALUE",
            MODE_REPORT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_MODE_REPORT_NOT_RECOGNIZED",
            MODE_REPORT_NOT_RECOGNIZED as i64,
        ),
        (
            "GHOSTTY_MODE_REPORT_PERMANENTLY_RESET",
            MODE_REPORT_PERMANENTLY_RESET as i64,
        ),
        (
            "GHOSTTY_MODE_REPORT_PERMANENTLY_SET",
            MODE_REPORT_PERMANENTLY_SET as i64,
        ),
        ("GHOSTTY_MODE_REPORT_RESET", MODE_REPORT_RESET as i64),
        ("GHOSTTY_MODE_REPORT_SET", MODE_REPORT_SET as i64),
        (
            "GHOSTTY_MOUSE_ACTION_MAX_VALUE",
            MOUSE_ACTION_MAX_VALUE as i64,
        ),
        ("GHOSTTY_MOUSE_ACTION_MOTION", MOUSE_ACTION_MOTION as i64),
        ("GHOSTTY_MOUSE_ACTION_PRESS", MOUSE_ACTION_PRESS as i64),
        ("GHOSTTY_MOUSE_ACTION_RELEASE", MOUSE_ACTION_RELEASE as i64),
        ("GHOSTTY_MOUSE_BUTTON_EIGHT", MOUSE_BUTTON_EIGHT as i64),
        ("GHOSTTY_MOUSE_BUTTON_ELEVEN", MOUSE_BUTTON_ELEVEN as i64),
        ("GHOSTTY_MOUSE_BUTTON_FIVE", MOUSE_BUTTON_FIVE as i64),
        ("GHOSTTY_MOUSE_BUTTON_FOUR", MOUSE_BUTTON_FOUR as i64),
        ("GHOSTTY_MOUSE_BUTTON_LEFT", MOUSE_BUTTON_LEFT as i64),
        (
            "GHOSTTY_MOUSE_BUTTON_MAX_VALUE",
            MOUSE_BUTTON_MAX_VALUE as i64,
        ),
        ("GHOSTTY_MOUSE_BUTTON_MIDDLE", MOUSE_BUTTON_MIDDLE as i64),
        ("GHOSTTY_MOUSE_BUTTON_NINE", MOUSE_BUTTON_NINE as i64),
        ("GHOSTTY_MOUSE_BUTTON_RIGHT", MOUSE_BUTTON_RIGHT as i64),
        ("GHOSTTY_MOUSE_BUTTON_SEVEN", MOUSE_BUTTON_SEVEN as i64),
        ("GHOSTTY_MOUSE_BUTTON_SIX", MOUSE_BUTTON_SIX as i64),
        ("GHOSTTY_MOUSE_BUTTON_TEN", MOUSE_BUTTON_TEN as i64),
        ("GHOSTTY_MOUSE_BUTTON_UNKNOWN", MOUSE_BUTTON_UNKNOWN as i64),
        (
            "GHOSTTY_MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED",
            MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED as i64,
        ),
        (
            "GHOSTTY_MOUSE_ENCODER_OPT_EVENT",
            MOUSE_ENCODER_OPT_EVENT as i64,
        ),
        (
            "GHOSTTY_MOUSE_ENCODER_OPT_FORMAT",
            MOUSE_ENCODER_OPT_FORMAT as i64,
        ),
        (
            "GHOSTTY_MOUSE_ENCODER_OPT_INVALID",
            MOUSE_ENCODER_OPT_INVALID as i64,
        ),
        (
            "GHOSTTY_MOUSE_ENCODER_OPT_MAX_VALUE",
            MOUSE_ENCODER_OPT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_MOUSE_ENCODER_OPT_SIZE",
            MOUSE_ENCODER_OPT_SIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_ENCODER_OPT_TRACK_LAST_CELL",
            MOUSE_ENCODER_OPT_TRACK_LAST_CELL as i64,
        ),
        (
            "GHOSTTY_MOUSE_FORMAT_MAX_VALUE",
            MOUSE_FORMAT_MAX_VALUE as i64,
        ),
        ("GHOSTTY_MOUSE_FORMAT_SGR", MOUSE_FORMAT_SGR as i64),
        (
            "GHOSTTY_MOUSE_FORMAT_SGR_PIXELS",
            MOUSE_FORMAT_SGR_PIXELS as i64,
        ),
        ("GHOSTTY_MOUSE_FORMAT_URXVT", MOUSE_FORMAT_URXVT as i64),
        ("GHOSTTY_MOUSE_FORMAT_UTF8", MOUSE_FORMAT_UTF8 as i64),
        ("GHOSTTY_MOUSE_FORMAT_X10", MOUSE_FORMAT_X10 as i64),
        ("GHOSTTY_MOUSE_SHAPE_ALIAS", MOUSE_SHAPE_ALIAS as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_ALL_SCROLL",
            MOUSE_SHAPE_ALL_SCROLL as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_CELL", MOUSE_SHAPE_CELL as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_COL_RESIZE",
            MOUSE_SHAPE_COL_RESIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_SHAPE_CONTEXT_MENU",
            MOUSE_SHAPE_CONTEXT_MENU as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_COPY", MOUSE_SHAPE_COPY as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_CROSSHAIR",
            MOUSE_SHAPE_CROSSHAIR as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_DEFAULT", MOUSE_SHAPE_DEFAULT as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_EW_RESIZE",
            MOUSE_SHAPE_EW_RESIZE as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_E_RESIZE", MOUSE_SHAPE_E_RESIZE as i64),
        ("GHOSTTY_MOUSE_SHAPE_GRAB", MOUSE_SHAPE_GRAB as i64),
        ("GHOSTTY_MOUSE_SHAPE_GRABBING", MOUSE_SHAPE_GRABBING as i64),
        ("GHOSTTY_MOUSE_SHAPE_HELP", MOUSE_SHAPE_HELP as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_MAX_VALUE",
            MOUSE_SHAPE_MAX_VALUE as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_MOVE", MOUSE_SHAPE_MOVE as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_NESW_RESIZE",
            MOUSE_SHAPE_NESW_RESIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_SHAPE_NE_RESIZE",
            MOUSE_SHAPE_NE_RESIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED",
            MOUSE_SHAPE_NOT_ALLOWED as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_NO_DROP", MOUSE_SHAPE_NO_DROP as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_NS_RESIZE",
            MOUSE_SHAPE_NS_RESIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE",
            MOUSE_SHAPE_NWSE_RESIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_SHAPE_NW_RESIZE",
            MOUSE_SHAPE_NW_RESIZE as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_N_RESIZE", MOUSE_SHAPE_N_RESIZE as i64),
        ("GHOSTTY_MOUSE_SHAPE_POINTER", MOUSE_SHAPE_POINTER as i64),
        ("GHOSTTY_MOUSE_SHAPE_PROGRESS", MOUSE_SHAPE_PROGRESS as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_ROW_RESIZE",
            MOUSE_SHAPE_ROW_RESIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_SHAPE_SE_RESIZE",
            MOUSE_SHAPE_SE_RESIZE as i64,
        ),
        (
            "GHOSTTY_MOUSE_SHAPE_SW_RESIZE",
            MOUSE_SHAPE_SW_RESIZE as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_S_RESIZE", MOUSE_SHAPE_S_RESIZE as i64),
        ("GHOSTTY_MOUSE_SHAPE_TEXT", MOUSE_SHAPE_TEXT as i64),
        (
            "GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT",
            MOUSE_SHAPE_VERTICAL_TEXT as i64,
        ),
        ("GHOSTTY_MOUSE_SHAPE_WAIT", MOUSE_SHAPE_WAIT as i64),
        ("GHOSTTY_MOUSE_SHAPE_W_RESIZE", MOUSE_SHAPE_W_RESIZE as i64),
        ("GHOSTTY_MOUSE_SHAPE_ZOOM_IN", MOUSE_SHAPE_ZOOM_IN as i64),
        ("GHOSTTY_MOUSE_SHAPE_ZOOM_OUT", MOUSE_SHAPE_ZOOM_OUT as i64),
        ("GHOSTTY_MOUSE_TRACKING_ANY", MOUSE_TRACKING_ANY as i64),
        (
            "GHOSTTY_MOUSE_TRACKING_BUTTON",
            MOUSE_TRACKING_BUTTON as i64,
        ),
        (
            "GHOSTTY_MOUSE_TRACKING_MAX_VALUE",
            MOUSE_TRACKING_MAX_VALUE as i64,
        ),
        ("GHOSTTY_MOUSE_TRACKING_NONE", MOUSE_TRACKING_NONE as i64),
        (
            "GHOSTTY_MOUSE_TRACKING_NORMAL",
            MOUSE_TRACKING_NORMAL as i64,
        ),
        ("GHOSTTY_MOUSE_TRACKING_X10", MOUSE_TRACKING_X10 as i64),
        ("GHOSTTY_NO_VALUE", NO_VALUE as i64),
        ("GHOSTTY_OPTIMIZE_DEBUG", GHOSTTY_OPTIMIZE_DEBUG as i64),
        (
            "GHOSTTY_OPTIMIZE_MODE_MAX_VALUE",
            GHOSTTY_OPTIMIZE_MODE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_OPTIMIZE_RELEASE_FAST",
            GHOSTTY_OPTIMIZE_RELEASE_FAST as i64,
        ),
        (
            "GHOSTTY_OPTIMIZE_RELEASE_SAFE",
            GHOSTTY_OPTIMIZE_RELEASE_SAFE as i64,
        ),
        (
            "GHOSTTY_OPTIMIZE_RELEASE_SMALL",
            GHOSTTY_OPTIMIZE_RELEASE_SMALL as i64,
        ),
        ("GHOSTTY_OPTION_AS_ALT_FALSE", OPTION_AS_ALT_FALSE as i64),
        ("GHOSTTY_OPTION_AS_ALT_LEFT", OPTION_AS_ALT_LEFT as i64),
        (
            "GHOSTTY_OPTION_AS_ALT_MAX_VALUE",
            OPTION_AS_ALT_MAX_VALUE as i64,
        ),
        ("GHOSTTY_OPTION_AS_ALT_RIGHT", OPTION_AS_ALT_RIGHT as i64),
        ("GHOSTTY_OPTION_AS_ALT_TRUE", OPTION_AS_ALT_TRUE as i64),
        (
            "GHOSTTY_OSC_COMMAND_CHANGE_WINDOW_ICON",
            OSC_COMMAND_CHANGE_WINDOW_ICON as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CHANGE_WINDOW_TITLE",
            OSC_COMMAND_CHANGE_WINDOW_TITLE as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CLIPBOARD_CONTENTS",
            OSC_COMMAND_CLIPBOARD_CONTENTS as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_COLOR_OPERATION",
            OSC_COMMAND_COLOR_OPERATION as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_CHANGE_TAB_TITLE",
            OSC_COMMAND_CONEMU_CHANGE_TAB_TITLE as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_COMMENT",
            OSC_COMMAND_CONEMU_COMMENT as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_GUIMACRO",
            OSC_COMMAND_CONEMU_GUIMACRO as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_OUTPUT_ENVIRONMENT_VARIABLE",
            OSC_COMMAND_CONEMU_OUTPUT_ENVIRONMENT_VARIABLE as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_PROGRESS_REPORT",
            OSC_COMMAND_CONEMU_PROGRESS_REPORT as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_RUN_PROCESS",
            OSC_COMMAND_CONEMU_RUN_PROCESS as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_SHOW_MESSAGE_BOX",
            OSC_COMMAND_CONEMU_SHOW_MESSAGE_BOX as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_SLEEP",
            OSC_COMMAND_CONEMU_SLEEP as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_WAIT_INPUT",
            OSC_COMMAND_CONEMU_WAIT_INPUT as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_CONEMU_XTERM_EMULATION",
            OSC_COMMAND_CONEMU_XTERM_EMULATION as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_HIERARCHICAL_CONTEXT",
            OSC_COMMAND_HIERARCHICAL_CONTEXT as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_HYPERLINK_END",
            OSC_COMMAND_HYPERLINK_END as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_HYPERLINK_START",
            OSC_COMMAND_HYPERLINK_START as i64,
        ),
        ("GHOSTTY_OSC_COMMAND_INVALID", OSC_COMMAND_INVALID as i64),
        (
            "GHOSTTY_OSC_COMMAND_KITTY_CLIPBOARD_PROTOCOL",
            OSC_COMMAND_KITTY_CLIPBOARD_PROTOCOL as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_KITTY_COLOR_PROTOCOL",
            OSC_COMMAND_KITTY_COLOR_PROTOCOL as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_KITTY_DESKTOP_NOTIFICATION",
            OSC_COMMAND_KITTY_DESKTOP_NOTIFICATION as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_KITTY_DND_PROTOCOL",
            OSC_COMMAND_KITTY_DND_PROTOCOL as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_KITTY_TEXT_SIZING",
            OSC_COMMAND_KITTY_TEXT_SIZING as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_MOUSE_SHAPE",
            OSC_COMMAND_MOUSE_SHAPE as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_PROGRAM_STATUS",
            OSC_COMMAND_PROGRAM_STATUS as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_REPORT_PWD",
            OSC_COMMAND_REPORT_PWD as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_SEMANTIC_PROMPT",
            OSC_COMMAND_SEMANTIC_PROMPT as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_SHOW_DESKTOP_NOTIFICATION",
            OSC_COMMAND_SHOW_DESKTOP_NOTIFICATION as i64,
        ),
        (
            "GHOSTTY_OSC_COMMAND_TYPE_MAX_VALUE",
            OSC_COMMAND_TYPE_MAX_VALUE as i64,
        ),
        ("GHOSTTY_OSC_COMMAND_UNKNOWN", OSC_COMMAND_UNKNOWN as i64),
        (
            "GHOSTTY_OSC_DATA_CHANGE_WINDOW_TITLE_STR",
            OSC_DATA_CHANGE_WINDOW_TITLE_STR as i64,
        ),
        ("GHOSTTY_OSC_DATA_INVALID", OSC_DATA_INVALID as i64),
        ("GHOSTTY_OSC_DATA_MAX_VALUE", OSC_DATA_MAX_VALUE as i64),
        (
            "GHOSTTY_OSC_DATA_UNKNOWN_CONTENT",
            OSC_DATA_UNKNOWN_CONTENT as i64,
        ),
        (
            "GHOSTTY_OSC_DATA_UNKNOWN_TERMINATOR",
            OSC_DATA_UNKNOWN_TERMINATOR as i64,
        ),
        (
            "GHOSTTY_OSC_DATA_UNKNOWN_TRUNCATED",
            OSC_DATA_UNKNOWN_TRUNCATED as i64,
        ),
        ("GHOSTTY_OSC_OPT_INVALID", OSC_OPT_INVALID as i64),
        ("GHOSTTY_OSC_OPT_MAX_VALUE", OSC_OPT_MAX_VALUE as i64),
        (
            "GHOSTTY_OSC_OPT_UNKNOWN_MAX_BYTES",
            OSC_OPT_UNKNOWN_MAX_BYTES as i64,
        ),
        ("GHOSTTY_OSC_TERMINATOR_BEL", OSC_TERMINATOR_BEL as i64),
        (
            "GHOSTTY_OSC_TERMINATOR_MAX_VALUE",
            OSC_TERMINATOR_MAX_VALUE as i64,
        ),
        ("GHOSTTY_OSC_TERMINATOR_ST", OSC_TERMINATOR_ST as i64),
        ("GHOSTTY_OUT_OF_MEMORY", OUT_OF_MEMORY as i64),
        ("GHOSTTY_OUT_OF_SPACE", OUT_OF_SPACE as i64),
        (
            "GHOSTTY_PASTE_SOURCE_CLIPBOARD",
            PASTE_SOURCE_CLIPBOARD as i64,
        ),
        (
            "GHOSTTY_PASTE_SOURCE_MAX_VALUE",
            PASTE_SOURCE_MAX_VALUE as i64,
        ),
        ("GHOSTTY_PASTE_SOURCE_TEXT", PASTE_SOURCE_TEXT as i64),
        ("GHOSTTY_POINT_TAG_ACTIVE", POINT_ACTIVE as i64),
        ("GHOSTTY_POINT_TAG_HISTORY", POINT_HISTORY as i64),
        ("GHOSTTY_POINT_TAG_MAX_VALUE", POINT_MAX_VALUE as i64),
        ("GHOSTTY_POINT_TAG_SCREEN", POINT_SCREEN as i64),
        ("GHOSTTY_POINT_TAG_VIEWPORT", POINT_VIEWPORT as i64),
        (
            "GHOSTTY_PROGRAM_STATUS_KIND_AUTH",
            PROGRAM_STATUS_KIND_AUTH as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_KIND_MAX_VALUE",
            PROGRAM_STATUS_KIND_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_KIND_NONE",
            PROGRAM_STATUS_KIND_NONE as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_KIND_PERMISSION",
            PROGRAM_STATUS_KIND_PERMISSION as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_KIND_QUESTION",
            PROGRAM_STATUS_KIND_QUESTION as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_STATE_BLOCKED",
            PROGRAM_STATUS_BLOCKED as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_STATE_CLEAR",
            PROGRAM_STATUS_CLEAR as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_STATE_DONE",
            PROGRAM_STATUS_DONE as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_STATE_ERROR",
            PROGRAM_STATUS_ERROR as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_STATE_IDLE",
            PROGRAM_STATUS_IDLE as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_STATE_MAX_VALUE",
            PROGRAM_STATUS_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_PROGRAM_STATUS_STATE_WORKING",
            PROGRAM_STATUS_WORKING as i64,
        ),
        ("GHOSTTY_REJECTED", REJECTED as i64),
        ("GHOSTTY_RENDER_STATE_DATA_COLORS", RS_COLORS as i64),
        (
            "GHOSTTY_RENDER_STATE_DATA_COLOR_BACKGROUND",
            RS_COLOR_BACKGROUND as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_COLOR_CURSOR",
            RS_COLOR_CURSOR as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_COLOR_CURSOR_HAS_VALUE",
            RS_COLOR_CURSOR_HAS_VALUE as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_COLOR_FOREGROUND",
            RS_COLOR_FOREGROUND as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_COLOR_PALETTE",
            RS_COLOR_PALETTE as i64,
        ),
        ("GHOSTTY_RENDER_STATE_DATA_COLS", RS_COLS as i64),
        ("GHOSTTY_RENDER_STATE_DATA_CURSOR", RS_CURSOR as i64),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_BLINKING",
            RS_CURSOR_BLINKING as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_PASSWORD_INPUT",
            RS_CURSOR_PASSWORD_INPUT as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_HAS_VALUE",
            RS_CURSOR_VIEWPORT_HAS_VALUE as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_WIDE_TAIL",
            RS_CURSOR_VIEWPORT_WIDE_TAIL as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_X",
            RS_CURSOR_VIEWPORT_X as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_Y",
            RS_CURSOR_VIEWPORT_Y as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_VISIBLE",
            RS_CURSOR_VISIBLE as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_CURSOR_VISUAL_STYLE",
            RS_CURSOR_VISUAL_STYLE as i64,
        ),
        ("GHOSTTY_RENDER_STATE_DATA_DIRTY", RS_DIRTY as i64),
        (
            "GHOSTTY_RENDER_STATE_DATA_IMAGE_ITERATOR",
            RS_IMAGE_ITERATOR as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DATA_IMAGE_PLACEMENTS_GENERATION",
            RS_IMAGE_PLACEMENTS_GENERATION as i64,
        ),
        ("GHOSTTY_RENDER_STATE_DATA_INVALID", RS_INVALID as i64),
        ("GHOSTTY_RENDER_STATE_DATA_MAX_VALUE", RS_MAX_VALUE as i64),
        ("GHOSTTY_RENDER_STATE_DATA_OVERSCAN", RS_OVERSCAN as i64),
        (
            "GHOSTTY_RENDER_STATE_DATA_OVERSCAN_REQUEST",
            RS_OVERSCAN_REQUEST as i64,
        ),
        ("GHOSTTY_RENDER_STATE_DATA_ROWS", RS_ROWS as i64),
        (
            "GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR",
            RS_ROW_ITERATOR as i64,
        ),
        ("GHOSTTY_RENDER_STATE_DIRTY_FALSE", RS_DIRTY_FALSE as i64),
        ("GHOSTTY_RENDER_STATE_DIRTY_FULL", RS_DIRTY_FULL as i64),
        (
            "GHOSTTY_RENDER_STATE_DIRTY_MAX_VALUE",
            RS_DIRTY_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_DIRTY_PARTIAL",
            RS_DIRTY_PARTIAL as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_X",
            RENDER_IMAGE_CELL_OFFSET_X as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_Y",
            RENDER_IMAGE_CELL_OFFSET_Y as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_COLS",
            RENDER_IMAGE_GRID_COLS as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_ROWS",
            RENDER_IMAGE_GRID_ROWS as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_GENERATION",
            RENDER_IMAGE_IMAGE_GENERATION as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_ID",
            RENDER_IMAGE_IMAGE_ID as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_INVALID",
            RENDER_IMAGE_INVALID as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_KIND",
            RENDER_IMAGE_KITTY_KIND as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_PLACEMENT_ID",
            RENDER_IMAGE_KITTY_PLACEMENT_ID as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_LAYER",
            RENDER_IMAGE_LAYER as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_MAX_VALUE",
            RENDER_IMAGE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_HEIGHT",
            RENDER_IMAGE_PIXEL_HEIGHT as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_WIDTH",
            RENDER_IMAGE_PIXEL_WIDTH as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_PROTOCOL",
            RENDER_IMAGE_PROTOCOL as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_HEIGHT",
            RENDER_IMAGE_SOURCE_HEIGHT as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_WIDTH",
            RENDER_IMAGE_SOURCE_WIDTH as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_X",
            RENDER_IMAGE_SOURCE_X as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_Y",
            RENDER_IMAGE_SOURCE_Y as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_COL",
            RENDER_IMAGE_VIEWPORT_COL as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_ROW",
            RENDER_IMAGE_VIEWPORT_ROW as i64,
        ),
        ("GHOSTTY_RENDER_STATE_IMAGE_DATA_Z", RENDER_IMAGE_Z as i64),
        (
            "GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_FIXED",
            KITTY_PLACEMENT_KIND_FIXED as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_MAX_VALUE",
            KITTY_PLACEMENT_KIND_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_RELATIVE",
            KITTY_PLACEMENT_KIND_RELATIVE as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_VIRTUAL",
            KITTY_PLACEMENT_KIND_VIRTUAL as i64,
        ),
        ("GHOSTTY_RENDER_STATE_OPT_DIRTY", RS_OPT_DIRTY as i64),
        ("GHOSTTY_RENDER_STATE_OPT_INVALID", RS_OPT_INVALID as i64),
        (
            "GHOSTTY_RENDER_STATE_OPT_MAX_VALUE",
            RS_OPT_MAX_VALUE as i64,
        ),
        ("GHOSTTY_RENDER_STATE_OPT_OVERSCAN", RS_OPT_OVERSCAN as i64),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_BG_COLOR",
            CELL_BG_COLOR as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_FG_COLOR",
            CELL_FG_COLOR as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_BUF",
            CELL_GRAPHEMES_BUF as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_LEN",
            CELL_GRAPHEMES_LEN as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_UTF8",
            CELL_GRAPHEMES_UTF8 as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_HAS_STYLING",
            CELL_HAS_STYLING as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_INVALID",
            CELL_INVALID as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_MAX_VALUE",
            CELL_MAX_VALUE as i64,
        ),
        ("GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_RAW", CELL_RAW as i64),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_SELECTED",
            CELL_SELECTED as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_STYLE",
            CELL_STYLE as i64,
        ),
        ("GHOSTTY_RENDER_STATE_ROW_DATA_CELLS", ROW_DATA_CELLS as i64),
        (
            "GHOSTTY_RENDER_STATE_ROW_DATA_CELLS_RAW",
            ROW_DATA_CELLS_RAW as i64,
        ),
        ("GHOSTTY_RENDER_STATE_ROW_DATA_DIRTY", ROW_DATA_DIRTY as i64),
        ("GHOSTTY_RENDER_STATE_ROW_DATA_ID", ROW_DATA_ID as i64),
        (
            "GHOSTTY_RENDER_STATE_ROW_DATA_INVALID",
            ROW_DATA_INVALID as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_DATA_MAX_VALUE",
            ROW_DATA_MAX_VALUE as i64,
        ),
        ("GHOSTTY_RENDER_STATE_ROW_DATA_RAW", ROW_DATA_RAW as i64),
        (
            "GHOSTTY_RENDER_STATE_ROW_DATA_SELECTION",
            ROW_DATA_SELECTION as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_DATA_VIEWPORT_Y",
            ROW_DATA_VIEWPORT_Y as i64,
        ),
        ("GHOSTTY_RENDER_STATE_ROW_OPT_DIRTY", ROW_OPT_DIRTY as i64),
        (
            "GHOSTTY_RENDER_STATE_ROW_OPT_INVALID",
            ROW_OPT_INVALID as i64,
        ),
        (
            "GHOSTTY_RENDER_STATE_ROW_OPT_MAX_VALUE",
            ROW_OPT_MAX_VALUE as i64,
        ),
        ("GHOSTTY_RESULT_MAX_VALUE", GHOSTTY_RESULT_MAX_VALUE as i64),
        ("GHOSTTY_ROW_DATA_DIRTY", ROW_GET_DIRTY as i64),
        ("GHOSTTY_ROW_DATA_GRAPHEME", ROW_GET_GRAPHEME as i64),
        ("GHOSTTY_ROW_DATA_HYPERLINK", ROW_GET_HYPERLINK as i64),
        ("GHOSTTY_ROW_DATA_INVALID", ROW_GET_INVALID as i64),
        (
            "GHOSTTY_ROW_DATA_KITTY_VIRTUAL_PLACEHOLDER",
            ROW_GET_KITTY_VIRTUAL_PLACEHOLDER as i64,
        ),
        ("GHOSTTY_ROW_DATA_MAX_VALUE", ROW_GET_MAX_VALUE as i64),
        (
            "GHOSTTY_ROW_DATA_SEMANTIC_PROMPT",
            ROW_GET_SEMANTIC_PROMPT as i64,
        ),
        ("GHOSTTY_ROW_DATA_STYLED", ROW_GET_STYLED as i64),
        ("GHOSTTY_ROW_DATA_WRAP", ROW_GET_WRAP as i64),
        (
            "GHOSTTY_ROW_DATA_WRAP_CONTINUATION",
            ROW_GET_WRAP_CONTINUATION as i64,
        ),
        (
            "GHOSTTY_ROW_SEMANTIC_MAX_VALUE",
            GHOSTTY_ROW_SEMANTIC_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_ROW_SEMANTIC_NONE",
            GHOSTTY_ROW_SEMANTIC_NONE as i64,
        ),
        (
            "GHOSTTY_ROW_SEMANTIC_PROMPT",
            GHOSTTY_ROW_SEMANTIC_PROMPT as i64,
        ),
        (
            "GHOSTTY_ROW_SEMANTIC_PROMPT_CONTINUATION",
            GHOSTTY_ROW_SEMANTIC_PROMPT_CONTINUATION as i64,
        ),
        ("GHOSTTY_SEARCH_DATA_INVALID", SEARCH_DATA_INVALID as i64),
        ("GHOSTTY_SEARCH_DATA_MATCHES", SEARCH_DATA_MATCHES as i64),
        (
            "GHOSTTY_SEARCH_DATA_MAX_VALUE",
            SEARCH_DATA_MAX_VALUE as i64,
        ),
        ("GHOSTTY_SEARCH_DATA_NEEDLE", SEARCH_DATA_NEEDLE as i64),
        (
            "GHOSTTY_SEARCH_DATA_SELECTED_INDEX",
            SEARCH_DATA_SELECTED_INDEX as i64,
        ),
        (
            "GHOSTTY_SEARCH_DATA_SELECTED_MATCH",
            SEARCH_DATA_SELECTED_MATCH as i64,
        ),
        (
            "GHOSTTY_SEARCH_DATA_SELECT_SCROLL",
            SEARCH_DATA_SELECT_SCROLL as i64,
        ),
        ("GHOSTTY_SEARCH_DATA_STATUS", SEARCH_DATA_STATUS as i64),
        (
            "GHOSTTY_SEARCH_DATA_TOTAL_MATCHES",
            SEARCH_DATA_TOTAL_MATCHES as i64,
        ),
        (
            "GHOSTTY_SEARCH_DATA_VIEWPORT_MATCHES",
            SEARCH_DATA_VIEWPORT_MATCHES as i64,
        ),
        ("GHOSTTY_SEARCH_OPT_INVALID", SEARCH_OPT_INVALID as i64),
        ("GHOSTTY_SEARCH_OPT_MAX_VALUE", SEARCH_OPT_MAX_VALUE as i64),
        ("GHOSTTY_SEARCH_OPT_NEEDLE", SEARCH_OPT_NEEDLE as i64),
        (
            "GHOSTTY_SEARCH_OPT_SELECT_SCROLL",
            SEARCH_OPT_SELECT_SCROLL as i64,
        ),
        (
            "GHOSTTY_SEARCH_SCROLL_IF_NEEDED",
            SEARCH_SCROLL_IF_NEEDED as i64,
        ),
        (
            "GHOSTTY_SEARCH_SCROLL_MAX_VALUE",
            SEARCH_SCROLL_MAX_VALUE as i64,
        ),
        ("GHOSTTY_SEARCH_SCROLL_NONE", SEARCH_SCROLL_NONE as i64),
        (
            "GHOSTTY_SEARCH_STATUS_COMPLETE",
            SEARCH_STATUS_COMPLETE as i64,
        ),
        (
            "GHOSTTY_SEARCH_STATUS_FEED_REQUIRED",
            SEARCH_STATUS_FEED_REQUIRED as i64,
        ),
        (
            "GHOSTTY_SEARCH_STATUS_MAX_VALUE",
            SEARCH_STATUS_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SEARCH_STATUS_RUNNING",
            SEARCH_STATUS_RUNNING as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_BEGINNING_OF_LINE",
            SELECTION_ADJUST_BEGINNING_OF_LINE as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_DOWN",
            SELECTION_ADJUST_DOWN as i64,
        ),
        ("GHOSTTY_SELECTION_ADJUST_END", SELECTION_ADJUST_END as i64),
        (
            "GHOSTTY_SELECTION_ADJUST_END_OF_LINE",
            SELECTION_ADJUST_END_OF_LINE as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_HOME",
            SELECTION_ADJUST_HOME as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_LEFT",
            SELECTION_ADJUST_LEFT as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_MAX_VALUE",
            SELECTION_ADJUST_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_PAGE_DOWN",
            SELECTION_ADJUST_PAGE_DOWN as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_PAGE_UP",
            SELECTION_ADJUST_PAGE_UP as i64,
        ),
        (
            "GHOSTTY_SELECTION_ADJUST_RIGHT",
            SELECTION_ADJUST_RIGHT as i64,
        ),
        ("GHOSTTY_SELECTION_ADJUST_UP", SELECTION_ADJUST_UP as i64),
        (
            "GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_DOWN",
            GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_DOWN as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_MAX_VALUE",
            GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE",
            GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_UP",
            GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_UP as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL",
            GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE",
            GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_BEHAVIOR_MAX_VALUE",
            GHOSTTY_SELECTION_GESTURE_BEHAVIOR_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_BEHAVIOR_OUTPUT",
            GHOSTTY_SELECTION_GESTURE_BEHAVIOR_OUTPUT as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD",
            GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_DATA_ANCHOR",
            GHOSTTY_SELECTION_GESTURE_DATA_ANCHOR as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_DATA_AUTOSCROLL",
            GHOSTTY_SELECTION_GESTURE_DATA_AUTOSCROLL as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_DATA_BEHAVIOR",
            GHOSTTY_SELECTION_GESTURE_DATA_BEHAVIOR as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_DATA_CLICK_COUNT",
            GHOSTTY_SELECTION_GESTURE_DATA_CLICK_COUNT as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_DATA_DRAGGED",
            GHOSTTY_SELECTION_GESTURE_DATA_DRAGGED as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_DATA_INVALID",
            GHOSTTY_SELECTION_GESTURE_DATA_INVALID as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_DATA_MAX_VALUE",
            GHOSTTY_SELECTION_GESTURE_DATA_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_BEHAVIORS",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_BEHAVIORS as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_INVALID",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_INVALID as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_MAX_VALUE",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_DISTANCE",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_DISTANCE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_INTERVAL_NS",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_INTERVAL_NS as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_TIME_NS",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_TIME_NS as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_VIEWPORT",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_VIEWPORT as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS",
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_AUTOSCROLL_TICK",
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_AUTOSCROLL_TICK as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DEEP_PRESS",
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DEEP_PRESS as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG",
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_MAX_VALUE",
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS",
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS as i64,
        ),
        (
            "GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE",
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE as i64,
        ),
        (
            "GHOSTTY_SELECTION_ORDER_FORWARD",
            SELECTION_ORDER_FORWARD as i64,
        ),
        (
            "GHOSTTY_SELECTION_ORDER_MAX_VALUE",
            SELECTION_ORDER_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SELECTION_ORDER_MIRRORED_FORWARD",
            SELECTION_ORDER_MIRRORED_FORWARD as i64,
        ),
        (
            "GHOSTTY_SELECTION_ORDER_MIRRORED_REVERSE",
            SELECTION_ORDER_MIRRORED_REVERSE as i64,
        ),
        (
            "GHOSTTY_SELECTION_ORDER_REVERSE",
            SELECTION_ORDER_REVERSE as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_COMMAND_END",
            SEMANTIC_PROMPT_COMMAND_END as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_INPUT_START",
            SEMANTIC_PROMPT_INPUT_START as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_INVALID",
            SEMANTIC_PROMPT_INVALID as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_MAX_VALUE",
            SEMANTIC_PROMPT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_OUTPUT_START",
            SEMANTIC_PROMPT_OUTPUT_START as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_PROMPT_CONTINUATION",
            SEMANTIC_PROMPT_PROMPT_CONTINUATION as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_PROMPT_MAX_VALUE",
            SEMANTIC_PROMPT_PROMPT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_PROMPT_PRIMARY",
            SEMANTIC_PROMPT_PROMPT_PRIMARY as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_PROMPT_RIGHT",
            SEMANTIC_PROMPT_PROMPT_RIGHT as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_PROMPT_SECONDARY",
            SEMANTIC_PROMPT_PROMPT_SECONDARY as i64,
        ),
        (
            "GHOSTTY_SEMANTIC_PROMPT_PROMPT_START",
            SEMANTIC_PROMPT_PROMPT_START as i64,
        ),
        ("GHOSTTY_SGR_ATTR_BG_256", SGR_ATTR_BG_256 as i64),
        ("GHOSTTY_SGR_ATTR_BG_8", SGR_ATTR_BG_8 as i64),
        ("GHOSTTY_SGR_ATTR_BLINK", SGR_ATTR_BLINK as i64),
        ("GHOSTTY_SGR_ATTR_BOLD", SGR_ATTR_BOLD as i64),
        ("GHOSTTY_SGR_ATTR_BRIGHT_BG_8", SGR_ATTR_BRIGHT_BG_8 as i64),
        ("GHOSTTY_SGR_ATTR_BRIGHT_FG_8", SGR_ATTR_BRIGHT_FG_8 as i64),
        (
            "GHOSTTY_SGR_ATTR_DIRECT_COLOR_BG",
            SGR_ATTR_DIRECT_COLOR_BG as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_DIRECT_COLOR_FG",
            SGR_ATTR_DIRECT_COLOR_FG as i64,
        ),
        ("GHOSTTY_SGR_ATTR_FAINT", SGR_ATTR_FAINT as i64),
        ("GHOSTTY_SGR_ATTR_FG_256", SGR_ATTR_FG_256 as i64),
        ("GHOSTTY_SGR_ATTR_FG_8", SGR_ATTR_FG_8 as i64),
        ("GHOSTTY_SGR_ATTR_INVERSE", SGR_ATTR_INVERSE as i64),
        ("GHOSTTY_SGR_ATTR_INVISIBLE", SGR_ATTR_INVISIBLE as i64),
        ("GHOSTTY_SGR_ATTR_ITALIC", SGR_ATTR_ITALIC as i64),
        ("GHOSTTY_SGR_ATTR_MAX_VALUE", SGR_ATTR_MAX_VALUE as i64),
        ("GHOSTTY_SGR_ATTR_OVERLINE", SGR_ATTR_OVERLINE as i64),
        ("GHOSTTY_SGR_ATTR_RESET_BG", SGR_ATTR_RESET_BG as i64),
        ("GHOSTTY_SGR_ATTR_RESET_BLINK", SGR_ATTR_RESET_BLINK as i64),
        ("GHOSTTY_SGR_ATTR_RESET_BOLD", SGR_ATTR_RESET_BOLD as i64),
        ("GHOSTTY_SGR_ATTR_RESET_FG", SGR_ATTR_RESET_FG as i64),
        (
            "GHOSTTY_SGR_ATTR_RESET_INVERSE",
            SGR_ATTR_RESET_INVERSE as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_RESET_INVISIBLE",
            SGR_ATTR_RESET_INVISIBLE as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_RESET_ITALIC",
            SGR_ATTR_RESET_ITALIC as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_RESET_OVERLINE",
            SGR_ATTR_RESET_OVERLINE as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_RESET_STRIKETHROUGH",
            SGR_ATTR_RESET_STRIKETHROUGH as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_RESET_UNDERLINE_COLOR",
            SGR_ATTR_RESET_UNDERLINE_COLOR as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_STRIKETHROUGH",
            SGR_ATTR_STRIKETHROUGH as i64,
        ),
        ("GHOSTTY_SGR_ATTR_UNDERLINE", SGR_ATTR_UNDERLINE as i64),
        (
            "GHOSTTY_SGR_ATTR_UNDERLINE_COLOR",
            SGR_ATTR_UNDERLINE_COLOR as i64,
        ),
        (
            "GHOSTTY_SGR_ATTR_UNDERLINE_COLOR_256",
            SGR_ATTR_UNDERLINE_COLOR_256 as i64,
        ),
        ("GHOSTTY_SGR_ATTR_UNKNOWN", SGR_ATTR_UNKNOWN as i64),
        ("GHOSTTY_SGR_ATTR_UNSET", SGR_ATTR_UNSET as i64),
        ("GHOSTTY_SGR_UNDERLINE_CURLY", SGR_UNDERLINE_CURLY as i64),
        ("GHOSTTY_SGR_UNDERLINE_DASHED", SGR_UNDERLINE_DASHED as i64),
        ("GHOSTTY_SGR_UNDERLINE_DOTTED", SGR_UNDERLINE_DOTTED as i64),
        ("GHOSTTY_SGR_UNDERLINE_DOUBLE", SGR_UNDERLINE_DOUBLE as i64),
        (
            "GHOSTTY_SGR_UNDERLINE_MAX_VALUE",
            SGR_UNDERLINE_MAX_VALUE as i64,
        ),
        ("GHOSTTY_SGR_UNDERLINE_NONE", SGR_UNDERLINE_NONE as i64),
        ("GHOSTTY_SGR_UNDERLINE_SINGLE", SGR_UNDERLINE_SINGLE as i64),
        ("GHOSTTY_SIZE_REPORT_CSI_14_T", SIZE_REPORT_CSI_14_T as i64),
        ("GHOSTTY_SIZE_REPORT_CSI_16_T", SIZE_REPORT_CSI_16_T as i64),
        ("GHOSTTY_SIZE_REPORT_CSI_18_T", SIZE_REPORT_CSI_18_T as i64),
        ("GHOSTTY_SIZE_REPORT_CSI_19_T", SIZE_REPORT_CSI_19_T as i64),
        (
            "GHOSTTY_SIZE_REPORT_MODE_2048",
            SIZE_REPORT_MODE_2048 as i64,
        ),
        (
            "GHOSTTY_SIZE_REPORT_STYLE_MAX_VALUE",
            SIZE_REPORT_STYLE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_COMPRESS_HISTORY",
            SNAPSHOT_DECODER_DATA_COMPRESS_HISTORY as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_HISTORY_ROWS_ALTERNATE",
            SNAPSHOT_DECODER_DATA_HISTORY_ROWS_ALTERNATE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_HISTORY_ROWS_PRIMARY",
            SNAPSHOT_DECODER_DATA_HISTORY_ROWS_PRIMARY as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_INVALID",
            SNAPSHOT_DECODER_DATA_INVALID as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGES_ALTERNATE",
            SNAPSHOT_DECODER_DATA_KITTY_IMAGES_ALTERNATE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGES_PRIMARY",
            SNAPSHOT_DECODER_DATA_KITTY_IMAGES_PRIMARY as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_IMAGE_STORAGE_LIMIT",
            SNAPSHOT_DECODER_DATA_KITTY_IMAGE_STORAGE_LIMIT as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_ALTERNATE",
            SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_ALTERNATE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_PRIMARY",
            SNAPSHOT_DECODER_DATA_KITTY_PENDING_BYTES_PRIMARY as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_MAX_CONTINUATION_BYTES",
            SNAPSHOT_DECODER_DATA_MAX_CONTINUATION_BYTES as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_MAX_VALUE",
            SNAPSHOT_DECODER_DATA_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_BYTES",
            SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_BYTES as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_FRAME",
            SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_FRAME as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_ID",
            SNAPSHOT_DECODER_DATA_PROGRESS_IMAGE_ID as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_KIND",
            SNAPSHOT_DECODER_DATA_PROGRESS_KIND as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_REMAINING",
            SNAPSHOT_DECODER_DATA_PROGRESS_REMAINING as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_ROWS",
            SNAPSHOT_DECODER_DATA_PROGRESS_ROWS as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_PROGRESS_SCREEN",
            SNAPSHOT_DECODER_DATA_PROGRESS_SCREEN as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_RETAIN_CONTINUATION",
            SNAPSHOT_DECODER_DATA_RETAIN_CONTINUATION as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_DATA_SOURCE_OFFSET",
            SNAPSHOT_DECODER_DATA_SOURCE_OFFSET as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_OPT_COMPRESS_HISTORY",
            SNAPSHOT_DECODER_OPT_COMPRESS_HISTORY as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_OPT_INVALID",
            SNAPSHOT_DECODER_OPT_INVALID as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_OPT_KITTY_IMAGE_STORAGE_LIMIT",
            SNAPSHOT_DECODER_OPT_KITTY_IMAGE_STORAGE_LIMIT as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_OPT_MAX_CONTINUATION_BYTES",
            SNAPSHOT_DECODER_OPT_MAX_CONTINUATION_BYTES as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_OPT_MAX_VALUE",
            SNAPSHOT_DECODER_OPT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_OPT_RETAIN_CONTINUATION",
            SNAPSHOT_DECODER_OPT_RETAIN_CONTINUATION as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_IMAGE",
            SNAPSHOT_DECODER_PROGRESS_KIND_IMAGE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_MAX_VALUE",
            SNAPSHOT_DECODER_PROGRESS_KIND_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SNAPSHOT_DECODER_PROGRESS_KIND_PAGE",
            SNAPSHOT_DECODER_PROGRESS_KIND_PAGE as i64,
        ),
        ("GHOSTTY_STYLE_COLOR_NONE", STYLE_COLOR_NONE as i64),
        ("GHOSTTY_STYLE_COLOR_PALETTE", STYLE_COLOR_PALETTE as i64),
        ("GHOSTTY_STYLE_COLOR_RGB", STYLE_COLOR_RGB as i64),
        (
            "GHOSTTY_STYLE_COLOR_TAG_MAX_VALUE",
            STYLE_COLOR_TAG_MAX_VALUE as i64,
        ),
        ("GHOSTTY_SUCCESS", SUCCESS as i64),
        (
            "GHOSTTY_SYS_LOG_LEVEL_DEBUG",
            GHOSTTY_SYS_LOG_LEVEL_DEBUG as i64,
        ),
        (
            "GHOSTTY_SYS_LOG_LEVEL_ERROR",
            GHOSTTY_SYS_LOG_LEVEL_ERROR as i64,
        ),
        (
            "GHOSTTY_SYS_LOG_LEVEL_INFO",
            GHOSTTY_SYS_LOG_LEVEL_INFO as i64,
        ),
        (
            "GHOSTTY_SYS_LOG_LEVEL_MAX_VALUE",
            GHOSTTY_SYS_LOG_LEVEL_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_SYS_LOG_LEVEL_WARNING",
            GHOSTTY_SYS_LOG_LEVEL_WARNING as i64,
        ),
        ("GHOSTTY_SYS_OPT_DECODE_PNG", SYS_OPT_DECODE_PNG as i64),
        ("GHOSTTY_SYS_OPT_INVALID", SYS_OPT_INVALID as i64),
        ("GHOSTTY_SYS_OPT_LOG", SYS_OPT_LOG as i64),
        ("GHOSTTY_SYS_OPT_MAX_VALUE", SYS_OPT_MAX_VALUE as i64),
        (
            "GHOSTTY_SYS_OPT_RANDOM_SECURE",
            SYS_OPT_RANDOM_SECURE as i64,
        ),
        ("GHOSTTY_SYS_OPT_USERDATA", SYS_OPT_USERDATA as i64),
        ("GHOSTTY_TERMINAL_BOUNDARY_APC_END", BOUNDARY_APC_END as i64),
        (
            "GHOSTTY_TERMINAL_BOUNDARY_APC_START",
            BOUNDARY_APC_START as i64,
        ),
        ("GHOSTTY_TERMINAL_BOUNDARY_DCS_END", BOUNDARY_DCS_END as i64),
        (
            "GHOSTTY_TERMINAL_BOUNDARY_DCS_START",
            BOUNDARY_DCS_START as i64,
        ),
        ("GHOSTTY_TERMINAL_BOUNDARY_GROUND", BOUNDARY_GROUND as i64),
        (
            "GHOSTTY_TERMINAL_BOUNDARY_MAX_VALUE",
            BOUNDARY_MAX_VALUE as i64,
        ),
        ("GHOSTTY_TERMINAL_BOUNDARY_OSC_END", BOUNDARY_OSC_END as i64),
        (
            "GHOSTTY_TERMINAL_BOUNDARY_OSC_START",
            BOUNDARY_OSC_START as i64,
        ),
        (
            "GHOSTTY_TERMINAL_COMPRESSION_MODE_FULL",
            COMPRESSION_MODE_FULL as i64,
        ),
        (
            "GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL",
            COMPRESSION_MODE_INCREMENTAL as i64,
        ),
        (
            "GHOSTTY_TERMINAL_COMPRESSION_MODE_MAX_VALUE",
            COMPRESSION_MODE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE",
            COMPRESSION_RESULT_COMPLETE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_COMPRESSION_RESULT_MAX_VALUE",
            COMPRESSION_RESULT_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING",
            COMPRESSION_RESULT_PENDING as i64,
        ),
        (
            "GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED",
            COMPRESSION_RESULT_UNSUPPORTED as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN",
            TDATA_ACTIVE_SCREEN as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_CLIPBOARD_WRITE_MAX_BYTES",
            TDATA_CLIPBOARD_WRITE_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_BACKGROUND",
            TDATA_COLOR_BACKGROUND as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_BACKGROUND_DEFAULT",
            TDATA_COLOR_BACKGROUND_DEFAULT as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_CURSOR",
            TDATA_COLOR_CURSOR as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_CURSOR_DEFAULT",
            TDATA_COLOR_CURSOR_DEFAULT as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_FOREGROUND",
            TDATA_COLOR_FOREGROUND as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_FOREGROUND_DEFAULT",
            TDATA_COLOR_FOREGROUND_DEFAULT as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_PALETTE",
            TDATA_COLOR_PALETTE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_COLOR_PALETTE_DEFAULT",
            TDATA_COLOR_PALETTE_DEFAULT as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_COLS", TDATA_COLS as i64),
        (
            "GHOSTTY_TERMINAL_DATA_CONTINUATION_MAX_BYTES",
            TDATA_CONTINUATION_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_CURSOR_AT_PROMPT",
            TDATA_CURSOR_AT_PROMPT as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_CURSOR_PENDING_WRAP",
            TDATA_CURSOR_PENDING_WRAP as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_CURSOR_SGR_STYLE",
            TDATA_CURSOR_SGR_STYLE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_CURSOR_VISIBLE",
            TDATA_CURSOR_VISIBLE as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_CURSOR_X", TDATA_CURSOR_X as i64),
        ("GHOSTTY_TERMINAL_DATA_CURSOR_Y", TDATA_CURSOR_Y as i64),
        ("GHOSTTY_TERMINAL_DATA_HEIGHT_PX", TDATA_HEIGHT_PX as i64),
        ("GHOSTTY_TERMINAL_DATA_INVALID", TDATA_INVALID as i64),
        (
            "GHOSTTY_TERMINAL_DATA_KITTY_GRAPHICS",
            TDATA_KITTY_GRAPHICS as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_FILE",
            TDATA_KITTY_IMAGE_MEDIUM_FILE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_SHARED_MEM",
            TDATA_KITTY_IMAGE_MEDIUM_SHARED_MEM as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_TEMP_FILE",
            TDATA_KITTY_IMAGE_MEDIUM_TEMP_FILE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_STORAGE_LIMIT",
            TDATA_KITTY_IMAGE_STORAGE_LIMIT as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_KITTY_KEYBOARD_FLAGS",
            TDATA_KITTY_KEYBOARD_FLAGS as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_MAX_VALUE", TDATA_MAX_VALUE as i64),
        (
            "GHOSTTY_TERMINAL_DATA_MEMORY_USAGE",
            TDATA_MEMORY_USAGE as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_MODE", TDATA_MODE as i64),
        (
            "GHOSTTY_TERMINAL_DATA_MOUSE_SHAPE",
            TDATA_MOUSE_SHAPE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_MOUSE_TRACKING",
            TDATA_MOUSE_TRACKING as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_PWD", TDATA_PWD as i64),
        ("GHOSTTY_TERMINAL_DATA_ROWS", TDATA_ROWS as i64),
        (
            "GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_BYTES",
            TDATA_SCROLLBACK_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_LINES",
            TDATA_SCROLLBACK_MAX_LINES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_DATA_SCROLLBACK_ROWS",
            TDATA_SCROLLBACK_ROWS as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_SCROLLBAR", TDATA_SCROLLBAR as i64),
        ("GHOSTTY_TERMINAL_DATA_SELECTION", TDATA_SELECTION as i64),
        ("GHOSTTY_TERMINAL_DATA_TITLE", TDATA_TITLE as i64),
        ("GHOSTTY_TERMINAL_DATA_TOTAL_ROWS", TDATA_TOTAL_ROWS as i64),
        (
            "GHOSTTY_TERMINAL_DATA_VIEWPORT_ACTIVE",
            TDATA_VIEWPORT_ACTIVE as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_VT_GROUND", TDATA_VT_GROUND as i64),
        (
            "GHOSTTY_TERMINAL_DATA_VT_PROCESSING_ERROR",
            TDATA_VT_PROCESSING_ERROR as i64,
        ),
        ("GHOSTTY_TERMINAL_DATA_WIDTH_PX", TDATA_WIDTH_PX as i64),
        (
            "GHOSTTY_TERMINAL_OPT_APC_MAX_BYTES",
            OPT_APC_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_APC_MAX_BYTES_KITTY",
            OPT_APC_MAX_BYTES_KITTY as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_BELL", OPT_BELL as i64),
        (
            "GHOSTTY_TERMINAL_OPT_CLIPBOARD_READ",
            OPT_CLIPBOARD_READ as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE",
            OPT_CLIPBOARD_WRITE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE_MAX_BYTES",
            OPT_CLIPBOARD_WRITE_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_COLOR_BACKGROUND",
            OPT_COLOR_BACKGROUND as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_COLOR_CURSOR", OPT_COLOR_CURSOR as i64),
        (
            "GHOSTTY_TERMINAL_OPT_COLOR_FOREGROUND",
            OPT_COLOR_FOREGROUND as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_COLOR_PALETTE",
            OPT_COLOR_PALETTE as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_COLOR_SCHEME", OPT_COLOR_SCHEME as i64),
        (
            "GHOSTTY_TERMINAL_OPT_CONTINUATION_MAX_BYTES",
            OPT_CONTINUATION_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_DEFAULT_CURSOR_BLINK",
            OPT_DEFAULT_CURSOR_BLINK as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_DEFAULT_CURSOR_STYLE",
            OPT_DEFAULT_CURSOR_STYLE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_DESKTOP_NOTIFICATION",
            OPT_DESKTOP_NOTIFICATION as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_DEVICE_ATTRIBUTES",
            OPT_DEVICE_ATTRIBUTES as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_ENQUIRY", OPT_ENQUIRY as i64),
        (
            "GHOSTTY_TERMINAL_OPT_GLYPH_PROTOCOL",
            OPT_GLYPH_PROTOCOL as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_INVALID", OPT_INVALID as i64),
        (
            "GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_FILE",
            OPT_KITTY_IMAGE_MEDIUM_FILE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM",
            OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE",
            OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_STORAGE_LIMIT",
            OPT_KITTY_IMAGE_STORAGE_LIMIT as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_MAX_VALUE", OPT_MAX_VALUE as i64),
        ("GHOSTTY_TERMINAL_OPT_MODE", OPT_MODE as i64),
        ("GHOSTTY_TERMINAL_OPT_MODE_DEFAULT", OPT_MODE_DEFAULT as i64),
        (
            "GHOSTTY_TERMINAL_OPT_PROGRAM_STATUS",
            OPT_PROGRAM_STATUS as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_PROGRESS_REPORT",
            OPT_PROGRESS_REPORT as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_PWD", OPT_PWD as i64),
        ("GHOSTTY_TERMINAL_OPT_PWD_CHANGED", OPT_PWD_CHANGED as i64),
        ("GHOSTTY_TERMINAL_OPT_RENDER_HOLD", OPT_RENDER_HOLD as i64),
        ("GHOSTTY_TERMINAL_OPT_RESET", OPT_RESET as i64),
        (
            "GHOSTTY_TERMINAL_OPT_RESIZE_PULL_SCROLLBACK",
            OPT_RESIZE_PULL_SCROLLBACK as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_RESIZE_WINDOW",
            OPT_RESIZE_WINDOW as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_BYTES",
            OPT_SCROLLBACK_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES",
            OPT_SCROLLBACK_MAX_LINES as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_SELECTION", OPT_SELECTION as i64),
        (
            "GHOSTTY_TERMINAL_OPT_SEMANTIC_PROMPT",
            OPT_SEMANTIC_PROMPT as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_SIZE", OPT_SIZE as i64),
        (
            "GHOSTTY_TERMINAL_OPT_TERMINFO_NAME",
            OPT_TERMINFO_NAME as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_TITLE", OPT_TITLE as i64),
        (
            "GHOSTTY_TERMINAL_OPT_TITLE_CHANGED",
            OPT_TITLE_CHANGED as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_TITLE_REPORT", OPT_TITLE_REPORT as i64),
        (
            "GHOSTTY_TERMINAL_OPT_UNKNOWN_MAX_BYTES",
            OPT_UNKNOWN_MAX_BYTES as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_UNKNOWN_SEQUENCE",
            OPT_UNKNOWN_SEQUENCE as i64,
        ),
        ("GHOSTTY_TERMINAL_OPT_USERDATA", OPT_USERDATA as i64),
        ("GHOSTTY_TERMINAL_OPT_WRITE_PTY", OPT_WRITE_PTY as i64),
        ("GHOSTTY_TERMINAL_OPT_XTVERSION", OPT_XTVERSION as i64),
        (
            "GHOSTTY_TERMINAL_OPT_XT_CHECKSUM_EXTENSION",
            OPT_XT_CHECKSUM_EXTENSION as i64,
        ),
        (
            "GHOSTTY_TERMINAL_OPT_XT_CHECKSUM_REPORT",
            OPT_XT_CHECKSUM_REPORT as i64,
        ),
        (
            "GHOSTTY_TERMINAL_PROGRESS_STATE_ERROR",
            PROGRESS_STATE_ERROR as i64,
        ),
        (
            "GHOSTTY_TERMINAL_PROGRESS_STATE_INDETERMINATE",
            PROGRESS_STATE_INDETERMINATE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_PROGRESS_STATE_MAX_VALUE",
            PROGRESS_STATE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_PROGRESS_STATE_PAUSE",
            PROGRESS_STATE_PAUSE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_PROGRESS_STATE_REMOVE",
            PROGRESS_STATE_REMOVE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_PROGRESS_STATE_SET",
            PROGRESS_STATE_SET as i64,
        ),
        (
            "GHOSTTY_TERMINAL_RESIZE_WINDOW_GRID",
            RESIZE_WINDOW_GRID as i64,
        ),
        (
            "GHOSTTY_TERMINAL_RESIZE_WINDOW_MAX_VALUE",
            RESIZE_WINDOW_MAX_VALUE as i64,
        ),
        ("GHOSTTY_TERMINAL_SCREEN_ALTERNATE", SCREEN_ALTERNATE as i64),
        ("GHOSTTY_TERMINAL_SCREEN_MAX_VALUE", SCREEN_MAX_VALUE as i64),
        ("GHOSTTY_TERMINAL_SCREEN_PRIMARY", SCREEN_PRIMARY as i64),
        (
            "GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM",
            SCROLL_BOTTOM as i64,
        ),
        (
            "GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA",
            SCROLL_DELTA as i64,
        ),
        (
            "GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA_PROMPT",
            SCROLL_DELTA_PROMPT as i64,
        ),
        (
            "GHOSTTY_TERMINAL_SCROLL_VIEWPORT_MAX_VALUE",
            SCROLL_MAX_VALUE as i64,
        ),
        ("GHOSTTY_TERMINAL_SCROLL_VIEWPORT_ROW", SCROLL_ROW as i64),
        ("GHOSTTY_TERMINAL_SCROLL_VIEWPORT_TOP", SCROLL_TOP as i64),
        (
            "GHOSTTY_TERMINAL_STRING_END_ABORTED",
            STRING_END_ABORTED as i64,
        ),
        ("GHOSTTY_TERMINAL_STRING_END_BEL", STRING_END_BEL as i64),
        (
            "GHOSTTY_TERMINAL_STRING_END_CANCELLED",
            STRING_END_CANCELLED as i64,
        ),
        (
            "GHOSTTY_TERMINAL_STRING_END_MAX_VALUE",
            STRING_END_MAX_VALUE as i64,
        ),
        ("GHOSTTY_TERMINAL_STRING_END_ST_C1", STRING_END_ST_C1 as i64),
        (
            "GHOSTTY_TERMINAL_STRING_END_ST_ESC",
            STRING_END_ST_ESC as i64,
        ),
        (
            "GHOSTTY_TERMINAL_STRING_INTRODUCER_C1",
            STRING_INTRODUCER_C1 as i64,
        ),
        (
            "GHOSTTY_TERMINAL_STRING_INTRODUCER_ESC",
            STRING_INTRODUCER_ESC as i64,
        ),
        (
            "GHOSTTY_TERMINAL_STRING_INTRODUCER_MAX_VALUE",
            STRING_INTRODUCER_MAX_VALUE as i64,
        ),
        ("GHOSTTY_TERMINAL_STRING_KIND_APC", STRING_KIND_APC as i64),
        ("GHOSTTY_TERMINAL_STRING_KIND_DCS", STRING_KIND_DCS as i64),
        (
            "GHOSTTY_TERMINAL_STRING_KIND_MAX_VALUE",
            STRING_KIND_MAX_VALUE as i64,
        ),
        ("GHOSTTY_TERMINAL_STRING_KIND_OSC", STRING_KIND_OSC as i64),
        (
            "GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_APC",
            UNKNOWN_SEQUENCE_APC as i64,
        ),
        (
            "GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_MAX_VALUE",
            UNKNOWN_SEQUENCE_MAX_VALUE as i64,
        ),
        (
            "GHOSTTY_TERMINAL_UNKNOWN_SEQUENCE_OSC",
            UNKNOWN_SEQUENCE_OSC as i64,
        ),
        ("GHOSTTY_UNSUPPORTED", UNSUPPORTED as i64),
    ]
}

unsafe extern "C" {
    pub fn ghostty_alloc(allocator: *const GhosttyAllocator, len: usize) -> *mut u8;
    pub fn ghostty_build_info(data: GhosttyBuildInfo, out: *mut c_void) -> GhosttyResult;
    pub fn ghostty_cell_get(
        cell: GhosttyCell,
        data: GhosttyCellData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_cell_get_multi(
        cell: GhosttyCell,
        count: usize,
        keys: *const GhosttyCellData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_color_contrast(a: *const GhosttyColorRgb, b: *const GhosttyColorRgb) -> f64;
    pub fn ghostty_color_luminance(color: *const GhosttyColorRgb) -> f64;
    pub fn ghostty_color_palette_default(out: *mut GhosttyColorRgb);
    pub fn ghostty_color_palette_generate(
        base: *const GhosttyColorRgb,
        skip: *const GhosttyColorPaletteMask,
        bg: *const GhosttyColorRgb,
        fg: *const GhosttyColorRgb,
        harmonious: bool,
        out: *mut GhosttyColorRgb,
    );
    pub fn ghostty_color_parse(
        value: *const c_char,
        len: usize,
        out: *mut GhosttyColorRgb,
    ) -> GhosttyResult;
    pub fn ghostty_color_parse_palette_entry(
        value: *const c_char,
        len: usize,
        out_index: *mut u8,
        out_rgb: *mut GhosttyColorRgb,
    ) -> GhosttyResult;
    pub fn ghostty_color_parse_x11(
        name: *const c_char,
        len: usize,
        out: *mut GhosttyColorRgb,
    ) -> GhosttyResult;
    pub fn ghostty_color_perceived_luminance(color: *const GhosttyColorRgb) -> f64;
    pub fn ghostty_color_rgb_get(color: *const GhosttyColorRgb, r: *mut u8, g: *mut u8, b: *mut u8);
    pub fn ghostty_color_scheme_report_encode(
        scheme: GhosttyColorScheme,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_color_x11_name_count() -> usize;
    pub fn ghostty_color_x11_names() -> *const GhosttyColorX11Entry;
    pub fn ghostty_focus_encode(
        event: GhosttyFocusEvent,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_formatter_format(
        formatter: GhosttyFormatter,
        writer: GhosttyWriter,
    ) -> GhosttyResult;
    pub fn ghostty_formatter_format_alloc(
        formatter: GhosttyFormatter,
        allocator: *const GhosttyAllocator,
        out_ptr: *mut *mut u8,
        out_len: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_formatter_format_buf(
        formatter: GhosttyFormatter,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_formatter_free(formatter: GhosttyFormatter);
    pub fn ghostty_formatter_get(
        formatter: GhosttyFormatter,
        option: GhosttyFormatterOption,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_formatter_set(
        formatter: GhosttyFormatter,
        option: GhosttyFormatterOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_formatter_terminal_new(
        allocator: *const GhosttyAllocator,
        formatter: *mut GhosttyFormatter,
        terminal: GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_free(allocator: *const GhosttyAllocator, ptr: *mut u8, len: usize);
    pub fn ghostty_grid_ref_cell(
        ref_: *const GhosttyGridRef,
        out_cell: *mut GhosttyCell,
    ) -> GhosttyResult;
    pub fn ghostty_grid_ref_graphemes(
        ref_: *const GhosttyGridRef,
        buf: *mut u32,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_grid_ref_hyperlink_uri(
        ref_: *const GhosttyGridRef,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_grid_ref_row(
        ref_: *const GhosttyGridRef,
        out_row: *mut GhosttyRow,
    ) -> GhosttyResult;
    pub fn ghostty_grid_ref_style(
        ref_: *const GhosttyGridRef,
        out_style: *mut GhosttyStyle,
    ) -> GhosttyResult;
    pub fn ghostty_key_encoder_encode(
        encoder: GhosttyKeyEncoder,
        event: GhosttyKeyEvent,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_key_encoder_free(encoder: GhosttyKeyEncoder);
    pub fn ghostty_key_encoder_new(
        allocator: *const GhosttyAllocator,
        encoder: *mut GhosttyKeyEncoder,
    ) -> GhosttyResult;
    pub fn ghostty_key_encoder_set(
        encoder: GhosttyKeyEncoder,
        option: GhosttyKeyEncoderOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_key_encoder_set_from_terminal(
        encoder: GhosttyKeyEncoder,
        terminal: GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_key_event_free(event: GhosttyKeyEvent);
    pub fn ghostty_key_event_get_action(event: GhosttyKeyEvent) -> GhosttyKeyAction;
    pub fn ghostty_key_event_get_composing(event: GhosttyKeyEvent) -> bool;
    pub fn ghostty_key_event_get_consumed_mods(event: GhosttyKeyEvent) -> GhosttyMods;
    pub fn ghostty_key_event_get_key(event: GhosttyKeyEvent) -> GhosttyKey;
    pub fn ghostty_key_event_get_mods(event: GhosttyKeyEvent) -> GhosttyMods;
    pub fn ghostty_key_event_get_unshifted_codepoint(event: GhosttyKeyEvent) -> u32;
    pub fn ghostty_key_event_get_utf8(event: GhosttyKeyEvent) -> GhosttyString;
    pub fn ghostty_key_event_new(
        allocator: *const GhosttyAllocator,
        event: *mut GhosttyKeyEvent,
    ) -> GhosttyResult;
    pub fn ghostty_key_event_set_action(
        event: GhosttyKeyEvent,
        action: GhosttyKeyAction,
    ) -> GhosttyResult;
    pub fn ghostty_key_event_set_composing(
        event: GhosttyKeyEvent,
        composing: bool,
    ) -> GhosttyResult;
    pub fn ghostty_key_event_set_consumed_mods(
        event: GhosttyKeyEvent,
        consumed_mods: GhosttyMods,
    ) -> GhosttyResult;
    pub fn ghostty_key_event_set_key(event: GhosttyKeyEvent, key: GhosttyKey) -> GhosttyResult;
    pub fn ghostty_key_event_set_mods(event: GhosttyKeyEvent, mods: GhosttyMods) -> GhosttyResult;
    pub fn ghostty_key_event_set_unshifted_codepoint(
        event: GhosttyKeyEvent,
        codepoint: u32,
    ) -> GhosttyResult;
    pub fn ghostty_key_event_set_utf8(event: GhosttyKeyEvent, utf8: GhosttyString)
        -> GhosttyResult;
    pub fn ghostty_kitty_graphics_animation_tick(
        graphics: GhosttyKittyGraphics,
        now_ms: u64,
        next_ms: *mut u64,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_get(
        graphics: GhosttyKittyGraphics,
        data: GhosttyKittyGraphicsData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_image(
        graphics: GhosttyKittyGraphics,
        image_id: u32,
    ) -> GhosttyKittyGraphicsImage;
    pub fn ghostty_kitty_graphics_image_get(
        image: GhosttyKittyGraphicsImage,
        data: GhosttyKittyGraphicsImageData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_image_get_multi(
        image: GhosttyKittyGraphicsImage,
        count: usize,
        keys: *const GhosttyKittyGraphicsImageData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_get(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        data: GhosttyKittyGraphicsPlacementData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_get_multi(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        count: usize,
        keys: *const GhosttyKittyGraphicsPlacementData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_grid_size(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        image: GhosttyKittyGraphicsImage,
        terminal: GhosttyTerminal,
        out_cols: *mut u32,
        out_rows: *mut u32,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_iterator_free(
        iterator: GhosttyKittyGraphicsPlacementIterator,
    );
    pub fn ghostty_kitty_graphics_placement_iterator_new(
        allocator: *const GhosttyAllocator,
        out_iterator: *mut GhosttyKittyGraphicsPlacementIterator,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_iterator_set(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        option: GhosttyKittyGraphicsPlacementIteratorOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_next(
        iterator: GhosttyKittyGraphicsPlacementIterator,
    ) -> bool;
    pub fn ghostty_kitty_graphics_placement_pixel_size(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        image: GhosttyKittyGraphicsImage,
        terminal: GhosttyTerminal,
        out_width: *mut u32,
        out_height: *mut u32,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_rect(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        image: GhosttyKittyGraphicsImage,
        terminal: GhosttyTerminal,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_render_info(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        image: GhosttyKittyGraphicsImage,
        terminal: GhosttyTerminal,
        out_info: *mut GhosttyKittyGraphicsPlacementRenderInfo,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_source_rect(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        image: GhosttyKittyGraphicsImage,
        out_x: *mut u32,
        out_y: *mut u32,
        out_width: *mut u32,
        out_height: *mut u32,
    ) -> GhosttyResult;
    pub fn ghostty_kitty_graphics_placement_viewport_pos(
        iterator: GhosttyKittyGraphicsPlacementIterator,
        image: GhosttyKittyGraphicsImage,
        terminal: GhosttyTerminal,
        out_col: *mut i32,
        out_row: *mut i32,
    ) -> GhosttyResult;
    pub fn ghostty_mode_report_encode(
        mode: GhosttyMode,
        state: GhosttyModeReportState,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_encoder_encode(
        encoder: GhosttyMouseEncoder,
        event: GhosttyMouseEvent,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_encoder_free(encoder: GhosttyMouseEncoder);
    pub fn ghostty_mouse_encoder_new(
        allocator: *const GhosttyAllocator,
        encoder: *mut GhosttyMouseEncoder,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_encoder_reset(encoder: GhosttyMouseEncoder) -> GhosttyResult;
    pub fn ghostty_mouse_encoder_set(
        encoder: GhosttyMouseEncoder,
        option: GhosttyMouseEncoderOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_encoder_set_from_terminal(
        encoder: GhosttyMouseEncoder,
        terminal: GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_event_clear_button(event: GhosttyMouseEvent) -> GhosttyResult;
    pub fn ghostty_mouse_event_free(event: GhosttyMouseEvent);
    pub fn ghostty_mouse_event_get_action(event: GhosttyMouseEvent) -> GhosttyMouseAction;
    pub fn ghostty_mouse_event_get_button(
        event: GhosttyMouseEvent,
        out_button: *mut GhosttyMouseButton,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_event_get_mods(event: GhosttyMouseEvent) -> GhosttyMods;
    pub fn ghostty_mouse_event_get_position(event: GhosttyMouseEvent) -> GhosttyMousePosition;
    pub fn ghostty_mouse_event_new(
        allocator: *const GhosttyAllocator,
        event: *mut GhosttyMouseEvent,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_event_set_action(
        event: GhosttyMouseEvent,
        action: GhosttyMouseAction,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_event_set_button(
        event: GhosttyMouseEvent,
        button: GhosttyMouseButton,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_event_set_mods(
        event: GhosttyMouseEvent,
        mods: GhosttyMods,
    ) -> GhosttyResult;
    pub fn ghostty_mouse_event_set_position(
        event: GhosttyMouseEvent,
        position: GhosttyMousePosition,
    ) -> GhosttyResult;
    pub fn ghostty_osc_command_data(
        command: GhosttyOscCommand,
        data: GhosttyOscCommandData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_osc_command_type(command: GhosttyOscCommand) -> GhosttyOscCommandType;
    pub fn ghostty_osc_end(parser: GhosttyOscParser, terminator: u8) -> GhosttyOscCommand;
    pub fn ghostty_osc_free(parser: GhosttyOscParser);
    pub fn ghostty_osc_new(
        allocator: *const GhosttyAllocator,
        parser: *mut GhosttyOscParser,
    ) -> GhosttyResult;
    pub fn ghostty_osc_next(parser: GhosttyOscParser, byte: u8);
    pub fn ghostty_osc_reset(parser: GhosttyOscParser);
    pub fn ghostty_osc_set(
        parser: GhosttyOscParser,
        option: GhosttyOscOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_paste_encode(
        data: *mut c_char,
        data_len: usize,
        bracketed: bool,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_paste_is_safe(data: *const c_char, len: usize) -> bool;
    pub fn ghostty_render_state_begin_update(
        state: GhosttyRenderState,
        terminal: GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_clean(state: GhosttyRenderState) -> GhosttyResult;
    pub fn ghostty_render_state_end_update(state: GhosttyRenderState) -> GhosttyResult;
    pub fn ghostty_render_state_free(state: GhosttyRenderState);
    pub fn ghostty_render_state_get(
        state: GhosttyRenderState,
        data: GhosttyRenderStateData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_get_multi(
        state: GhosttyRenderState,
        count: usize,
        keys: *const GhosttyRenderStateData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_image_get(
        iterator: GhosttyRenderStateImageIterator,
        data: GhosttyRenderStateImageData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_image_get_multi(
        iterator: GhosttyRenderStateImageIterator,
        count: usize,
        keys: *const GhosttyRenderStateImageData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_image_iterator_free(iterator: GhosttyRenderStateImageIterator);
    pub fn ghostty_render_state_image_iterator_new(
        allocator: *const GhosttyAllocator,
        out_iterator: *mut GhosttyRenderStateImageIterator,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_image_iterator_next(
        iterator: GhosttyRenderStateImageIterator,
    ) -> bool;
    pub fn ghostty_render_state_new(
        allocator: *const GhosttyAllocator,
        state: *mut GhosttyRenderState,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_cells_free(cells: GhosttyRenderStateRowCells);
    pub fn ghostty_render_state_row_cells_get(
        cells: GhosttyRenderStateRowCells,
        data: GhosttyRenderStateRowCellsData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_cells_get_multi(
        cells: GhosttyRenderStateRowCells,
        count: usize,
        keys: *const GhosttyRenderStateRowCellsData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_cells_new(
        allocator: *const GhosttyAllocator,
        out_cells: *mut GhosttyRenderStateRowCells,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_cells_next(cells: GhosttyRenderStateRowCells) -> bool;
    pub fn ghostty_render_state_row_cells_select(
        cells: GhosttyRenderStateRowCells,
        x: u16,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_get(
        iterator: GhosttyRenderStateRowIterator,
        data: GhosttyRenderStateRowData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_get_multi(
        iterator: GhosttyRenderStateRowIterator,
        count: usize,
        keys: *const GhosttyRenderStateRowData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_iterator_free(iterator: GhosttyRenderStateRowIterator);
    pub fn ghostty_render_state_row_iterator_new(
        allocator: *const GhosttyAllocator,
        out_iterator: *mut GhosttyRenderStateRowIterator,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_row_iterator_next(iterator: GhosttyRenderStateRowIterator) -> bool;
    pub fn ghostty_render_state_row_iterator_next_dirty(
        iterator: GhosttyRenderStateRowIterator,
        out_y: *mut u16,
    ) -> bool;
    pub fn ghostty_render_state_row_set(
        iterator: GhosttyRenderStateRowIterator,
        option: GhosttyRenderStateRowOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_set(
        state: GhosttyRenderState,
        option: GhosttyRenderStateOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_render_state_update(
        state: GhosttyRenderState,
        terminal: GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_row_get(
        row: GhosttyRow,
        data: GhosttyRowData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_row_get_multi(
        row: GhosttyRow,
        count: usize,
        keys: *const GhosttyRowData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_search_feed(search: GhosttySearch) -> GhosttyResult;
    pub fn ghostty_search_free(search: GhosttySearch);
    pub fn ghostty_search_get(
        search: GhosttySearch,
        data: GhosttySearchData,
        value: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_search_get_multi(
        search: GhosttySearch,
        count: usize,
        keys: *const GhosttySearchData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_search_new(
        allocator: *const GhosttyAllocator,
        out_search: *mut GhosttySearch,
        terminal: GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_search_run(search: GhosttySearch) -> GhosttyResult;
    pub fn ghostty_search_select_next(search: GhosttySearch) -> GhosttyResult;
    pub fn ghostty_search_select_prev(search: GhosttySearch) -> GhosttyResult;
    pub fn ghostty_search_set(
        search: GhosttySearch,
        option: GhosttySearchOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_search_tick(
        search: GhosttySearch,
        out_status: *mut GhosttySearchStatus,
    ) -> GhosttyResult;
    pub fn ghostty_selection_gesture_event(
        gesture: GhosttySelectionGesture,
        terminal: GhosttyTerminal,
        event: GhosttySelectionGestureEvent,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_selection_gesture_event_free(event: GhosttySelectionGestureEvent);
    pub fn ghostty_selection_gesture_event_new(
        allocator: *const GhosttyAllocator,
        out_event: *mut GhosttySelectionGestureEvent,
        type_: GhosttySelectionGestureEventType,
    ) -> GhosttyResult;
    pub fn ghostty_selection_gesture_event_set(
        event: GhosttySelectionGestureEvent,
        option: GhosttySelectionGestureEventOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_selection_gesture_free(
        gesture: GhosttySelectionGesture,
        terminal: GhosttyTerminal,
    );
    pub fn ghostty_selection_gesture_get(
        gesture: GhosttySelectionGesture,
        terminal: GhosttyTerminal,
        data: GhosttySelectionGestureData,
        value: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_selection_gesture_get_multi(
        gesture: GhosttySelectionGesture,
        terminal: GhosttyTerminal,
        count: usize,
        keys: *const GhosttySelectionGestureData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_selection_gesture_new(
        allocator: *const GhosttyAllocator,
        out_gesture: *mut GhosttySelectionGesture,
    ) -> GhosttyResult;
    pub fn ghostty_selection_gesture_reset(
        gesture: GhosttySelectionGesture,
        terminal: GhosttyTerminal,
    );
    pub fn ghostty_sgr_attribute_tag(attr: *const GhosttySgrAttribute) -> GhosttySgrAttributeTag;
    pub fn ghostty_sgr_attribute_value(
        attr: *mut GhosttySgrAttribute,
    ) -> *mut GhosttySgrAttributeValue;
    pub fn ghostty_sgr_free(parser: GhosttySgrParser);
    pub fn ghostty_sgr_new(
        allocator: *const GhosttyAllocator,
        parser: *mut GhosttySgrParser,
    ) -> GhosttyResult;
    pub fn ghostty_sgr_next(parser: GhosttySgrParser, attr: *mut GhosttySgrAttribute) -> bool;
    pub fn ghostty_sgr_reset(parser: GhosttySgrParser);
    pub fn ghostty_sgr_set_params(
        parser: GhosttySgrParser,
        params: *const u16,
        separators: *const c_char,
        len: usize,
    ) -> GhosttyResult;
    pub fn ghostty_sgr_unknown_full(unknown: GhosttySgrUnknown, ptr: *mut *const u16) -> usize;
    pub fn ghostty_sgr_unknown_partial(unknown: GhosttySgrUnknown, ptr: *mut *const u16) -> usize;
    pub fn ghostty_size_report_encode(
        style: GhosttySizeReportStyle,
        size: *const GhosttySizeReportSize,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_sized_init(ptr: *mut c_void, size: usize);
    pub fn ghostty_snapshot_decoder_decode(
        decoder: GhosttySnapshotDecoder,
        terminal: *mut GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_decoder_free(decoder: GhosttySnapshotDecoder);
    pub fn ghostty_snapshot_decoder_get(
        decoder: GhosttySnapshotDecoder,
        data: GhosttySnapshotDecoderData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_decoder_get_multi(
        decoder: GhosttySnapshotDecoder,
        count: usize,
        keys: *const GhosttySnapshotDecoderData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_decoder_new(
        allocator: *const GhosttyAllocator,
        decoder: *mut GhosttySnapshotDecoder,
        reader: GhosttyReader,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_decoder_new_buf(
        allocator: *const GhosttyAllocator,
        decoder: *mut GhosttySnapshotDecoder,
        ptr: *const u8,
        len: usize,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_decoder_next(decoder: GhosttySnapshotDecoder) -> GhosttyResult;
    pub fn ghostty_snapshot_decoder_ready(
        decoder: GhosttySnapshotDecoder,
        terminal: *mut GhosttyTerminal,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_decoder_set(
        decoder: GhosttySnapshotDecoder,
        option: GhosttySnapshotDecoderOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_encode(
        terminal: GhosttyTerminal,
        writer: GhosttyWriter,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_encode_alloc(
        terminal: GhosttyTerminal,
        allocator: *const GhosttyAllocator,
        out_ptr: *mut *mut u8,
        out_len: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_snapshot_encode_buf(
        terminal: GhosttyTerminal,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_style_default(style: *mut GhosttyStyle);
    pub fn ghostty_style_is_default(style: *const GhosttyStyle) -> bool;
    pub fn ghostty_sys_log_stderr(
        userdata: *mut c_void,
        level: GhosttySysLogLevel,
        scope: *const u8,
        scope_len: usize,
        message: *const u8,
        message_len: usize,
    );
    pub fn ghostty_sys_set(option: GhosttySysOption, value: *const c_void) -> GhosttyResult;
    pub fn ghostty_terminal_compress(
        terminal: GhosttyTerminal,
        mode: GhosttyTerminalCompressionMode,
        out_result: *mut GhosttyTerminalCompressionResult,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_compression_activity(
        terminal: GhosttyTerminal,
        out_activity: *mut u64,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_continuation_alloc(
        terminal: GhosttyTerminal,
        allocator: *const GhosttyAllocator,
        out_ptr: *mut *mut u8,
        out_len: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_continuation_buf(
        terminal: GhosttyTerminal,
        buf: *mut u8,
        buf_len: usize,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_continuation_write(
        terminal: GhosttyTerminal,
        writer: GhosttyWriter,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_free(terminal: GhosttyTerminal);
    pub fn ghostty_terminal_get(
        terminal: GhosttyTerminal,
        data: GhosttyTerminalData,
        out: *mut c_void,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_get_multi(
        terminal: GhosttyTerminal,
        count: usize,
        keys: *const GhosttyTerminalData,
        values: *mut *mut c_void,
        out_written: *mut usize,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_grid_ref(
        terminal: GhosttyTerminal,
        point: GhosttyPoint,
        out_ref: *mut GhosttyGridRef,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_grid_ref_track(
        terminal: GhosttyTerminal,
        point: GhosttyPoint,
        out_ref: *mut GhosttyTrackedGridRef,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_new(
        allocator: *const GhosttyAllocator,
        terminal: *mut GhosttyTerminal,
        cols: u16,
        rows: u16,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_paste(
        terminal: GhosttyTerminal,
        paste: *const GhosttyPaste,
        out_pasted: *mut bool,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_point_from_grid_ref(
        terminal: GhosttyTerminal,
        ref_: *const GhosttyGridRef,
        tag: GhosttyPointTag,
        out: *mut GhosttyPointCoordinate,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_reset(terminal: GhosttyTerminal);
    pub fn ghostty_terminal_resize(
        terminal: GhosttyTerminal,
        cols: u16,
        rows: u16,
        cell_width_px: u32,
        cell_height_px: u32,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_scroll_viewport(
        terminal: GhosttyTerminal,
        behavior: GhosttyTerminalScrollViewport,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_select_all(
        terminal: GhosttyTerminal,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_select_line(
        terminal: GhosttyTerminal,
        options: *const GhosttyTerminalSelectLineOptions,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_select_output(
        terminal: GhosttyTerminal,
        ref_: *const GhosttyGridRef,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_select_word(
        terminal: GhosttyTerminal,
        options: *const GhosttyTerminalSelectWordOptions,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_select_word_between(
        terminal: GhosttyTerminal,
        options: *const GhosttyTerminalSelectWordBetweenOptions,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_selection_adjust(
        terminal: GhosttyTerminal,
        selection: *mut GhosttySelection,
        adjustment: GhosttySelectionAdjust,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_selection_contains(
        terminal: GhosttyTerminal,
        selection: *const GhosttySelection,
        point: GhosttyPoint,
        out_contains: *mut bool,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_selection_equal(
        terminal: GhosttyTerminal,
        a: *const GhosttySelection,
        b: *const GhosttySelection,
        out_equal: *mut bool,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_selection_order(
        terminal: GhosttyTerminal,
        selection: *const GhosttySelection,
        out_order: *mut GhosttySelectionOrder,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_selection_ordered(
        terminal: GhosttyTerminal,
        selection: *const GhosttySelection,
        desired: GhosttySelectionOrder,
        out_selection: *mut GhosttySelection,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_set(
        terminal: GhosttyTerminal,
        option: GhosttyTerminalOption,
        value: *const c_void,
    ) -> GhosttyResult;
    pub fn ghostty_terminal_vt_write(terminal: GhosttyTerminal, data: *const u8, len: usize);
    pub fn ghostty_terminal_vt_write_until(
        terminal: GhosttyTerminal,
        data: *const u8,
        len: usize,
        boundaries: u32,
        out: *mut GhosttyTerminalWriteStop,
    ) -> GhosttyResult;
    pub fn ghostty_tracked_grid_ref_free(ref_: GhosttyTrackedGridRef);
    pub fn ghostty_tracked_grid_ref_has_value(ref_: GhosttyTrackedGridRef) -> bool;
    pub fn ghostty_tracked_grid_ref_point(
        ref_: GhosttyTrackedGridRef,
        tag: GhosttyPointTag,
        out_point: *mut GhosttyPointCoordinate,
    ) -> GhosttyResult;
    pub fn ghostty_tracked_grid_ref_set(
        ref_: GhosttyTrackedGridRef,
        terminal: GhosttyTerminal,
        point: GhosttyPoint,
    ) -> GhosttyResult;
    pub fn ghostty_tracked_grid_ref_snapshot(
        ref_: GhosttyTrackedGridRef,
        out_ref: *mut GhosttyGridRef,
    ) -> GhosttyResult;
    pub fn ghostty_type_json() -> *const c_char;
    pub fn ghostty_unicode_codepoint_width(cp: u32) -> u8;
    pub fn ghostty_unicode_grapheme_width(cps: *const u32, len: usize, width: *mut u8) -> usize;
    pub fn ghostty_version() -> *const c_char;
}
