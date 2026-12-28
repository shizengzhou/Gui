using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Threading;
using Gui.Term.Native;

namespace Gui.Term;

/// <summary>Cell size in physical pixels.</summary>
public struct CellMetrics
{
    public uint Width;
    public uint Height;

    public CellMetrics(uint width, uint height)
    {
        Width = width;
        Height = height;
    }
}

/// <summary>
/// One horizontal search highlight in viewport coordinates: zero-based row, inclusive
/// start/end columns, and whether it is the currently selected match.
/// </summary>
public readonly record struct SearchSpan(int Row, int StartX, int EndX, bool Selected);

/// <summary>
/// Windows terminal session backed by the shared Rust GuiCoreSession and GuiCoreFrame.
/// The platform ConPTY stays host-owned and its output is pumped through the Rust VT core.
/// </summary>
public sealed unsafe class GuiCoreTerminalSession : IDisposable
{
    public Guid Id { get; } = Guid.CreateVersion7();

    private readonly ITerminalPlatform _platform;
    private readonly GuiCoreSession _core;
    private IPtyProcess? _pty;
    private bool _disposed;
    private bool _exitNotified;
    private readonly PendingOutput _pending = new();
    private readonly object _pendingLock = new();
    private readonly object _inputLock = new();
    private readonly ProgramStatusTracker _programStatus = new();
    private readonly RestoreText _restoreText = new();
    private ushort _cols = 80;
    private ushort _rows = 24;
    private CellMetrics _cellMetrics = new(8, 16);
    private string _shellExecutable = string.Empty;
    private long _unownedSince;
    private const long UnownedGraceMs = 10_000;
    private string _clipboardReadPolicy = "ask";
    private string _clipboardWritePolicy = "allow";
    private ulong _scrollbackBytes = 50_000_000;
    private ulong _scrollbackLines = ulong.MaxValue;
    private bool _shellIntegrationEngaged;
    private bool _xtChecksumReport;
    private byte _xtChecksumExtension;

    public Action<Action>? Post;
    public Action? OnUpdate;
    public Action? OnOutput;
    public Action<string>? OnTitle;
    public Action? OnBell;
    public Action? OnExit;
    public Action<int, TimeSpan>? OnCommandFinished;
    public Action<int, int>? OnProgress;
    public Action? OnProgramStatus;
    public Action<ProgramStatusInfo>? OnProgramAttention;
    public Action<string, string>? OnDesktopNotification;
    public Action<int, int>? OnResizeWindow;

    public GuiCoreTerminalSession(ITerminalPlatform platform, byte[]? snapshot = null)
    {
        _platform = platform;
        _core = new GuiCoreSession(cols: 80, rows: 24);
        _core.WriteOutputHandler = bytes => WriteInput(bytes);
        _programStatus.Attention = info => OnProgramAttention?.Invoke(info);
        GuiCorePngDecoder.Install(platform.PngDecoder);
        if (snapshot is not null) Restored = BuildRestoreText(snapshot);
        ApplyTheme(ThemeTokens.Terminal);
        SetKittyImageStorageLimit(320_000_000);
    }

    public int ExitCode => _pty?.ExitCode ?? -1;
    public TimeSpan Runtime => _pty?.Runtime ?? TimeSpan.Zero;
    public ProgramStatusInfo? ProgramStatus => _programStatus.Current;
    public bool Running => _pty is not null;
    internal long Revision => unchecked((long)_core.Revision);
    internal bool Restored { get; private set; }
    public bool AtPrompt => _core.AtPrompt;
    public bool CommandRunning
    {
        get
        {
            if (_exitNotified) return false;
            return _shellIntegrationEngaged
                ? _core.CommandRunning
                : (_pty?.HasChildProcesses ?? false);
        }
    }

    // ---------------- theme / options ----------------

    public void ApplyTheme(TerminalTheme theme)
    {
        Rgb background = theme.Background;
        Rgb foreground = theme.Foreground;
        Rgb cursor = theme.Cursor;
        Rgb[] palette;
        if (theme.Design)
        {
            bool light = ThemeTokens.PerceivedLuminance(background) > 0.5;
            palette = TerminalTheme.DesignPalette(light);
        }
        else if (theme.Custom)
        {
            palette = theme.Palette;
        }
        else
        {
            palette = TerminalTheme.DesignPalette(ThemeTokens.PerceivedLuminance(background) > 0.5);
        }

        var native = new GuiTheme
        {
            StructSize = (uint)sizeof(GuiTheme),
            Fg = Pack(foreground),
            Bg = Pack(background),
            Cursor = theme.CursorSet ? Pack(cursor) : 0,
            Flags = (theme.CursorSet ? 1u : 0u) | (1u << 3),
        };
        uint* p = native.Palette;
        int count = Math.Min(palette.Length, 256);
        for (int i = 0; i < count; i++) p[i] = Pack(palette[i]);
        _core.ApplyTheme(native);
    }

    private static uint Pack(Rgb color) =>
        ((uint)color.R << 16) | ((uint)color.G << 8) | color.B;

    public void SetScrollbackLimit(ulong bytes)
    {
        _scrollbackBytes = bytes;
        _core.SetScrollbackLimits((nuint)_scrollbackBytes, (nuint)_scrollbackLines);
    }

    public void SetScrollbackLimitLines(ulong lines)
    {
        _scrollbackLines = lines;
        _core.SetScrollbackLimits((nuint)_scrollbackBytes, (nuint)_scrollbackLines);
    }

    public void SetKittyImageStorageLimit(ulong bytes)
    {
        _core.SetKittyImageOptions(bytes, false, null, false);
    }

    public void SetTitleReport(bool enabled) => _core.SetTitleReport(enabled);

    public void SetEnquiryResponse(string response) => _core.SetEnquiryResponse(response);

    public void SetOscColorReportFormat(string format) => _core.SetOscColorReportFormat(format);

    public void SetXtChecksumReport(bool enabled)
    {
        _xtChecksumReport = enabled;
        _core.SetXtChecksum(_xtChecksumReport, _xtChecksumExtension);
    }

    public void SetXtChecksumExtension(byte bits)
    {
        _xtChecksumExtension = bits;
        _core.SetXtChecksum(_xtChecksumReport, _xtChecksumExtension);
    }

    public void ApplyClipboardSettings(string read, string write, ulong writeLimitBytes)
    {
        _clipboardReadPolicy = read;
        _clipboardWritePolicy = write;
        bool readAllowed = read == "allow";
        bool writeAllowed = write == "allow";
        _core.SetClipboardPolicies(readAllowed, writeAllowed, writeLimitBytes);
        if (readAllowed) RefreshClipboardText();
    }

    private void RefreshClipboardText()
    {
        if (_platform.Clipboard.TryReadText(out string text)) _core.SetClipboardText(text);
        else _core.SetClipboardText(string.Empty);
    }

    // ---------------- lifecycle ----------------

    public bool Start(string command, string workingDirectory, ushort cols, ushort rows, CellMetrics metrics,
        IReadOnlyList<(string Name, string Value)>? environment, string term, string input,
        string shellIntegration, ShellIntegrationFeatures shellFeatures)
    {
        if (_pty is not null) return false;

        _cols = cols;
        _rows = rows;
        _cellMetrics = metrics;

        if (string.IsNullOrEmpty(command)) command = _platform.Shells.DefaultShellPath();
        command = _platform.Shells.PreferGitBash(command);
        string executable = ExecutableToken(command);
        _shellExecutable = executable;
        command = ShellIntegration.Inject(command, shellIntegration, shellFeatures, executable);

        try
        {
            Diag.Debug("pty.start", $"session={Id} cols={cols} rows={rows} exec={executable}");
            var cellVariables = new List<(string Name, string Value)>
            {
                ("GUI_CELL_WIDTH", metrics.Width.ToString(System.Globalization.CultureInfo.InvariantCulture)),
                ("GUI_CELL_HEIGHT", metrics.Height.ToString(System.Globalization.CultureInfo.InvariantCulture)),
            };
            var merged = new List<(string Name, string Value)>(environment ?? Array.Empty<(string Name, string Value)>());
            merged.AddRange(cellVariables);
            environment = merged;
            _pty = _platform.PtyFactory.Start(command, (short)cols, (short)rows, workingDirectory,
                environment, term, inheritCursor: Restored);
        }
        catch (Exception error)
        {
            Diag.LogException("Session.start", error);
            return false;
        }

        _pty.OutputReceived += OnPtyOutput;
        _pty.Exited += OnPtyExited;
        _pty.ProcessExited += OnPtyProcessExited;

        Resize(cols, rows, metrics);
        _pty.BeginRead();
        if (input.Length > 0) _pty.Write(Encoding.UTF8.GetBytes(input));
        return true;
    }

    public void Stop()
    {
        if (_disposed) return;
        DetachPty();
    }

    private void DetachPty()
    {
        IPtyProcess? pty = Interlocked.Exchange(ref _pty, null);
        if (pty is null) return;
        pty.OutputReceived -= OnPtyOutput;
        pty.Exited -= OnPtyExited;
        pty.ProcessExited -= OnPtyProcessExited;
        pty.Dispose();
    }

    private void OnPtyOutput(byte[] buffer, int count)
    {
        Tap.Write("in", buffer.AsSpan(0, count));

        if (Post is null)
        {
            long since = Interlocked.CompareExchange(ref _unownedSince, Environment.TickCount64, 0);
            if (since != 0 && Environment.TickCount64 - since > UnownedGraceMs)
            {
                Diag.Warn("session.orphan", "no pane adopted this session; stopping the shell");
                DetachPty();
                return;
            }
        }
        else
        {
            Interlocked.Exchange(ref _unownedSince, 0);
        }

        lock (_pendingLock)
        {
            if (_disposed) return;
            _pending.Append(new ReadOnlySpan<byte>(buffer, 0, count));
        }
        Post?.Invoke(Drain);
    }

    private void OnPtyExited() => NotifyExit();
    private void OnPtyProcessExited() => NotifyExit();

    private void NotifyExit()
    {
        if (_exitNotified) return;
        _exitNotified = true;
        Post?.Invoke(() =>
        {
            Drain();
            Diag.Log("session.exit", $"code={ExitCode} runtime={Runtime.TotalMilliseconds:0}ms ");
            if (_programStatus.ClearBusy()) OnProgramStatus?.Invoke();
            OnExit?.Invoke();
        });
    }

    internal void FlushPending() => Post?.Invoke(Drain);

    private void Drain()
    {
        byte[]? bytes;
        lock (_pendingLock)
        {
            bytes = _pending.Take();
        }
        if (bytes is null) return;

        (byte[] visible, List<string> replies) = WindowSizeQueries.Extract(bytes, _cols, _rows,
            _cellMetrics.Width, _cellMetrics.Height);
        if (replies.Count > 0)
            WriteInput(Encoding.UTF8.GetBytes(string.Concat(replies)));
        if (_clipboardReadPolicy == "allow" && visible.AsSpan().IndexOf("\u001b]52;"u8) >= 0)
            RefreshClipboardText();
        if (visible.Length > 0)
        {
            try { _core.FeedPtyOutput(visible); }
            catch (Exception error) { Diag.LogException("Session.feed", error); }
        }
        PollEvents();
        OnOutput?.Invoke();
        OnUpdate?.Invoke();
    }

    public void WriteInput(ReadOnlySpan<byte> utf8)
    {
        if (utf8.IsEmpty) return;
        Tap.Write("out", utf8);
        lock (_inputLock)
            _pty?.Write(utf8);
    }

    public void WriteNotice(string text)
    {
        if (text.Length == 0) return;
        try { _core.FeedVt(text); } catch (Exception error) { Diag.LogException("Session.notice", error); }
        PollEvents();
        OnUpdate?.Invoke();
    }

    public void Resize(ushort cols, ushort rows, CellMetrics metrics)
    {
        if (cols == 0 || rows == 0) return;
        _cols = cols;
        _rows = rows;
        _cellMetrics = metrics;
        Diag.Debug("session.resize", $"cols={cols} rows={rows} pty={_pty is not null}");
        _pty?.Resize((short)cols, (short)rows);
        _core.Resize(cols, rows, metrics.Width, metrics.Height);
        OnUpdate?.Invoke();
    }

    // ---------------- events ----------------

    private void PollEvents()
    {
        GuiCoreEventRecord[] events;
        try { events = _core.DrainEvents(); }
        catch (Exception error)
        {
            Diag.LogException("Session.events", error);
            return;
        }
        foreach (GuiCoreEventRecord e in events) HandleEvent(e);
    }

    private void HandleEvent(GuiCoreEventRecord e)
    {
        switch (e.Kind)
        {
            case GuiCoreConstants.EventTitleChanged:
                if (!string.IsNullOrEmpty(e.Title)) OnTitle?.Invoke(e.Title);
                break;
            case GuiCoreConstants.EventBell:
                OnBell?.Invoke();
                break;
            case GuiCoreConstants.EventSemanticPrompt:
                _shellIntegrationEngaged = true;
                if (e.A == 1)
                {
                    if (_programStatus.ClearBusy()) OnProgramStatus?.Invoke();
                }
                break;
            case GuiCoreConstants.EventClipboardWrite:
                if ((e.Flags & 1) != 0)
                {
                    if (e.Body.Length == 0) _platform.Clipboard.TryClear();
                    else _platform.Clipboard.TryWriteText(e.Body);
                }
                break;
            case GuiCoreConstants.EventCommandFinished:
                OnCommandFinished?.Invoke((int)e.A, TimeSpan.FromMilliseconds(Math.Max(0, e.B)));
                break;
            case GuiCoreConstants.EventProgress:
                OnProgress?.Invoke((int)e.A, e.B < 0 ? 0 : (int)e.B);
                break;
            case GuiCoreConstants.EventDesktopNotification:
                OnDesktopNotification?.Invoke(e.Title, e.Body);
                break;
            case GuiCoreConstants.EventProgramStatus:
                HandleProgramStatusEvent(e);
                break;
            case GuiCoreConstants.EventResizeWindow:
                OnResizeWindow?.Invoke((int)e.B, (int)e.A);
                break;
            case GuiCoreConstants.EventReset:
                _shellIntegrationEngaged = false;
                if (_programStatus.Reset()) OnProgramStatus?.Invoke();
                break;
        }
    }

    private void HandleProgramStatusEvent(GuiCoreEventRecord e)
    {
        int state = (int)e.A;
        string id = _core.ProgramStatusText(3);
        if (state == 5)
        {
            if (_programStatus.Clear(id)) OnProgramStatus?.Invoke();
            return;
        }
        if (state < 0 || state > 4) return;

        int kind = (int)(e.Flags & 0xFF);
        int progress = e.B is >= 0 and <= 100 ? (int)e.B : -1;
        string app = _core.ProgramStatusText(2);
        string title = _core.ProgramStatusText(0);
        string message = _core.ProgramStatusText(1);
        if (title.Length == 0) title = e.Title;
        if (message.Length == 0) message = e.Body;

        var info = new ProgramStatusInfo(
            (ProgramState)state,
            kind is >= 0 and <= 3 ? (ProgramKind)kind : ProgramKind.None,
            progress, id, app, title, message);
        if (_programStatus.Apply(info)) OnProgramStatus?.Invoke();
    }

    public void AcknowledgeProgramStatus()
    {
        if (_programStatus.Acknowledge()) OnProgramStatus?.Invoke();
    }

    // ---------------- scroll ----------------

    public bool Scrollbar(out ulong total, out ulong offset, out ulong len)
    {
        GuiScrollbar state = _core.Scrollbar();
        total = state.Total;
        offset = state.Offset;
        len = state.Len;
        return total > 0;
    }

    public void ScrollTo(ulong row)
    {
        _core.ScrollTo(row);
        OnUpdate?.Invoke();
    }

    public void Scroll(int rows)
    {
        if (rows == 0) return;
        _core.Scroll(rows);
        OnUpdate?.Invoke();
    }

    public void ScrollToBottom()
    {
        _core.ScrollToBottom();
        OnUpdate?.Invoke();
    }

    public void ScrollPage(bool up)
    {
        if (!Scrollbar(out _, out _, out ulong len) || len == 0) return;
        int rows = (int)Math.Min(len, int.MaxValue);
        Scroll(up ? -rows : rows);
    }

    public void JumpToPrompt(int delta)
    {
        if (delta == 0) return;
        _core.ScrollPrompt(delta);
        OnUpdate?.Invoke();
    }

    public bool ScrollAlternateScreen(bool up, int repeat)
    {
        if (repeat <= 0) return false;
        if (!ModeEnabled(1049) && !ModeEnabled(1047) && !ModeEnabled(47)) return false;
        if (!ModeEnabled(1007)) return false;
        byte[] escape = ModeEnabled(1)
            ? (up ? "\u001bOA"u8.ToArray() : "\u001bOB"u8.ToArray())
            : (up ? "\u001b[A"u8.ToArray() : "\u001b[B"u8.ToArray());
        var bytes = new byte[escape.Length * repeat];
        for (int i = 0; i < repeat; i++) escape.CopyTo(bytes, i * escape.Length);
        WriteInput(bytes);
        return true;
    }

    // ---------------- modes ----------------

    private bool ModeEnabled(int mode, bool ansi = false) => _core.IsModeEnabled(mode, ansi);

    public bool CursorKeysApplication => ModeEnabled(1);
    public bool AlternateScreenActive => ModeEnabled(1049) || ModeEnabled(1047) || ModeEnabled(47);
    public bool ProgramManagesSelection => AlternateScreenActive || MouseTrackingActive();
    public bool BracketedPaste() => ModeEnabled(2004);
    public bool KeyboardActionMode() => ModeEnabled(2, ansi: true);
    public bool MouseTrackingActive() => _core.MouseTrackingActive;

    // ---------------- selection ----------------

    public bool SetSelection(ushort anchorX, ushort anchorY, ushort cursorX, ushort cursorY)
    {
        try
        {
            _core.SetSelection(anchorX, anchorY, cursorX, cursorY);
            return true;
        }
        catch
        {
            return false;
        }
    }

    public bool SetSelectionScreen(ushort anchorX, uint anchorY, ushort cursorX, uint cursorY)
    {
        try
        {
            _core.SetSelectionScreen(anchorX, anchorY, cursorX, cursorY);
            return true;
        }
        catch
        {
            return false;
        }
    }

    public void ClearSelection() => _core.ClearSelection();
    public bool HasSelection() => _core.HasSelection();
    public byte[] CopySelection() => _core.CopySelection();

    public byte[] Format(bool selectionOnly, int emit) =>
        _core.Format((uint)emit, selectionOnly);

    public bool CursorCell(out ushort x, out ushort y) => _core.CursorCell(out x, out y);

    public void Reset()
    {
        try { _core.FeedVt("\x1bc"); } catch (Exception error) { Diag.LogException("Session.reset", error); }
        PollEvents();
        OnUpdate?.Invoke();
    }

    public bool SelectionScreenCells(out ushort startX, out uint startY, out ushort endX, out uint endY) =>
        _core.SelectionScreenCells(out startX, out startY, out endX, out endY);

    public bool SelectedRow(out ulong row)
    {
        if (_core.SelectionScreenCells(out _, out uint startY, out _, out _))
        {
            row = startY;
            return true;
        }
        row = 0;
        return false;
    }

    public void ClearScreen()
    {
        WriteVt("\x1b[3J");
        if (AtPrompt)
        {
            WriteVt("\x1b[2J");
            WriteInput(new byte[] { 0x0C });
        }
        else
        {
            WriteVt("\x1b[1J");
        }
        PollEvents();
        OnUpdate?.Invoke();
    }

    private void WriteVt(string text)
    {
        if (text.Length == 0) return;
        try { _core.FeedVt(text); } catch (Exception error) { Diag.LogException("Session.vt", error); }
    }

    // ---------------- search ----------------

    public bool SearchSetNeedle(string? needle)
    {
        try { _core.SearchSetNeedle(string.IsNullOrEmpty(needle) ? null : needle); }
        catch (Exception error)
        {
            Diag.LogException("Session.search", error);
            return false;
        }
        return true;
    }

    public bool SearchStep()
    {
        try { return _core.SearchTick(8); }
        catch (Exception error)
        {
            Diag.LogException("Session.search", error);
            return true;
        }
    }

    public bool SearchSelect(bool next)
    {
        try
        {
            _core.SearchAdvance(next);
            return true;
        }
        catch (Exception error)
        {
            Diag.LogException("Session.search", error);
            return false;
        }
    }

    public void SearchStats(out ulong total, out ulong? selected)
    {
        try { _core.SearchStats(out total, out selected); }
        catch
        {
            total = 0;
            selected = null;
        }
    }

    public List<SearchSpan> SearchSpans()
    {
        var spans = new List<SearchSpan>();
        using GuiCoreFrame frame = _core.AcquireFrame();
        GuiFrameView view = frame.View;
        int cols = view.Cols;
        int rows = checked((int)view.RowCount);
        if (cols == 0 || rows == 0 || view.CellsPtr == 0 || view.RowsPtr == 0) return spans;
        GuiFrameRow* rowPtr = (GuiFrameRow*)view.RowsPtr;
        GuiFrameCell* cellPtr = (GuiFrameCell*)view.CellsPtr;
        for (int slot = 0; slot < rows; slot++)
        {
            int y = rowPtr[slot].ViewportY;
            int runStart = -1;
            bool runSelected = false;
            for (int x = 0; x < cols; x++)
            {
                uint flags = cellPtr[slot * cols + x].StyleFlags;
                bool match = (flags & GuiCoreConstants.CellSearchMatch) != 0;
                bool selected = (flags & GuiCoreConstants.CellSearchSelected) != 0;
                if (match)
                {
                    if (runStart < 0 || selected != runSelected)
                    {
                        if (runStart >= 0) spans.Add(new SearchSpan(y, runStart, x - 1, runSelected));
                        runStart = x;
                        runSelected = selected;
                    }
                }
                else if (runStart >= 0)
                {
                    spans.Add(new SearchSpan(y, runStart, x - 1, runSelected));
                    runStart = -1;
                }
            }
            if (runStart >= 0) spans.Add(new SearchSpan(y, runStart, cols - 1, runSelected));
        }
        return spans;
    }

    // ---------------- frame helpers ----------------

    public GuiCoreFrame AcquireFrame() => _core.AcquireFrame();

    public bool UpdateRenderState() => false;

    public string[]? RowCells(int viewportY)
    {
        using GuiCoreFrame frame = _core.AcquireFrame();
        GuiFrameView view = frame.View;
        int slot = FindRowSlot(view, viewportY);
        if (slot < 0) return null;
        int cols = view.Cols;
        GuiFrameCell* cells = (GuiFrameCell*)view.CellsPtr;
        var result = new string[cols];
        for (int x = 0; x < cols; x++) result[x] = CellText(view, cells[slot * cols + x]);
        return result;
    }

    public int[]? RowCellKinds(int viewportY)
    {
        using GuiCoreFrame frame = _core.AcquireFrame();
        GuiFrameView view = frame.View;
        int slot = FindRowSlot(view, viewportY);
        if (slot < 0) return null;
        int cols = view.Cols;
        GuiFrameCell* cells = (GuiFrameCell*)view.CellsPtr;
        var result = new int[cols];
        for (int x = 0; x < cols; x++)
        {
            result[x] = cells[slot * cols + x].CellWidth switch
            {
                2 => GuiCoreConstants.WIDE_WIDE,
                0 => GuiCoreConstants.WIDE_SPACER_TAIL,
                3 => GuiCoreConstants.WIDE_SPACER_HEAD,
                _ => GuiCoreConstants.WIDE_NARROW,
            };
        }
        return result;
    }

    public bool WideSpan(int viewportY, int x, out int start, out int end)
    {
        start = end = x;
        int[]? kinds = RowCellKinds(viewportY);
        if (kinds is null || x < 0 || x >= kinds.Length) return false;
        (start, end) = WideText.SpanOf(kinds[x], x);
        return true;
    }

    public int CellKind(int viewportY, int x)
    {
        int[]? kinds = RowCellKinds(viewportY);
        if (kinds is null || x < 0 || x >= kinds.Length) return GuiCoreConstants.WIDE_NARROW;
        return kinds[x];
    }

    public List<(int Y, string[] Cells)>? WrappedLineAt(int viewportY)
    {
        using GuiCoreFrame frame = _core.AcquireFrame();
        GuiFrameView view = frame.View;
        int rows = checked((int)view.RowCount);
        if (rows == 0 || view.RowsPtr == 0 || view.CellsPtr == 0) return null;
        GuiFrameRow* rowPtr = (GuiFrameRow*)view.RowsPtr;
        int cols = view.Cols;
        var flags = new List<(int Y, bool Wrap, bool Continuation)>(rows);
        for (int slot = 0; slot < rows; slot++)
        {
            GuiFrameRow row = rowPtr[slot];
            flags.Add((row.ViewportY, (row.Flags & GuiCoreConstants.RowWrap) != 0,
                (row.Flags & GuiCoreConstants.RowWrapContinuation) != 0));
        }
        flags.Sort((a, b) => a.Y.CompareTo(b.Y));
        int target = flags.FindIndex(f => f.Y == viewportY);
        if (target < 0) return null;
        int first = target;
        while (first > 0 && flags[first].Continuation) first--;
        int last = first;
        while (last < flags.Count - 1 && flags[last].Wrap) last++;
        int top = flags[first].Y;
        int bottom = flags[last].Y;

        var line = new List<(int Y, string[] Cells)>(last - first + 1);
        for (int slot = 0; slot < rows; slot++)
        {
            int y = rowPtr[slot].ViewportY;
            if (y < top || y > bottom) continue;
            GuiFrameCell* cells = (GuiFrameCell*)view.CellsPtr;
            var row = new string[cols];
            for (int x = 0; x < cols; x++) row[x] = CellText(view, cells[slot * cols + x]);
            line.Add((y, row));
        }
        line.Sort((a, b) => a.Y.CompareTo(b.Y));
        return line.Count > 0 ? line : null;
    }

    public bool RowWraps(int viewportY) => RowFlags(viewportY, out bool wrap, out _) && wrap;
    public bool RowIsContinuation(int viewportY) => RowFlags(viewportY, out _, out bool continuation) && continuation;

    private bool RowFlags(int viewportY, out bool wrap, out bool continuation)
    {
        wrap = false;
        continuation = false;
        using GuiCoreFrame frame = _core.AcquireFrame();
        GuiFrameView view = frame.View;
        if (view.RowsPtr == 0) return false;
        GuiFrameRow* rows = (GuiFrameRow*)view.RowsPtr;
        int rowCount = checked((int)view.RowCount);
        for (int slot = 0; slot < rowCount; slot++)
        {
            if (rows[slot].ViewportY != viewportY) continue;
            wrap = (rows[slot].Flags & GuiCoreConstants.RowWrap) != 0;
            continuation = (rows[slot].Flags & GuiCoreConstants.RowWrapContinuation) != 0;
            return true;
        }
        return false;
    }

    private static int FindRowSlot(GuiFrameView view, int viewportY)
    {
        if (view.RowsPtr == 0) return -1;
        GuiFrameRow* rows = (GuiFrameRow*)view.RowsPtr;
        int rowCount = checked((int)view.RowCount);
        for (int slot = 0; slot < rowCount; slot++)
            if (rows[slot].ViewportY == viewportY) return slot;
        return -1;
    }

    private static string CellText(GuiFrameView view, GuiFrameCell cell)
    {
        if (cell.GraphemeLen == 0 || view.StringsPtr == 0) return " ";
        byte* ptr = (byte*)view.StringsPtr + cell.GraphemeOffset;
        return Encoding.UTF8.GetString(ptr, checked((int)cell.GraphemeLen));
    }

    public string? HyperlinkAt(ushort x, ushort y) => _core.HyperlinkAt(x, y);

    // ---------------- input ----------------

    public void PasteText(byte[] utf8)
    {
        if (utf8.Length == 0) return;
        try { _core.PasteText(utf8); } catch (Exception error) { Diag.LogException("Session.paste", error); }
    }

    public int KittyKeyboardFlags() => (int)_core.KittyKeyboardFlags;

    public void SendKey(int key, int mods, byte[]? utf8, int action = (int)GuiCoreConstants.KeyActionPress,
        uint unshiftedCodepoint = 0)
    {
        try
        {
            ReadOnlySpan<byte> bytes = utf8 ?? ReadOnlySpan<byte>.Empty;
            _core.SendKey(key, (uint)mods, bytes, (uint)action, unshiftedCodepoint);
        }
        catch (Exception error)
        {
            Diag.LogException("Session.key", error);
        }
    }

    public bool EncodeMouse(int action, int button, int mods, double cellX, double cellY, out byte[] bytes)
    {
        bytes = Array.Empty<byte>();
        byte[]? encoded = _core.EncodeMouse(action, button, (uint)mods, (float)cellX, (float)cellY);
        if (encoded is null || encoded.Length == 0) return false;
        bytes = encoded;
        return true;
    }

    // ---------------- kitty graphics ----------------

    internal ulong TickKittyAnimation() =>
        _core.KittyAnimationTick((ulong)Environment.TickCount64);

    internal bool TryGetKittyImage(uint imageId, out uint width, out uint height, out int format,
        out ulong generation, out byte[] pixels)
    {
        width = height = 0;
        format = 0;
        generation = 0;
        pixels = Array.Empty<byte>();
        if (_core.GetKittyImageInfo(imageId) is not { } info) return false;
        width = info.Width;
        height = info.Height;
        format = (int)info.Format;
        generation = info.Generation;
        pixels = _core.CopyKittyImagePixels(imageId);
        return pixels.Length > 0;
    }

    // ---------------- process introspection ----------------

    public bool CurrentDirectory(out string directory)
    {
        string? pwd = _core.WorkingDirectory;
        if (!string.IsNullOrEmpty(pwd))
        {
            directory = pwd;
            return true;
        }
        if (_pty is not null) return _pty.TryGetCurrentDirectory(out directory);
        directory = string.Empty;
        return false;
    }

    public string ShellExecutable()
    {
        string path = _pty?.ExecutablePath() ?? string.Empty;
        return path.Length > 0 ? path : _shellExecutable;
    }

    public static string FirstToken(string command)
    {
        int start = 0;
        while (start < command.Length && (command[start] == ' ' || command[start] == '\t')) start++;
        if (start >= command.Length) return string.Empty;
        if (command[start] == '"')
        {
            int end = command.IndexOf('"', start + 1);
            return end < 0 ? command[(start + 1)..] : command[(start + 1)..end];
        }
        int stop = start;
        while (stop < command.Length && command[stop] != ' ' && command[stop] != '\t') stop++;
        return command[start..stop];
    }

    public static string ExecutableToken(string command)
    {
        string trimmed = command.Trim();
        return File.Exists(trimmed) ? trimmed : FirstToken(command);
    }

    // ---------------- window-save-state ----------------

    private static string WithoutDividers(string text)
    {
        const string marker = "── restored · session ended";
        if (text.IndexOf(marker, StringComparison.Ordinal) < 0) return text;
        var kept = new StringBuilder(text.Length);
        foreach (string line in text.Split('\n'))
        {
            if (line.Contains(marker, StringComparison.Ordinal)) continue;
            kept.Append(line).Append('\n');
        }
        return kept.ToString();
    }

    private bool BuildRestoreText(byte[] snapshot)
    {
        byte[] vt;
        try { vt = GuiCoreSession.SnapshotToVt(snapshot); }
        catch (Exception error)
        {
            Diag.LogException("Session.snapshot", error);
            return false;
        }
        if (vt.Length == 0) return false;
        string text = Encoding.UTF8.GetString(vt);
        _restoreText.Set(WithoutDividers(text).TrimEnd('\r', '\n'));
        return _restoreText.Length > 0;
    }

    internal bool WriteSnapshotTo(string path)
    {
        const int maxBytes = 128 * 1024 * 1024;
        if (_disposed) return false;
        byte[] snapshot;
        try { snapshot = _core.EncodeSnapshot(); }
        catch (Exception error)
        {
            Diag.Warn("window-state", $"snapshot encode failed: {error.Message}");
            return false;
        }
        if (snapshot.Length == 0 || snapshot.Length > maxBytes) return false;
        try
        {
            File.WriteAllBytes(path, snapshot);
            return true;
        }
        catch (Exception error)
        {
            Diag.LogException("Session.snapshot", error);
            return false;
        }
    }

    internal void PrepareRestored(ushort cols, ushort rows, CellMetrics metrics, string banner)
    {
        if (!Restored) return;
        WriteVt("\x1b[?1049l" +
                "\x1b[?1000l\x1b[?1002l\x1b[?1003l\x1b[?1006l" +
                "\x1b[?2004l" +
                "\x1b[?25h\x1b[?7h\x1b[0m");
        Resize(cols, rows, metrics);
        int restored = _restoreText.Length;
        if (restored > 0) WriteVt(_restoreText.Take());
        _core.ScrollToBottom();
        if (banner.Length > 0) WriteVt("\r\n\x1b[2m" + banner + "\x1b[0m\r\n");
        PollEvents();
        OnUpdate?.Invoke();
        Diag.Debug("restore", $"restored {restored} chars into {cols}x{rows}");
    }

    public void Dispose()
    {
        if (_disposed) return;
        Stop();
        _disposed = true;
        try { _core.Dispose(); } catch { }
        GC.SuppressFinalize(this);
    }
}
