use std::path::Path;

fn main() {
    windows_reactor_setup::as_self_contained();

    // The spike borrows the checked-in libghostty-vt binary from the checkout.
    let manifest = std::env::var("CARGO_MANIFEST_DIR").unwrap();
    let source = Path::new(&manifest).join("../Gui/Gui/native/x64/ghostty-vt.dll");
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
}
