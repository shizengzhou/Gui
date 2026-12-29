use std::env;
use std::path::{Path, PathBuf};

fn main() {
    println!("cargo:rerun-if-env-changed=GHOSTTY_VT_LIB_DIR");
    if env::var_os("CARGO_FEATURE_VT").is_none() {
        return;
    }

    let manifest = PathBuf::from(env::var_os("CARGO_MANIFEST_DIR").unwrap());
    let repo = manifest
        .join("../../..")
        .canonicalize()
        .unwrap_or_else(|_| manifest.join("../../.."));
    let os = env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();

    match os.as_str() {
        "windows" => {
            let arch = match env::var("CARGO_CFG_TARGET_ARCH").as_deref() {
                Ok("x86_64") => "x64",
                Ok("aarch64") => "ARM64",
                other => panic!(
                    "libghostty-vt for Windows is only available for x64/ARM64, got {other:?}"
                ),
            };
            let dir = repo.join("src/Gui/native").join(arch);
            println!("cargo:rustc-link-search=native={}", dir.display());
            println!("cargo:rustc-link-lib=dylib=ghostty-vt");
        }
        "macos" => {
            let dir = env::var_os("GHOSTTY_VT_LIB_DIR")
                .map(PathBuf::from)
                .unwrap_or_else(|| {
                    repo.join("src/Gui.macOS/Vendor/ghostty-vt.xcframework/macos-arm64_x86_64")
                });
            if !Path::new(&dir).join("libghostty-vt.a").exists() {
                panic!(
                    "libghostty-vt.a not found in {}; run scripts/native/fetch-ghostty-vt-macos.sh",
                    dir.display()
                );
            }
            println!("cargo:rustc-link-search=native={}", dir.display());
            println!("cargo:rustc-link-lib=static=ghostty-vt");
        }
        other => panic!("libghostty-vt link is not configured for target OS {other}"),
    }
}
