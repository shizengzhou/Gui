# P0 status and go/no-go (spike/reactor, 2026-12-02)

## Status table

| Area | Status | Evidence |
| --- | --- | --- |
| reactor window (Win10 1909, 200% DPI) | pass, with app-side DPI awareness | `SetProcessDpiAwarenessContext(-4)`; 560x320 DIP = 1120x640 px; no manifest, `GetDpiForWindow` 96 otherwise |
| Win2D rendering | pass | Win2D `CanvasSwapChain` in reactor `SwapChainPanel`; 58-59 fps at 200% (XAML ceiling); plain Win32 Win2D 60; `rev_shot.png` |
| ConPTY sideload | pass | bundled `conpty.dll`/`OpenConsole.exe`; 65-73 MB/s emitter; DSR replies via `OPT_WRITE_PTY`; license copied |
| IME zh/en | pass | commit `echo 你好`, Esc cancel, ASCII mixed; `docs/upstream-ime-pr.md`; logs in NOTES |
| IME ja-JP | not verified | no ja-JP environment |
| Keyboard focus | pass | activation hook (`WM_ACTIVATE`/`WM_SETFOCUS`), 4 initial retries, `click focus Ok(true)` |
| Chrome | pass (Win10 limits) | custom 38 DIP header; drag/resize/min/max/close/Aero Snap; caption hover; default WinUI title strip removed via collapsed TitleBar; Win11 snap Regions unavailable |
| selection / palette | pass via Win32 raw pointer | ghostty `OPT_SELECTION`+formatter+clipboard; `copy 40 bytes ok=true`; `selcopy_shot.png`; Win2D palette `pal3_shot.png` |
| Toast popup | pass | `Microsoft.Windows.AppNotifications` bindings; AUMID `GuiSpike.P0`; `registered`/`toast shown`; `toast_right.png` |
| Toast activation | **blocked** | ShellLink IPropertyStore AUMID verified (`aumid=GuiSpike.P0`); shell launches activator processes; `AppInstance.GetCurrent()/GetActivatedEventArgs()` hangs (13MB/36K procs, no activation log); running-instance focus/forward not reached |
| ARM64 cross build | pass | AA64 exe + ghostty/conpty/Win2D payload; real device not verified |
| Win10 vendor patch | pass | lazy-loaded PackageDependency APIs; `docs/win10-vendor-patch.md` |
| XAML DPI pointer | open upstream issue | physical px treated as DIP at 200%; `docs/upstream-xaml-pointer-dpi.md`; Win32 raw layer works around it |

## Toast activation alternatives (not time-boxed further)

1. Inno `[Icons] AppUserModelID` shortcut: the setup hung under the local security software; the compiler accepted the script.
2. Classic COM activator: `INotificationActivationCallback` + `HKCU\Software\Classes\CLSID\{...}\LocalServer32` +
   `AppUserModelId\<AUMID>\CustomActivator`, bypassing AppLifecycle. Needs the toast XML via `Windows.UI.Notifications`.
3. Fix the AppLifecycle second-process path first: start the WinUI `App`/Dispatcher before reading
   `GetActivatedEventArgs`, or read the WASDK command-line activation contract instead of AppInstance.

## Go / no-go

**No-go for a full migration now; keep the C# Gui as the shipping app. Do not start a partial UI port.**

Key evidence:

- The P0 shows the terminal core is reproducible (ConPTY+libghostty-vt+Win2D 58-59 fps, IME, focus,
  chrome), but the reactor preview imposes Win32 reimplementation of whole UI areas: the XAML pointer
  input is not DPI-scaled, the XAML native event dispatch and the OverlappedPresenter are timing/DPI
  fragile, and the toast activation path is blocked.
- The existing C#/WinUI 3 Gui already uses the same libghostty-vt/Win2D/ConPTY and handles DPI input,
  the title bar, notifications and Win10 support. The port has no demonstrated performance gain
  (58-59 fps is the XAML compositor ceiling; the C# app shares it) and a large regression surface.
- The 0.101 preview lacks manifest/DPI integration, title-bar/AUMID helpers, and a reliable unpackaged
  activation story. Upstream work is needed before a port can be evaluated again.

Revisit only if (a) the reactor's XAML DPI/input and AppLifecycle activation are fixed upstream, and
(b) there is a concrete product requirement the C# app cannot meet. A contained Rust component could
be reconsidered later, but the current evidence does not justify a partial migration either.
