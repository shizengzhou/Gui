# windows-reactor 0.101 against Gui: DPI / title-bar findings

> Spike notes for the migration evaluation. Windows 10 1909 (build 18363), 2560x1600 panel at
> 200% (logical 1280x800), WinAppSDK 2.6.4 self-contained, Windows Reactor 0.101.

## 1. The exe is DPI-unaware without a manifest

The stock `windows-reactor` app exe carries no `app.manifest` DPI declaration, so the process
starts **DPI-unaware**. On the 200% panel:

- `GetDpiForWindow` reports **96** while the monitor is at 192.
- XAML lays out 1:1 in physical pixels (a requested 640 DIP client becomes a 640 px window), but
  the compositor still reports `RasterizationScale = 2`.
- The `SwapChainPanel` metrics come back 640x391 DIP @ scale 2, so a Win2D swapchain created at
  DIP size x 192 DPI is 1280x782 physical in a 640x391 physical panel: the terminal renders 2x
  and is clipped to the top-left quarter. The C# Gui avoids this with
  `PerMonitorV2` in `app.manifest`.

**Workaround used by the spike:** call `SetProcessDpiAwarenessContext(-4)` (PER_MONITOR_AWARE_V2)
as the first statement of `main`. After that the window is really 640 DIP = 1280 physical, the
XAML metrics are DIPs, and the renderer stays 1:1. The equivalent manifest declaration is
probably the upstream fix; a runtime call is enough for the spike.

## 2. XAML pointer input is not DPI-scaled

With PerMonitorV2 active the **layout** is in DIPs but `PointerEventInfo` arrives in **physical
pixels treated as DIPs**:

- Click at client physical (410, 38) on a window whose header is 38 DIP high and whose caption
  spans physical 1004..1280.
- The event goes to the **content** Border with `window_x = 410`, `window_y = 38.5` - i.e. the
  pointer y is 38.5 *DIP* while the visual header is 76 physical / 38 DIP. The point is on the
  header visually but below it in input space, and x = 410 is far right of the 320 DIP content
  that is actually under the cursor.

Consequences: XAML caption buttons, hover, terminal selection, the command palette and anything
else driven by pointer position are off by the rasterization scale at 200%. Keyboard, TextBox
text input and IME are unaffected.

**Workaround used by the spike for the window chrome:** the header is covered by a layered,
non-activating owned popup (`GuiSpikeDragBar`) whose `WM_NCHITTEST` splits it into
`HTCAPTION` / `HTMINBUTTON` / `HTMAXBUTTON` / `HTCLOSE` in physical pixels. The XAML header still
draws the title and the three glyphs; the Win32 layer owns all input. This mirrors what the C#
Gui does with `InputNonClientPointerSource` regions on Windows 11.

This one is a migration blocker for panel/palette/selection parity and needs an upstream fix or
a blanket Win32 input layer.

## 3. `OverlappedPresenter` timing vs XAML native events

Calling `AppWindow.Presenter().cast::<OverlappedPresenter>().SetBorderAndTitleBar(true, false)`
from the reactor `create` callback (before the first view / before the XAML content exists)
**silently kills the native control events**:

- TextBox `TextChanged` and our added `TextCompositionStarted/Changed/Ended` never fire.
- Button `Click` never fires.
- Routed UIElement events (GotFocus, PointerPressed) still work; `request_text`/`request_set_text`
  still work, so the TextBox and its text are alive - only the native handler dispatch is gone.

Deferring the same call with `PostMessage(WM_APP_PRESENTER)` until after the first frame restores
everything (verified with the IME end-to-end run). On Win10 1909 the presenter call then succeeds
but leaves the **system caption** in the client; `SetWindowLong(GWL_STYLE) & ~WS_CAPTION` +
`SetWindowPos(SWP_FRAMECHANGED)` in the deferred step removes it.

Even with the caption removed, WinUI still reserves a ~36 px default TitleBar strip above the
XAML content on this build. The remaining fix is the XAML-side
`Window.SetExtendsContentIntoTitleBar(true)` (the reactor does this when the view contains its
`TitleBar` control, but the custom chrome deliberately has none). Until then the window has the
custom 38 DIP header plus a blank default title strip.

## 4. Misc

- The panel metrics are **DIPs** (XAML `ActualWidth/Height`), not physical pixels. Divide/multiply
  by the rasterization scale only where the Win32 side needs physical coordinates.
- `GetDpiForWindow` on the reactor window still returns 96 on the Rust side even after
  `SetProcessDpiAwarenessContext(-4)` (the window itself reports 192 from other processes). The
  spike seeds the chrome layout with the panel's `RasterizationScale` instead.
- The reactor's window is cascaded at (20%, 20%) of the work area and can end up partly
  off-screen. Center it after the window is shown (the C# `MainWindow` does the same).
- Windows 11 snap-layouts flyouts (`InputNonClientPointerSource` regions) do not exist on
  Windows 10 1909; Aero Snap (drag to edge) works through the normal `HTCAPTION` move loop.
