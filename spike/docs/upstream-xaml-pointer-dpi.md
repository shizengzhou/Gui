# Upstream report draft: XAML pointer input is not DPI-scaled (windows-reactor 0.101)

> Draft only; no issue/PR has been opened. Windows 10 1909, 2560x1600 panel at 200%,
> WinAppSDK 2.6.4 self-contained.

## Symptom

A PerMonitorV2 windows-reactor window whose XAML content is laid out in DIPs receives
`PointerEventInfo` coordinates in **physical pixels treated as DIPs**. XAML controls that are
visually under the pointer are missed; at 200% everything is offset by the rasterization
scale (2x). Keyboard and IME are unaffected.

## Reproduction (spike, 560x320 DIP client = 1120x640 physical)

- A 38 DIP header with three 46 DIP caption cells at the right. The right-most cell is
  physically at x 1004..1280.
- A single click at client physical (410, 38) - visually on the header - produces a
  `PointerPressed` on the **content** Border with `window_x = 410`, `window_y = 38.5`.
  The header is 0..38 **DIP** in input space, so the point is below it; x = 410 is also far
  outside the 320 DIP of content that is actually under the pointer.
- The caption Buttons (`Border` with `on_pointer_released`) never fire; a click at the
  physical caption position hits the terminal instead.
- The same window at 100% behaves correctly, which points at the scale conversion rather
  than at the hit-test tree.

## Where it seems to go wrong

- The XAML island host is the visible `Microsoft.UI.Content.DesktopChildSiteBridge` child
  HWND (plus the hidden `InputSiteWindowClass`). The XAML content's `ActualWidth` is DIPs
  (560), the window client is physical (1120), and the compositor reports
  `RasterizationScale = 2`.
- The pointer events reach the XAML, but the point is not divided by the rasterization
  scale on the way in (or the island's input-space size is taken as the physical client
  instead of client/scale). We could not find a reactor-side switch that changes this.
- WinUI 3 routes pointer/keyboard through CoreMessaging/raw input: the classic
  `WM_MOUSE*`/`WM_POINTER*` messages never reach the top-level window proc (a
  `SetWindowSubclass` sees none of them), so an app cannot trivially rewrite the messages
  either.

## Suggested fix

- Convert the `DesktopChildSiteBridge`/`InputSite` pointer coordinates by the island's
  `RasterizationScale` (or size the XAML input space to the client in DIPs) before the
  `PointerPoint` is built. The same correction should apply to touch/pen and to the
  pointer hover/capture paths.
- A regression test could host a 200% XAML island with a full-window Grid and assert that
  a click at physical (x, y) reports (x/2, y/2) DIPs and hits the element drawn there.

## App-side workaround used by the Gui spike

- The window chrome hit layer is a layered owned popup (`WM_NCHITTEST` -> HTCAPTION /
  HTMINBUTTON / HTMAXBUTTON / HTCLOSE), independent of XAML input.
- The terminal/palette pointer layer owns a raw mouse registration
  (`RegisterRawInputDevices(RIDEV_INPUTSINK)`) on the top-level window; `WM_INPUT` ->
  `GetCursorPos` -> `ScreenToClient` -> divide by the panel rasterization scale -> DIPs ->
  grid cell / palette row. Selection/copy and palette clicks work at 200% this way.
- The Reactor app must call `SetProcessDpiAwarenessContext(-4)` itself: without a manifest
  the exe starts DPI-unaware (GetDpiForWindow 96), the XAML lays out 1:1 in physical
  pixels while the compositor still reports scale 2, and the swap chain renders 2x clipped.
