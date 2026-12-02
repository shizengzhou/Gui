# Win10 vendor patch: windows-reactor 0.101

## Symptom

On Windows 10 1909 (build 18363) the stock `windows-reactor` 0.101 binary fails **before `main`**:

```
gui-spike.exe - 无法找到入口
无法定位程序输入点 TryCreatePackageDependency ...
```

This happens even with a self-contained Windows App Runtime (2.6.4) and even though the
self-contained path never calls the dependency APIs.

## Root cause

`windows-reactor`'s generated native bindings statically link two Windows 11-only entry points
from `api-ms-win-appmodel-runtime-l1-1-5.dll`:

- `TryCreatePackageDependency`
- `AddPackageDependency`

The import table is resolved by the loader at process start on every Windows version. Windows 10
does not provide those entry points, so the module never loads. The framework-dependent bootstrap
(`native/bootstrap.rs`) is the only caller, but its import is unconditional.

## Patch (this spike)

Files:

- `spike/vendor/windows-reactor/src/native/bindings.rs`
  - the two `windows_core::link!("api-ms-win-appmodel-runtime-l1-1-5.dll" ...)` lines are removed;
  - `include!("appmodel_lazy.rs");` is appended.
- `spike/vendor/windows-reactor/src/native/appmodel_lazy.rs`
  - declares `LoadLibraryW`/`GetProcAddress` from `kernel32.dll`;
  - resolves the two functions lazily from `kernelbase.dll` on first call;
  - returns `E_NOTIMPL` (`0x80004001`) when the functions are absent (Windows 10 framework-dependent
    startup), while self-contained apps never call them;
  - caches the resolved addresses in `OnceLock<Option<usize>>`.

No other behavior changes. On Windows 11 the same functions resolve from `kernelbase.dll`, so the
framework-dependent path keeps working.

Enabled with:

```toml
[patch.crates-io]
windows-reactor = { path = "vendor/windows-reactor" }
```

## Verification

- Stock 0.101 on this Windows 10 1909 machine: loader dialog, no window.
- Patched build: window + ConPTY + ghostty + canvas run; `dumpbin /imports` no longer lists
  `api-ms-win-appmodel-runtime-l1-1-5.dll`.

## Upstream recommendation

Preferred: make the dependency APIs lazy or cfg-gated (e.g. only compile the package-dependency
path for a `framework-dependent` feature / Windows 11 target), and add a Windows 10 1809 test to
the reactor matrix. A minimal upstreamable change is the same `GetProcAddress` wrapper; the
`E_NOTIMPL` fallback should be documented.

## Removal

When a fixed reactor release is available:

1. bump `windows-reactor` / `windows-reactor-setup` / `windows-canvas` to the fixed version;
2. delete `spike/vendor/windows-reactor` and the `[patch.crates-io]` entry;
3. verify `dumpbin /imports` no longer lists the Win11-only API set;
4. re-run the Win10 1809/1909 smoke test (window + ConPTY + typed command).

The IME composition patch is separate; see `docs/upstream-ime-pr.md`.
