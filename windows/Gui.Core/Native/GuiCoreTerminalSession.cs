using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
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
/// Host session control layer for one terminal pane. It owns the platform
/// ConPTY, shell process, UI callback wiring and lifecycle; the Rust
/// <see cref="GuiCoreSession"/> / <see cref="GuiCoreFrame"/> remain the single
/// shared VT core and are not a second terminal implementation.
/// </summary>
public enum GuiCoreTerminalSessionState
{
    Active,
    Closing,
    Closed,
}

public sealed unsafe class GuiCoreTerminalSession : IDisposable
{
    public Guid Id { get; } = Guid.CreateVersion7();

    private readonly ITerminalPlatform _platform;
    private readonly GuiCoreSession _core;
    private IPtyProcess? _pty;
    private int _state = (int)GuiCoreTerminalSessionState.Active;
    private int _exitNotified;
    private int _exitPending;
    private int _exitDelivered;
    private readonly object _lifecycleLock = new();
    private int _activeOperations;
    [ThreadStatic] private static GuiCoreTerminalSession? _currentOperation;
    private readonly PendingOutput _pending = new();
    private readonly object _pendingLock = new();
    private readonly TaskCompletionSource<bool> _closedCompletion =
        new(TaskCreationOptions.RunContinuationsAsynchronously);

    private readonly struct OperationScope : IDisposable
    {
        private readonly GuiCoreTerminalSession? _session;
        public bool Entered => _session is not null;
        public OperationScope(GuiCoreTerminalSession? session) { _session = session; }
        public void Dispose() { _session?.ExitOperation(); }
    }

    private OperationScope BeginOperation() =>
        TryEnterOperation() ? new OperationScope(this) : default;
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

    public GuiCoreTerminalSessionState State => (GuiCoreTerminalSessionState)Volatile.Read(ref _state);
    public bool IsActive => State == GuiCoreTerminalSessionState.Active;
    public bool IsClosed => State == GuiCoreTerminalSessionState.Closed;

    /// <summary>
    /// Completes once final destruction has reached <see cref="GuiCoreTerminalSessionState.Closed"/>.
    /// </summary>
    public Task ClosedTask => _closedCompletion.Task;

    /// <summary>
    /// Observes the final-destruction completion contract. Use this instead of
    /// assuming a <see cref="Dispose"/> call that returns while an operation
    /// is in flight already reached Closed. Do not call this synchronously on
    /// a UI thread while an in-flight operation still needs that UI thread;
    /// await <see cref="ClosedTask"/> instead.
    /// </summary>
    public bool WaitForClosed(TimeSpan timeout)
    {
        bool infinite = timeout == Timeout.InfiniteTimeSpan;
        long deadline = infinite ? 0 : Environment.TickCount64 + (long)Math.Max(0, timeout.TotalMilliseconds);
        lock (_lifecycleLock)
        {
            while (_state != (int)GuiCoreTerminalSessionState.Closed)
            {
                if (infinite)
                {
                    Monitor.Wait(_lifecycleLock);
                    continue;
                }
                long remaining = deadline - Environment.TickCount64;
                if (remaining <= 0) return false;
                if (!Monitor.Wait(_lifecycleLock, (int)Math.Min(remaining, int.MaxValue)))
                    return false;
            }
            return true;
        }
    }

    public bool WaitForClosed() => WaitForClosed(TimeSpan.FromSeconds(5));

    /// <summary>Alias matching the Swift host session completion contract.</summary>
    public bool WaitUntilClosed(TimeSpan timeout) => WaitForClosed(timeout);
    public bool WaitUntilClosed() => WaitForClosed();

    /// <summary>True while a UI pane owns this session's callback wiring.</summary>
    public bool IsUIAttached { get; private set; }

    /// <summary>
    /// Marks the UI subscription active. Native retain/release counts never
    /// imply UI ownership; only AttachUI/DetachUI track that.
    /// </summary>
    public void AttachUI() => IsUIAttached = true;

    /// <summary>
    /// Unbinds every UI callback without stopping the shell or releasing the
    /// native session. Used by window handoff before the old pane is released.
    /// </summary>
    public void DetachUI()
    {
        IsUIAttached = false;
        Post = null;
        OnUpdate = null;
        OnOutput = null;
        OnTitle = null;
        OnBell = null;
        OnExit = null;
        OnCommandFinished = null;
        OnProgress = null;
        OnProgramStatus = null;
        OnProgramAttention = null;
        OnDesktopNotification = null;
        OnResizeWindow = null;
    }

    public int ExitCode => _pty?.ExitCode ?? -1;
    public TimeSpan Runtime => _pty?.Runtime ?? TimeSpan.Zero;
    public ProgramStatusInfo? ProgramStatus => _programStatus.Current;
    public bool Running => _pty is not null;
    internal long Revision => unchecked((long)_core.Revision);
    internal bool Restored { get; private set; }
    public bool AtPrompt
    {
        get
        {
            using var op = BeginOperation();
            return op.Entered && _core.AtPrompt;
        }
    }

    public bool CommandRunning
    {
        get
        {
            using var op = BeginOperation();
            if (!op.Entered || Volatile.Read(ref _exitNotified) != 0) return false;
            return _shellIntegrationEngaged
                ? _core.CommandRunning
                : (_pty?.HasChildProcesses ?? false);
        }
    }

    // ---------------- theme / options ----------------

    public void ApplyTheme(TerminalTheme theme)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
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
        using var op = BeginOperation();
        if (!op.Entered) return;
        _scrollbackBytes = bytes;
        _core.SetScrollbackLimits((nuint)_scrollbackBytes, (nuint)_scrollbackLines);
    }

    public void SetScrollbackLimitLines(ulong lines)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
        _scrollbackLines = lines;
        _core.SetScrollbackLimits((nuint)_scrollbackBytes, (nuint)_scrollbackLines);
    }

    public void SetKittyImageStorageLimit(ulong bytes)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
        _core.SetKittyImageOptions(bytes, false, null, false);
    }

    public void SetTitleReport(bool enabled)
    {
        using var op = BeginOperation();
        if (op.Entered) _core.SetTitleReport(enabled);
    }

    public void SetEnquiryResponse(string response)
    {
        using var op = BeginOperation();
        if (op.Entered) _core.SetEnquiryResponse(response);
    }

    public void SetOscColorReportFormat(string format)
    {
        using var op = BeginOperation();
        if (op.Entered) _core.SetOscColorReportFormat(format);
    }

    public void SetXtChecksumReport(bool enabled)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
        _xtChecksumReport = enabled;
        _core.SetXtChecksum(_xtChecksumReport, _xtChecksumExtension);
    }

    public void SetXtChecksumExtension(byte bits)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
        _xtChecksumExtension = bits;
        _core.SetXtChecksum(_xtChecksumReport, _xtChecksumExtension);
    }

    public void ApplyClipboardSettings(string read, string write, ulong writeLimitBytes)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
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
        using var op = BeginOperation();
        if (!op.Entered) return false;
        if (_pty is not null) return false;

        _cols = cols;
        _rows = rows;
        _cellMetrics = metrics;

        if (string.IsNullOrEmpty(command)) command = _platform.Shells.DefaultShellPath();
        command = _platform.Shells.PreferGitBash(command);
        string executable = ExecutableToken(command);
        _shellExecutable = executable;
        command = ShellIntegration.Inject(command, shellIntegration, shellFeatures, executable);

        IPtyProcess pty;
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
            pty = _platform.PtyFactory.Start(command, (short)cols, (short)rows, workingDirectory,
                environment, term, inheritCursor: Restored);
        }
        catch (Exception error)
        {
            Diag.LogException("Session.start", error);
            return false;
        }

        lock (_inputLock)
        {
            if (!IsActive)
            {
                pty.Dispose();
                return false;
            }
            pty.OutputReceived += OnPtyOutput;
            pty.Exited += OnPtyExited;
            pty.ProcessExited += OnPtyProcessExited;
            _pty = pty;
        }

        Resize(cols, rows, metrics);
        if (!IsActive)
        {
            DetachPty();
            return false;
        }
        lock (_inputLock)
        {
            if (!IsActive || !ReferenceEquals(_pty, pty))
            {
                return false;
            }
            pty.BeginRead();
            if (input.Length > 0) pty.Write(Encoding.UTF8.GetBytes(input));
        }
        return true;
    }

    /// <summary>
    /// Stops only the host-owned child process and PTY I/O. The Rust core and
    /// its scrollback remain readable until <see cref="Dispose"/> performs
    /// final destruction. This deliberately does not use the Rust ownerless
    /// stop path: SessionCore::stop only controls a PTY Rust itself owns.
    /// </summary>
    public void StopProcess()
    {
        if (State == GuiCoreTerminalSessionState.Closed) return;
        DetachPty();
    }

    /// <summary>Compatibility name for stopping the host process only.</summary>
    public void Stop() => StopProcess();

    private void DetachPty()
    {
        IPtyProcess? pty;
        lock (_inputLock)
        {
            pty = _pty;
            _pty = null;
        }
        if (pty is null) return;
        pty.OutputReceived -= OnPtyOutput;
        pty.Exited -= OnPtyExited;
        pty.ProcessExited -= OnPtyProcessExited;
        pty.Dispose();
    }

    private bool TryEnterOperation()
    {
        lock (_lifecycleLock)
        {
            if (_state != (int)GuiCoreTerminalSessionState.Active) return false;
            _activeOperations++;
        }
        return true;
    }

    private void ExitOperation()
    {
        lock (_lifecycleLock)
        {
            _activeOperations = Math.Max(0, _activeOperations - 1);
            if (_activeOperations == 0) Monitor.PulseAll(_lifecycleLock);
        }
    }

    private void OnPtyOutput(byte[] buffer, int count)
    {
        if (!IsActive) return;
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
            if (!IsActive || Volatile.Read(ref _exitDelivered) != 0) return;
            _pending.Append(new ReadOnlySpan<byte>(buffer, 0, count));
        }
        Post?.Invoke(Drain);
    }

    private void OnPtyExited() => NotifyExit();
    private void OnPtyProcessExited() => NotifyExit();

    private void NotifyExit()
    {
        if (Interlocked.Exchange(ref _exitNotified, 1) != 0) return;
        Interlocked.Exchange(ref _exitPending, 1);
        // During a window handoff Post is temporarily null; FlushPending on
        // the adopting pane delivers the queued exit notification.
        Post?.Invoke(DeliverExit);
    }

    private void DeliverExit()
    {
        if (Interlocked.Exchange(ref _exitPending, 0) == 0) return;
        if (!TryEnterOperation())
        {
            Interlocked.Exchange(ref _exitPending, 1);
            return;
        }
        var previous = _currentOperation;
        _currentOperation = this;
        try
        {
            // Drain until the final output batch is consumed, then close the
            // gate under the same lock that producers append through, so no
            // output can slip in after the exit notification.
            while (true)
            {
                DrainCore();
                lock (_pendingLock)
                {
                    if (_pending.Count == 0)
                    {
                        Interlocked.Exchange(ref _exitDelivered, 1);
                        break;
                    }
                }
            }
            Diag.Log("session.exit", $"code={ExitCode} runtime={Runtime.TotalMilliseconds:0}ms ");
            if (_programStatus.ClearBusy()) OnProgramStatus?.Invoke();
            OnExit?.Invoke();
        }
        finally
        {
            _currentOperation = previous;
            ExitOperation();
        }
    }

    internal void FlushPending()
    {
        Action<Action>? post = Post;
        if (post is null) return;
        post(Drain);
        if (Volatile.Read(ref _exitPending) != 0) post(DeliverExit);
    }

    private void Drain()
    {
        if (!TryEnterOperation()) return;
        var previous = _currentOperation;
        _currentOperation = this;
        try
        {
            DrainCore();
        }
        finally
        {
            _currentOperation = previous;
            ExitOperation();
        }
    }

    private void DrainCore()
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
        using var op = BeginOperation();
        if (!op.Entered) return;
        Tap.Write("out", utf8);
        lock (_inputLock)
            _pty?.Write(utf8);
    }

    public void WriteNotice(string text)
    {
        if (text.Length == 0) return;
        using var op = BeginOperation();
        if (!op.Entered) return;
        try { _core.FeedVt(text); } catch (Exception error) { Diag.LogException("Session.notice", error); }
        PollEvents();
        OnUpdate?.Invoke();
    }

    public void Resize(ushort cols, ushort rows, CellMetrics metrics)
    {
        if (cols == 0 || rows == 0) return;
        using var op = BeginOperation();
        if (!op.Entered) return;
        _cols = cols;
        _rows = rows;
        _cellMetrics = metrics;
        Diag.Debug("session.resize", $"cols={cols} rows={rows} pty={_pty is not null}");
        lock (_inputLock)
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
        using var op = BeginOperation();
        if (!op.Entered)
        {
            total = offset = len = 0;
            return false;
        }
        GuiScrollbar state = _core.Scrollbar();
        total = state.Total;
        offset = state.Offset;
        len = state.Len;
        return total > 0;
    }

    public void ScrollTo(ulong row)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
        _core.ScrollTo(row);
        OnUpdate?.Invoke();
    }

    public void Scroll(int rows)
    {
        if (rows == 0) return;
        using var op = BeginOperation();
        if (!op.Entered) return;
        _core.Scroll(rows);
        OnUpdate?.Invoke();
    }

    public void ScrollToBottom()
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
        _core.ScrollToBottom();
        OnUpdate?.Invoke();
    }

    public void ScrollPage(bool up)
    {
        if (!Scrollbar(out _, out _, out ulong len) || len == 0) return;
        int rows = (int)Math.Min(len, int.MaxValue);
        Scroll(up ? -rows : rows);
    }

    public void ScrollPageFractional(double fraction) =>
        Scroll((int)ActionParameterParser.FractionalScrollRows(fraction, _rows));

    public void ScrollLines(int lines) => Scroll(lines);

    public void ScrollToRow(ulong row) => ScrollTo(row);

    public void JumpToPrompt(int delta)
    {
        if (delta == 0) return;
        using var op = BeginOperation();
        if (!op.Entered) return;
        _core.ScrollPrompt(delta);
        OnUpdate?.Invoke();
    }

    public bool ScrollAlternateScreen(bool up, int repeat)
    {
        if (repeat <= 0) return false;
        using var op = BeginOperation();
        if (!op.Entered) return false;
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

    private bool ModeEnabled(int mode, bool ansi = false)
    {
        using var op = BeginOperation();
        return op.Entered && _core.IsModeEnabled(mode, ansi);
    }

    public bool CursorKeysApplication => ModeEnabled(1);
    public bool AlternateScreenActive => ModeEnabled(1049) || ModeEnabled(1047) || ModeEnabled(47);
    public bool ProgramManagesSelection => AlternateScreenActive || MouseTrackingActive();
    public bool BracketedPaste() => ModeEnabled(2004);
    public bool KeyboardActionMode() => ModeEnabled(2, ansi: true);
    public bool MouseTrackingActive()
    {
        using var op = BeginOperation();
        return op.Entered && _core.MouseTrackingActive;
    }

    // ---------------- selection ----------------

    public bool SetSelection(ushort anchorX, ushort anchorY, ushort cursorX, ushort cursorY)
    {
        using var op = BeginOperation();
        if (!op.Entered) return false;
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
        using var op = BeginOperation();
        if (!op.Entered) return false;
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

    public void ClearSelection()
    {
        using var op = BeginOperation();
        if (op.Entered) _core.ClearSelection();
    }

    public bool HasSelection()
    {
        using var op = BeginOperation();
        return op.Entered && _core.HasSelection();
    }

    public byte[] CopySelection()
    {
        using var op = BeginOperation();
        return op.Entered ? _core.CopySelection() : Array.Empty<byte>();
    }

    public byte[] Format(bool selectionOnly, int emit)
    {
        using var op = BeginOperation();
        return op.Entered ? _core.Format((uint)emit, selectionOnly) : Array.Empty<byte>();
    }

    /// <summary>Formats scrollback history only ("write_scrollback_file"); empty on alt screen or no history.</summary>
    public byte[] FormatHistory(int emit)
    {
        using var op = BeginOperation();
        return op.Entered ? _core.FormatFull((uint)emit, selectionOnly: false, historyOnly: true,
            trim: false, unwrap: true) : Array.Empty<byte>();
    }

    /// <summary>Adjusts selection by a GHOSTTY_SELECTION_ADJUST_* direction (0..9).</summary>
    public bool AdjustSelection(int adjustment)
    {
        using var op = BeginOperation();
        if (!op.Entered) return false;
        bool changed = _core.AdjustSelection(adjustment);
        if (changed) OnUpdate?.Invoke();
        return changed;
    }

    public bool CursorCell(out ushort x, out ushort y)
    {
        using var op = BeginOperation();
        if (!op.Entered)
        {
            x = y = 0;
            return false;
        }
        return _core.CursorCell(out x, out y);
    }

    public void Reset()
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
        try { _core.FeedVt("\x1bc"); } catch (Exception error) { Diag.LogException("Session.reset", error); }
        PollEvents();
        OnUpdate?.Invoke();
    }

    public bool SelectionScreenCells(out ushort startX, out uint startY, out ushort endX, out uint endY)
    {
        using var op = BeginOperation();
        if (!op.Entered)
        {
            startX = 0;
            startY = 0;
            endX = 0;
            endY = 0;
            return false;
        }
        return _core.SelectionScreenCells(out startX, out startY, out endX, out endY);
    }

    public bool SelectedRow(out ulong row)
    {
        using var op = BeginOperation();
        if (!op.Entered)
        {
            row = 0;
            return false;
        }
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
        using var op = BeginOperation();
        if (!op.Entered) return;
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
        using var op = BeginOperation();
        if (!op.Entered) return;
        try { _core.FeedVt(text); } catch (Exception error) { Diag.LogException("Session.vt", error); }
    }

    // ---------------- search ----------------

    public bool SearchSetNeedle(string? needle)
    {
        using var op = BeginOperation();
        if (!op.Entered) return false;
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
        using var op = BeginOperation();
        if (!op.Entered) return true;
        try { return _core.SearchTick(8); }
        catch (Exception error)
        {
            Diag.LogException("Session.search", error);
            return true;
        }
    }

    public bool SearchSelect(bool next)
    {
        using var op = BeginOperation();
        if (!op.Entered) return false;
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
        using var op = BeginOperation();
        if (!op.Entered)
        {
            total = 0;
            selected = null;
            return;
        }
        try { _core.SearchStats(out total, out selected); }
        catch
        {
            total = 0;
            selected = null;
        }
    }

    public List<SearchSpan> SearchSpans()
    {
        using var op = BeginOperation();
        if (!op.Entered) return new List<SearchSpan>();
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

    public GuiCoreFrame AcquireFrame()
    {
        using var op = BeginOperation();
        if (!op.Entered) throw new ObjectDisposedException(nameof(GuiCoreTerminalSession));
        return _core.AcquireFrame();
    }

    public bool UpdateRenderState() => false;

    public string[]? RowCells(int viewportY)
    {
        using var op = BeginOperation();
        if (!op.Entered) return null;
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
        using var op = BeginOperation();
        if (!op.Entered) return null;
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
        using var op = BeginOperation();
        if (!op.Entered) return null;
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
        using var op = BeginOperation();
        if (!op.Entered) return false;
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

    public string? HyperlinkAt(ushort x, ushort y)
    {
        using var op = BeginOperation();
        return op.Entered ? _core.HyperlinkAt(x, y) : null;
    }

    // ---------------- input ----------------

    public void PasteText(byte[] utf8)
    {
        if (utf8.Length == 0) return;
        using var op = BeginOperation();
        if (!op.Entered) return;
        try { _core.PasteText(utf8); } catch (Exception error) { Diag.LogException("Session.paste", error); }
    }

    public int KittyKeyboardFlags()
    {
        using var op = BeginOperation();
        return op.Entered ? (int)_core.KittyKeyboardFlags : 0;
    }

    public void SendKey(int key, int mods, byte[]? utf8, int action = (int)GuiCoreConstants.KeyActionPress,
        uint unshiftedCodepoint = 0)
    {
        using var op = BeginOperation();
        if (!op.Entered) return;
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
        using var op = BeginOperation();
        if (!op.Entered) return false;
        byte[]? encoded = _core.EncodeMouse(action, button, (uint)mods, (float)cellX, (float)cellY);
        if (encoded is null || encoded.Length == 0) return false;
        bytes = encoded;
        return true;
    }

    // ---------------- kitty graphics ----------------

    internal ulong TickKittyAnimation()
    {
        using var op = BeginOperation();
        return op.Entered ? _core.KittyAnimationTick((ulong)Environment.TickCount64) : 0;
    }

    internal bool TryGetKittyImage(uint imageId, out uint width, out uint height, out int format,
        out ulong generation, out byte[] pixels)
    {
        width = height = 0;
        format = 0;
        generation = 0;
        pixels = Array.Empty<byte>();
        using var op = BeginOperation();
        if (!op.Entered) return false;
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
        using var op = BeginOperation();
        if (!op.Entered)
        {
            directory = string.Empty;
            return false;
        }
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
        using var op = BeginOperation();
        if (!op.Entered) return false;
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
        using var op = BeginOperation();
        if (!op.Entered) return;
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

    /// <summary>
    /// Final destruction with the explicit Active -> Closing -> Closed
    /// transition. It is idempotent and runs only once.
    /// </summary>
    public void Dispose()
    {
        if (Interlocked.CompareExchange(ref _state,
                (int)GuiCoreTerminalSessionState.Closing,
                (int)GuiCoreTerminalSessionState.Active) != (int)GuiCoreTerminalSessionState.Active)
        {
            return;
        }

        GC.SuppressFinalize(this);
        // 1. New input and new posted work are rejected (State != Active).
        // 2. Unbind UI subscriptions before stopping the process/IO. This host
        //    layer has no blocking clipboard confirmation; the native core's
        //    clipboard policies are cleared when its callbacks are released.
        DetachUI();
        _clipboardReadPolicy = "deny";
        _clipboardWritePolicy = "deny";
        // 3. Stop timers/IO: dispose the ConPTY process and unread pending bytes.
        StopProcess();
        lock (_pendingLock)
        {
            _pending.Take();
        }

        // 4. Wait for in-flight parse work unless we are inside one (or on a
        //    UI thread that an operation may need); in that case finish on a
        //    worker so the caller never synchronously waits on main-thread work.
        bool defer;
        lock (_lifecycleLock)
        {
            defer = _activeOperations > 0 || _currentOperation == this;
        }
        if (defer)
        {
            ThreadPool.QueueUserWorkItem(_ => FinalizeDispose());
            return;
        }
        FinalizeDispose();
    }

    private void FinalizeDispose()
    {
        lock (_lifecycleLock)
        {
            while (_activeOperations > 0)
            {
                Monitor.Wait(_lifecycleLock);
            }
        }
        // Stop again in case an in-flight Start installed a PTY after the
        // early StopProcess call.
        StopProcess();
        // 5. Clear native callbacks and release the session/callback context.
        try { _core.ClearCallbacks(); } catch { }
        _core.WriteOutputHandler = null;
        try { _core.Dispose(); } catch { }
        // 6. Release is complete: no posted task can pass the Active check now.
        Interlocked.Exchange(ref _state, (int)GuiCoreTerminalSessionState.Closed);
        lock (_lifecycleLock)
        {
            Monitor.PulseAll(_lifecycleLock);
        }
        _closedCompletion.TrySetResult(true);
    }
}
