//! Isolates portable-pty's ConPTY reader from the reactor/ghostty code.

use portable_pty::{native_pty_system, CommandBuilder, PtySize};
use std::io::Read;
use std::sync::mpsc;
use std::time::Duration;

fn main() {
    let pair = native_pty_system()
        .openpty(PtySize {
            rows: 24,
            cols: 80,
            pixel_width: 0,
            pixel_height: 0,
        })
        .unwrap();
    let mut command = CommandBuilder::new("cmd.exe");
    command.env("TERM", "xterm-256color");
    let mut child = pair.slave.spawn_command(command).unwrap();
    drop(pair.slave);
    let mut reader = pair.master.try_clone_reader().unwrap();

    let (tx, rx) = mpsc::channel::<String>();
    std::thread::spawn(move || {
        let mut buffer = [0u8; 4096];
        loop {
            match reader.read(&mut buffer) {
                Ok(0) => {
                    let _ = tx.send("EOF".into());
                    break;
                }
                Ok(count) => {
                    let sample = String::from_utf8_lossy(&buffer[..count.min(160)]).to_string();
                    let _ = tx.send(format!("{count} bytes: {sample:?}"));
                }
                Err(error) => {
                    let _ = tx.send(format!("ERR {error}"));
                    break;
                }
            }
        }
    });

    let mut total = 0usize;
    for _ in 0..8 {
        match rx.recv_timeout(Duration::from_millis(500)) {
            Ok(message) => {
                println!("{message}");
                if let Some(size) = message.split_whitespace().next() {
                    total += size.parse::<usize>().unwrap_or(0);
                }
            }
            Err(_) => println!("(timeout)"),
        }
    }
    println!("total={total}");
    let _ = child.kill();
}
