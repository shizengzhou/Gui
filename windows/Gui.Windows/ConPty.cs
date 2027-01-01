using System;
using System.Collections;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace Gui.Term;

/// <summary>
/// Hosts a child shell inside a Windows pseudoconsole (ConPTY, Windows 10 1809+).
/// </summary>
internal sealed partial class ConPty : IPtyProcess
{
    private const uint EXTENDED_STARTUPINFO_PRESENT = 0x00080000;
    private const uint CREATE_UNICODE_ENVIRONMENT = 0x00000400;
    private const int PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE = 0x00020016;
    private const uint TH32CS_SNAPPROCESS = 0x00000002;
    private const uint PROCESS_QUERY_LIMITED_INFORMATION = 0x1000;
    private const int ErrorAccessDenied = 5;

    /// <summary>
    /// CreatePseudoConsole flag: the console asks the terminal where its cursor is (DSR) and
    /// starts there. A restored pane relies on it, so the new shell draws under the history
    /// instead of at the top of the screen.
    /// </summary>
    private const uint PSEUDOCONSOLE_INHERIT_CURSOR = 0x0001;

    private delegate int CreatePseudoConsoleFn(COORD size, IntPtr input, IntPtr output, uint flags,
        out IntPtr pseudoConsole);

    private delegate int ResizePseudoConsoleFn(IntPtr pseudoConsole, COORD size);
    private delegate void ClosePseudoConsoleFn(IntPtr pseudoConsole);

    // The ConPTY entry points: a conpty.dll shipped next to the app wins, the system's own
    // kernel32 implementation is the fallback. The bundled one keeps PTY behaviour (cursor
    // inheritance, repaint, VT input details) tied to what we ship instead of the installed
    // Windows build; it needs its OpenConsole.exe beside it.
    private static readonly CreatePseudoConsoleFn? BundledCreate;
    private static readonly ResizePseudoConsoleFn? BundledResize;
    private static readonly ClosePseudoConsoleFn? BundledClose;

    static ConPty()
    {
        try
        {
            string directory = AppContext.BaseDirectory;
            string library = Path.Combine(directory, "conpty.dll");
            if (!File.Exists(library) || !File.Exists(Path.Combine(directory, "OpenConsole.exe"))) return;

            IntPtr module = NativeLibrary.Load(library);
            if (!NativeLibrary.TryGetExport(module, "CreatePseudoConsole", out IntPtr create) ||
                !NativeLibrary.TryGetExport(module, "ResizePseudoConsole", out IntPtr resize) ||
                !NativeLibrary.TryGetExport(module, "ClosePseudoConsole", out IntPtr close))
            {
                Diag.Warn("pty.conpty", "conpty.dll is missing an export; using the system ConPTY");
                return;
            }

            BundledCreate = Marshal.GetDelegateForFunctionPointer<CreatePseudoConsoleFn>(create);
            BundledResize = Marshal.GetDelegateForFunctionPointer<ResizePseudoConsoleFn>(resize);
            BundledClose = Marshal.GetDelegateForFunctionPointer<ClosePseudoConsoleFn>(close);
            Diag.Log("pty.conpty", $"using bundled conpty.dll from '{directory}'");
        }
        catch (Exception error)
        {
            Diag.Warn("pty.conpty", $"bundled ConPTY unusable ({error.Message}); using the system one");
        }
    }

    private static int CreatePseudoConsole(COORD size, IntPtr input, IntPtr output, uint flags,
        out IntPtr pseudoConsole)
    {
        if (BundledCreate is not null) return BundledCreate(size, input, output, flags, out pseudoConsole);
        return SystemCreatePseudoConsole(size, input, output, flags, out pseudoConsole);
    }

    private static int ResizePseudoConsole(IntPtr pseudoConsole, COORD size) =>
        BundledResize is not null ? BundledResize(pseudoConsole, size) : SystemResizePseudoConsole(pseudoConsole, size);

    private static void ClosePseudoConsole(IntPtr pseudoConsole)
    {
        if (BundledClose is not null) BundledClose(pseudoConsole);
        else SystemClosePseudoConsole(pseudoConsole);
    }

    /// <summary>What GetExitCodeProcess returns while the process is still running.</summary>
    private const uint StillActive = 259;

    private readonly IntPtr _pseudoConsole;
    private readonly IntPtr _inputWrite;
    private readonly IntPtr _outputRead;
    private readonly IntPtr _process;
    private readonly Thread _reader;
    private readonly long _startedTicks;
    /// <summary>The shell's creation FILETIME, used to reject stale parent ids; 0 if unknown.</summary>
    private readonly long _createdAtFileTime;
    /// <summary>Set by Dispose so the reader and the exit watcher stop at once.</summary>
    private readonly ManualResetEvent _stop = new(false);
    private Thread? _watcher;
    private bool _readerStarted;
    private uint _readerThreadId;
    private uint _watcherThreadId;
    /// <summary>
    /// 1 once Dispose has claimed the instance, 0 while it runs. Stop() on the UI thread and
    /// the orphan path on the reader thread can reach Dispose at the same time, so the flag
    /// is claimed with Interlocked instead of tested and then set.
    /// </summary>
    private int _disposed;

    private bool IsDisposed => Volatile.Read(ref _disposed) != 0;

    /// <summary>Raised on the reader thread with raw PTY output.</summary>
    public event Action<byte[], int>? OutputReceived;

    /// <summary>Raised on the reader thread once the shell's output pipe closes.</summary>
    public event Action? Exited;

    /// <summary>
    /// Raised on a pool thread as soon as the shell process is gone, with
    /// <see cref="ExitCode"/> and <see cref="Runtime"/> filled in. ConPTY keeps the output
    /// pipe open behind OpenConsole, so <see cref="Exited"/> is not enough to notice a shell
    /// that exited on its own.
    /// </summary>
    public event Action? ProcessExited;

    /// <summary>
    /// Exit code of the shell, read when its output closes. -1 when Windows still reports
    /// STILL_ACTIVE or the query failed, which is the only answer a killed process gives.
    /// </summary>
    public int ExitCode { get; private set; } = -1;

    /// <summary>
    /// How long the shell ran, from the moment the pseudoconsole was created to the moment its
    /// output closed. "abnormal-command-exit-runtime" is measured against it.
    /// </summary>
    public TimeSpan Runtime { get; private set; }

    public int ProcessId { get; }

    public IntPtr ProcessHandle => _process;

    /// <summary>
    /// True while a process other than the shell itself still runs under it. Shell integration
    /// reports a running command over OSC 133; without it the process tree
    /// is the only signal, which is what Windows Terminal and otty use for their close prompt.
    /// A process whose parent id matches the shell only counts when it started no earlier
    /// than the shell: Windows leaves an orphan's parent id in place, so a recycled id would
    /// otherwise make a long-lived background process look like a child of the new shell.
    /// </summary>
    public bool HasChildProcesses
    {
        get
        {
            if (IsDisposed || ProcessId <= 0) return false;
            if (!GetExitCodeProcess(_process, out uint code) || code != StillActive) return false;
            return HasLiveChild(ProcessId, _createdAtFileTime);
        }
    }

    /// <summary>Enumerates every process in the system to find one parented by the shell.</summary>
    private static bool HasLiveChild(int parentProcessId, long parentCreatedAt)
    {
        IntPtr snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
        if (snapshot == new IntPtr(-1)) return false;
        try
        {
            var entry = new PROCESSENTRY32
            {
                dwSize = (uint)Marshal.SizeOf<PROCESSENTRY32>(),
                szExeFile = string.Empty,
            };
            if (!Process32First(snapshot, ref entry)) return false;
            do
            {
                if ((int)entry.th32ParentProcessID != parentProcessId) continue;
                if (entry.th32ProcessID == (uint)parentProcessId) continue;
                if (parentCreatedAt == 0 || StartedNoEarlierThan((int)entry.th32ProcessID, parentCreatedAt))
                    return true;
            } while (Process32Next(snapshot, ref entry));
            return false;
        }
        finally
        {
            Win32.CloseHandle(snapshot);
        }
    }

    /// <summary>
    /// Whether process <paramref name="processId"/> started at or after the given FILETIME.
    /// A process that cannot be opened is only assumed to be a child when access was denied;
    /// a vanished id simply is not running any more.
    /// </summary>
    private static bool StartedNoEarlierThan(int processId, long createdAtFileTime)
    {
        IntPtr process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, (uint)processId);
        if (process == IntPtr.Zero)
            return Marshal.GetLastWin32Error() == ErrorAccessDenied;
        try
        {
            if (!GetProcessTimes(process, out FILETIME created, out _, out _, out _)) return true;
            long ticks = ((long)created.dwHighDateTime << 32) | created.dwLowDateTime;
            return ticks >= createdAtFileTime;
        }
        finally
        {
            Win32.CloseHandle(process);
        }
    }

    private ConPty(IntPtr pseudoConsole, IntPtr inputWrite, IntPtr outputRead, IntPtr process, int pid)
    {
        _pseudoConsole = pseudoConsole;
        _inputWrite = inputWrite;
        _outputRead = outputRead;
        _process = process;
        ProcessId = pid;
        if (GetProcessTimes(_process, out FILETIME created, out _, out _, out _))
            _createdAtFileTime = ((long)created.dwHighDateTime << 32) | created.dwLowDateTime;
        // The shell starts a few instructions before this constructor runs; the difference is
        // far below the resolution "abnormal-command-exit-runtime" cares about.
        _startedTicks = Environment.TickCount64;
        WatchProcess();

        _reader = new Thread(ReadLoop)
        {
            IsBackground = true,
            Name = "ConPTY reader",
        };
    }

    /// <summary>
    /// Starts pumping PTY output. Call this after subscribing to <see cref="OutputReceived"/>,
    /// otherwise the shell banner can be read (and dropped) before anyone listens.
    /// </summary>
    public void BeginRead()
    {
        _readerStarted = true;
        _reader.Start();
    }

    public static ConPty Start(string commandLine, short cols, short rows, string? workingDirectory = null,
        IReadOnlyList<(string Name, string Value)>? environment = null, string term = "",
        bool inheritCursor = false)
    {
        // The console host duplicates these handles into its own process, and
        // CreatePseudoConsole expects inheritable pipes (see the ConPTY sample).
        var sa = new SECURITY_ATTRIBUTES { nLength = Marshal.SizeOf<SECURITY_ATTRIBUTES>(), bInheritHandle = true };
        if (!CreatePipe(out IntPtr inRead, out IntPtr inWrite, ref sa, 0))
            throw new Win32Exception(Marshal.GetLastWin32Error(), "CreatePipe (stdin) failed");
        if (!CreatePipe(out IntPtr outRead, out IntPtr outWrite, ref sa, 0))
        {
            Win32.CloseHandle(inRead);
            Win32.CloseHandle(inWrite);
            throw new Win32Exception(Marshal.GetLastWin32Error(), "CreatePipe (stdout) failed");
        }

        var size = new COORD { X = cols, Y = rows };
        uint flags = inheritCursor ? PSEUDOCONSOLE_INHERIT_CURSOR : 0;
        int hr = CreatePseudoConsole(size, inRead, outWrite, flags, out IntPtr hpc);
        if (hr != 0)
        {
            Win32.CloseHandle(inRead);
            Win32.CloseHandle(inWrite);
            Win32.CloseHandle(outRead);
            Win32.CloseHandle(outWrite);
            throw new Win32Exception(hr, "CreatePseudoConsole failed");
        }

        // The console owns its ends of the pipes; the host keeps the other ends.
        Win32.CloseHandle(inRead);
        Win32.CloseHandle(outWrite);

        IntPtr attrList = IntPtr.Zero;
        IntPtr environmentBlock = IntPtr.Zero;
        PROCESS_INFORMATION pi = default;
        try
        {
            environmentBlock = BuildEnvironment(environment, term);
            nuint attrSize = 0;
            InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref attrSize);
            attrList = Marshal.AllocHGlobal((int)attrSize);
            if (!InitializeProcThreadAttributeList(attrList, 1, 0, ref attrSize))
                throw new Win32Exception(Marshal.GetLastWin32Error(), "InitializeProcThreadAttributeList failed");
            if (!UpdateProcThreadAttribute(attrList, 0, (IntPtr)PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE, hpc, (nuint)IntPtr.Size, IntPtr.Zero, IntPtr.Zero))
                throw new Win32Exception(Marshal.GetLastWin32Error(), "UpdateProcThreadAttribute failed");

            var si = new STARTUPINFOEX();
            si.StartupInfo.cb = Marshal.SizeOf<STARTUPINFOEX>();
            si.lpAttributeList = attrList;

            // An invalid working directory makes CreateProcess fail outright; fall back to
            // the parent's directory instead.
            string? cwd = workingDirectory;
            if (!string.IsNullOrEmpty(cwd) && !System.IO.Directory.Exists(cwd))
                cwd = null;

            if (!CreateProcess(null, commandLine, IntPtr.Zero, IntPtr.Zero, false,
                    EXTENDED_STARTUPINFO_PRESENT | CREATE_UNICODE_ENVIRONMENT, environmentBlock, cwd,
                    ref si, out pi))
                throw new Win32Exception(Marshal.GetLastWin32Error(), "CreateProcess failed");
        }
        catch
        {
            Win32.CloseHandle(inWrite);
            Win32.CloseHandle(outRead);
            Win32.CloseHandle(hpc);
            throw;
        }
        finally
        {
            if (attrList != IntPtr.Zero)
            {
                DeleteProcThreadAttributeList(attrList);
                Marshal.FreeHGlobal(attrList);
            }
            if (environmentBlock != IntPtr.Zero)
                Marshal.FreeHGlobal(environmentBlock);
        }

        Win32.CloseHandle(pi.hThread);
        return new ConPty(hpc, inWrite, outRead, pi.hProcess, pi.dwProcessId);
    }

    /// <summary>
    /// Builds a sorted UTF-16 "NAME=VALUE\0...\0" block, or IntPtr.Zero to inherit the
    /// parent environment. CreateProcess requires the double NUL terminator.
    /// </summary>
    private static IntPtr BuildEnvironment(IReadOnlyList<(string Name, string Value)>? extra, string term)
    {
        bool hasTerm = !string.IsNullOrEmpty(term);

        var variables = new SortedDictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (DictionaryEntry entry in System.Environment.GetEnvironmentVariables())
        {
            if (entry.Key is string name)
                variables[name] = entry.Value as string ?? string.Empty;
        }

        // Refresh PATH for every new pane instead of handing down the snapshot Gui inherited
        // at launch. An installer that writes PATH after Gui started (starship, winget, ...) is
        // otherwise invisible to every shell until the app restarts.
        variables["PATH"] = RegistryPath.Rebuild(
            variables.TryGetValue("PATH", out string? inheritedPath) ? inheritedPath : null);

        if (hasTerm) variables["TERM"] = term;
        // Programs inside a pane detect what the terminal can do through TERM_PROGRAM: the
        // kitty graphics protocol here, which "gui +list-fonts" uses for its font previews.
        variables["TERM_PROGRAM"] = "Gui";

        // MSYS and Cygwin programs resolve TERM through terminfo, and Windows ships no entry
        // for xterm-ghostty, so the payload carries one and this points the search path at
        // it. The trailing colon keeps the system directories in the list, so a program that
        // sets its own TERM still resolves that name. A native Windows program ignores both
        // variables, so nothing changes there.
        string terminfo = System.IO.Path.Combine(AppContext.BaseDirectory, "Assets", "terminfo");
        if (System.IO.Directory.Exists(terminfo) && MsysPath(terminfo) is { } terminfoDirs)
        {
            variables.TryGetValue("TERMINFO_DIRS", out string? inheritedDirs);
            variables["TERMINFO_DIRS"] = terminfoDirs + ":" + inheritedDirs;
        }
        if (extra is not null)
        {
            foreach ((string name, string value) in extra)
                variables[name] = value;
        }

        AddCliToPath(variables);

        var block = new StringBuilder();
        foreach (KeyValuePair<string, string> pair in variables)
            block.Append(pair.Key).Append('=').Append(pair.Value).Append('\0');
        block.Append('\0');

        return Marshal.StringToHGlobalUni(block.ToString());
    }

    /// <summary>
    /// A Windows path the way an MSYS or Cygwin runtime spells it: <c>C:\dir</c> becomes
    /// <c>/c/dir</c>, and <c>\\server\share</c> becomes <c>//server/share</c>. Null when the
    /// path has no such spelling, so a caller leaves it out instead of handing over a path
    /// that runtime cannot open.
    /// </summary>
    private static string? MsysPath(string path)
    {
        if (path.Length >= 2 && path[1] == ':')
            return "/" + char.ToLowerInvariant(path[0]) + path[2..].Replace('\\', '/');
        if (path.StartsWith("\\\\", StringComparison.Ordinal))
            return path.Replace('\\', '/');
        return null;
    }

    /// <summary>
    /// The folder holding the CLI for this build: bin\gui.exe, in an installed payload and in a
    /// build output alike. "gui" only ever lives in bin — in the app's own folder the name
    /// would be Gui.exe, which on Windows is the same file.
    /// </summary>
    private static string CliDirectory()
    {
        string bin = System.IO.Path.Combine(AppContext.BaseDirectory, "bin");
        return System.IO.File.Exists(System.IO.Path.Combine(bin, "gui.exe")) ? bin : string.Empty;
    }

    /// <summary>
    /// Puts the CLI on the shell's PATH instead of relying on the installer's PATH entry. A
    /// process only sees the environment it inherited when it started, so a Gui that was
    /// already running when the entry was added would otherwise hand its shells a PATH
    /// without "gui" until the next restart.
    /// </summary>
    private static void AddCliToPath(SortedDictionary<string, string> variables)
    {
        string cliDir = CliDirectory();
        if (cliDir.Length == 0) return;

        variables.TryGetValue("PATH", out string? existing);
        existing ??= string.Empty;
        foreach (string entry in existing.Split(';', StringSplitOptions.RemoveEmptyEntries))
        {
            if (string.Equals(entry.Trim(), cliDir, StringComparison.OrdinalIgnoreCase)) return;
        }

        variables["PATH"] = cliDir + ";" + existing;
        Diag.Debug("pty.path", $"prepended {cliDir}");
    }

    /// <summary>
    /// Waits for the shell process so its exit code and runtime are known even when ConPTY
    /// keeps the output pipe open behind OpenConsole. The wait is short so Dispose is noticed
    /// without needing to close a handle someone else is blocked on.
    /// </summary>
    private void WatchProcess()
    {
        var thread = new Thread(() =>
        {
            const uint WaitTimeout = 0x102;
            Volatile.Write(ref _watcherThreadId, GetCurrentThreadId());
            IntPtr[] handles = { _process, _stop.SafeWaitHandle.DangerousGetHandle() };

            // Index 0 is the shell, index 1 the stop event Dispose sets, so a teardown wakes this
            // thread at once instead of at the end of its poll.
            while (!IsDisposed && WaitForMultipleObjects(2, handles, false, 250) == WaitTimeout) { }

            if (IsDisposed) return;

            if (GetExitCodeProcess(_process, out uint code) && code != StillActive)
                ExitCode = (int)code;
            Runtime = TimeSpan.FromMilliseconds(Environment.TickCount64 - _startedTicks);

            // The pane closes as soon as this is reported, so give the reader a moment to take
            // whatever the pty flushed; otherwise a command's last lines leave with the pane.
            if (_stop.WaitOne(150) || IsDisposed) return;

            ProcessExited?.Invoke();
        })
        {
            IsBackground = true,
            Name = "gui-pty-exit",
        };
        _watcher = thread;
        thread.Start();
    }

    private unsafe void ReadLoop()
    {
        // Dispose cancels this thread's read through its OS id, which a managed Thread does not
        // expose.
        Volatile.Write(ref _readerThreadId, GetCurrentThreadId());

        var buffer = new byte[64 * 1024];
        try
        {
            fixed (byte* pinned = buffer)
            {
                while (!IsDisposed)
                {
                    if (!ReadFile(_outputRead, pinned, buffer.Length, out int bytesRead, IntPtr.Zero) || bytesRead <= 0)
                        break;
                    OutputReceived?.Invoke(buffer, bytesRead);
                }
            }
        }
        catch
        {
            // Pipe closed: treat as EOF.
        }

        if (!IsDisposed)
        {
            // The output pipe closes when the child goes away, but "gone" is not the same as
            // "reaped": wait for the process briefly so the code is the real one rather than
            // STILL_ACTIVE, and stamp the runtime before anyone reacts to the exit. The stop
            // event ends that wait early, so a teardown never has this thread touch a process
            // handle that is about to be closed.
            IntPtr[] handles = { _process, _stop.SafeWaitHandle.DangerousGetHandle() };
            WaitForMultipleObjects(2, handles, false, 2000);
            if (IsDisposed) return;

            if (GetExitCodeProcess(_process, out uint code) && code != StillActive)
                ExitCode = (int)code;
            Runtime = TimeSpan.FromMilliseconds(Environment.TickCount64 - _startedTicks);
            Exited?.Invoke();
        }
    }

    public void Write(ReadOnlySpan<byte> data)
    {
        if (IsDisposed || data.IsEmpty)
            return;
        unsafe
        {
            fixed (byte* p = data)
            {
                int offset = 0;
                while (offset < data.Length)
                {
                    if (!WriteFile(_inputWrite, p + offset, data.Length - offset, out int written, IntPtr.Zero) || written <= 0)
                        return;
                    offset += written;
                }
            }
        }
    }

    public void Resize(short cols, short rows)
    {
        if (IsDisposed)
            return;
        int hr = ResizePseudoConsole(_pseudoConsole, new COORD { X = cols, Y = rows });
        Diag.Debug("pty.resize", $"cols={cols} rows={rows} hr={hr}");
    }

    public string ExecutablePath()
    {
        if (_process == IntPtr.Zero) return string.Empty;
        var buffer = new StringBuilder(1024);
        uint size = (uint)buffer.Capacity;
        if (QueryFullProcessImageName(_process, 0, buffer, ref size))
            return buffer.ToString(0, (int)size);
        return string.Empty;
    }

    /// <summary>
    /// Reads the shell's current directory straight from its process environment block.
    /// PowerShell does not emit OSC 7 by default, so this is the only reliable source
    /// without modifying the user's prompt.
    /// </summary>
    public unsafe bool TryGetCurrentDirectory(out string directory)
    {
        directory = string.Empty;
        IntPtr process = _process;
        if (process == IntPtr.Zero) return false;

        PROCESS_BASIC_INFORMATION info = default;
        if (NtQueryInformationProcess(process, 0, &info, (uint)sizeof(PROCESS_BASIC_INFORMATION), out _) != 0)
            return false;
        if (info.PebBaseAddress == IntPtr.Zero) return false;

        // The PEB prefix: ProcessParameters is the fifth pointer-sized field on x64.
        var peb = new byte[0x30];
        fixed (byte* pebPtr = peb)
        {
            if (!ReadProcessMemory(process, info.PebBaseAddress, pebPtr, (nuint)peb.Length, out _))
                return false;
        }
        IntPtr parameters = MemoryMarshal.Read<IntPtr>(peb.AsSpan(0x20));
        if (parameters == IntPtr.Zero) return false;

        ProcessParametersPrefix prefix = default;
        if (!ReadProcessMemory(process, parameters, (byte*)&prefix, (nuint)sizeof(ProcessParametersPrefix), out _))
            return false;
        if (prefix.CurrentDirectoryLength == 0 || prefix.CurrentDirectoryBuffer == IntPtr.Zero)
            return false;

        var buffer = new byte[prefix.CurrentDirectoryLength];
        fixed (byte* target = buffer)
        {
            if (!ReadProcessMemory(process, prefix.CurrentDirectoryBuffer, target, (nuint)buffer.Length, out _))
                return false;
        }

        directory = Encoding.Unicode.GetString(buffer);
        return directory.Length > 0;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct PROCESS_BASIC_INFORMATION
    {
        public IntPtr Reserved1;
        public IntPtr PebBaseAddress;
        public IntPtr Reserved2a;
        public IntPtr Reserved2b;
        public IntPtr UniqueProcessId;
        public IntPtr Reserved3;
    }

    // Mirrors RTL_USER_PROCESS_PARAMETERS up to CurrentDirectory.
    [StructLayout(LayoutKind.Explicit, Size = 80)]
    private struct ProcessParametersPrefix
    {
        [FieldOffset(0)] public uint MaximumLength;
        [FieldOffset(4)] public uint Length;
        [FieldOffset(56)] public ushort CurrentDirectoryLength;
        [FieldOffset(58)] public ushort CurrentDirectoryMaximumLength;
        [FieldOffset(64)] public IntPtr CurrentDirectoryBuffer;
    }

    [DllImport("ntdll.dll")]
    private static unsafe extern int NtQueryInformationProcess(IntPtr process, int infoClass, void* info, uint infoLength, out uint returned);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern unsafe bool ReadProcessMemory(IntPtr process, IntPtr address, void* buffer, nuint size, out nuint read);

    public void Dispose()
    {
        // Only the thread that claims the flag may tear the handles down; the loser returns
        // instead of closing a pseudo console the winner is already closing.
        if (Interlocked.Exchange(ref _disposed, 1) != 0)
            return;

        _stop.Set();

        // Closing a handle another thread is blocked on is undefined behaviour, and the value may
        // already be recycled by the time that thread wakes. The reader is blocked in ReadFile
        // on the output pipe and the watcher on the process handle, so both are woken and joined
        // first; a handle whose thread would not stop is left open rather than closed under it.
        // The orphan path reaches this from the reader thread itself, where joining would throw
        // and is pointless: that thread is running this method, not blocked on a handle.
        uint self = GetCurrentThreadId();
        bool readerStopped = self == Volatile.Read(ref _readerThreadId) || StopReader();

        // The console host holds the far ends of both pipes: closing the pseudo console is what
        // makes a reader that is between reads see EOF, and it touches none of our own handles.
        try { ClosePseudoConsole(_pseudoConsole); } catch { }
        try { TerminateProcess(_process, 0); } catch { }

        bool watcherStopped = _watcher is null || self == Volatile.Read(ref _watcherThreadId) ||
            _watcher.Join(500);

        if (watcherStopped && _process != IntPtr.Zero) Win32.CloseHandle(_process);
        if (_inputWrite != IntPtr.Zero) Win32.CloseHandle(_inputWrite);
        if (readerStopped && _outputRead != IntPtr.Zero) Win32.CloseHandle(_outputRead);

        if (!readerStopped) Diag.Warn("pty.dispose", "the reader thread did not stop; its output pipe stays open");
        if (!watcherStopped) Diag.Warn("pty.dispose", "the exit watcher did not stop; the process handle stays open");

        if (readerStopped && watcherStopped) _stop.Dispose();
    }

    /// <summary>
    /// Cancels the read the reader thread is blocked in and waits for it to end. A synchronous
    /// ReadFile only unblocks through CancelSynchronousIo, which needs the thread's OS handle;
    /// the reader records its own id for exactly this.
    /// </summary>
    private bool StopReader()
    {
        // A thread that was never started cannot be joined, and has nothing to stop.
        if (!_readerStarted) return true;

        for (int attempt = 0; attempt < 3 && _reader.IsAlive; attempt++)
        {
            IntPtr thread = OpenThread(ThreadTerminate, false, Volatile.Read(ref _readerThreadId));
            if (thread != IntPtr.Zero)
            {
                try { CancelSynchronousIo(thread); } catch { }
                Win32.CloseHandle(thread);
            }

            // The reader checks the disposed flag before every read, so once it wakes it cannot
            // start another one; a second cancel covers a read that began in between.
            if (_reader.Join(200)) return true;
        }

        return !_reader.IsAlive;
    }

    // ---------------- Win32 ----------------


    [StructLayout(LayoutKind.Sequential)]
    private struct SECURITY_ATTRIBUTES
    {
        public int nLength;
        public IntPtr lpSecurityDescriptor;
        [MarshalAs(UnmanagedType.Bool)]
        public bool bInheritHandle;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct COORD
    {
        public short X;
        public short Y;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct STARTUPINFO
    {
        public int cb;
        public IntPtr lpReserved;
        public IntPtr lpDesktop;
        public IntPtr lpTitle;
        public int dwX;
        public int dwY;
        public int dwXSize;
        public int dwYSize;
        public int dwXCountChars;
        public int dwYCountChars;
        public int dwFillAttribute;
        public int dwFlags;
        public short wShowWindow;
        public short cbReserved2;
        public IntPtr lpReserved2;
        public IntPtr hStdInput;
        public IntPtr hStdOutput;
        public IntPtr hStdError;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct STARTUPINFOEX
    {
        public STARTUPINFO StartupInfo;
        public IntPtr lpAttributeList;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct PROCESS_INFORMATION
    {
        public IntPtr hProcess;
        public IntPtr hThread;
        public int dwProcessId;
        public int dwThreadId;
    }

    /// <summary>PROCESSENTRY32W, the record CreateToolhelp32Snapshot hands out per process.</summary>
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct PROCESSENTRY32
    {
        public uint dwSize;
        public uint cntUsage;
        public uint th32ProcessID;
        public IntPtr th32DefaultHeapID;
        public uint th32ModuleID;
        public uint cntThreads;
        public uint th32ParentProcessID;
        public int pcPriClassBase;
        public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
        public string szExeFile;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct FILETIME
    {
        public uint dwLowDateTime;
        public uint dwHighDateTime;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr CreateToolhelp32Snapshot(uint flags, uint processId);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inheritHandle, uint processId);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetProcessTimes(IntPtr process, out FILETIME creationTime, out FILETIME exitTime,
        out FILETIME kernelTime, out FILETIME userTime);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool Process32First(IntPtr snapshot, ref PROCESSENTRY32 entry);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool Process32Next(IntPtr snapshot, ref PROCESSENTRY32 entry);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CreatePipe(out IntPtr readPipe, out IntPtr writePipe, ref SECURITY_ATTRIBUTES securityAttributes, int size);

    [DllImport("kernel32.dll", EntryPoint = "CreatePseudoConsole", SetLastError = true)]
    private static extern int SystemCreatePseudoConsole(COORD size, IntPtr input, IntPtr output, uint flags,
        out IntPtr pseudoConsole);

    [DllImport("kernel32.dll", EntryPoint = "ResizePseudoConsole", SetLastError = true)]
    private static extern int SystemResizePseudoConsole(IntPtr pseudoConsole, COORD size);

    [DllImport("kernel32.dll", EntryPoint = "ClosePseudoConsole", SetLastError = true)]
    private static extern void SystemClosePseudoConsole(IntPtr pseudoConsole);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool InitializeProcThreadAttributeList(IntPtr attributeList, int attributeCount, int flags, ref nuint size);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UpdateProcThreadAttribute(IntPtr attributeList, uint flags, IntPtr attribute, IntPtr value, nuint size, IntPtr previousValue, IntPtr returnSize);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern void DeleteProcThreadAttributeList(IntPtr attributeList);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CreateProcess(string? applicationName, string commandLine, IntPtr processAttributes, IntPtr threadAttributes,
        [MarshalAs(UnmanagedType.Bool)] bool inheritHandles, uint creationFlags, IntPtr environment, string? currentDirectory,
        ref STARTUPINFOEX startupInfo, out PROCESS_INFORMATION processInformation);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern unsafe bool ReadFile(IntPtr file, byte* buffer, int numberOfBytesToRead, out int numberOfBytesRead, IntPtr overlapped);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern unsafe bool WriteFile(IntPtr file, byte* buffer, int numberOfBytesToWrite, out int numberOfBytesWritten, IntPtr overlapped);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool TerminateProcess(IntPtr process, uint exitCode);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern uint WaitForMultipleObjects(uint count, IntPtr[] handles,
        [MarshalAs(UnmanagedType.Bool)] bool waitAll, uint milliseconds);

    private const uint ThreadTerminate = 0x0001;

    [DllImport("kernel32.dll")]
    private static extern uint GetCurrentThreadId();

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenThread(uint access, [MarshalAs(UnmanagedType.Bool)] bool inheritHandle,
        uint threadId);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CancelSynchronousIo(IntPtr thread);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetExitCodeProcess(IntPtr process, out uint exitCode);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool QueryFullProcessImageName(IntPtr process, uint flags, StringBuilder name, ref uint size);
}
