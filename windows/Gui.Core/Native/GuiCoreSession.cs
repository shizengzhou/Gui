using System;
using System.Collections.Generic;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace Gui.Term.Native;

internal unsafe delegate void WriteSpanHandler(ReadOnlySpan<byte> span);

/// <summary>
/// Managed owner of a guicore terminal session. Callbacks use unmanaged function pointers and
/// a GCHandle context so the type is compatible with Native AOT.
/// </summary>
public sealed unsafe class GuiCoreSession : IDisposable
{
    private sealed class CallbackContext
    {
        public WeakReference<GuiCoreSession>? Owner;
    }

    private ulong _handle;
    private readonly CallbackContext _context;
    private GCHandle _gcHandle;
    private IPtyProcess? _pty;
    internal WriteSpanHandler? SpanWriter;
    private Action<byte[], int>? _onPtyOutput;
    private Action? _onPtyExit;
    private readonly object _queueSync = new();
    private readonly List<byte[]> _callbackOutput = new();

    [ThreadStatic]
    private static GuiCoreSession? _callbackSession;

    public GuiCoreSession(GuiCoreConfig? config = null, ReadOnlySpan<byte> snapshot = default,
        ushort cols = 80, ushort rows = 24)
    {
        GuiCoreNative.EnsureInitialized();
        _context = new CallbackContext { Owner = new WeakReference<GuiCoreSession>(this) };
        _gcHandle = GCHandle.Alloc(_context);

        var callbacks = new GuiCallbacks
        {
            StructSize = (uint)sizeof(GuiCallbacks),
            Version = 1,
            Userdata = GCHandle.ToIntPtr(_gcHandle),
            OnWake = (nint)(delegate* unmanaged[Cdecl]<nint, ulong, void>)&OnWakeCallback,
            WriteOutput = (nint)(delegate* unmanaged[Cdecl]<nint, nint, nuint, void>)&WriteOutputCallback,
        };

        ulong handle = 0;
        int status;
        fixed (byte* snapshotPtr = snapshot)
        {
            status = GuiCoreNative.gui_session_create(
                config != null ? config.NativeHandle : 0,
                snapshotPtr, (nuint)snapshot.Length, cols, rows, &callbacks, &handle);
        }

        if (status != GuiCoreStatus.Ok)
        {
            if (_gcHandle.IsAllocated) _gcHandle.Free();
            GuiCoreNative.ThrowIfError(status);
        }

        _handle = handle;
    }

    public ulong NativeHandle => Volatile.Read(ref _handle);

    public event Action<ulong>? Wake;

    /// <summary>
    /// Receives bytes the VT parser wants written to the child (query replies, DA/DSR, etc.).
    /// Defaults to writing to the attached PTY, or queues them for <see cref="DrainCallbackOutput"/>.
    /// </summary>
    public Action<byte[]>? WriteOutputHandler { get; set; }

    [UnmanagedCallersOnly(CallConvs = new[] { typeof(CallConvCdecl) })]
    private static void OnWakeCallback(nint userdata, ulong revision)
    {
        try
        {
            if (userdata == 0) return;
            if (GCHandle.FromIntPtr(userdata).Target is CallbackContext ctx &&
                ctx.Owner != null && ctx.Owner.TryGetTarget(out GuiCoreSession? session))
            {
                var previous = _callbackSession;
                _callbackSession = session;
                try
                {
                    session.Wake?.Invoke(revision);
                }
                finally
                {
                    _callbackSession = previous;
                }
            }
        }
        catch
        {
            // Never throw across an unmanaged boundary.
        }
    }

    [UnmanagedCallersOnly(CallConvs = new[] { typeof(CallConvCdecl) })]
    private static void WriteOutputCallback(nint userdata, nint data, nuint len)
    {
        try
        {
            if (userdata == 0 || data == 0 || len == 0 || len > int.MaxValue) return;
            if (GCHandle.FromIntPtr(userdata).Target is not CallbackContext ctx ||
                ctx.Owner == null || !ctx.Owner.TryGetTarget(out GuiCoreSession? session))
                return;

            var previous = _callbackSession;
            _callbackSession = session;
            try
            {
                int count = (int)len;
                WriteSpanHandler? spanWriter = session.SpanWriter;
                if (spanWriter != null)
                {
                    spanWriter(new ReadOnlySpan<byte>((void*)data, count));
                    return;
                }

                byte[] bytes = new byte[count];
                new ReadOnlySpan<byte>((void*)data, count).CopyTo(bytes);

                Action<byte[]>? handler = session.WriteOutputHandler;
                if (handler != null)
                {
                    handler(bytes);
                }
                else
                {
                    lock (session._queueSync) session._callbackOutput.Add(bytes);
                }
            }
            finally
            {
                _callbackSession = previous;
            }
        }
        catch
        {
            // Never throw across an unmanaged boundary.
        }
    }

    public byte[] DrainCallbackOutput()
    {
        lock (_queueSync)
        {
            if (_callbackOutput.Count == 0) return Array.Empty<byte>();
            int total = 0;
            foreach (byte[] chunk in _callbackOutput) total += chunk.Length;
            byte[] merged = new byte[total];
            int offset = 0;
            foreach (byte[] chunk in _callbackOutput)
            {
                chunk.CopyTo(merged, offset);
                offset += chunk.Length;
            }

            _callbackOutput.Clear();
            return merged;
        }
    }

    /// <summary>
    /// Connects an externally owned platform PTY: PTY output feeds the native parser, exit events
    /// notify exit, parser replies and <see cref="WriteInput"/> write to the PTY. The caller keeps
    /// ownership of the <see cref="IPtyProcess"/> instance.
    /// </summary>
    public void AttachPtyProcess(IPtyProcess pty)
    {
        ArgumentNullException.ThrowIfNull(pty);
        RequireHandle();

        DetachPty();
        _pty = pty;
        _onPtyOutput = (data, len) =>
        {
            try
            {
                if (data == null || len <= 0 || Volatile.Read(ref _handle) == 0) return;
                int count = Math.Min(len, data.Length);
                if (count > 0) FeedPtyOutput(data.AsSpan(0, count));
            }
            catch
            {
            }
        };
        _onPtyExit = () =>
        {
            try
            {
                if (Volatile.Read(ref _handle) == 0) return;
                int code = 0;
                try { code = pty.ExitCode; } catch { }
                GuiCoreNative.gui_session_notify_exit(NativeHandle, code);
            }
            catch
            {
            }
        };

        pty.OutputReceived += _onPtyOutput;
        pty.Exited += _onPtyExit;
        pty.ProcessExited += _onPtyExit;
        SpanWriter = span =>
        {
            try { pty.Write(span); } catch { }
        };
        pty.BeginRead();
    }

    private void DetachPty()
    {
        IPtyProcess? pty = _pty;
        if (pty == null) return;
        _pty = null;
        if (_onPtyOutput != null) pty.OutputReceived -= _onPtyOutput;
        if (_onPtyExit != null)
        {
            pty.Exited -= _onPtyExit;
            pty.ProcessExited -= _onPtyExit;
        }

        _onPtyOutput = null;
        _onPtyExit = null;
        WriteOutputHandler = null;
        SpanWriter = null;
    }

    public void StartPty(string command, string? cwd = null, string? term = null,
        ushort cols = 80, ushort rows = 24, uint cellW = 8, uint cellH = 16,
        int integrationMode = 0, string integrationFeatures = "")
    {
        ulong h = RequireHandle();
        byte[] cmd = GuiCoreNative.Utf8Bytes(command);
        byte[] cwdBytes = GuiCoreNative.Utf8Bytes(cwd);
        byte[] termBytes = GuiCoreNative.Utf8Bytes(term);
        byte[] featureBytes = GuiCoreNative.Utf8Bytes(integrationFeatures);

        fixed (byte* cmdP = cmd)
        fixed (byte* cwdP = cwdBytes)
        fixed (byte* termP = termBytes)
        fixed (byte* featP = featureBytes)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_start_pty(
                h, cmdP, (nuint)cmd.Length, cwdP, (nuint)cwdBytes.Length, termP, (nuint)termBytes.Length,
                cols, rows, cellW, cellH, integrationMode, featP, (nuint)featureBytes.Length));
        }
    }

    public void FeedPtyOutput(ReadOnlySpan<byte> data)
    {
        ulong h = RequireHandle();
        fixed (byte* p = data)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_feed_pty_output(h, p, (nuint)data.Length));
        }
    }

    public void NotifyExit(int code)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_notify_exit(h, code));
    }

    public void WriteInput(ReadOnlySpan<byte> data)
    {
        RequireHandle();
        if (_pty != null)
        {
            _pty.Write(data);
            return;
        }

        fixed (byte* p = data)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_write_input(NativeHandle, p, (nuint)data.Length));
        }
    }

    public byte[] DrainOutputBytes()
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_drain_output_bytes(h, dst, cap, outLen));
    }

    public void FeedVt(ReadOnlySpan<byte> data)
    {
        ulong h = RequireHandle();
        fixed (byte* p = data)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_feed_vt(h, p, (nuint)data.Length));
        }
    }

    public void FeedVt(string text) => FeedVt(GuiCoreNative.Utf8Bytes(text));

    public void Resize(ushort cols, ushort rows, uint cellW = 8, uint cellH = 16)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_resize(h, cols, rows, cellW, cellH));
        _pty?.Resize((short)cols, (short)rows);
    }

    public bool IsRunning
    {
        get
        {
            ulong h = RequireHandle();
            int running = 0;
            int status = GuiCoreNative.gui_session_is_running(h, &running);
            if (status == GuiCoreStatus.Empty) return _pty != null;
            GuiCoreNative.ThrowIfError(status);
            return running != 0;
        }
    }

    public int ExitCode
    {
        get
        {
            ulong h = RequireHandle();
            int code = -1;
            int status = GuiCoreNative.gui_session_exit_code(h, &code);
            if (status == GuiCoreStatus.Empty) return -1;
            GuiCoreNative.ThrowIfError(status);
            return code;
        }
    }

    public int ProcessId
    {
        get
        {
            ulong h = RequireHandle();
            uint pid = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_process_id(h, &pid));
            return unchecked((int)pid);
        }
    }

    public ulong Revision
    {
        get
        {
            ulong h = RequireHandle();
            ulong rev = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_revision(h, &rev));
            return rev;
        }
    }

    public string? WorkingDirectory
    {
        get
        {
            ulong h = RequireHandle();
            return ReadOptionalUtf8((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_session_working_directory(h, dst, cap, outLen));
        }
    }

    public bool HasChildProcess => ReadBoolFlag(static (ulong h, int* outVal) => GuiCoreNative.gui_session_has_child_process(h, outVal));

    public bool CommandRunning => ReadBoolFlag(static (ulong h, int* outVal) => GuiCoreNative.gui_session_command_running(h, outVal));

    public bool AtPrompt => ReadBoolFlag(static (ulong h, int* outVal) => GuiCoreNative.gui_session_at_prompt(h, outVal));

    public bool Mode(ushort mode)
    {
        ulong h = RequireHandle();
        int set = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_mode(h, mode, &set));
        return set != 0;
    }

    public bool IsModeEnabled(int mode, bool ansi = false) =>
        Mode((ushort)(ansi ? mode | 0x8000 : mode & 0x7FFF));

    public ulong WaitChange(uint timeoutMs)
    {
        ulong h = RequireHandle();
        ulong rev = 0;
        try { rev = Revision; } catch { }
        int status = GuiCoreNative.gui_session_wait_change(h, timeoutMs, &rev);
        if (status == GuiCoreStatus.Empty) return rev;
        GuiCoreNative.ThrowIfError(status);
        return rev;
    }

    public void SendKey(int key, uint mods, ReadOnlySpan<byte> utf8, uint action = GuiCoreConstants.KeyActionPress, uint unshiftedCodepoint = 0)
    {
        ulong h = RequireHandle();
        fixed (byte* p = utf8)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_send_key(
                h, key, mods, action, p, (nuint)utf8.Length, unshiftedCodepoint));
        }
    }

    public byte[]? EncodeMouse(int action, int button, uint mods, float cellX, float cellY)
    {
        ulong h = RequireHandle();
        nuint needed = 64;
        for (int attempt = 0; attempt < 4; attempt++)
        {
            byte[] buffer = new byte[(int)needed];
            nuint written = 0;
            int encoded = 0;
            int status;
            fixed (byte* bp = buffer)
            {
                status = GuiCoreNative.gui_session_encode_mouse(
                    h, action, button, mods, cellX, cellY, bp, (nuint)buffer.Length, &written, &encoded);
            }

            if (status == GuiCoreStatus.Empty) return null;
            if (status == GuiCoreStatus.BufferTooSmall)
            {
                needed = written > needed ? written : needed * 2;
                continue;
            }

            GuiCoreNative.ThrowIfError(status);
            if (encoded == 0 || written == 0) return null;
            int count = (int)(written < (nuint)buffer.Length ? written : (nuint)buffer.Length);
            if (count == buffer.Length) return buffer;
            Array.Resize(ref buffer, count);
            return buffer;
        }

        throw new GuiCoreNativeException(GuiCoreStatus.BufferTooSmall, "gui_session_encode_mouse buffer retry limit exceeded.");
    }

    public void PasteText(ReadOnlySpan<byte> text)
    {
        ulong h = RequireHandle();
        fixed (byte* p = text)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_paste_text(h, p, (nuint)text.Length));
        }
    }

    public void PasteText(string text) => PasteText(GuiCoreNative.Utf8Bytes(text));

    /// <summary>Selects cells from (startX,startY) to inclusive end coordinates (endX,endY).</summary>
    public void SetSelection(ushort startX, ushort startY, ushort endX, ushort endY)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_selection(h, startX, startY, endX, endY));
    }

    public void ClearSelection()
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_clear_selection(h));
    }

    public bool HasSelection()
    {
        ulong h = RequireHandle();
        int has = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_has_selection(h, &has));
        return has != 0;
    }

    public byte[] CopySelection()
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_copy_selection(h, dst, cap, outLen));
    }

    public string CopySelectionText() => Encoding.UTF8.GetString(CopySelection()).TrimEnd('\0');

    public byte[] Format(uint emitKind, bool selectionOnly = false)
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_format(h, emitKind, selectionOnly ? 1 : 0, dst, cap, outLen));
    }

    public byte[] FormatFull(uint emitKind, bool selectionOnly = false, bool historyOnly = false,
        bool trim = false, bool unwrap = true)
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_format_full(h, emitKind, selectionOnly ? 1 : 0,
                historyOnly ? 1 : 0, trim ? 1 : 0, unwrap ? 1 : 0, dst, cap, outLen));
    }

    /// <summary>Applies one GHOSTTY_SELECTION_ADJUST_* value (0..9); true when applied.</summary>
    public bool AdjustSelection(int adjustment)
    {
        ulong h = RequireHandle();
        int applied = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_adjust_selection(h, adjustment, &applied));
        return applied != 0;
    }

    public string? HyperlinkAt(ushort col, ushort row)
    {
        ulong h = RequireHandle();
        return ReadOptionalUtf8((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_hyperlink_at(h, col, row, dst, cap, outLen));
    }

    public void Scroll(int rows) => ScrollDelta(rows);

    public void ScrollDelta(long rows)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_scroll_delta(h, rows));
    }

    public void ScrollTo(ulong row)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_scroll_to(h, row));
    }

    public void ScrollPrompt(long delta)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_scroll_prompt(h, delta));
    }

    public void ScrollToTop()
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_scroll_to_top(h));
    }

    public void ScrollToBottom()
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_scroll_to_bottom(h));
    }

    public GuiScrollbar Scrollbar()
    {
        ulong h = RequireHandle();
        GuiScrollbar bar = default;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_scrollbar(h, &bar));
        return bar;
    }

    public void SearchSetNeedle(string? needle)
    {
        ulong h = RequireHandle();
        byte[] bytes = GuiCoreNative.Utf8Bytes(needle);
        fixed (byte* p = bytes)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_search_set(h, p, (nuint)bytes.Length));
        }
    }

    /// <summary>
    /// Advances search selection by one match (next when <paramref name="forward"/> is true,
    /// previous otherwise); Rust completes any pending scan ticks first.
    /// </summary>
    public void SearchAdvance(bool forward = true)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_search_step(h, forward ? 1 : 0));
    }

    public void SearchStep(bool forward = true) => SearchAdvance(forward);

    public void SearchStats(out ulong total, out ulong? selected)
    {
        ulong h = RequireHandle();
        ulong t = 0;
        ulong s = ulong.MaxValue;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_search_stats(h, &t, &s));
        total = t;
        selected = s == ulong.MaxValue ? null : s;
    }

    public void ApplyTheme(GuiTheme theme)
    {
        ulong h = RequireHandle();
        theme.StructSize = (uint)sizeof(GuiTheme);
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_apply_theme(h, &theme));
    }

    public void ApplyTheme(GuiCoreTheme theme)
    {
        ArgumentNullException.ThrowIfNull(theme);
        ApplyTheme(theme.ToNative());
    }

    public void SetMinimumContrast(float ratio)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_minimum_contrast(h, ratio));
    }

    public void SetScrollbackLimits(nuint maxBytes, nuint maxLines)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_scrollback_limits(h, maxBytes, maxLines));
    }

    public void SetKittyImageLimit(nuint bytes)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_kitty_image_limit(h, bytes));
    }

    public void SetTitleReport(bool enabled)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_title_report(h, enabled ? 1 : 0));
    }

    public void SetClipboardText(ReadOnlySpan<byte> text)
    {
        ulong h = RequireHandle();
        fixed (byte* p = text)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_clipboard_text(h, p, (nuint)text.Length));
        }
    }

    public void SetClipboardText(string text) => SetClipboardText(GuiCoreNative.Utf8Bytes(text));

    public GuiCoreFrame AcquireFrame()
    {
        ulong h = RequireHandle();
        ulong frame = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_acquire_frame(h, &frame));
        if (frame == 0)
            throw new GuiCoreNativeException(GuiCoreStatus.Ghostty, "gui_session_acquire_frame returned a null frame handle.");
        return new GuiCoreFrame(frame);
    }

    public (uint Width, uint Height, uint Format, ulong Generation, nuint PixelLength)? GetKittyImageInfo(ulong id)
    {
        ulong h = RequireHandle();
        uint w = 0, hgt = 0, fmt = 0;
        ulong generation = 0;
        nuint pixelLen = 0;
        int status = GuiCoreNative.gui_session_kitty_image_info(h, id, &w, &hgt, &fmt, &generation, &pixelLen);
        if (status == GuiCoreStatus.Empty) return null;
        GuiCoreNative.ThrowIfError(status);
        return (w, hgt, fmt, generation, pixelLen);
    }

    public byte[] CopyKittyImagePixels(ulong id)
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_copy_kitty_image_pixels(h, id, dst, cap, outLen));
    }

    public byte[] EncodeSnapshot()
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_snapshot_encode(h, dst, cap, outLen));
    }

    public static byte[] SnapshotToVt(ReadOnlySpan<byte> snapshot)
    {
        fixed (byte* p = snapshot)
        {
            nint addr = (nint)p;
            nuint len = (nuint)snapshot.Length;
            return GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_snapshot_to_vt((byte*)addr, len, dst, cap, outLen));
        }
    }

    public GuiCoreEventRecord[] DrainEvents()
    {
        ulong h = RequireHandle();
        ulong eventsHandle = 0;
        int status = GuiCoreNative.gui_session_poll_events(h, &eventsHandle);
        if (status == GuiCoreStatus.Empty) return Array.Empty<GuiCoreEventRecord>();
        GuiCoreNative.ThrowIfError(status);
        if (eventsHandle == 0 || eventsHandle == GuiCoreConstants.HandleNone)
            return Array.Empty<GuiCoreEventRecord>();

        try
        {
            GuiEventsView view = default;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_events_view(eventsHandle, &view));
            int count = checked((int)view.Count);
            if (count == 0 || view.EventsPtr == 0) return Array.Empty<GuiCoreEventRecord>();

            var eventsSpan = new ReadOnlySpan<GuiEvent>((void*)view.EventsPtr, count);
            var stringsSpan = view.StringsPtr != 0 && view.StringsLen > 0
                ? new ReadOnlySpan<byte>((void*)view.StringsPtr, checked((int)view.StringsLen))
                : ReadOnlySpan<byte>.Empty;

            var result = new GuiCoreEventRecord[count];
            for (int i = 0; i < count; i++)
            {
                GuiEvent e = eventsSpan[i];
                result[i] = new GuiCoreEventRecord(
                    e.Kind, e.Flags, e.A, e.B,
                    SliceUtf8(stringsSpan, e.TitleOffset, e.TitleLen),
                    SliceUtf8(stringsSpan, e.BodyOffset, e.BodyLen));
            }

            return result;
        }
        finally
        {
            try { GuiCoreNative.gui_events_release(eventsHandle); } catch { }
        }
    }

    public void SetEnquiryResponse(string text)
    {
        ulong h = RequireHandle();
        byte[] bytes = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = bytes)
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_enquiry_response(h, p, (nuint)bytes.Length));
    }

    public void SetOscColorReportFormat(string format)
    {
        ulong h = RequireHandle();
        byte[] bytes = GuiCoreNative.Utf8Bytes(format);
        fixed (byte* p = bytes)
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_osc_color_report_format(h, p, (nuint)bytes.Length));
    }

    public void SetKittyImageOptions(ulong storageLimit, bool fileEnabled, string? tempFileDirectory, bool sharedMemoryEnabled)
    {
        ulong h = RequireHandle();
        byte[] bytes = GuiCoreNative.Utf8Bytes(tempFileDirectory);
        fixed (byte* p = bytes)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_kitty_image_options(
                h, storageLimit, fileEnabled ? 1 : 0, p, (nuint)bytes.Length, sharedMemoryEnabled ? 1 : 0));
        }
    }

    public void SetModeDefault(ushort mode, bool enabled)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_mode_default(h, mode, enabled ? 1 : 0));
    }

    public void SetXtChecksum(bool report, byte extension)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_xt_checksum(h, report ? 1 : 0, extension));
    }

    public void SetClipboardPolicies(bool readAllowed, bool writeAllowed, ulong writeLimitBytes)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_clipboard_policies(
            h, readAllowed ? 1 : 0, writeAllowed ? 1 : 0, writeLimitBytes));
    }

    public void SetSelectionScreen(ushort startX, uint startY, ushort endX, uint endY)
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_selection_screen(h, startX, startY, endX, endY));
    }

    public bool SelectionScreenCells(out ushort startX, out uint startY, out ushort endX, out uint endY)
    {
        ulong h = RequireHandle();
        ushort sx = 0, ex = 0;
        uint sy = 0, ey = 0;
        int status = GuiCoreNative.gui_session_selection_screen_cells(h, &sx, &sy, &ex, &ey);
        startX = sx;
        startY = sy;
        endX = ex;
        endY = ey;
        if (status == GuiCoreStatus.Empty) return false;
        GuiCoreNative.ThrowIfError(status);
        return true;
    }

    public bool CursorCell(out ushort x, out ushort y)
    {
        ulong h = RequireHandle();
        ushort cx = 0, cy = 0;
        int status = GuiCoreNative.gui_session_cursor_cell(h, &cx, &cy);
        x = cx;
        y = cy;
        if (status == GuiCoreStatus.Empty) return false;
        GuiCoreNative.ThrowIfError(status);
        return true;
    }

    public uint KittyKeyboardFlags
    {
        get
        {
            ulong h = RequireHandle();
            uint flags = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_kitty_keyboard_flags(h, &flags));
            return flags;
        }
    }

    public bool MouseTrackingActive
    {
        get
        {
            ulong h = RequireHandle();
            int active = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_mouse_tracking_active(h, &active));
            return active != 0;
        }
    }

    public bool SearchTick(int budgetMs)
    {
        ulong h = RequireHandle();
        int complete = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_search_tick(h, budgetMs, &complete));
        return complete != 0;
    }

    public string ProgramStatusText(int which)
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_program_status_text(h, which, dst, cap, outLen));
    }

    public ulong KittyAnimationTick(ulong nowMs)
    {
        ulong h = RequireHandle();
        ulong next = 0;
        int playing = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_kitty_animation_tick(h, nowMs, &next, &playing));
        return playing != 0 ? next : 0;
    }

    public void Stop()
    {
        ulong h = Volatile.Read(ref _handle);
        if (h == 0) return;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_stop(h));
    }

    public void ClearCallbacks()
    {
        ulong h = Volatile.Read(ref _handle);
        if (h == 0) return;
        int status = GuiCoreNative.gui_session_clear_callbacks(h);
        if (status != GuiCoreStatus.Ok && status != GuiCoreStatus.Pending)
            GuiCoreNative.ThrowIfError(status);
    }

    public void Dispose()
    {
        DisposeCore();
        GC.SuppressFinalize(this);
    }

    ~GuiCoreSession()
    {
        try { DisposeCore(); } catch { }
    }

    private void DisposeCore()
    {
        ulong h = Interlocked.Exchange(ref _handle, 0);
        if (h == 0) return;

        try { DetachPty(); } catch { }
        WriteOutputHandler = null;

        if (_callbackSession == this)
        {
            // Dispose called from inside a native callback: waiting here would wait
            // on the current callback. Defer native clear/release and GCHandle free
            // to a worker; clear_callbacks blocks until every in-flight callback exits.
            ThreadPool.QueueUserWorkItem(_ =>
            {
                try { GuiCoreNative.gui_session_clear_callbacks(h); } catch { }
                try { GuiCoreNative.gui_session_stop(h); } catch { }
                try { GuiCoreNative.gui_session_release(h); } catch { }
                if (_gcHandle.IsAllocated) _gcHandle.Free();
            });
            return;
        }

        // Quiesce native producers and callbacks BEFORE releasing the session and GCHandle.
        try { GuiCoreNative.gui_session_stop(h); } catch { }
        try { GuiCoreNative.gui_session_clear_callbacks(h); } catch { }
        try { GuiCoreNative.gui_session_release(h); } catch { }

        if (_gcHandle.IsAllocated) _gcHandle.Free();
    }

    private ulong RequireHandle()
    {
        ulong h = Volatile.Read(ref _handle);
        ObjectDisposedException.ThrowIf(h == 0, this);
        return h;
    }

    private delegate int BoolFlagCall(ulong handle, int* outValue);

    private bool ReadBoolFlag(BoolFlagCall call)
    {
        ulong h = RequireHandle();
        int value = 0;
        int status = call(h, &value);
        if (status == GuiCoreStatus.Empty) return false;
        GuiCoreNative.ThrowIfError(status);
        return value != 0;
    }

    private static string? ReadOptionalUtf8(NativeBufferWriter writer)
    {
        nuint needed = 0;
        int status = writer(null, (nuint)0, &needed);
        if (status == GuiCoreStatus.Empty) return null;
        GuiCoreNative.ThrowIfError(status);

        for (int attempt = 0; attempt < 4; attempt++)
        {
            if (needed == 0) return string.Empty;
            byte[] buffer = new byte[checked((int)needed)];
            nuint written = 0;
            fixed (byte* bp = buffer)
            {
                status = writer(bp, (nuint)buffer.Length, &written);
            }

            if (status == GuiCoreStatus.Empty) return null;
            if (status == GuiCoreStatus.BufferTooSmall)
            {
                needed = written > (nuint)buffer.Length ? written : (nuint)(buffer.Length * 2);
                continue;
            }

            GuiCoreNative.ThrowIfError(status);
            return GuiCoreNative.ReadUtf8StringFrom(buffer, written);
        }

        throw new GuiCoreNativeException(GuiCoreStatus.BufferTooSmall, "UTF-8 buffer retry limit exceeded.");
    }

    private static string SliceUtf8(ReadOnlySpan<byte> strings, uint offset, uint len)
    {
        if (len == 0 || strings.Length == 0) return string.Empty;
        if (offset >= (ulong)strings.Length || (long)offset + len > (long)strings.Length) return string.Empty;
        return Encoding.UTF8.GetString(strings.Slice(checked((int)offset), checked((int)len)));
    }
}
