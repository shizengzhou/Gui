using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Threading;
using System.Threading.Tasks;
using Gui.Term;
using Gui.Term.Native;

namespace Gui.CoreNativeSmoke;

/// <summary>
/// Cross-platform host session checks: repeated Dispose, observable close completion,
/// frames outliving the session, and external PTY ownership on GuiCoreSession.
/// </summary>
internal static class HostSessionChecks
{
    public static void Run()
    {
        ExternalPtyOwnershipAndRepeatedDispose();
        HostSessionCompletionAndFrameLifetime();
        DeferredDisposeCompletionFromOutputCallback();
    }

    private static void ExternalPtyOwnershipAndRepeatedDispose()
    {
        var external = new FakePty();
        var session = new GuiCoreSession(cols: 40, rows: 8);
        session.AttachPtyProcess(external);
        LayoutChecks.Require(external.SubscriberCount > 0,
            "AttachPtyProcess should subscribe to the external PTY.");

        session.Dispose();
        session.Dispose(); // repeated Dispose must be idempotent
        LayoutChecks.Require(!external.Disposed,
            "GuiCoreSession must not dispose an externally owned PTY.");
        LayoutChecks.Require(external.SubscriberCount == 0,
            "GuiCoreSession must detach its handlers from the external PTY on Dispose.");

        bool threw = false;
        try { session.FeedVt("after-dispose"); }
        catch (ObjectDisposedException) { threw = true; }
        LayoutChecks.Require(threw, "GuiCoreSession must reject calls after repeated Dispose.");
    }

    private static void HostSessionCompletionAndFrameLifetime()
    {
        var platform = new FakePlatform();
        var session = new GuiCoreTerminalSession(platform);
        session.Post = action => action();

        bool started = session.Start("fake-shell", "/tmp", 40, 8, new CellMetrics(8, 16), null,
            "xterm-256color", string.Empty, "off", ShellIntegrationFeatures.Default);
        LayoutChecks.Require(started, "GuiCoreTerminalSession.Start should succeed.");
        FakePty pty = platform.Pty.Last ?? throw new InvalidOperationException("No fake PTY created.");

        session.WriteNotice("HOST_FRAME_MARKER");
        GuiCoreFrame frame = session.AcquireFrame();
        session.Dispose();
        session.Dispose(); // repeated Dispose must be idempotent
        LayoutChecks.Require(session.IsClosed, "GuiCoreTerminalSession must be Closed after Dispose.");
        LayoutChecks.Require(session.WaitForClosed(TimeSpan.FromSeconds(2)),
            "WaitForClosed should observe Closed.");
        LayoutChecks.Require(session.WaitUntilClosed(TimeSpan.FromSeconds(2)),
            "WaitUntilClosed should observe Closed.");
        LayoutChecks.Require(session.ClosedTask.IsCompleted, "ClosedTask must complete after Close.");
        LayoutChecks.Require(pty.DisposeCount == 1,
            $"Host PTY should be disposed exactly once, got {pty.DisposeCount}.");
        LayoutChecks.Require(frame.GetText().Contains("HOST_FRAME_MARKER", StringComparison.Ordinal),
            "Acquired host frame must remain readable after session Dispose.");
        frame.Dispose();

        bool rejected = false;
        try { session.AcquireFrame(); }
        catch (ObjectDisposedException) { rejected = true; }
        LayoutChecks.Require(rejected, "GuiCoreTerminalSession must reject new frames after Dispose.");
    }

    private static void DeferredDisposeCompletionFromOutputCallback()
    {
        var platform = new FakePlatform();
        var session = new GuiCoreTerminalSession(platform);
        session.Post = action => action();
        bool started = session.Start("fake-shell", "/tmp", 40, 8, new CellMetrics(8, 16), null,
            "xterm-256color", string.Empty, "off", ShellIntegrationFeatures.Default);
        LayoutChecks.Require(started, "Deferred-dispose session Start should succeed.");
        FakePty pty = platform.Pty.Last ?? throw new InvalidOperationException("No fake PTY created.");

        var disposed = new ManualResetEventSlim(false);
        session.OnOutput = () =>
        {
            // Runs inside Drain's in-flight operation; Dispose must return without
            // blocking UI/main work and complete final release asynchronously.
            session.Dispose();
            disposed.Set();
        };
        pty.Emit(System.Text.Encoding.UTF8.GetBytes("callback-dispose\r\n"));
        LayoutChecks.Require(disposed.Wait(2000), "Dispose inside output callback deadlocked.");
        LayoutChecks.Require(session.WaitForClosed(TimeSpan.FromSeconds(3)),
            "Deferred Dispose did not reach Closed.");
        LayoutChecks.Require(session.ClosedTask.IsCompleted, "ClosedTask must complete after deferred Dispose.");
        LayoutChecks.Require(pty.DisposeCount == 1,
            $"Deferred Dispose must dispose the host PTY once, got {pty.DisposeCount}.");
        session.Dispose();
    }

    private sealed class FakePlatform : ITerminalPlatform
    {
        public FakePtyFactory Pty { get; } = new();
        public FakeClipboard Clipboard { get; } = new();
        public FakePngDecoder PngDecoder { get; } = new();
        public FakeShellCatalog Shells { get; } = new();
        public FakeLauncher Launcher { get; } = new();
        public FakeIcons Icons { get; } = new();
        public FakeGlobalHotkeys GlobalHotkeys { get; } = new();
        public FakeCrashDumps CrashDumps { get; } = new();
        public FakeSystemAppearance SystemAppearance { get; } = new();

        IPtyFactory ITerminalPlatform.PtyFactory => Pty;
        ITerminalClipboard ITerminalPlatform.Clipboard => Clipboard;
        IPngDecoder ITerminalPlatform.PngDecoder => PngDecoder;
        IShellCatalog ITerminalPlatform.Shells => Shells;
        IFileLauncher ITerminalPlatform.Launcher => Launcher;
        IShellIconProvider ITerminalPlatform.Icons => Icons;
        IGlobalHotkeyRegistry ITerminalPlatform.GlobalHotkeys => GlobalHotkeys;
        ICrashDumpService ITerminalPlatform.CrashDumps => CrashDumps;
        ISystemAppearance ITerminalPlatform.SystemAppearance => SystemAppearance;
    }

    private sealed class FakeShellCatalog : IShellCatalog
    {
        public string DefaultShellPath() => "fake-shell";
        public string PreferredShellPath(string command) => "fake-shell";
        public string PreferGitBash(string command) => command;
    }

    private sealed class FakePtyFactory : IPtyFactory
    {
        public FakePty? Last { get; private set; }

        public IPtyProcess Start(string commandLine, short cols, short rows, string? workingDirectory,
            IReadOnlyList<(string Name, string Value)>? environment, string term, bool inheritCursor)
        {
            Last = new FakePty();
            return Last;
        }
    }

    private sealed class FakePty : IPtyProcess
    {
        private readonly object _eventLock = new();
        private Action<byte[], int>? _outputReceived;
        private Action? _exited;
        private Action? _processExited;
        private int _disposeCount;

        public int DisposeCount => Volatile.Read(ref _disposeCount);
        public int SubscriberCount
        {
            get
            {
                lock (_eventLock)
                    return (_outputReceived?.GetInvocationList().Length ?? 0) +
                           (_exited?.GetInvocationList().Length ?? 0) +
                           (_processExited?.GetInvocationList().Length ?? 0);
            }
        }
        public bool Disposed => DisposeCount > 0;
        public int ProcessId => 4242;
        public int ExitCode => 0;
        public TimeSpan Runtime => TimeSpan.FromMilliseconds(10);
        public bool HasChildProcesses => false;

        public event Action<byte[], int>? OutputReceived
        {
            add { lock (_eventLock) _outputReceived += value; }
            remove { lock (_eventLock) _outputReceived -= value; }
        }

        public event Action? Exited
        {
            add { lock (_eventLock) _exited += value; }
            remove { lock (_eventLock) _exited -= value; }
        }

        public event Action? ProcessExited
        {
            add { lock (_eventLock) _processExited += value; }
            remove { lock (_eventLock) _processExited -= value; }
        }

        public void BeginRead() { }
        public void Write(ReadOnlySpan<byte> data) { }
        public void Resize(short cols, short rows) { }
        public string ExecutablePath() => "fake-shell";
        public bool TryGetCurrentDirectory(out string directory)
        {
            directory = "/tmp";
            return true;
        }
        public void Emit(byte[] data)
        {
            Action<byte[], int>? handler;
            lock (_eventLock) handler = _outputReceived;
            handler?.Invoke(data, data.Length);
        }
        public void Dispose() => Interlocked.Increment(ref _disposeCount);
    }

    private sealed class FakeClipboard : ITerminalClipboard
    {
        public bool TryReadText(out string text)
        {
            text = string.Empty;
            return false;
        }
        public bool TryWriteText(string text) => true;
        public bool TryClear() => true;
    }

    private sealed class FakePngDecoder : IPngDecoder
    {
        public bool TryDecode(byte[] png, out byte[] rgba, out int width, out int height)
        {
            rgba = Array.Empty<byte>();
            width = 0;
            height = 0;
            return false;
        }
    }

    private sealed class FakeLauncher : IFileLauncher
    {
        public void Open(string target, string scope, Action? onError = null) { }
        public void Start(ProcessStartInfo info, string scope, Action? onError = null) { }
        public void Start(string fileName, string arguments, string scope, Action? onError = null) { }
    }

    private sealed class FakeIcons : IShellIconProvider
    {
        public Task<IconPixels?> GetAsync(string executable) => Task.FromResult<IconPixels?>(null);
    }

    private sealed class FakeGlobalHotkeys : IGlobalHotkeyRegistry
    {
        public IDisposable? Register(string chord, Action callback, out string failure)
        {
            failure = string.Empty;
            return null;
        }
    }

    private sealed class FakeCrashDumps : ICrashDumpService
    {
        public bool Enable() => true;
        public string DumpFolder => string.Empty;
    }

    private sealed class FakeSystemAppearance : ISystemAppearance
    {
        public bool UsesLightTheme => true;
        public event Action? Changed;
        public void StartListening() => Changed?.Invoke();
    }
}
