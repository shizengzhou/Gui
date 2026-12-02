//! Win2D renderer hosted by a reactor `SwapChainPanel`.
//!
//! The panel expects an `IDXGISwapChain`; Win2D's `CanvasSwapChain` exposes its native swap chain
//! through the internal `ICanvasResourceWrapperNative` interface.

use crate::ghostty::Terminal;
use crate::win2d;
use crate::win2d_native::ICanvasResourceWrapperNative;
use windows_core::{GUID, IUnknown, Interface};

const IDXGISWAPCHAIN_IID: GUID = GUID::from_u128(0x310D36A0_D2E7_4C0A_AA04_6A9D23B8886A);

struct RowCache {
    text: String,
    layout: win2d::CanvasTextLayout,
}

pub struct Win2dRenderer {
    device: win2d::CanvasDevice,
    format: win2d::CanvasTextFormat,
    chain: Option<win2d::CanvasSwapChain>,
    target: Option<win2d::CanvasRenderTarget>,
    layouts: Vec<Option<RowCache>>,
    settle: u32,
    pub width: f32,
    pub height: f32,
    pub dpi: f32,
    pub cell_w: f32,
    pub cell_h: f32,
}

impl Win2dRenderer {
    pub fn new(font_size: f32) -> windows_core::Result<Self> {
        let device = win2d::CanvasDevice::new()?;
        let format = win2d::CanvasTextFormat::new()?;
        format.SetFontFamily("Consolas")?;
        format.SetFontSize(font_size)?;
        format.SetWordWrapping(win2d::CanvasWordWrapping::NoWrap)?;
        Ok(Self {
            device,
            format,
            chain: None,
            target: None,
            layouts: Vec::new(),
            settle: 0,
            width: 0.0,
            height: 0.0,
            dpi: 96.0,
            // Measured from Consolas at the same sizes as the windows-canvas path.
            cell_w: font_size * 0.55,
            cell_h: font_size * 1.171,
        })
    }

    pub fn needs_paint(&self) -> bool {
        self.target.is_none()
    }

    pub fn grid_size(&self) -> (u16, u16) {
        (
            ((self.width / self.cell_w).floor() as u16).clamp(1, 500),
            ((self.height / self.cell_h).floor() as u16).clamp(1, 500),
        )
    }

    pub fn set_metrics(
        &mut self,
        panel: &windows_reactor::ElementRef<windows_reactor::SwapChainPanel>,
        width: f64,
        height: f64,
        scale: f32,
    ) -> windows_core::Result<()> {
        let width = width as f32;
        let height = height as f32;
        let dpi = 96.0 * scale.max(f32::EPSILON);
        if width < 1.0 || height < 1.0 {
            return Ok(());
        }
        if self.chain.is_some()
            && (self.width - width).abs() < 0.5
            && (self.height - height).abs() < 0.5
            && (self.dpi - dpi).abs() < 0.5
        {
            return Ok(());
        }

        let creator = self.device.cast::<win2d::ICanvasResourceCreator>()?;
        let chain =
            win2d::CanvasSwapChain::CreateWithWidthAndHeightAndDpi(&creator, width, height, dpi)?;
        let native = unsafe { native_swapchain(&chain, &self.device, dpi)? };
        let _ = panel.request_set_swap_chain(native, |result| {
            eprintln!("swapchain set {result:?}");
        });
        self.chain = Some(chain);
        self.target = None;
        self.settle = 0;
        self.layouts.clear();
        self.width = width;
        self.height = height;
        self.dpi = dpi;
        eprintln!("win2d surface {width}x{height} dips dpi {dpi}");
        Ok(())
    }

    pub fn draw(
        &mut self,
        term: &mut Terminal,
        dirty: bool,
        selection: Option<((u16, u16), (u16, u16))>,
        palette: Option<((f32, f32, f32, f32), usize, Option<usize>)>,
    ) -> windows_core::Result<()> {
        let Some(chain) = self.chain.clone() else {
            return Ok(());
        };
        let black = win2d::Color {
            a: 255,
            r: 0,
            g: 0,
            b: 0,
        };
        let text = win2d::Color {
            a: 255,
            r: 222,
            g: 226,
            b: 230,
        };
        let cursor = win2d::Color {
            a: 110,
            r: 120,
            g: 180,
            b: 255,
        };
        let selection_color = win2d::Color {
            a: 90,
            r: 58,
            g: 110,
            b: 165,
        };
        let creator = self.device.cast::<win2d::ICanvasResourceCreator>()?;

        let repaint = dirty || self.target.is_none();
        if repaint {
            let target = match self.target.clone() {
                Some(target) => target,
                None => {
                    let target = win2d::CanvasRenderTarget::CreateWithWidthAndHeightAndDpi(
                        &creator,
                        self.width,
                        self.height,
                        self.dpi,
                    )?;
                    self.target = Some(target.clone());
                    target
                }
            };
            let session = target.CreateDrawingSession()?;
            session.Clear(black)?;

            if let Some((anchor, cursor_cell)) = selection {
                let (ax, ay) = anchor;
                let (bx, by) = cursor_cell;
                let (x0, y0) = (ax.min(bx), ay.min(by));
                let (x1, y1) = (ax.max(bx), ay.max(by));
                let rows = term.rows_count;
                let cols = term.cols;
                let last_row = y1.min(rows.saturating_sub(1));
                for row in y0..=last_row {
                    let start = if row == y0 { x0 } else { 0 };
                    let end = if row == y1 {
                        x1.saturating_add(1)
                    } else {
                        cols
                    };
                    let end = end.min(cols);
                    if end > start {
                        let rect = win2d::Rect {
                            x: start as f32 * self.cell_w,
                            y: row as f32 * self.cell_h,
                            width: (end - start) as f32 * self.cell_w,
                            height: self.cell_h,
                        };
                        let _ = session.FillRectangleWithColor(rect, selection_color);
                    }
                }
            }

            let cell_h = self.cell_h;
            let width = self.width;
            let format = self.format.clone();
            let layouts = &mut self.layouts;
            term.for_each_row(|row, row_text| {
                let index = row as usize;
                if layouts.len() <= index {
                    layouts.resize_with(index + 1, || None);
                }
                let stale = layouts[index]
                    .as_ref()
                    .map_or(true, |cache| cache.text != row_text);
                if stale {
                    layouts[index] = win2d::CanvasTextLayout::Create(
                        &creator,
                        row_text,
                        &format,
                        width,
                        cell_h,
                    )
                    .ok()
                    .map(|layout| RowCache {
                        text: row_text.to_string(),
                        layout,
                    });
                }
                if let Some(cache) = &layouts[index] {
                    let _ = session.DrawTextLayoutAtCoordsWithColor(
                        &cache.layout,
                        0.0,
                        row as f32 * cell_h,
                        text,
                    );
                }
            });
            if let Some(position) = term.cursor() {
                let rect = win2d::Rect {
                    x: position.viewport_x as f32 * self.cell_w,
                    y: position.viewport_y as f32 * self.cell_h,
                    width: self.cell_w,
                    height: self.cell_h,
                };
                let _ = session.FillRectangleWithColor(rect, cursor);
            }

            if let Some(((px, py, pw, ph), selected, hover)) = palette {
                let background = win2d::Color {
                    a: 246,
                    r: 30,
                    g: 30,
                    b: 30,
                };
                let selected_bg = win2d::Color {
                    a: 255,
                    r: 38,
                    g: 79,
                    b: 120,
                };
                let hover_bg = win2d::Color {
                    a: 255,
                    r: 48,
                    g: 48,
                    b: 52,
                };
                let palette_text = win2d::Color {
                    a: 255,
                    r: 232,
                    g: 232,
                    b: 232,
                };
                let rect = win2d::Rect {
                    x: px,
                    y: py,
                    width: pw,
                    height: ph,
                };
                let _ = session.FillRectangleWithColor(rect, background);

                for (index, label) in crate::PALETTE_ROWS.iter().enumerate() {
                    let row_y = py + crate::PALETTE_PAD + index as f32 * crate::PALETTE_ROW;
                    let row_rect = win2d::Rect {
                        x: px + 4.0,
                        y: row_y,
                        width: pw - 8.0,
                        height: crate::PALETTE_ROW,
                    };
                    if selected == index {
                        let _ = session.FillRectangleWithColor(row_rect, selected_bg);
                    } else if hover == Some(index) {
                        let _ = session.FillRectangleWithColor(row_rect, hover_bg);
                    }
                    if let Ok(layout) = win2d::CanvasTextLayout::Create(
                        &creator,
                        label,
                        &format,
                        pw - 32.0,
                        crate::PALETTE_ROW,
                    ) {
                        let _ = session.DrawTextLayoutAtCoordsWithColor(
                            &layout,
                            px + 16.0,
                            row_y + 8.0,
                            palette_text,
                        );
                    }
                }
            }
            drop(session);
        }

        if !repaint && self.settle == 0 {
            // Both swap-chain buffers already carry the cached frame; presenting again is enough.
            chain.PresentWithSyncInterval(0)?;
            return Ok(());
        }

        let target = self
            .target
            .as_ref()
            .expect("render target initialized above");
        let session = chain.CreateDrawingSession(black)?;
        let _ = session.DrawImageAtOrigin(target);
        drop(session);
        chain.PresentWithSyncInterval(0)?;
        self.settle = if repaint { 1 } else { self.settle - 1 };
        Ok(())
    }
}

unsafe fn native_swapchain(
    chain: &win2d::CanvasSwapChain,
    device: &win2d::CanvasDevice,
    dpi: f32,
) -> windows_core::Result<IUnknown> {
    let wrapper = chain.cast::<ICanvasResourceWrapperNative>()?;
    let device = device.cast::<win2d::ICanvasDevice>()?;
    let mut raw = std::ptr::null_mut();
    let hr = unsafe {
        wrapper.GetNativeResource(
            windows_core::Interface::as_raw(&device),
            dpi,
            &IDXGISWAPCHAIN_IID,
            &mut raw,
        )
    };
    hr.ok()?;
    unsafe { windows_core::imp::from_abi(raw) }
}
