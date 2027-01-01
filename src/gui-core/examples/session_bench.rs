use gui_core::terminal::vt::session::{SessionCallbacks, SessionCore, SessionOptions};
use std::ffi::c_void;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Instant;

static SINK: AtomicU64 = AtomicU64::new(0);

unsafe extern "C" fn sink_write(_userdata: *mut c_void, _data: *const u8, len: usize) {
    SINK.fetch_add(len as u64, Ordering::Relaxed);
}

fn build_plain(target: usize) -> Vec<u8> {
    let mut lines = Vec::new();
    for i in 0..8 {
        let line = format!(
            "{i}  2026-11-13T12:00:00.000Z  INFO  worker[{}]  completed request in {} ms  path=/api/v1/items/{i}",
            i % 16,
            i % 997
        );
        let line = &line[..line.len().min(118)];
        lines.push(format!("{line}\r\n").into_bytes());
    }
    repeat(&lines, target)
}

fn build_sgr(target: usize) -> Vec<u8> {
    let mut lines = Vec::new();
    for i in 0..8 {
        let line = format!(
            "\x1b[38;2;{};{};{}mcolored segment {i}\x1b[1m bold\x1b[0m plain tail text for the line",
            i * 31 % 256,
            i * 53 % 256,
            i * 97 % 256
        );
        lines.push(format!("{line}\r\n").into_bytes());
    }
    repeat(&lines, target)
}

fn build_unicode(target: usize) -> Vec<u8> {
    let samples = [
        "日本語出力：中文測試 0123456789",
        "テキストを更新しました",
        "한국어 테스트 완료",
        "🚀🎉 deployed ✅ to production",
        "e\u{301} a\u{308} n\u{303} combining marks",
    ];
    let lines: Vec<Vec<u8>> = samples
        .iter()
        .map(|s| format!("{s}\r\n").into_bytes())
        .collect();
    repeat(&lines, target)
}

fn repeat(lines: &[Vec<u8>], target: usize) -> Vec<u8> {
    let cycle: usize = lines.iter().map(|l| l.len()).sum();
    let size = (target + cycle - 1) / cycle * cycle;
    let mut out = vec![0u8; size];
    let mut offset = 0;
    let mut index = 0;
    while offset < size {
        let line = &lines[index % lines.len()];
        out[offset..offset + line.len()].copy_from_slice(line);
        offset += line.len();
        index += 1;
    }
    out
}

fn chunks(data: &[u8]) -> Vec<&[u8]> {
    data.chunks(64 * 1024).collect()
}

fn measure_parse(label: &str, corpus: &[u8]) {
    let opts = SessionOptions {
        cols: 200,
        rows: 50,
        cell_w_px: 8,
        cell_h_px: 16,
        scrollback_max_bytes: 256 * 1024 * 1024,
        ..SessionOptions::default()
    };
    let callbacks = SessionCallbacks {
        userdata: 0,
        on_wake: None,
        write_output: Some(sink_write),
        ..SessionCallbacks::default()
    };
    let chunk_list = chunks(corpus);
    let mut samples = Vec::new();
    for rep in 0..8 {
        let session = SessionCore::create(None, None, opts.clone(), callbacks).unwrap();
        let start = Instant::now();
        for c in &chunk_list {
            session.feed_pty_output(c).unwrap();
        }
        let elapsed = start.elapsed().as_secs_f64();
        if rep > 0 {
            samples.push(corpus.len() as f64 / (1024.0 * 1024.0) / elapsed);
        }
        drop(session);
    }
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let median = samples[samples.len() / 2];
    println!("RESULT,rust-native-session/{label},MB/s,{median:.3},higher");
}

fn measure_frame() {
    let opts = SessionOptions {
        cols: 120,
        rows: 40,
        cell_w_px: 8,
        cell_h_px: 16,
        ..SessionOptions::default()
    };
    let line = b"\x1b[38;2;120;200;255m  build  \x1b[0m 12:00:00  INFO  worker[3]  wrote 128 bytes to C:\\dev\\project\\out\\artifact.bin                 \r\n";
    let mut samples = Vec::new();
    for rep in 0..9 {
        let session =
            SessionCore::create(None, None, opts.clone(), SessionCallbacks::default()).unwrap();
        for _ in 0..40 {
            session.feed_vt(line).unwrap();
        }
        let mut checksum = 0u64;
        let start = Instant::now();
        for _ in 0..3000 {
            session.feed_vt(line).unwrap();
            let frame = session.acquire_frame().unwrap();
            for c in &frame.cell_items {
                checksum = checksum.wrapping_add(
                    c.fg_rgb as u64
                        + c.bg_rgb as u64
                        + c.grapheme_len as u64
                        + c.style_flags as u64,
                );
            }
        }
        let elapsed = start.elapsed().as_secs_f64();
        std::hint::black_box(checksum);
        if rep > 1 {
            samples.push(elapsed * 1_000_000.0 / 3000.0);
        }
        drop(session);
    }
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let median = samples[samples.len() / 2];
    println!("RESULT,rust-native-frame/snapshot+rust-read,us/frame,{median:.4},lower");
}

fn measure_keys() {
    let callbacks = SessionCallbacks {
        userdata: 0,
        on_wake: None,
        write_output: Some(sink_write),
        ..SessionCallbacks::default()
    };
    let session = SessionCore::create(None, None, SessionOptions::default(), callbacks).unwrap();
    let key_a = gui_core::terminal::vt::bindings::GHOSTTY_KEY_A as i32;
    let utf8 = [b'a'];
    let mut samples = Vec::new();
    for rep in 0..6 {
        let start = Instant::now();
        for _ in 0..200_000 {
            session.send_key(key_a, 0, 1, &utf8, b'a' as u32).unwrap();
        }
        let elapsed = start.elapsed().as_secs_f64();
        if rep > 0 {
            samples.push(elapsed * 1_000_000_000.0 / 200_000.0);
        }
    }
    drop(session);
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap());
    println!(
        "RESULT,rust-native-send-key,ns/key,{:.3},lower",
        samples[samples.len() / 2]
    );
}

fn main() {
    println!("RESULT,rust-native-arch,info,{}", std::env::consts::ARCH);
    measure_parse("ascii", &build_plain(8 * 1024 * 1024));
    measure_parse("sgr", &build_sgr(8 * 1024 * 1024));
    measure_parse("unicode", &build_unicode(4 * 1024 * 1024));
    measure_frame();
    measure_keys();
}
