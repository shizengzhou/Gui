//! P0 spike: reactor window -> ConPTY (cmd.exe) -> libghostty-vt -> Win2D or windows-canvas.
//! Experimental code; not part of the shipping app.

use std::cell::RefCell;
use std::rc::Rc;
use std::sync::atomic::Ordering;
use std::time::{Duration, Instant};

use portable_pty::CommandBuilder;
use windows_reactor::*;

#[cfg(feature = "canvas")]
use windows_canvas::{animated_canvas, ColorF, DrawContext, Rect};
#[cfg(feature = "canvas")]
use windows_text::{TextFormat, TextLayout, WordWrapping};

#[path = "../ref/appwindow.rs"]
mod appwindow;

#[cfg(not(feature = "canvas"))]
#[path = "../ref/win2d.rs"]
mod win2d;
#[cfg(not(feature = "canvas"))]
mod win2d_native;
#[cfg(not(feature = "canvas"))]
mod win2d_renderer;

mod chrome;
mod ghostty;
mod pty;

use ghostty::Terminal;
#[cfg(not(feature = "canvas"))]
use win2d_renderer::Win2dRenderer;

const FONT_FAMILY: &str = "Consolas";
const FONT_SIZE: f32 = 16.0;
const TITLE: &str = "Gui spike - reactor/ConPTY/ghostty";

#[derive(Clone, Copy)]
enum Message {
    Focus,
    Chrome,
}

struct Core {
    term: Terminal,
    pty: pty::PtySession,
    grid: (u16, u16),
    frames: u64,
    last_stat: Instant,
    last_bytes: u64,
    fps: f32,
    mbps: f32,
    scale: f32,
    composing: bool,
    base_text: String,
    sink_text: String,
    ime_sink: Option<ElementRef<TextBox>>,
    pending_ime: u32,
    parsed: u64,
    dirty_frames: u64,
    #[cfg(feature = "canvas")]
    format: TextFormat,
    #[cfg(feature = "canvas")]
    overlay: TextFormat,
    #[cfg(feature = "canvas")]
    cell_w: f32,
    #[cfg(feature = "canvas")]
    cell_h: f32,
    #[cfg(not(feature = "canvas"))]
    win2d: Win2dRenderer,
}

impl Core {
    fn new() -> Result<Self, String> {
        let emit = std::env::var("SPIKE_EMIT").is_ok();
        let (cols, rows) = if emit { (200, 50) } else { (80, 24) };
        let term = Terminal::new(cols, rows).map_err(|error| format!("terminal: {error}"))?;
        let pty = if emit {
            let mut command = CommandBuilder::new("cmd.exe");
            command.env("TERM", "xterm-256color");
            command.arg("/c");
            command.arg(r"D:/source/repos/Gui-spike/tests/perf-emitter/bin/Release/net10.0/emit.exe");
            command.arg("16");
            command.arg(r"D:/source/repos/Gui-spike/spike/canvas_result.txt");
            pty::PtySession::spawn_with(cols, rows, command)
        } else {
            pty::PtySession::spawn(cols, rows)
        }
        .map_err(|error| format!("pty: {error}"))?;

        let font_size = std::env::var("SPIKE_FONT")
            .ok()
            .and_then(|value| value.parse::<f32>().ok())
            .unwrap_or(FONT_SIZE);

        #[cfg(feature = "canvas")]
        let (format, overlay, cell_w, cell_h) = {
            let format =
                TextFormat::new(FONT_FAMILY, font_size).with_word_wrapping(WordWrapping::NoWrap);
            let overlay =
                TextFormat::new(FONT_FAMILY, 12.0).with_word_wrapping(WordWrapping::NoWrap);
            let layout = TextLayout::new("M", &format, 4096.0, 4096.0);
            let metrics = layout.metrics();
            (format, overlay, metrics.width.max(4.0), metrics.height.max(8.0))
        };

        #[cfg(not(feature = "canvas"))]
        let win2d =
            Win2dRenderer::new(font_size).map_err(|error| format!("win2d: {error:?}"))?;

        Ok(Self {
            term,
            pty,
            grid: (cols, rows),
            frames: 0,
            last_stat: Instant::now(),
            last_bytes: 0,
            fps: 0.0,
            mbps: 0.0,
            scale: 0.0,
            composing: false,
            base_text: String::new(),
            sink_text: String::new(),
            ime_sink: None,
            pending_ime: 0,
            parsed: 0,
            dirty_frames: 0,
            #[cfg(feature = "canvas")]
            format,
            #[cfg(feature = "canvas")]
            overlay,
            #[cfg(feature = "canvas")]
            cell_w,
            #[cfg(feature = "canvas")]
            cell_h,
            #[cfg(not(feature = "canvas"))]
            win2d,
        })
    }

    fn log_stats(&mut self) {
        self.frames += 1;
        let elapsed = self.last_stat.elapsed().as_secs_f32();
        if elapsed < 1.0 {
            return;
        }
        self.fps = self.frames as f32 / elapsed;
        let total = self.pty.bytes_in.load(Ordering::Relaxed);
        self.mbps = (total.saturating_sub(self.last_bytes)) as f32 / (1024.0 * 1024.0) / elapsed;
        self.last_bytes = total;
        self.frames = 0;
        self.last_stat = Instant::now();
        eprintln!(
            "fps {:.1} | {:.2} MB/s | total {} B | parsed {} B | grid {}x{} | scale {:.1} | dirty {}",
            self.fps, self.mbps, total, self.parsed, self.grid.0, self.grid.1, self.scale, self.dirty_frames
        );
        self.dirty_frames = 0;
    }

    #[cfg(feature = "canvas")]
    fn draw(&mut self, ctx: &DrawContext<'_>) -> windows_canvas::Result<()> {
        let bytes = self.pty.drain();
        if !bytes.is_empty() {
            self.parsed += bytes.len() as u64;
            self.term.write(&bytes);
        }

        self.scale = ctx.scale();
        let cols = ((ctx.width / self.cell_w).floor() as u16).clamp(1, 500);
        let rows = ((ctx.height / self.cell_h).floor() as u16).clamp(1, 500);
        if (cols, rows) != self.grid {
            self.grid = (cols, rows);
            self.term.resize(
                cols,
                rows,
                (self.cell_w * ctx.scale()).round() as u32,
                (self.cell_h * ctx.scale()).round() as u32,
            );
            self.pty.resize(cols, rows);
        }

        ctx.clear(ColorF::BLACK);
        let text_brush = ctx.create_solid_brush(ColorF::from_rgba8(222, 226, 230, 255))?;
        let cursor_brush = ctx.create_solid_brush(ColorF::from_rgba8(120, 180, 255, 110))?;
        let overlay_brush = ctx.create_solid_brush(ColorF::from_rgba8(120, 200, 140, 220))?;

        let _ = self.term.update();

        let cell_w = self.cell_w;
        let cell_h = self.cell_h;
        let format = self.format.clone();
        let width = cols as f32 * cell_w;
        self.term.for_each_row(|row, text| {
            let rect = Rect::from_xywh(0.0, row as f32 * cell_h, width, cell_h);
            ctx.draw_text(text, &format, &rect, &text_brush);
        });

        if let Some(cursor) = self.term.cursor() {
            let rect = Rect::from_xywh(
                cursor.viewport_x as f32 * cell_w,
                cursor.viewport_y as f32 * cell_h,
                cell_w,
                cell_h,
            );
            ctx.fill_rect(&rect, &cursor_brush);
        }

        let overlay = format!(
            "{:.1} fps  {:.2} MB/s  {}x{}",
            self.fps, self.mbps, cols, rows
        );
        ctx.draw_text(
            &overlay,
            &self.overlay,
            &Rect::from_xywh(8.0, (ctx.height - 20.0).max(0.0), 420.0, 18.0),
            &overlay_brush,
        );

        self.log_stats();
        Ok(())
    }

    #[cfg(not(feature = "canvas"))]
    fn win2d_metrics(
        &mut self,
        panel: &ElementRef<SwapChainPanel>,
        width: f64,
        height: f64,
        scale: f32,
    ) {
        if width < 1.0 || height < 1.0 {
            return;
        }
        // The reactor reports the panel's DIP extent (XAML ActualWidth/Height); Win2D sizes
        // the swapchain in DIPs at 96*scale too, so the two stay 1:1.
        let scale = scale.max(1.0);
        if let Err(error) = self.win2d.set_metrics(panel, width, height, scale) {
            eprintln!("win2d metrics failed: {error:?}");
            return;
        }
        self.scale = scale;
        chrome::set_scale(scale);
        let (cols, rows) = self.win2d.grid_size();
        if (cols, rows) != self.grid {
            self.grid = (cols, rows);
            self.term.resize(
                cols,
                rows,
                (self.win2d.cell_w * scale).round() as u32,
                (self.win2d.cell_h * scale).round() as u32,
            );
            self.pty.resize(cols, rows);
        }
    }

    #[cfg(not(feature = "canvas"))]
    fn win2d_draw(&mut self, core: &Rc<RefCell<Core>>) {
        let bytes = self.pty.drain();
        if !bytes.is_empty() {
            self.parsed += bytes.len() as u64;
            self.term.write(&bytes);
        }
        let had_bytes = !bytes.is_empty();
        if had_bytes || self.win2d.needs_paint() {
            let _ = self.term.update();
        }
        if had_bytes {
            self.dirty_frames += 1;
        }
        if let Err(error) = self.win2d.draw(&mut self.term, had_bytes) {
            eprintln!("win2d draw failed: {error:?}");
        }
        self.flush_ime(core);
        self.log_stats();
    }

    fn on_key(&self, info: KeyEventInfo) -> bool {
        // While an IME composition is open the input method owns every key: Enter/Space
        // select or commit the candidate and Esc cancels it. Intercepting them here would
        // send them to the shell and leave the composition stuck in the TextBox.
        if self.composing {
            return false;
        }
        let key = info.key.0;
        let ctrl = info.modifiers.contains(InputModifiers::CONTROL);

        if ctrl && (0x41..=0x5a).contains(&key) {
            let code = (key as u8) & 0x1f;
            self.pty.send(&[code]);
            return true;
        }

        let bytes: &[u8] = match info.key {
            VirtualKey::ENTER => b"\r",
            VirtualKey::BACK => b"\x7f",
            VirtualKey::TAB => b"\t",
            VirtualKey::ESCAPE => b"\x1b",
            VirtualKey::UP => b"\x1b[A",
            VirtualKey::DOWN => b"\x1b[B",
            VirtualKey::RIGHT => b"\x1b[C",
            VirtualKey::LEFT => b"\x1b[D",
            VirtualKey::HOME => b"\x1b[H",
            VirtualKey::END => b"\x1b[F",
            VirtualKey::DELETE => b"\x1b[3~",
            VirtualKey::PAGE_UP => b"\x1b[5~",
            VirtualKey::PAGE_DOWN => b"\x1b[6~",
            _ => return false,
        };
        self.pty.send(bytes);
        true
    }

    /// TextChanged only tracks the sink. Regular characters are sent by CharacterReceived and IME
    /// commits by TextCompositionEnded, so preedit text can never leak to the shell.
    fn on_sink_text(&mut self, text: &str) {
        eprintln!("sink {:?} composing={} pending={}", text, self.composing, self.pending_ime);
        self.sink_text = text.to_string();
        if self.composing || self.pending_ime > 0 {
            return;
        }
        if text.starts_with(&self.base_text) {
            let suffix = &text[self.base_text.len()..];
            if !suffix.is_empty() {
                self.pty.send(suffix.as_bytes());
            }
            self.base_text = text.to_string();
        } else {
            self.base_text = text.to_string();
        }
    }

    fn on_composition_started(&mut self, info: TextCompositionEventInfo) {
        eprintln!(
            "ime start base={:?} text={:?} len={}",
            self.base_text, info.text, info.length
        );
        // The IME may emit a second START while the same composition is open (candidate
        // selection/cancel). Only the first one defines the pre-composition text.
        if !self.composing {
            self.base_text = info.text.to_string();
        }
        self.composing = true;
        self.sink_text = info.text.to_string();
    }

    fn on_composition_changed(&mut self, info: TextCompositionEventInfo) {
        eprintln!(
            "ime changed start={} len={} text={:?}",
            info.start_index, info.length, info.text
        );
        self.composing = true;
    }

    fn on_composition_ended(&mut self, info: TextCompositionEventInfo) {
        eprintln!(
            "ime ended start={} len={} text={:?}",
            info.start_index, info.length, info.text
        );
        self.composing = false;
        self.sink_text = info.text.to_string();
        // The IME overwrites the raw preedit with the committed text after this event. Read the
        // final TextBox text on a later turn; a cancel leaves the pre-composition text, so the
        // suffix is empty and nothing is forwarded.
        self.pending_ime = 2;
    }

    fn flush_ime(&mut self, core: &Rc<RefCell<Core>>) {
        if self.pending_ime == 0 {
            return;
        }
        self.pending_ime -= 1;
        if self.pending_ime != 0 {
            return;
        }
        let Some(sink) = self.ime_sink.clone() else {
            return;
        };
        let core_for_read = Rc::clone(core);
        let _ = sink.request_text(move |result| {
            let mut core = core_for_read.borrow_mut();
            if let Ok(text) = result {
                core.finish_ime_read(text.as_ref());
            } else {
                core.pending_ime = 0;
            }
        });
    }

    fn finish_ime_read(&mut self, text: &str) {
        self.pending_ime = 0;
        // An IME commit replaces the preedit at the end of the pre-composition text. Anything
        // that does not start with that text is a cancel/clear, not new input.
        let suffix = if text.starts_with(&self.base_text) {
            &text[self.base_text.len()..]
        } else {
            ""
        };
        eprintln!("ime read base={:?} text={:?} suffix={:?}", self.base_text, text, suffix);
        if !suffix.is_empty() {
            self.pty.send(suffix.as_bytes());
        }
        self.base_text.clear();
        self.sink_text.clear();
        if let Some(sink) = self.ime_sink.clone() {
            let _ = sink.request_set_text("", |_| {});
        }
    }
}

struct Spike {
    core: Rc<RefCell<Core>>,
    focus: ElementRef<TextBox>,
    focus_timer: Option<ComponentTimer>,
    focus_attempts: u32,
    #[cfg(not(feature = "canvas"))]
    panel: ElementRef<SwapChainPanel>,
    #[cfg(not(feature = "canvas"))]
    panel_observation: RefCell<Option<ElementObservation>>,
}

impl Component for Spike {
    type Input = ();
    type Message = Message;

    fn create(_: &(), context: &ComponentContext<Self>) -> Self {
        let core = Core::new().unwrap_or_else(|error| {
            eprintln!("spike startup failed: {error}");
            std::process::exit(1);
        });
        let timer = context.set_timeout(Duration::from_millis(900), Message::Focus);
        let focus = ElementRef::new();
        let core = Rc::new(RefCell::new(core));
        core.borrow_mut().ime_sink = Some(focus.clone());
        let chrome_focus = focus.clone();
        if !context.run_window(move |window| {
            chrome::install(window.as_raw(), chrome_focus);
            Message::Chrome
        }) {
            eprintln!("chrome: run_window was not queued");
        }
        Self {
            core,
            focus,
            focus_timer: Some(timer),
            focus_attempts: 0,
            #[cfg(not(feature = "canvas"))]
            panel: ElementRef::new(),
            #[cfg(not(feature = "canvas"))]
            panel_observation: RefCell::new(None),
        }
    }

    fn update(&mut self, message: Message, context: &ComponentContext<Self>) {
        match message {
            Message::Focus => {
                let _ = self.focus.request_focus_result(|result| {
                    eprintln!("focus {result:?}");
                });
                self.focus_attempts += 1;
                // Initial attempts; later activation is handled by the WM_ACTIVATE hook.
                if self.focus_attempts < 4 {
                    self.focus_timer =
                        Some(context.set_timeout(Duration::from_millis(500), Message::Focus));
                }
            }
            Message::Chrome => {}
        }
    }

    fn view(&self, _: &(), _context: &mut ViewContext<Self>) -> View {
        let text_core = Rc::clone(&self.core);
        let started_core = Rc::clone(&self.core);
        let changed_core = Rc::clone(&self.core);
        let ended_core = Rc::clone(&self.core);
        let key_core = Rc::clone(&self.core);

        let sink = TextBox::new()
            .width(1.0)
            .height(1.0)
            .opacity(0.0)
            .is_hit_test_visible(false)
            .horizontal_alignment(HorizontalAlignment::Left)
            .vertical_alignment(VerticalAlignment::Top)
            .element_ref(&self.focus)
            .on_text_changed(move |text: Rc<str>| {
                text_core.borrow_mut().on_sink_text(text.as_ref());
            })
            .on_text_composition_started(RoutedCallback::new(move |info| {
                started_core.borrow_mut().on_composition_started(info);
                false
            }))
            .on_text_composition_changed(RoutedCallback::new(move |info| {
                changed_core.borrow_mut().on_composition_changed(info);
                false
            }))
            .on_text_composition_ended(RoutedCallback::new(move |info| {
                ended_core.borrow_mut().on_composition_ended(info);
                false
            }));

        #[cfg(feature = "canvas")]
        let content = {
            let canvas_core = Rc::clone(&self.core);
            let canvas = animated_canvas(move |ctx| {
                let mut core = canvas_core.borrow_mut();
                core.draw(ctx)?;
                core.flush_ime(&canvas_core);
                Ok(())
            });
            Grid::new().children((canvas, sink))
        };

        #[cfg(not(feature = "canvas"))]
        let content = {
            let panel_core = Rc::clone(&self.core);
            let panel_ref = self.panel.clone();
            let panel = SwapChainPanel::new().element_ref(&self.panel);
            let observation = self.panel.observe_surface(move |event| match event {
                SwapChainPanelEvent::Metrics {
                    width,
                    height,
                    scale_x,
                    scale_y,
                    ..
                } => {
                    panel_core.borrow_mut().win2d_metrics(
                        &panel_ref,
                        width,
                        height,
                        scale_x.max(scale_y),
                    );
                }
                SwapChainPanelEvent::Rendering => {
                    panel_core.borrow_mut().win2d_draw(&panel_core);
                }
            });
            *self.panel_observation.borrow_mut() = Some(observation);
            Grid::new().children((panel, sink))
        };

        let header = Grid::new()
            .height(38.0)
            .columns([
                GridLength::STAR,
                GridLength::Pixel(46.0),
                GridLength::Pixel(46.0),
                GridLength::Pixel(46.0),
            ])
            .children((
                TextBlock::new()
                    .text(TITLE)
                    .margin(Thickness::new(12.0, 0.0, 0.0, 0.0))
                    .vertical_alignment(VerticalAlignment::Center),
                Border::new()
                    .grid_column(1)
                    .width(46.0)
                    .height(38.0)
                    .is_tab_stop(false)
                    .focus_on_pointer_release(false)
                    .content(
                        TextBlock::new()
                            .text("—")
                            .horizontal_alignment(HorizontalAlignment::Center)
                            .vertical_alignment(VerticalAlignment::Center),
                    ),
                Border::new()
                    .grid_column(2)
                    .width(46.0)
                    .height(38.0)
                    .is_tab_stop(false)
                    .focus_on_pointer_release(false)
                    .content(
                        TextBlock::new()
                            .text("□")
                            .horizontal_alignment(HorizontalAlignment::Center)
                            .vertical_alignment(VerticalAlignment::Center),
                    ),
                Border::new()
                    .grid_column(3)
                    .width(46.0)
                    .height(38.0)
                    .is_tab_stop(false)
                    .focus_on_pointer_release(false)
                    .content(
                        TextBlock::new()
                            .text("✕")
                            .horizontal_alignment(HorizontalAlignment::Center)
                            .vertical_alignment(VerticalAlignment::Center),
                    ),
            ));

        let content = Border::new()
            .on_preview_key_down(RoutedCallback::new(move |info: KeyEventInfo| {
                key_core.borrow().on_key(info)
            }))
            .content(content);

        let root = Grid::new()
            .rows([GridLength::Auto, GridLength::STAR])
            .children((header, Border::new().grid_row(1).content(content)));
        root.into()
    }
}

fn main() {
    // The C# Gui carries a PerMonitorV2 manifest. Without it a plain exe is DPI-unaware:
    // GetDpiForWindow reports 96 while the monitor is at 200%, the XAML lays out in physical
    // pixels and the swapchain is created at twice the panel size (everything renders 2x).
    unsafe {
        #[link(name = "user32")]
        unsafe extern "system" {
            fn SetProcessDpiAwarenessContext(value: isize) -> i32;
        }
        let context = if std::env::var("SPIKE_DPI").as_deref() == Ok("unaware") {
            -1 // DPI_AWARENESS_CONTEXT_UNAWARE (comparison only)
        } else {
            -4 // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
        };
        let result = SetProcessDpiAwarenessContext(context);
        eprintln!("dpi awareness context {context} result {result}");
    }
    let (width, height) = std::env::var("SPIKE_CLIENT")
        .ok()
        .and_then(|value| {
            let (w, h) = value.split_once('x')?;
            Some((w.parse::<f64>().ok()?, h.parse::<f64>().ok()?))
        })
        .unwrap_or((560.0, 320.0));
    let policy = WindowPolicy::new()
        .title(TITLE)
        .client_size(width, height)
        .minimum_client_size(320.0, 240.0);
    App::run_component_with_policy::<Spike>((), policy).unwrap();
}
