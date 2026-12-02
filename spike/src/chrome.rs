//! Borderless window chrome: AppWindow/OverlappedPresenter + a Windows Terminal-style
//! layered DragBar child window, caption-button commands and an activation focus hook.

use std::cell::RefCell;
use std::ffi::c_void;
use std::sync::atomic::{AtomicIsize, AtomicU32, Ordering};
use std::sync::Once;

use windows_core::Interface;
use windows_reactor::{ElementRef, TextBox};

use crate::appwindow;

type Hwnd = *mut c_void;
type LResult = isize;
type WParam = usize;
type LParam = isize;

const WM_ACTIVATE: u32 = 0x0006;
const WM_SETFOCUS: u32 = 0x0007;
const WM_SIZE: u32 = 0x0005;
const WM_MOVE: u32 = 0x0003;
const WM_WINDOWPOSCHANGED: u32 = 0x0047;
const WM_DPICHANGED: u32 = 0x02E0;
const WM_NCDESTROY: u32 = 0x0082;
const WM_NCHITTEST: u32 = 0x0084;
const WM_NCLBUTTONDOWN: u32 = 0x00A1;
const WM_NCLBUTTONUP: u32 = 0x00A2;
const WM_NCLBUTTONDBLCLK: u32 = 0x00A3;
const WM_NCRBUTTONDOWN: u32 = 0x00A4;
const WM_NCRBUTTONUP: u32 = 0x00A5;
const WM_MOUSEMOVE: u32 = 0x0200;
const WM_LBUTTONDOWN: u32 = 0x0201;
const WM_LBUTTONUP: u32 = 0x0202;
const WM_POINTERUPDATE: u32 = 0x0245;
const WM_POINTERDOWN: u32 = 0x0246;
const WM_POINTERUP: u32 = 0x0247;
const WM_POINTERLEAVE: u32 = 0x024A;
const WM_MOUSEACTIVATE: u32 = 0x0021;
const WM_PAINT: u32 = 0x000F;
const WM_ERASEBKGND: u32 = 0x0014;
const WM_CLOSE: u32 = 0x0010;
const WM_MOUSELEAVE: u32 = 0x02A3;
const WM_SETCURSOR: u32 = 0x0020;
const WM_APP_FOCUS: u32 = 0x8001;
const WM_APP_PRESENTER: u32 = 0x8002;
const WM_APP_TOAST: u32 = 0x8020;
const WM_COPYDATA: u32 = 0x004A;
const WM_TIMER: u32 = 0x0113;
const WM_INPUT: u32 = 0x00FF;
const RID_INPUT: u32 = 0x10000003;
const RIDEV_INPUTSINK: u32 = 0x00000100;
const HID_USAGE_PAGE_GENERIC: u16 = 0x01;
const HID_USAGE_GENERIC_MOUSE: u16 = 0x02;
const RI_MOUSE_LEFT_BUTTON_DOWN: u16 = 0x0001;
const RI_MOUSE_LEFT_BUTTON_UP: u16 = 0x0002;
const TIMER_HOOK: usize = 1;
const TME_LEAVE: u32 = 0x0002;
const TME_NONCLIENT: u32 = 0x0010;
const WM_NCMOUSEMOVE: u32 = 0x00A0;
const WM_NCMOUSELEAVE: u32 = 0x02A2;
const IDC_IBEAM: *const u16 = 32513 as *const u16;

const HTCAPTION: LResult = 2;
const HTCLIENT: i32 = 1;
const HTMINBUTTON: LResult = 8;
const HTMAXBUTTON: LResult = 9;
const HTCLOSE: LResult = 20;
const MA_ACTIVATE: LResult = 1;
const WS_CHILD: u32 = 0x4000_0000;
const WS_VISIBLE: u32 = 0x1000_0000;
const WS_POPUP: u32 = 0x8000_0000;
const WS_EX_LAYERED: u32 = 0x0008_0000;
const WS_EX_NOACTIVATE: u32 = 0x0800_0000;
const WS_EX_TOOLWINDOW: u32 = 0x0000_0080;
const LWA_ALPHA: u32 = 0x0000_0002;
const SWP_NOSIZE: u32 = 0x0001;
const SWP_NOMOVE: u32 = 0x0002;
const SWP_NOZORDER: u32 = 0x0004;
const SWP_NOACTIVATE: u32 = 0x0010;
const SPI_GETWORKAREA: u32 = 0x0030;
const SWP_FRAMECHANGED: u32 = 0x0020;
const SWP_SHOWWINDOW: u32 = 0x0040;
const SW_MINIMIZE: i32 = 6;
const SW_MAXIMIZE: i32 = 3;
const SW_RESTORE: i32 = 9;
const GWL_STYLE: i32 = -16;
const WS_CAPTION: u32 = 0x00C0_0000;

#[repr(C)]
struct Rect {
    left: i32,
    top: i32,
    right: i32,
    bottom: i32,
}

#[repr(C)]
#[derive(Default)]
struct Point {
    x: i32,
    y: i32,
}

#[repr(C)]
#[derive(Default)]
struct PointerInfo {
    pointer_type: u32,
    pointer_id: u32,
    frame_id: u32,
    pointer_flags: u32,
    source_device: Hwnd,
    target: Hwnd,
    pt_pixel_location: Point,
    pt_himetric_location: Point,
    pt_pixel_location_raw: Point,
    pt_himetric_location_raw: Point,
    time: u32,
    history_count: u32,
    input_state: i32,
    key_states: u32,
    performance_count: u64,
    button_change_type: i32,
}

#[repr(C)]
struct CopyDataStruct {
    data: usize,
    size: u32,
    pointer: *const c_void,
}

#[repr(C)]
struct TrackMouseEventData {
    cb_size: u32,
    flags: u32,
    track: Hwnd,
    hover_time: u32,
}

#[repr(C)]
#[derive(Default)]
struct RawInputHeader {
    kind: u32,
    size: u32,
    device: Hwnd,
    wparam: usize,
}

#[repr(C)]
#[derive(Default)]
struct RawMouse {
    flags: u16,
    _pad: u16,
    button_flags: u16,
    button_data: u16,
    raw_buttons: u32,
    last_x: i32,
    last_y: i32,
    extra: u32,
}

#[repr(C)]
#[derive(Default)]
struct RawInput {
    header: RawInputHeader,
    mouse: RawMouse,
}

#[repr(C)]
struct RawInputDevice {
    usage_page: u16,
    usage: u16,
    flags: u32,
    target: Hwnd,
}

#[repr(C)]
struct WndClassW {
    style: u32,
    wnd_proc: Option<unsafe extern "system" fn(Hwnd, u32, WParam, LParam) -> LResult>,
    cls_extra: i32,
    wnd_extra: i32,
    instance: Hwnd,
    icon: Hwnd,
    cursor: Hwnd,
    background: Hwnd,
    menu_name: *const u16,
    class_name: *const u16,
}

type SubclassProc =
    unsafe extern "system" fn(Hwnd, u32, WParam, LParam, usize, usize) -> LResult;

#[link(name = "user32")]
unsafe extern "system" {
    fn GetClientRect(hwnd: Hwnd, rect: *mut Rect) -> i32;
    fn GetWindowRect(hwnd: Hwnd, rect: *mut Rect) -> i32;
    fn SystemParametersInfoW(action: u32, param: u32, data: *mut c_void, winini: u32) -> i32;
    fn GetDpiForWindow(hwnd: Hwnd) -> u32;
    fn GetParent(hwnd: Hwnd) -> Hwnd;
    fn GetWindow(hwnd: Hwnd, command: u32) -> Hwnd;
    fn ClientToScreen(hwnd: Hwnd, point: *mut Point) -> i32;
    fn ScreenToClient(hwnd: Hwnd, point: *mut Point) -> i32;
    fn GetWindowLongPtrW(hwnd: Hwnd, index: i32) -> isize;
    fn SetWindowLongPtrW(hwnd: Hwnd, index: i32, value: isize) -> isize;
    fn SetWindowPos(
        hwnd: Hwnd,
        insert_after: Hwnd,
        x: i32,
        y: i32,
        cx: i32,
        cy: i32,
        flags: u32,
    ) -> i32;
    fn RegisterClassW(class: *const WndClassW) -> u16;
    fn CreateWindowExW(
        ex_style: u32,
        class_name: *const u16,
        window_name: *const u16,
        style: u32,
        x: i32,
        y: i32,
        width: i32,
        height: i32,
        parent: Hwnd,
        menu: Hwnd,
        instance: Hwnd,
        param: *mut c_void,
    ) -> Hwnd;
    fn SetLayeredWindowAttributes(hwnd: Hwnd, color: u32, alpha: u8, flags: u32) -> i32;
    fn SendMessageW(hwnd: Hwnd, msg: u32, wparam: WParam, lparam: LParam) -> LResult;
    fn DefWindowProcW(hwnd: Hwnd, msg: u32, wparam: WParam, lparam: LParam) -> LResult;
    fn ValidateRect(hwnd: Hwnd, rect: *const Rect) -> i32;
    fn ShowWindow(hwnd: Hwnd, command: i32) -> i32;
    fn IsZoomed(hwnd: Hwnd) -> i32;
    fn PostMessageW(hwnd: Hwnd, msg: u32, wparam: WParam, lparam: LParam) -> i32;
    fn LoadCursorW(instance: Hwnd, name: *const u16) -> Hwnd;
    fn SetCursor(cursor: Hwnd) -> Hwnd;
    fn SetCapture(hwnd: Hwnd) -> Hwnd;
    fn ReleaseCapture() -> i32;
    fn GetCapture() -> Hwnd;
    fn TrackMouseEvent(event: *mut TrackMouseEventData) -> i32;
    fn GetPointerInfo(pointer_id: u32, pointer_info: *mut PointerInfo) -> i32;
    fn FindWindowExW(
        parent: Hwnd,
        child_after: Hwnd,
        class_name: *const u16,
        window_name: *const u16,
    ) -> Hwnd;
    fn SetTimer(hwnd: Hwnd, id: usize, elapse: u32, proc: *mut c_void) -> usize;
    fn KillTimer(hwnd: Hwnd, id: usize) -> i32;
    fn RegisterRawInputDevices(devices: *const RawInputDevice, count: u32, size: u32) -> i32;
    fn GetRawInputData(
        raw: *mut c_void,
        command: u32,
        data: *mut c_void,
        size: *mut u32,
        header_size: u32,
    ) -> u32;
    fn GetCursorPos(point: *mut Point) -> i32;
    fn GetForegroundWindow() -> Hwnd;
    fn SetForegroundWindow(hwnd: Hwnd) -> i32;
    fn IsIconic(hwnd: Hwnd) -> i32;
}

#[link(name = "kernel32")]
unsafe extern "system" {
    fn GetModuleHandleW(name: *const u16) -> Hwnd;
    fn GetLastError() -> u32;
}

#[link(name = "comctl32")]
unsafe extern "system" {
    fn SetWindowSubclass(
        hwnd: Hwnd,
        proc: Option<SubclassProc>,
        id: usize,
        data: usize,
    ) -> i32;
    fn DefSubclassProc(hwnd: Hwnd, msg: u32, wparam: WParam, lparam: LParam) -> LResult;
    fn RemoveWindowSubclass(hwnd: Hwnd, proc: Option<SubclassProc>, id: usize) -> i32;
}

struct Chrome {
    top: Hwnd,
    drag: Hwnd,
    popup: bool,
}

thread_local! {
    static CHROME: RefCell<Option<Chrome>> = const { RefCell::new(None) };
    static ACTIVATION_FOCUS: RefCell<Option<ElementRef<TextBox>>> = const { RefCell::new(None) };
    static POINTER: RefCell<Option<Box<dyn Fn(u32, f64, f64) -> bool>>> = const { RefCell::new(None) };
    static HOVER: RefCell<Option<Box<dyn Fn(u32)>>> = const { RefCell::new(None) };
}

static HOVER_CELL: AtomicU32 = AtomicU32::new(u32::MAX);

static TOP_HWND: AtomicIsize = AtomicIsize::new(0);
static UI_SCALE: AtomicU32 = AtomicU32::new(0); // rasterization scale from the XAML panel, f32 bits
static REGISTER_DRAG_CLASS: Once = Once::new();

const HEADER_DIP: f64 = 38.0;
const CAPTION_BUTTON_DIP: f64 = 46.0;
const CAPTION_BUTTONS: f64 = 3.0;

const DRAG_CLASS_NAME: &str = "GuiSpikeDragBar";
const XAML_CHILD_CLASS: &str = "Microsoft.UI.Content.DesktopChildSiteBridge";

fn wide(text: &str) -> Vec<u16> {
    text.encode_utf16().chain(std::iter::once(0)).collect()
}

pub fn install(
    top: Hwnd,
    focus: ElementRef<TextBox>,
    pointer: Box<dyn Fn(u32, f64, f64) -> bool>,
    hover: Box<dyn Fn(u32)>,
) {
    if top.is_null() {
        eprintln!("chrome: no window handle");
        return;
    }
    TOP_HWND.store(top as isize, Ordering::Relaxed);
    ACTIVATION_FOCUS.with(|slot| {
        *slot.borrow_mut() = Some(focus);
    });
    POINTER.with(|slot| {
        *slot.borrow_mut() = Some(pointer);
    });
    HOVER.with(|slot| {
        *slot.borrow_mut() = Some(hover);
    });

    // OverlappedPresenter: keep the resize border, drop the system title bar. This must wait
    // until the XAML content exists; applying it from `create` (before the first view) makes
    // the TextBox's native TextChanged/Composition events stop arriving.
    unsafe { PostMessageW(top, WM_APP_PRESENTER, 0, 0) };

    unsafe {
        if SetWindowSubclass(top, Some(chrome_proc), 1, 0) == 0 {
            eprintln!("chrome: SetWindowSubclass failed");
        }
    }

    let (drag, popup) = create_drag_bar(top);
    CHROME.with(|slot| {
        *slot.borrow_mut() = Some(Chrome { top, drag, popup });
    });
    reposition(top);
}

/// The XAML rasterization scale (physical / DIP). `GetDpiForWindow` reports 96 for this
/// window even at 200%, so the chrome layout follows the scale the panel actually renders at.
pub fn set_scale(scale: f32) {
    UI_SCALE.store(scale.max(0.0).to_bits(), Ordering::Relaxed);
    let top = TOP_HWND.load(Ordering::Relaxed) as Hwnd;
    if !top.is_null() {
        reposition(top);
    }
}

fn apply_presenter(top: Hwnd) {
    let window_id = appwindow::WindowId {
        value: top as usize as u64,
    };
    match appwindow::AppWindow::GetFromWindowId(window_id) {
        Ok(app) => match app
            .Presenter()
            .and_then(|presenter| presenter.cast::<appwindow::OverlappedPresenter>())
        {
            Ok(presenter) => {
                if let Err(error) = presenter.SetBorderAndTitleBar(true, false) {
                    eprintln!("chrome: SetBorderAndTitleBar failed: {error:?}");
                    fallback_remove_caption(top);
                }
            }
            Err(error) => {
                eprintln!("chrome: OverlappedPresenter unavailable: {error:?}");
                fallback_remove_caption(top);
            }
        },
        Err(error) => {
            eprintln!("chrome: AppWindow::GetFromWindowId failed: {error:?}");
            fallback_remove_caption(top);
        }
    }
    // Win10: the OverlappedPresenter call succeeds but leaves the system caption in place.
    // Drop WS_CAPTION after the XAML content exists (doing it from `create` made the TextBox's
    // native TextChanged/Composition events stop arriving).
    fallback_remove_caption(top);
    center_in_work_area(top);
    register_raw_mouse(top);
    if !hook_xaml_child(top) {
        unsafe {
            SetTimer(top, TIMER_HOOK, 700, std::ptr::null_mut());
        }
    }
}

/// WinUI 3 routes pointer/keyboard input through CoreMessaging/raw input, so the classic
/// WM_MOUSE/WM_POINTER messages never reach the window procs. The Win32 pointer layer owns
/// a raw mouse registration instead: WM_INPUT -> GetCursorPos -> client DIPs.
fn register_raw_mouse(top: Hwnd) {
    let device = RawInputDevice {
        usage_page: HID_USAGE_PAGE_GENERIC,
        usage: HID_USAGE_GENERIC_MOUSE,
        flags: RIDEV_INPUTSINK,
        target: top,
    };
    let ok = unsafe {
        RegisterRawInputDevices(&device, 1, std::mem::size_of::<RawInputDevice>() as u32)
    };
    if ok == 0 {
        eprintln!("chrome: RegisterRawInputDevices failed");
    }
}

unsafe fn handle_raw_input(hwnd: Hwnd, lparam: LParam) {
    let header_size = std::mem::size_of::<RawInputHeader>() as u32;
    let mut size = 0u32;
    if GetRawInputData(
        lparam as *mut c_void,
        RID_INPUT,
        std::ptr::null_mut(),
        &mut size,
        header_size,
    ) != 0
    {
        return;
    }
    if size < std::mem::size_of::<RawInput>() as u32 || size > 512 {
        return;
    }
    let mut buffer = [0u8; 512];
    let mut written = size;
    let copied = GetRawInputData(
        lparam as *mut c_void,
        RID_INPUT,
        buffer.as_mut_ptr() as *mut c_void,
        &mut written,
        header_size,
    );
    if copied != written || written > 512 {
        return;
    }
    let raw = &*(buffer.as_ptr() as *const RawInput);
    if raw.header.kind != 0 {
        return; // mouse only
    }
    if GetForegroundWindow() != hwnd {
        return;
    }
    let mut point = Point::default();
    if GetCursorPos(&mut point) == 0 {
        return;
    }
    let mut rect = Rect {
        left: 0,
        top: 0,
        right: 0,
        bottom: 0,
    };
    if GetClientRect(hwnd, &mut rect) == 0 {
        return;
    }
    let mut client = point;
    if ScreenToClient(hwnd, &mut client) == 0 {
        return;
    }
    if client.x < 0 || client.y < 0 || client.x >= rect.right || client.y >= rect.bottom {
        return;
    }
    let flags = raw.mouse.button_flags;
    let kind = if flags & RI_MOUSE_LEFT_BUTTON_DOWN != 0 {
        0
    } else if flags & RI_MOUSE_LEFT_BUTTON_UP != 0 {
        2
    } else {
        1
    };
    let scale = current_scale();
    let (x, y) = (client.x as f64 / scale, client.y as f64 / scale);
    eprintln!("raw kind {kind} {x:.1},{y:.1}");
    POINTER.with(|slot| {
        let borrow = slot.borrow();
        if let Some(handler) = borrow.as_ref() {
            handler(kind, x, y);
        }
    });
}

/// The WinUI 3 XAML content lives in a DesktopChildSiteBridge child HWND and all pointer
/// input goes there, not to the top-level window. The input-site HWND appears a frame later.
/// Subclass both; returns true once both are hooked.
fn hook_xaml_child(top: Hwnd) -> bool {
    let bridge_class = wide(XAML_CHILD_CLASS);
    let bridge = unsafe {
        FindWindowExW(
            top,
            std::ptr::null_mut(),
            bridge_class.as_ptr(),
            std::ptr::null(),
        )
    };
    if bridge.is_null() {
        eprintln!("chrome: {XAML_CHILD_CLASS} not found");
        return false;
    }
    let mut complete = true;
    unsafe {
        if SetWindowSubclass(bridge, Some(child_proc), 2, 0) == 0 {
            eprintln!("chrome: {XAML_CHILD_CLASS} subclass failed");
            complete = false;
        }
    }

    let input_class = wide("InputSiteWindowClass");
    let mut input = unsafe {
        FindWindowExW(
            bridge,
            std::ptr::null_mut(),
            input_class.as_ptr(),
            std::ptr::null(),
        )
    };
    if input.is_null() {
        input = unsafe {
            FindWindowExW(
                top,
                std::ptr::null_mut(),
                input_class.as_ptr(),
                std::ptr::null(),
            )
        };
    }
    if input.is_null() {
        eprintln!("chrome: InputSiteWindowClass not found");
        return false;
    }
    unsafe {
        if SetWindowSubclass(input, Some(child_proc), 3, 0) == 0 {
            eprintln!("chrome: InputSiteWindowClass subclass failed");
            complete = false;
        }
    }
    complete
}

unsafe extern "system" fn child_proc(
    hwnd: Hwnd,
    msg: u32,
    wparam: WParam,
    lparam: LParam,
    id: usize,
    _data: usize,
) -> LResult {
    match msg {
        WM_POINTERDOWN => {
            eprintln!("child ptr down");
            if dispatch_pointer_at(0, hwnd, wparam) {
                unsafe {
                    SetCapture(hwnd);
                }
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_POINTERUPDATE => {
            if dispatch_pointer_at(1, hwnd, wparam) {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_POINTERUP => {
            let handled = dispatch_pointer_at(2, hwnd, wparam);
            if unsafe { GetCapture() } == hwnd {
                unsafe {
                    ReleaseCapture();
                }
            }
            if handled {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_POINTERLEAVE => {
            dispatch_pointer(3, hwnd, lparam);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_SETCURSOR => {
            let hit = (lparam as u32 & 0xffff) as u16 as i16 as i32;
            if hit == HTCLIENT {
                unsafe {
                    SetCursor(LoadCursorW(std::ptr::null_mut(), IDC_IBEAM));
                }
                return 1;
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_LBUTTONDOWN => {
            let handled = dispatch_pointer(0, hwnd, lparam);
            if handled {
                unsafe {
                    SetCapture(hwnd);
                }
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_MOUSEMOVE => {
            if dispatch_pointer(1, hwnd, lparam) {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_LBUTTONUP => {
            let handled = dispatch_pointer(2, hwnd, lparam);
            if unsafe { GetCapture() } == hwnd {
                unsafe {
                    ReleaseCapture();
                }
            }
            if handled {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_NCDESTROY => {
            unsafe {
                RemoveWindowSubclass(hwnd, Some(child_proc), id);
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        _ => {
            if is_input_message(msg) {
                eprintln!("child msg {msg:#06x}");
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
    }
}

fn center_in_work_area(top: Hwnd) {
    unsafe {
        let mut work = Rect { left: 0, top: 0, right: 0, bottom: 0 };
        if SystemParametersInfoW(SPI_GETWORKAREA, 0, &mut work as *mut Rect as *mut c_void, 0) == 0 {
            return;
        }
        let mut rect = Rect { left: 0, top: 0, right: 0, bottom: 0 };
        if GetWindowRect(top, &mut rect) == 0 {
            return;
        }
        let width = rect.right - rect.left;
        let height = rect.bottom - rect.top;
        let x = work.left + ((work.right - work.left - width) / 2).max(0);
        let y = work.top + ((work.bottom - work.top - height) / 2).max(0);
        SetWindowPos(top, std::ptr::null_mut(), x, y, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
    }
}

fn fallback_remove_caption(hwnd: Hwnd) {
    unsafe {
        let style = GetWindowLongPtrW(hwnd, GWL_STYLE) as u32;
        let style = style & !WS_CAPTION;
        SetWindowLongPtrW(hwnd, GWL_STYLE, style as isize);
        SetWindowPos(
            hwnd,
            std::ptr::null_mut(),
            0,
            0,
            0,
            0,
            SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED,
        );
    }
}

fn create_drag_bar(top: Hwnd) -> (Hwnd, bool) {
    let class = wide(DRAG_CLASS_NAME);
    REGISTER_DRAG_CLASS.call_once(|| unsafe {
        let instance = GetModuleHandleW(std::ptr::null());
        let cursor = LoadCursorW(std::ptr::null_mut(), 32512 as *const u16); // IDC_ARROW
        let class = WndClassW {
            style: 0,
            wnd_proc: Some(drag_proc),
            cls_extra: 0,
            wnd_extra: 0,
            instance,
            icon: std::ptr::null_mut(),
            cursor,
            background: std::ptr::null_mut(),
            menu_name: std::ptr::null(),
            class_name: class.as_ptr(),
        };
        if RegisterClassW(&class) == 0 {
            eprintln!("chrome: RegisterClassW failed");
        }
    });
    let empty = wide("");
    let instance = unsafe { GetModuleHandleW(std::ptr::null()) };
    let child = unsafe {
        CreateWindowExW(
            WS_EX_LAYERED,
            class.as_ptr(),
            empty.as_ptr(),
            WS_CHILD | WS_VISIBLE,
            0,
            0,
            1,
            1,
            top,
            std::ptr::null_mut(),
            instance,
            std::ptr::null_mut(),
        )
    };
    if !child.is_null() {
        unsafe {
            SetLayeredWindowAttributes(child, 0, 1, LWA_ALPHA);
        }
        return (child, false);
    }
    eprintln!(
        "chrome: layered child drag bar failed ({}); trying owned popup",
        unsafe { GetLastError() }
    );
    let popup = unsafe {
        CreateWindowExW(
            WS_EX_LAYERED | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW,
            class.as_ptr(),
            empty.as_ptr(),
            WS_POPUP | WS_VISIBLE,
            100,
            100,
            1,
            1,
            top, // owner
            std::ptr::null_mut(),
            instance,
            std::ptr::null_mut(),
        )
    };
    if popup.is_null() {
        eprintln!(
            "chrome: CreateWindowExW(drag popup) failed ({})",
            unsafe { GetLastError() }
        );
    } else {
        unsafe {
            SetLayeredWindowAttributes(popup, 0, 1, LWA_ALPHA);
        }
    }
    (popup, true)
}

fn reposition(top: Hwnd) {
    let Some(chrome) = CHROME.with(|slot| {
        slot.borrow()
            .as_ref()
            .map(|chrome| (chrome.drag, chrome.popup))
    }) else {
        return;
    };
    let (drag, popup) = chrome;
    if drag.is_null() {
        return;
    }
    unsafe {
        let mut rect = Rect {
            left: 0,
            top: 0,
            right: 0,
            bottom: 0,
        };
        if GetClientRect(top, &mut rect) == 0 {
            return;
        }
        let panel_scale = f32::from_bits(UI_SCALE.load(Ordering::Relaxed)) as f64;
        let scale = if panel_scale > 0.0 {
            panel_scale
        } else {
            let dpi = GetDpiForWindow(top).max(96) as f64;
            dpi / 96.0
        };
        let header = (HEADER_DIP * scale).round() as i32;
        // Cover the whole header: the DragBar doubles as the caption hit layer (WM_NCHITTEST
        // splits it into drag / minimize / maximize / close) because the XAML pointer input is
        // not DPI-scaled by the reactor at 200%.
        let width = (rect.right - rect.left).max(1);
        let (x, y) = if popup {
            let mut origin = Point { x: 0, y: 0 };
            if ClientToScreen(top, &mut origin) == 0 {
                return;
            }
            (origin.x, origin.y)
        } else {
            (0, 0)
        };
        SetWindowPos(
            drag,
            std::ptr::null_mut(), // HWND_TOP
            x,
            y,
            width,
            header.max(1),
            SWP_NOACTIVATE | SWP_SHOWWINDOW,
        );
    }
}

fn is_input_message(msg: u32) -> bool {
    matches!(
        msg,
        0x0100..=0x0109 | 0x0200..=0x020E | 0x0240..=0x0250 | 0x02A3
    )
}

fn current_scale() -> f64 {
    let bits = UI_SCALE.load(Ordering::Relaxed);
    let scale = f32::from_bits(bits) as f64;
    if scale > 0.0 {
        return scale;
    }
    unsafe {
        let top = TOP_HWND.load(Ordering::Relaxed) as Hwnd;
        if top.is_null() {
            return 1.0;
        }
        (GetDpiForWindow(top).max(96) as f64) / 96.0
    }
}

fn client_point(lparam: LParam) -> (f64, f64) {
    let x = (lparam as u32 & 0xffff) as u16 as i16 as i32 as f64;
    let y = ((lparam as u32 >> 16) & 0xffff) as u16 as i16 as i32 as f64;
    (x, y)
}

/// Forwards a physical client point to the app as DIPs (the reactor's XAML input is not
/// DPI-scaled at 200%, so the terminal/palette pointer lives here instead).
fn dispatch_pointer(kind: u32, _hwnd: Hwnd, lparam: LParam) -> bool {
    let (x, y) = match kind {
        3 => (0.0, 0.0),
        _ => client_point(lparam),
    };
    let scale = current_scale();
    let (x, y) = (x / scale, y / scale);
    POINTER.with(|slot| {
        let borrow = slot.borrow();
        if let Some(handler) = borrow.as_ref() {
            handler(kind, x, y)
        } else {
            false
        }
    })
}

/// Converts a WM_POINTER message's screen position to client DIPs for the app pointer layer.
fn dispatch_pointer_at(kind: u32, hwnd: Hwnd, wparam: WParam) -> bool {
    let id = (wparam & 0xffff) as u32;
    let mut info = PointerInfo::default();
    if unsafe { GetPointerInfo(id, &mut info) } == 0 {
        return false;
    }
    let mut point = info.pt_pixel_location;
    if unsafe { ScreenToClient(hwnd, &mut point) } == 0 {
        return false;
    }
    let scale = current_scale();
    let (x, y) = (point.x as f64 / scale, point.y as f64 / scale);
    POINTER.with(|slot| {
        let borrow = slot.borrow();
        if let Some(handler) = borrow.as_ref() {
            handler(kind, x, y)
        } else {
            false
        }
    })
}

unsafe extern "system" fn chrome_proc(
    hwnd: Hwnd,
    msg: u32,
    wparam: WParam,
    lparam: LParam,
    _id: usize,
    _data: usize,
) -> LResult {
    match msg {
        WM_ACTIVATE => {
            let active = (wparam as u32 & 0xffff) != 0; // WA_INACTIVE
            if active {
                // Focus after the activation messages have settled.
                unsafe {
                    PostMessageW(hwnd, WM_APP_FOCUS, 0, 0);
                }
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_SETFOCUS => {
            unsafe {
                PostMessageW(hwnd, WM_APP_FOCUS, 0, 0);
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_APP_FOCUS => {
            ACTIVATION_FOCUS.with(|slot| {
                if let Some(focus) = slot.borrow().as_ref() {
                    let _ = focus.request_focus();
                }
            });
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_APP_PRESENTER => {
            apply_presenter(hwnd);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_TIMER => {
            if wparam == TIMER_HOOK && hook_xaml_child(hwnd) {
                unsafe {
                    KillTimer(hwnd, TIMER_HOOK);
                }
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_SIZE | WM_MOVE | WM_WINDOWPOSCHANGED | WM_DPICHANGED => {
            reposition(hwnd);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_MOUSELEAVE => {
            dispatch_pointer(3, hwnd, lparam);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_SETCURSOR => {
            let hit = (lparam as u32 & 0xffff) as u16 as i16 as i32;
            if hit == HTCLIENT {
                unsafe {
                    SetCursor(LoadCursorW(std::ptr::null_mut(), IDC_IBEAM));
                }
                return 1;
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_LBUTTONDOWN => {
            let handled = dispatch_pointer(0, hwnd, lparam);
            if handled {
                unsafe {
                    SetCapture(hwnd);
                }
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_MOUSEMOVE => {
            let mut track = TrackMouseEventData {
                cb_size: std::mem::size_of::<TrackMouseEventData>() as u32,
                flags: TME_LEAVE,
                track: hwnd,
                hover_time: 0,
            };
            unsafe {
                TrackMouseEvent(&mut track);
            }
            if dispatch_pointer(1, hwnd, lparam) {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_LBUTTONUP => {
            let handled = dispatch_pointer(2, hwnd, lparam);
            if unsafe { GetCapture() } == hwnd {
                unsafe {
                    ReleaseCapture();
                }
            }
            if handled {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_POINTERDOWN => {
            eprintln!("ptr down");
            if dispatch_pointer_at(0, hwnd, wparam) {
                unsafe {
                    SetCapture(hwnd);
                }
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_POINTERUPDATE => {
            if dispatch_pointer_at(1, hwnd, wparam) {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_POINTERUP => {
            let handled = dispatch_pointer_at(2, hwnd, wparam);
            if unsafe { GetCapture() } == hwnd {
                unsafe {
                    ReleaseCapture();
                }
            }
            if handled {
                0
            } else {
                unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
            }
        }
        WM_POINTERLEAVE => {
            dispatch_pointer(3, hwnd, lparam);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_INPUT => {
            unsafe { handle_raw_input(hwnd, lparam) };
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_COPYDATA => {
            let data = unsafe { &*(lparam as *const CopyDataStruct) };
            let argument = if data.size > 0 && !data.pointer.is_null() {
                String::from_utf8_lossy(unsafe {
                    std::slice::from_raw_parts(data.pointer as *const u8, data.size as usize)
                })
                .to_string()
            } else {
                String::new()
            };
            eprintln!("toast invoked (forwarded) argument={argument:?}");
            activate();
            1
        }
        WM_APP_TOAST => {
            eprintln!("toast invoked (forwarded)");
            activate();
            0
        }
        WM_NCDESTROY => {
            unsafe {
                RemoveWindowSubclass(hwnd, Some(chrome_proc), 1);
            }
            CHROME.with(|slot| *slot.borrow_mut() = None);
            TOP_HWND.store(0, Ordering::Relaxed);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        _ => {
            if is_input_message(msg) {
                eprintln!("top msg {msg:#06x}");
            }
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
    }
}

fn send_hover(cell: u32) {
    if HOVER_CELL.swap(cell, Ordering::Relaxed) == cell {
        return;
    }
    HOVER.with(|slot| {
        if let Some(callback) = slot.borrow().as_ref() {
            callback(cell);
        }
    });
}

unsafe extern "system" fn drag_proc(
    hwnd: Hwnd,
    msg: u32,
    wparam: WParam,
    lparam: LParam,
) -> LResult {
    match msg {
        WM_NCHITTEST => {
            let mut point = Point {
                x: (lparam as u32 & 0xffff) as u16 as i16 as i32,
                y: ((lparam as u32 >> 16) & 0xffff) as u16 as i16 as i32,
            };
            unsafe {
                ScreenToClient(hwnd, &mut point);
            }
            let mut rect = Rect { left: 0, top: 0, right: 0, bottom: 0 };
            let ok = unsafe { GetClientRect(hwnd, &mut rect) };
            let panel_scale = f32::from_bits(UI_SCALE.load(Ordering::Relaxed)) as f64;
            let scale = if panel_scale > 0.0 { panel_scale } else { 1.0 };
            let one = (CAPTION_BUTTON_DIP * scale).round() as i32;
            let caption = one * CAPTION_BUTTONS as i32;
            if ok != 0 && point.x >= rect.right - caption {
                let from_right = rect.right - point.x;
                return if from_right <= one {
                    HTCLOSE
                } else if from_right <= one * 2 {
                    HTMAXBUTTON
                } else {
                    HTMINBUTTON
                };
            }
            HTCAPTION
        }
        WM_MOUSEACTIVATE => MA_ACTIVATE,
        WM_NCLBUTTONDOWN | WM_NCLBUTTONUP | WM_NCLBUTTONDBLCLK | WM_NCRBUTTONDOWN
        | WM_NCRBUTTONUP => {
            if msg == WM_NCLBUTTONDOWN {
                let hit = wparam as LResult;
                if hit == HTMINBUTTON {
                    minimize();
                    return 0;
                }
                if hit == HTMAXBUTTON {
                    maximize();
                    return 0;
                }
                if hit == HTCLOSE {
                    close();
                    return 0;
                }
            }
            let mut target = unsafe { GetWindow(hwnd, 4) }; // GW_OWNER
            if target.is_null() {
                target = unsafe { GetParent(hwnd) };
            }
            if !target.is_null() {
                unsafe {
                    SendMessageW(target, msg, wparam, lparam);
                }
            }
            0
        }
        WM_NCMOUSEMOVE => {
            let hit = wparam as LResult;
            let cell = if hit == HTMINBUTTON {
                1
            } else if hit == HTMAXBUTTON {
                2
            } else if hit == HTCLOSE {
                3
            } else {
                0
            };
            send_hover(cell);
            let mut track = TrackMouseEventData {
                cb_size: std::mem::size_of::<TrackMouseEventData>() as u32,
                flags: TME_LEAVE | TME_NONCLIENT,
                track: hwnd,
                hover_time: 0,
            };
            unsafe {
                TrackMouseEvent(&mut track);
            }
            0
        }
        WM_NCMOUSELEAVE => {
            send_hover(0);
            0
        }
        WM_MOUSEMOVE => {
            let mut rect = Rect {
                left: 0,
                top: 0,
                right: 0,
                bottom: 0,
            };
            if unsafe { GetClientRect(hwnd, &mut rect) } != 0 {
                let x = (lparam as u32 & 0xffff) as u16 as i16 as i32;
                let scale = current_scale();
                let one = (CAPTION_BUTTON_DIP * scale).round() as i32;
                let caption = one * CAPTION_BUTTONS as i32;
                let cell = if x >= rect.right - caption {
                    let from_right = rect.right - x;
                    if from_right <= one {
                        3
                    } else if from_right <= one * 2 {
                        2
                    } else {
                        1
                    }
                } else {
                    0
                };
                send_hover(cell);
            }
            let mut track = TrackMouseEventData {
                cb_size: std::mem::size_of::<TrackMouseEventData>() as u32,
                flags: TME_LEAVE,
                track: hwnd,
                hover_time: 0,
            };
            unsafe {
                TrackMouseEvent(&mut track);
            }
            0
        }
        WM_MOUSELEAVE => {
            send_hover(0);
            0
        }
        WM_PAINT => {
            unsafe {
                ValidateRect(hwnd, std::ptr::null());
            }
            0
        }
        WM_ERASEBKGND => 1,
        _ => unsafe { DefWindowProcW(hwnd, msg, wparam, lparam) },
    }
}

pub fn minimize() {
    let hwnd = TOP_HWND.load(Ordering::Relaxed) as Hwnd;
    if !hwnd.is_null() {
        unsafe {
            ShowWindow(hwnd, SW_MINIMIZE);
        }
    }
}

/// Notification click activation: bring the window back and re-request the keyboard focus.
pub fn activate() {
    let hwnd = TOP_HWND.load(Ordering::Relaxed) as Hwnd;
    if hwnd.is_null() {
        return;
    }
    unsafe {
        if IsIconic(hwnd) != 0 {
            ShowWindow(hwnd, SW_RESTORE);
        }
        let foreground = SetForegroundWindow(hwnd);
        eprintln!("toast: SetForegroundWindow {foreground}");
        PostMessageW(hwnd, WM_APP_FOCUS, 0, 0);
    }
}

pub fn maximize() {
    let hwnd = TOP_HWND.load(Ordering::Relaxed) as Hwnd;
    if !hwnd.is_null() {
        unsafe {
            if IsZoomed(hwnd) != 0 {
                ShowWindow(hwnd, SW_RESTORE);
            } else {
                ShowWindow(hwnd, SW_MAXIMIZE);
            }
        }
    }
}

pub fn close() {
    let hwnd = TOP_HWND.load(Ordering::Relaxed) as Hwnd;
    if !hwnd.is_null() {
        unsafe {
            PostMessageW(hwnd, WM_CLOSE, 0, 0);
        }
    }
}
