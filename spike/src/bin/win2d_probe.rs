//! Win2D COM probe: D2D/DirectWrite text through a Win2D swap chain on a plain HWND.
//! This is the "reuse the current renderer's stack" comparison against windows-canvas.

#[path = "../ghostty.rs"]
mod ghostty;
#[path = "../pty.rs"]
mod pty;
#[path = "../../ref/win2d.rs"]
mod win2d;

use std::time::Instant;

use anyhow::{Context, Result};
use portable_pty::CommandBuilder;
use windows_core::Interface;
use windows_window::{run_with, Window};

fn main() -> Result<()> {
    // A true 100% surface: the window and swap chain stay 1100x616 physical pixels even on a
    // 200% desktop. Ignore failures (another component may have set awareness already).
    unsafe {
        #[link(name = "user32")]
        unsafe extern "system" {
            fn SetProcessDpiAwarenessContext(value: isize) -> i32;
        }
        const PER_MONITOR_AWARE_V2: isize = -4;
        let _ = SetProcessDpiAwarenessContext(PER_MONITOR_AWARE_V2);
    }

    let scale: f32 = std::env::var("SPIKE_SCALE")
        .ok()
        .and_then(|value| value.parse().ok())
        .unwrap_or(1.0);
    let window = Window::new("Win2D probe")
        .client_size((1100.0 * scale) as i32, (616.0 * scale) as i32)
        .create()
        .context("create window")?;
    let hwnd = window.hwnd();
    let window_id = win2d::WindowId {
        value: hwnd as usize as u64,
    };

    let device = win2d::CanvasDevice::new().context("CanvasDevice")?;
    let creator = device
        .cast::<win2d::ICanvasResourceCreator>()
        .context("ICanvasResourceCreator")?;
    let chain = win2d::CanvasSwapChain::CreateForWindowIdWithDpi(
        &creator,
        window_id,
        1100.0,
        616.0,
        96.0 * scale,
    )
    .context("CanvasSwapChain")?;

    let format = win2d::CanvasTextFormat::new().context("CanvasTextFormat")?;
    format.SetFontFamily("Consolas")?;
    format.SetFontSize(10.0)?;
    format.SetWordWrapping(win2d::CanvasWordWrapping::NoWrap)?;

    let mut command = CommandBuilder::new("cmd.exe");
    command.env("TERM", "xterm-256color");
    if std::env::var("SPIKE_EMIT").is_ok() {
        command.arg("/c");
        command.arg(r"D:\source\repos\Gui-spike\tests\perf-emitter\bin\Release\net10.0\emit.exe");
        command.arg("16");
        command.arg(r"D:\source\repos\Gui-spike\spike\win2d_result.txt");
    }
    let mut pty = pty::PtySession::spawn_with(200, 50, command).map_err(anyhow::Error::msg)?;
    let mut term = ghostty::Terminal::new(200, 50).map_err(anyhow::Error::msg)?;

    let fill_only = std::env::var("SPIKE_FILL").is_ok();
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

    let mut frames = 0u64;
    let mut parsed = 0u64;
    let mut last_stat = Instant::now();
    let mut last_bytes = 0u64;
    let mut fps = 0.0f32;
    let mut mbps = 0.0f32;

    run_with(move || {
        let bytes = pty.drain();
        if !bytes.is_empty() {
            parsed += bytes.len() as u64;
            term.write(&bytes);
        }
        let _ = term.update();

        let session = chain.CreateDrawingSession(win2d::Color {
            a: 255,
            r: 0,
            g: 0,
            b: 0,
        })?;
        if !fill_only {
            term.for_each_row(|row, row_text| {
                let rect = win2d::Rect {
                    x: 0.0,
                    y: row as f32 * 11.72,
                    width: 1100.0,
                    height: 11.72,
                };
                let _ = session.DrawTextAtRectWithColorAndFormat(row_text, rect, text, &format);
            });
            if let Some(position) = term.cursor() {
                let rect = win2d::Rect {
                    x: position.viewport_x as f32 * 5.5,
                    y: position.viewport_y as f32 * 11.72,
                    width: 5.5,
                    height: 11.72,
                };
                let _ = session.FillRectangleWithColor(rect, cursor);
            }
        }
        drop(session);
        chain.Present()?;

        frames += 1;
        let elapsed = last_stat.elapsed().as_secs_f32();
        if elapsed >= 1.0 {
            fps = frames as f32 / elapsed;
            let total = pty.bytes_in.load(std::sync::atomic::Ordering::Relaxed);
            mbps = (total.saturating_sub(last_bytes)) as f32 / (1024.0 * 1024.0) / elapsed;
            last_bytes = total;
            frames = 0;
            last_stat = Instant::now();
            eprintln!("fps {fps:.1} | {mbps:.2} MB/s | total {total} B | parsed {parsed} B | 200x50 win2d");
        }
        Ok(true)
    })?;

    drop(window);
    Ok(())
}
