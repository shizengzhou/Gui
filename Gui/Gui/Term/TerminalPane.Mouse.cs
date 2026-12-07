using System;
using System.Diagnostics;
using System.Text.RegularExpressions;
using DispatcherQueue = Microsoft.UI.Dispatching.DispatcherQueue;
using DispatcherQueueTimer = Microsoft.UI.Dispatching.DispatcherQueueTimer;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.Graphics.Canvas.UI.Xaml;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Input;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Animation;
using Microsoft.UI.Xaml.Shapes;
using Windows.ApplicationModel.DataTransfer;
using Windows.Foundation;
using Windows.System;
using Windows.UI;
using Windows.UI.Core;
using Windows.UI.Text;

namespace Gui.Term;

public sealed partial class TerminalPane
{
    // ---------------- selection auto-scroll ----------------

    /// <summary>
    /// The screen (scrollback-absolute) row currently shown at a viewport row. The anchor is
    /// kept in this space so it stays on the same text while auto-scrolling.
    /// </summary>
    private uint ScreenRow(ushort viewportY) =>
        _session.Scrollbar(out _, out ulong offset, out _)
            ? (uint)(offset + viewportY)
            : viewportY;

    private void SetSelectionScroll(int direction)
    {
        if (direction == 0 || _selectScrollTimer is null)
        {
            StopSelectionScroll();
            return;
        }

        _selectScrollDirection = direction;
        if (!_selectScrollTimer.IsRunning) _selectScrollTimer.Start();
    }

    private void StopSelectionScroll()
    {
        _selectScrollDirection = 0;
        _selectScrollTimer?.Stop();
    }

    /// <summary>One timer tick: scroll one row, then move the selection endpoint to the edge.</summary>
    private void StepSelectionScroll()
    {
        if (!_selecting || _selectScrollDirection == 0)
        {
            StopSelectionScroll();
            return;
        }

        if (!_session.Scrollbar(out ulong total, out ulong offset, out ulong len))
        {
            StopSelectionScroll();
            return;
        }

        ulong last = total > len ? total - len : 0;
        if ((_selectScrollDirection < 0 && offset > 0) ||
            (_selectScrollDirection > 0 && offset < last))
        {
            _session.Scroll(_selectScrollDirection);
        }

        ExtendSelectionToPointer();
    }

    /// <summary>
    /// Snaps mouse-selection endpoints out to the edges of a wide glyph: a CJK character owns
    /// both of its cells, so selecting either half has to select the whole glyph. The earlier
    /// endpoint takes the glyph's first cell and the later one its second.
    /// </summary>
    private void SnapWideSelection(ulong offset, uint anchorScreenY, uint cursorScreenY,
        ref ushort anchorX, ref ushort cursorX)
    {
        bool anchorLater = anchorScreenY > cursorScreenY ||
            (anchorScreenY == cursorScreenY && anchorX > cursorX);
        anchorX = SnapWideX(anchorX, anchorScreenY, offset, later: anchorLater);
        cursorX = SnapWideX(cursorX, cursorScreenY, offset, later: !anchorLater);
    }

    private ushort SnapWideX(ushort x, uint screenY, ulong offset, bool later)
    {
        // A scrolled-off anchor has no visible cells to measure; it keeps the column it was
        // clicked at. While it is on screen both endpoints get snapped on every move.
        long viewportY = (long)screenY - (long)offset;
        if (viewportY < 0 || viewportY >= _rows) return x;
        if (!_session.WideSpan((int)viewportY, x, out int start, out int end)) return x;
        return (ushort)(later ? end : start);
    }

    /// <summary>Extends the selection to the edge cell under the last pointer position.</summary>
    private void ExtendSelectionToPointer()
    {
        if (!_selecting) return;
        if (!_session.Scrollbar(out _, out ulong offset, out _)) return;

        CellMetrics metrics = _renderer.CellMetrics;
        if (metrics.Width == 0 || metrics.Height == 0) return;

        int x = Math.Clamp((int)(_selectPointerX / _renderer.CellAdvanceX), 0, Math.Max(0, _cols - 1));
        int y = _selectPointerY < 0 ? 0
            : _selectPointerY >= _canvas.ActualHeight ? Math.Max(0, _rows - 1)
            : Math.Clamp((int)(_selectPointerY / metrics.Height), 0, Math.Max(0, _rows - 1));

        uint cursorScreenY = (uint)(offset + (ulong)y);
        ushort anchor = _anchorX;
        ushort cursor = (ushort)x;
        SnapWideSelection(offset, _anchorScreenY, cursorScreenY, ref anchor, ref cursor);
        if (_session.SetSelectionScreen(anchor, _anchorScreenY, cursor, cursorScreenY))
            Redraw();
    }

    private void ExtendSelection(ushort x, ushort y)
    {
        if (!_session.Scrollbar(out _, out ulong offset, out _))
        {
            ushort anchor = _anchorX;
            ushort cursor = x;
            SnapWideSelection(0, _anchorY, y, ref anchor, ref cursor);
            if (_session.SetSelection(anchor, _anchorY, cursor, y)) Redraw();
            return;
        }

        uint cursorScreenY = (uint)(offset + y);
        ushort start = _anchorX;
        ushort end = x;
        SnapWideSelection(offset, _anchorScreenY, cursorScreenY, ref start, ref end);
        if (_session.SetSelectionScreen(start, _anchorScreenY, end, cursorScreenY))
            Redraw();
    }

    private void ApplyRightClickAction(Point position)
    {
        switch (_config.RightClickAction)
        {
            case "ignore":
                break;
            case "copy":
                CopySelection();
                break;
            case "paste":
                PasteFromClipboard();
                break;
            case "copy-or-paste":
                if (_session.HasSelection()) CopySelection();
                else PasteFromClipboard();
                break;
            default:
                // "context-menu" (the default) shows a menu instead of acting
                // immediately, like Ghostty.
                ShowContextMenu(position);
                break;
        }
    }

    /// <summary>
    /// "right-click-action = context-menu": Copy (only with a selection) and Paste.
    /// The menu is positioned at the pointer and never acts on its own.
    /// </summary>
    private void ShowContextMenu(Point position)
    {
        // Opening the flyout inside the pointer event lets the right-tap/context-request
        // that follows light-dismiss it. Post it so those events finish first.
        if (_dispatcher is null)
        {
            ShowContextMenuNow(position);
            return;
        }
        _dispatcher.TryEnqueue(() => Diag.Guard("pane.menu", () => ShowContextMenuNow(position)));
    }

    private void ShowContextMenuNow(Point position)
    {
        if (_closed) return;
        // Only one menu at a time: a second right-click while the first is up must not leave
        // the earlier one holding this pane through the handlers on its items.
        _contextMenu?.Hide();

        var menu = new MenuFlyout();
        _contextMenu = menu;
        // Every item's click captures `this`, so each has to come off when the menu goes away.
        // They are released on Closed rather than parked on _unsubscribes: a menu is built per
        // right-click, and a growing list of dead menus would root every one of them.
        var detaches = new List<Action>();

        void AddItem(string text, Action action)
        {
            var item = new MenuFlyoutItem { Text = text };
            RoutedEventHandler click = (_, _) =>
            {
                if (!_closed) action();
            };
            item.Click += click;
            menu.Items.Add(item);
            detaches.Add(() => item.Click -= click);
        }

        // The menu intentionally shows no shortcut hints: copy and paste are bound to
        // Ctrl+Shift+C / Ctrl+Shift+V, which the plain Ctrl+C / Ctrl+V labels would mislead.
        var copy = new MenuFlyoutItem
        {
            Text = Strings.Copy,
            IsEnabled = _session.HasSelection(),
        };
        RoutedEventHandler copyClick = (_, _) =>
        {
            if (!_closed) CopySelection();
        };
        copy.Click += copyClick;
        detaches.Add(() => copy.Click -= copyClick);
        menu.Items.Add(copy);

        var paste = new MenuFlyoutItem { Text = Strings.Paste };
        RoutedEventHandler pasteClick = (_, _) =>
        {
            if (!_closed) PasteFromClipboard();
        };
        paste.Click += pasteClick;
        detaches.Add(() => paste.Click -= pasteClick);
        menu.Items.Add(paste);

        menu.Items.Add(new MenuFlyoutSeparator());
        AddItem(Strings.SplitRight, () => OnSplitRight?.Invoke(this));
        AddItem(Strings.SplitDown, () => OnSplitDown?.Invoke(this));
        AddItem(Strings.SplitLeft, () => OnSplitLeft?.Invoke(this));
        AddItem(Strings.SplitUp, () => OnSplitUp?.Invoke(this));

        menu.Items.Add(new MenuFlyoutSeparator());
        AddItem(Strings.CloseSplit, () => OnClosePane?.Invoke(this));

        // Clearing the list leaves this closure holding nothing that captures `this`, so a
        // flyout XAML keeps alive after it closed cannot root the pane either.
        menu.Closed += (_, _) =>
        {
            foreach (Action detach in detaches) detach();
            detaches.Clear();
        };

        menu.ShowAt(_canvas, new FlyoutShowOptions { Position = position });
    }

    /// <summary>
    /// Hides the pane's right-click menu. A caption press has to call this: the drag bars are
    /// native child windows, so the flyout's light dismiss never sees the press.
    /// </summary>
    public void HideContextMenu()
    {
        _contextMenu?.Hide();
        _contextMenu = null;
    }

    // ---------------- mouse reporting and links ----------------

    private int PointerMods() => ModifierKeys.Chord(_config.KeyRemaps) &
        (GhosttyNative.MODS_CTRL | GhosttyNative.MODS_ALT | GhosttyNative.MODS_SHIFT);

    /// <summary>
    /// Sends one mouse event to the running program when it is in a mouse tracking mode.
    /// "mouse-reporting" and "mouse-shift-capture" decide whether the press is reported or
    /// handled locally (shift extends the selection unless the config says otherwise).
    /// </summary>
    private bool TryReportMouse(int action, int button, int mods, PointerPoint point)
    {
        if (!MouseReportingEnabled) return false;
        if (!_config.MouseReporting) return false;

        bool shift = (mods & GhosttyNative.MODS_SHIFT) != 0;
        if (shift && _config.MouseShiftCapture is not ("true" or "always")) return false;

        CellMetrics metrics = _renderer.CellMetrics;
        if (metrics.Width == 0 || metrics.Height == 0) return false;

        double cellX = Math.Max(0, Math.Floor(point.Position.X / _renderer.CellAdvanceX));
        double cellY = Math.Max(0, Math.Floor(point.Position.Y / metrics.Height));
        if (!_session.EncodeMouse(action, button, mods, cellX, cellY, out byte[] bytes))
            return false;

        _session.WriteInput(bytes);
        return true;
    }

    /// <summary>One row of a hovered link: the cell run it covers on that viewport row.</summary>
    private readonly record struct LinkRun(int Y, int StartX, int EndX);

    /// <summary>One hovered link: the value to open plus the cell runs it covers.</summary>
    private readonly record struct LinkTarget(string Text, bool Osc8, bool IsUrl, LinkRun[] Runs);

    /// <summary>
    /// Ghostty strips Shift from the comparison modifiers when it escapes a mouse capture;
    /// otherwise Shift is part of the chord and Ctrl+Shift must not match the Ctrl-only link.
    /// </summary>
    private int LinkMods(int mods)
    {
        if (!MouseTrackingCaptured()) return mods;

        bool shift = (mods & GhosttyNative.MODS_SHIFT) != 0;
        return shift && _config.MouseShiftCapture is not ("true" or "always")
            ? mods & ~GhosttyNative.MODS_SHIFT
            : mods;
    }

    /// <summary>
    /// Ghostty only looks for links when the pointer is not owned by a mouse-aware program,
    /// unless Shift is escaping that capture.
    /// </summary>
    private bool LinkHoverAllowed(int mods)
    {
        if (!MouseTrackingCaptured()) return true;

        bool shift = (mods & GhosttyNative.MODS_SHIFT) != 0;
        return shift && _config.MouseShiftCapture is not ("true" or "always");
    }

    private bool MouseTrackingCaptured() =>
        MouseReportingEnabled && _config.MouseReporting && _session.MouseTrackingActive();

    /// <summary>
    /// Re-evaluates the hovered link without waiting for pointer motion. Ghostty refreshes
    /// links whenever the modifier state changes (Ctrl press or release).
    /// </summary>
    public void RefreshLinkHover()
    {
        if (!_pointerInside) return;
        UpdateLinkHover(_hoverPoint, PointerMods());
    }

    private void UpdateLinkHover(Point position, int mods)
    {
        _hoverPoint = position;
        _pointerInside = true;

        if (!_config.LinkUrl && !_config.LinkOsc8)
        {
            SetHoverUrl(null);
            return;
        }

        if (!CellAt(position, out ushort x, out ushort y))
        {
            SetHoverUrl(null);
            return;
        }

        // The default URL matcher and OSC 8 both use exactly Ctrl (Ghostty's
        // ctrlOrSuper); Shift or Alt make it a different chord and must not match.
        if (!LinkHoverAllowed(mods) || LinkMods(mods) != GhosttyNative.MODS_CTRL)
        {
            _hoverX = x;
            _hoverY = y;
            _hoverHadCtrl = false;
            SetHoverUrl(null);
            return;
        }

        if (_hoverUrl is not null && _hoverHadCtrl && x == _hoverX && y == _hoverY)
        {
            UpdateLinkPreview();
            UpdateLinkUnderline();
            return;
        }

        _hoverX = x;
        _hoverY = y;
        _hoverHadCtrl = true;

        LinkTarget? link = LinkAt(x, y);
        _hoverOsc8 = link?.Osc8 == true;
        _hoverRuns.Clear();
        if (link is { } target) _hoverRuns.AddRange(target.Runs);
        SetHoverUrl(link?.Text);
    }

    /// <summary>The OSC 8 hyperlink or matched URL/path at a viewport cell.</summary>
    private LinkTarget? LinkAt(ushort x, ushort y)
    {
        if (_config.LinkOsc8)
        {
            string? uri = _session.HyperlinkAt(x, y);
            if (uri is not null) return Osc8Run(uri, x, y);
        }

        if (_config.LinkUrl) return UrlAt(x, y);

        return null;
    }

    /// <summary>
    /// The run of cells carrying one OSC 8 URI. The run follows the soft wrap onto the
    /// rows above and below, so a hyperlink split by the right edge still underlines and
    /// opens as one link.
    /// </summary>
    private LinkTarget Osc8Run(string uri, ushort x, ushort y)
    {
        int firstY = y;
        int firstX = x;
        while (true)
        {
            if (firstX > 0 && _session.HyperlinkAt((ushort)(firstX - 1), (ushort)firstY) == uri)
            {
                firstX--;
                continue;
            }
            if (firstX == 0 && firstY > 0 && _session.RowIsContinuation(firstY) &&
                _session.HyperlinkAt((ushort)(_cols - 1), (ushort)(firstY - 1)) == uri)
            {
                firstY--;
                firstX = _cols - 1;
                continue;
            }
            break;
        }

        var runs = new List<LinkRun>();
        int rowStart = firstX;
        int currentY = firstY;
        int currentX = firstX;
        while (true)
        {
            if (_session.HyperlinkAt((ushort)currentX, (ushort)currentY) != uri)
            {
                // The cell clicked is always part of the run; the scan only leaves it when
                // the run itself has no cells there (a stale render state).
                if (runs.Count == 0) runs.Add(new LinkRun(y, x, x));
                break;
            }

            if (currentX + 1 < _cols &&
                _session.HyperlinkAt((ushort)(currentX + 1), (ushort)currentY) == uri)
            {
                currentX++;
                continue;
            }

            runs.Add(new LinkRun(currentY, rowStart, currentX));
            if (_session.RowWraps(currentY) && currentY + 1 < _rows)
            {
                currentY++;
                currentX = 0;
                rowStart = 0;
                continue;
            }
            break;
        }

        return new LinkTarget(uri, true, true, runs.ToArray());
    }

    /// <summary>
    /// The URL or file path covering the cell, matching Ghostty's default matcher. A
    /// soft-wrapped line is matched as one string, so a URL split by the right edge is found
    /// whole; the joined text is mapped back to cells so the covered runs can be underlined
    /// row by row. A grapheme can be more than one UTF-16 unit, so a plain string index would
    /// drift and report the wrong cell.
    /// </summary>
    private LinkTarget? UrlAt(ushort x, ushort y)
    {
        _session.UpdateRenderState();
        List<(int Y, string[] Cells)>? line = _session.WrappedLineAt(y);
        if (line is null || line.Count == 0) return null;

        var text = new System.Text.StringBuilder();
        var cellTextStart = new List<int>();
        var cellY = new List<int>();
        var cellX = new List<int>();
        int targetCell = -1;

        for (int r = 0; r < line.Count; r++)
        {
            (int rowY, string[] cells) = line[r];
            for (int i = 0; i < cells.Length; i++)
            {
                if (rowY == y && i == x) targetCell = cellTextStart.Count;
                cellTextStart.Add(text.Length);
                cellY.Add(rowY);
                cellX.Add(i);
                text.Append(cells[i]);
            }
        }
        if (targetCell < 0) return null;
        cellTextStart.Add(text.Length);

        try
        {
            foreach (Match match in UrlPattern.Matches(text.ToString()))
            {
                int matchStart = match.Index;
                int matchEnd = match.Index + match.Length;
                if (matchEnd <= cellTextStart[targetCell] || matchStart >= cellTextStart[targetCell + 1])
                    continue;

                // One run per row: a wrapped match is underlined on every row it covers.
                var runs = new List<LinkRun>();
                int runY = -1, runStart = 0, runEnd = -1;
                for (int cell = 0; cell < cellY.Count; cell++)
                {
                    if (cellTextStart[cell + 1] <= matchStart || cellTextStart[cell] >= matchEnd) continue;
                    if (cellY[cell] != runY)
                    {
                        if (runY >= 0) runs.Add(new LinkRun(runY, runStart, runEnd));
                        runY = cellY[cell];
                        runStart = cellX[cell];
                    }
                    runEnd = cellX[cell];
                }
                if (runY >= 0) runs.Add(new LinkRun(runY, runStart, runEnd));
                if (runs.Count == 0) continue;

                string value = match.Value;
                bool isUrl = UrlSchemePattern.IsMatch(value) ||
                             value.StartsWith("www.", StringComparison.OrdinalIgnoreCase);
                if (value.StartsWith("www.", StringComparison.OrdinalIgnoreCase))
                    value = "https://" + value;

                return new LinkTarget(value, false, isUrl, runs.ToArray());
            }
        }
        catch (RegexMatchTimeoutException)
        {
            // A pathological line must not stall the pointer; treat it as plain text.
        }

        return null;
    }

    private void SetHoverUrl(string? url)
    {
        _hoverUrl = url;
        if (url is null)
        {
            _hoverOsc8 = false;
            _hoverRuns.Clear();
        }
        UpdateLinkPreview();
        UpdateLinkUnderline();
        _canvasHost?.ShowHand(url is not null);
    }

    /// <summary>
    /// "link-previews" true shows a badge for every hovered link, "osc8" only for OSC 8
    /// hyperlinks, and false hides it. The badge follows the pointer and never takes input.
    /// </summary>
    private void UpdateLinkPreview()
    {
        if (_linkPreview is null || _linkPreviewText is null) return;

        bool enabled = _config.LinkPreviews != "false" &&
                       (_config.LinkPreviews != "osc8" || _hoverOsc8);
        if (_hoverUrl is null || !enabled)
        {
            _linkPreview.Visibility = Visibility.Collapsed;
            return;
        }

        _linkPreviewText.Text = _hoverUrl;
        _linkPreview.Visibility = Visibility.Visible;

        // The badge lives in the canvas row, so the point is relative to the canvas; the
        // margin restores the pane padding and keeps the badge inside the surface.
        double left = Math.Clamp(_canvas.Margin.Left + _hoverPoint.X + 14, 4,
            Math.Max(4, _canvas.Margin.Left + _canvas.ActualWidth - 120));
        double top = _canvas.Margin.Top + _hoverPoint.Y + 24;
        if (top + 28 > _canvas.Margin.Top + _canvas.ActualHeight)
            top = Math.Max(4, _canvas.Margin.Top + _hoverPoint.Y - 32);
        _linkPreview.Margin = new Thickness(left, top, 0, 0);
    }

    /// <summary>
    /// Draws Ghostty's hover underline across the link's cell runs: one border per viewport
    /// row, so a link that wraps at the right edge is underlined on every row it covers.
    /// </summary>
    private void UpdateLinkUnderline()
    {
        if (_underlineLayer is null) return;

        CellMetrics metrics = _renderer.CellMetrics;
        bool visible = _hoverUrl is not null && _pointerInside && _hoverRuns.Count > 0 &&
                       metrics.Width != 0 && metrics.Height != 0;

        for (int i = 0; i < _hoverRuns.Count; i++)
        {
            if (!visible) break;

            LinkRun run = _hoverRuns[i];
            if (run.StartX < 0 || run.EndX < run.StartX) continue;

            while (_linkUnderlines.Count <= i)
            {
                var underline = new Border
                {
                    HorizontalAlignment = HorizontalAlignment.Left,
                    VerticalAlignment = VerticalAlignment.Top,
                    IsHitTestVisible = false,
                    Visibility = Visibility.Collapsed,
                    Background = new SolidColorBrush(Theme.TextStrong()),
                };
                _linkUnderlines.Add(underline);
                _underlineLayer.Children.Add(underline);
            }

            Border border = _linkUnderlines[i];
            double left = _canvas.Margin.Left + run.StartX * (double)_renderer.CellAdvanceX;
            double top = _canvas.Margin.Top + run.Y * (double)metrics.Height + metrics.Height - 1.5;
            border.Margin = new Thickness(left, top, 0, 0);
            border.Width = Math.Max(1.0, (run.EndX - run.StartX + 1) * (double)_renderer.CellAdvanceX);
            border.Height = 1.5;
            border.Visibility = Visibility.Visible;
        }

        for (int i = visible ? _hoverRuns.Count : 0; i < _linkUnderlines.Count; i++)
            _linkUnderlines[i].Visibility = Visibility.Collapsed;
    }

    /// <summary>
    /// Ghostty resolves a relative path match against the terminal's working directory and
    /// only uses the result when it exists; everything else goes to the opener unchanged.
    /// </summary>
    private string ResolveForOpening(string text)
    {
        if (System.IO.Path.IsPathRooted(text)) return text;

        string directory = WorkingDirectory();
        if (string.IsNullOrEmpty(directory)) return text;

        try
        {
            string resolved = System.IO.Path.GetFullPath(System.IO.Path.Combine(directory, text));
            if (System.IO.File.Exists(resolved) || System.IO.Directory.Exists(resolved))
                return resolved;
        }
        catch (Exception error) when (error is ArgumentException or NotSupportedException or
                                          System.IO.PathTooLongException)
        {
            // Not something the file system can resolve; open the raw match instead.
        }

        return text;
    }

    private static void OpenLink(string url)
    {
        try
        {
            Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
        }
        catch (Exception error)
        {
            Diag.LogException("pane.openLink", error);
        }
    }

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern int ShowCursor(bool show);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern bool MessageBeep(uint type);

    private const string BellTitlePrefix = "\U0001F514 ";

    /// <summary>
    /// "bell-features = audio": plays "bell-audio-path" through the media pipeline so
    /// "bell-audio-volume" is honored. Failures are non-fatal, like Ghostty's.
    /// </summary>
    private void PlayBellAudio()
    {
        string path = _config.BellAudioPath;
        if (path.Length == 0 || !System.IO.File.Exists(path)) return;
        try
        {
            _bellPlayer ??= new Windows.Media.Playback.MediaPlayer();
            _bellPlayer.Source = Windows.Media.Core.MediaSource.CreateFromUri(new Uri(path));
            _bellPlayer.Volume = _config.BellAudioVolume;
            _bellPlayer.Play();
        }
        catch (Exception error)
        {
            Diag.LogException("pane.bellAudio", error);
        }
    }

    private void HidePointer()
    {
        if (!_config.MouseHideWhileTyping || _cursorHidden) return;
        ShowCursor(false);
        _cursorHidden = true;
    }

    private void ShowPointer()
    {
        if (!_cursorHidden) return;
        ShowCursor(true);
        _cursorHidden = false;
    }

    /// <summary>
    /// Double-click selects the word under the pointer. "selection-word-chars" lists the
    /// characters that end a word; blank cells and whitespace always end one.
    /// </summary>
    private void SelectWordAt(ushort x, ushort y)
    {
        if (!_ready) return;

        // The last frame may have painted before the most recent output arrived.
        _session.UpdateRenderState();
        string[]? row = _session.RowCells(y);
        if (row is null) return;

        // Ghostty's own cell widths, so a click on the empty second cell of a wide glyph is
        // treated as a click on the glyph and a word ending on one keeps its second cell.
        int[]? kinds = _session.RowCellKinds(y);
        bool IsHead(int cell) => kinds is not null && cell >= 0 && cell < kinds.Length &&
            kinds[cell] is GhosttyNative.WIDE_WIDE or GhosttyNative.WIDE_SPACER_HEAD;
        bool IsTail(int cell) => kinds is not null && cell >= 0 && cell < kinds.Length &&
            kinds[cell] == GhosttyNative.WIDE_SPACER_TAIL;

        int click = x;
        if (IsTail(click)) click--;

        if (!WordSelection.TryExpand(row, click, _config.SelectionWordChars, out int start, out int end))
        {
            _session.ClearSelection();
            Redraw();
            return;
        }

        if (end + 1 < row.Length && IsHead(end)) end++;

        _anchorX = (ushort)start;
        _anchorY = y;
        if (!_session.SetSelection((ushort)start, y, (ushort)end, y)) return;

        Redraw();
        if (_config.CopyOnSelect) CopySelection();
    }

    /// <summary>Triple-click selects the whole line, ignoring trailing blanks.</summary>
    private void SelectLineAt(ushort y)
    {
        if (!_ready) return;

        _session.UpdateRenderState();
        string[]? row = _session.RowCells(y);
        if (row is null) return;

        int end = row.Length - 1;
        while (end >= 0 && string.IsNullOrWhiteSpace(row[end])) end--;
        if (end < 0)
        {
            _session.ClearSelection();
            Redraw();
            return;
        }

        // Trailing blank detection stops on a wide glyph's head; add its second cell back.
        int[]? kinds = _session.RowCellKinds(y);
        if (end + 1 < row.Length && kinds is not null && end < kinds.Length &&
            kinds[end] is GhosttyNative.WIDE_WIDE or GhosttyNative.WIDE_SPACER_HEAD) end++;

        _anchorX = 0;
        _anchorY = y;
        if (!_session.SetSelection(0, y, (ushort)end, y)) return;

        Redraw();
        if (_config.CopyOnSelect) CopySelection();
    }
}
