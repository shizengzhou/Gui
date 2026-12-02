//! P0 spike: reactor window -> ConPTY (cmd.exe) -> libghostty-vt -> windows-canvas.
//! Experimental code; not part of the shipping app.

use std::cell::RefCell;
use std::rc::Rc;
use std::sync::atomic::Ordering;
use std::time::{Duration, Instant};

use portable_pty::CommandBuilder;

use windows_canvas::{animated_canvas, ColorF, DrawContext, Rect};
use windows_reactor::*;
use windows_text::{TextFormat, TextLayout, WordWrapping};

mod ghostty;
mod pty;

use ghostty::Terminal;

const FONT_FAMILY: &str = "Consolas";
const FONT_SIZE: f32 = 16.0;

#[derive(Clone, Copy)]
enum Message {
    Focus,
}

struct Core {
    term: Terminal,
    pty: pty::PtySession,
    format: TextFormat,
    overlay: TextFormat,
    cell_w: f32,
    cell_h: f32,
    grid: (u16, u16),
    frames: u64,
    last_stat: Instant,
    last_bytes: u64,
    fps: f32,
    mbps: f32,
    composing: bool,
    base_text: String,
    sink_text: String,
    parsed: u64,
    scale: f32,
}

impl Core {
    fn new() -> Result<Self, String> {
        let emit = std::env::var("SPIKE_EMIT").is_ok();
        let (cols, rows) = if emit { (200, 50) } else { (80, 24) };
        let term = Terminal::new(cols, rows)?;
        let pty = if emit {
            let mut command = CommandBuilder::new("cmd.exe");
            command.env("TERM", "xterm-256color");
            command.arg("/c");
            command.arg(r"D:/source/repos/Gui-spike/tests/perf-emitter/bin/Release/net10.0/emit.exe");
            command.arg("16");
            command.arg(r"D:/source/repos/Gui-spike/spike/canvas_result.txt");
            pty::PtySession::spawn_with(cols, rows, command)?
        } else {
            pty::PtySession::spawn(cols, rows)?
        };

        let font_size = std::env::var("SPIKE_FONT")
            .ok()
            .and_then(|value| value.parse::<f32>().ok())
            .unwrap_or(FONT_SIZE);
        let format =
            TextFormat::new(FONT_FAMILY, font_size).with_word_wrapping(WordWrapping::NoWrap);
        let overlay = TextFormat::new(FONT_FAMILY, 12.0).with_word_wrapping(WordWrapping::NoWrap);
        let layout = TextLayout::new("M", &format, 4096.0, 4096.0);
        let metrics = layout.metrics();
        let cell_w = metrics.width.max(4.0);
        let cell_h = metrics.height.max(8.0);

        Ok(Self {
            term,
            pty,
            format,
            overlay,
            cell_w,
            cell_h,
            grid: (cols, rows),
            frames: 0,
            last_stat: Instant::now(),
            last_bytes: 0,
            fps: 0.0,
            mbps: 0.0,
            composing: false,
            base_text: String::new(),
            sink_text: String::new(),
            parsed: 0,
            scale: 0.0,
        })
    }

    fn draw(&mut self, ctx: &DrawContext<'_>) -> windows_canvas::Result<()> {
        // 1. Feed everything the reader thread queued since the last frame.
        let bytes = self.pty.drain();
        if !bytes.is_empty() {
            self.parsed += bytes.len() as u64;
            self.term.write(&bytes);
        }

        // 2. Resize the grid to the surface.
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

        // 3. Update ghostty's incremental render state and paint.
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

        // 4. Stats: frames per second and PTY bytes per second, refreshed once a second.
        self.frames += 1;
        let elapsed = self.last_stat.elapsed().as_secs_f32();
        if elapsed >= 1.0 {
            self.fps = self.frames as f32 / elapsed;
            let total = self.pty.bytes_in.load(Ordering::Relaxed);
            self.mbps =
                (total.saturating_sub(self.last_bytes)) as f32 / (1024.0 * 1024.0) / elapsed;
            self.last_bytes = total;
            self.frames = 0;
            self.last_stat = Instant::now();
            eprintln!(
                "fps {:.1} | {:.2} MB/s | total {} B | parsed {} B | grid {}x{} | cell {:.2}x{:.2} | scale {:.1}",
                self.fps, self.mbps, total, self.parsed, cols, rows, cell_w, cell_h, self.scale
            );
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

        Ok(())
    }

    fn on_key(&self, info: KeyEventInfo) -> bool {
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

    /// TextBox text changes cover plain typing and the IME sink. While a composition is open,
    /// the text is only tracked; the committed text arrives with TextCompositionEnded.
    fn on_character(&mut self, info: CharacterEventInfo) -> bool {
        let code = info.character;
        if code < 0x20 || code == 0x7f {
            return false;
        }
        // The IME owns the keys while a composition is open. CharacterReceived normally does not
        // fire for preedit input, but CHANGED can arrive late, so guard with `composing` too.
        if self.composing {
                return false;
        }
        if (0xd800..=0xdfff).contains(&code) {
            return false;
        }
        if let Some(character) = char::from_u32(code as u32) {
            let mut buffer = [0u8; 4];
            self.pty
                .send(character.encode_utf8(&mut buffer).as_bytes());
        }
        false
    }

    /// TextChanged only tracks the sink. Regular characters are sent by CharacterReceived and IME
    /// commits by TextCompositionEnded, so preedit text can never leak to the shell.
    fn on_sink_text(&mut self, text: &str) {
        self.sink_text = text.to_string();
        if !self.composing {
            self.base_text = text.to_string();
        }
    }

    fn on_composition_started(&mut self, info: TextCompositionEventInfo) {
        eprintln!(
            "ime start base={:?} text={:?} len={}",
            self.base_text, info.text, info.length
        );
        self.composing = true;
        self.base_text = info.text.to_string();
        self.sink_text = info.text.to_string();
    }

    fn on_composition_changed(&mut self, info: TextCompositionEventInfo) {
        eprintln!(
            "ime changed start={} len={} text={:?}",
            info.start_index, info.length, info.text
        );
        // START can be missed when the IME was already composing; CHANGED still marks the sink
        // as busy so preedit TextChanged events are not forwarded.
        self.composing = true;
    }

    fn on_composition_ended(&mut self, info: TextCompositionEventInfo) {
        eprintln!(
            "ime ended start={} len={} text={:?}",
            info.start_index, info.length, info.text
        );
        self.composing = false;
        self.sink_text = info.text.to_string();
        let text = info.text.as_ref();
        // A commit replaces the ASCII preedit with the chosen (usually non-ASCII) text.
        // Cancelling ends the composition while the event still carries the raw preedit, so only
        // a non-ASCII suffix after the pre-composition text is forwarded.
        let suffix = if text.starts_with(&self.base_text) {
            &text[self.base_text.len()..]
        } else {
            text
        };
        if suffix.chars().any(|character| !character.is_ascii()) {
            self.pty.send(suffix.as_bytes());
            self.base_text = text.to_string();
        }
    }
}

struct Spike {
    core: Rc<RefCell<Core>>,
    focus: ElementRef<TextBox>,
    focus_timer: Option<ComponentTimer>,
    focus_attempts: u32,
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
        Self {
            core: Rc::new(RefCell::new(core)),
            focus: ElementRef::new(),
            focus_timer: Some(timer),
            focus_attempts: 0,
        }
    }

    fn update(&mut self, message: Message, context: &ComponentContext<Self>) {
        match message {
            Message::Focus => {
                let _ = self.focus.request_focus_result(|result| {
                    eprintln!("focus {result:?}");
                });
                self.focus_attempts += 1;
                // The first request can land while the window is still inactive. Retry briefly so
                // the sink takes keyboard focus as soon as the window is activated.
                if self.focus_attempts < 12 {
                    self.focus_timer =
                        Some(context.set_timeout(Duration::from_millis(500), Message::Focus));
                }
            }
        }
    }

    fn view(&self, _: &(), context: &mut ViewContext<Self>) -> View {
        let canvas_core = Rc::clone(&self.core);
        let canvas = animated_canvas(move |ctx| {
            let mut core = canvas_core.borrow_mut();
            core.draw(ctx)
        });

        let text_core = Rc::clone(&self.core);
        let started_core = Rc::clone(&self.core);
        let changed_core = Rc::clone(&self.core);
        let ended_core = Rc::clone(&self.core);
        let key_core = Rc::clone(&self.core);
        let character_core = Rc::clone(&self.core);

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

        let content = Grid::new().children((canvas, sink));
        let root = Border::new()
            .on_preview_key_down(RoutedCallback::new(move |info: KeyEventInfo| {
                key_core.borrow().on_key(info)
            }))
            .on_character_received(RoutedCallback::new(move |info: CharacterEventInfo| {
                character_core.borrow_mut().on_character(info)
            }))
            .content(content);

        context.window_frame("Gui spike - reactor/ConPTY/ghostty", root)
    }
}

fn main() {
    if std::env::var("SPIKE_DPI").as_deref() == Ok("unaware") {
        unsafe {
            #[link(name = "user32")]
            unsafe extern "system" {
                fn SetProcessDpiAwarenessContext(value: isize) -> i32;
            }
            let result = SetProcessDpiAwarenessContext(-1);
            eprintln!("dpi unaware result {result}");
        }
    }
    let (width, height) = std::env::var("SPIKE_CLIENT")
        .ok()
        .and_then(|value| {
            let (w, h) = value.split_once('x')?;
            Some((w.parse::<f64>().ok()?, h.parse::<f64>().ok()?))
        })
        .unwrap_or((1200.0, 800.0));
    let policy = WindowPolicy::new()
        .title("Gui spike - reactor/ConPTY/ghostty")
        .client_size(width, height)
        .minimum_client_size(640.0, 400.0);
    App::run_component_with_policy::<Spike>((), policy).unwrap();
}
