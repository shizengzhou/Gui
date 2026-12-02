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
const WM_MOUSEACTIVATE: u32 = 0x0021;
const WM_PAINT: u32 = 0x000F;
const WM_ERASEBKGND: u32 = 0x0014;
const WM_CLOSE: u32 = 0x0010;
const WM_APP_FOCUS: u32 = 0x8001;
const WM_APP_PRESENTER: u32 = 0x8002;

const HTCAPTION: LResult = 2;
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
struct Point {
    x: i32,
    y: i32,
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
}

static TOP_HWND: AtomicIsize = AtomicIsize::new(0);
static UI_SCALE: AtomicU32 = AtomicU32::new(0); // rasterization scale from the XAML panel, f32 bits
static REGISTER_DRAG_CLASS: Once = Once::new();

const HEADER_DIP: f64 = 38.0;
const CAPTION_BUTTON_DIP: f64 = 46.0;
const CAPTION_BUTTONS: f64 = 3.0;

const DRAG_CLASS_NAME: &str = "GuiSpikeDragBar";

fn wide(text: &str) -> Vec<u16> {
    text.encode_utf16().chain(std::iter::once(0)).collect()
}

pub fn install(top: Hwnd, focus: ElementRef<TextBox>) {
    if top.is_null() {
        eprintln!("chrome: no window handle");
        return;
    }
    TOP_HWND.store(top as isize, Ordering::Relaxed);
    ACTIVATION_FOCUS.with(|slot| {
        *slot.borrow_mut() = Some(focus);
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
        WM_SIZE | WM_MOVE | WM_WINDOWPOSCHANGED | WM_DPICHANGED => {
            reposition(hwnd);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        WM_NCDESTROY => {
            unsafe {
                RemoveWindowSubclass(hwnd, Some(chrome_proc), 1);
            }
            CHROME.with(|slot| *slot.borrow_mut() = None);
            TOP_HWND.store(0, Ordering::Relaxed);
            unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) }
        }
        _ => unsafe { DefSubclassProc(hwnd, msg, wparam, lparam) },
    }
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
