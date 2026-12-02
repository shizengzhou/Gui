use std::path::Path;

fn main() {
    windows_reactor_setup::as_self_contained();

    // The spike borrows the checked-in libghostty-vt binary from the checkout.
    let manifest = std::env::var("CARGO_MANIFEST_DIR").unwrap();
    let arch = std::env::var("CARGO_CFG_TARGET_ARCH").unwrap_or_default();
    let native_dir = if arch == "aarch64" { "ARM64" } else { "x64" };
    let win2d_dir = if arch == "aarch64" { "win-arm64" } else { "win-x64" };
    let source = Path::new(&manifest).join(format!("../Gui/Gui/native/{native_dir}/ghostty-vt.dll"));
    if source.exists() {
        let out = std::env::var("OUT_DIR").unwrap();
        let profile_dir = Path::new(&out)
            .ancestors()
            .nth(3)
            .expect("profile output directory");
        let destination = profile_dir.join("ghostty-vt.dll");
        if let Err(error) = std::fs::copy(&source, &destination) {
            println!("cargo:warning=could not copy ghostty-vt.dll: {error}");
        }
        println!("cargo:rerun-if-changed={}", source.display());
    } else {
        println!("cargo:warning=ghostty-vt.dll not found at {}", source.display());
    }

    // The probes use the same Windows Terminal ConPTY the shipping app ships.
    let conpty = Path::new(&manifest).join(format!("../Gui/Gui/native/{native_dir}/conpty"));
    let out = std::env::var("OUT_DIR").unwrap();
    let profile_dir = Path::new(&out)
        .ancestors()
        .nth(3)
        .expect("profile output directory");
    for name in ["conpty.dll", "OpenConsole.exe", "ConPTY-LICENSE.txt"] {
        let source = conpty.join(name);
        if source.exists() {
            let destination = profile_dir.join(name);
            if let Err(error) = std::fs::copy(&source, &destination) {
                println!("cargo:warning=could not copy {name}: {error}");
            }
            println!("cargo:rerun-if-changed={}", source.display());
        }
    }

    // Win2D probe: reg-free activation loads `Microsoft.Graphics.Canvas.dll` from the app dir.
    let win2d = Path::new(
        "C:/Users/szz/.nuget/packages/microsoft.graphics.win2d/1.4.0/runtimes",
    )
    .join(win2d_dir)
    .join("native/Microsoft.Graphics.Canvas.dll");
    if win2d.exists() {
        let out = std::env::var("OUT_DIR").unwrap();
        let profile_dir = Path::new(&out)
            .ancestors()
            .nth(3)
            .expect("profile output directory");
        let destination = profile_dir.join("Microsoft.Graphics.Canvas.dll");
        if let Err(error) = std::fs::copy(&win2d, &destination) {
            println!("cargo:warning=could not copy Win2D: {error}");
        }
        println!("cargo:rerun-if-changed={}", win2d.display());
    } else {
        println!("cargo:warning=Microsoft.Graphics.Canvas.dll not found");
    }
}
