using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Threading.Tasks;

namespace Gui.Term;

/// <summary>A child process hosted in a platform pseudoterminal.</summary>
public interface IPtyProcess : IDisposable
{
    event Action<byte[], int>? OutputReceived;
    event Action? Exited;
    event Action? ProcessExited;

    int ProcessId { get; }
    int ExitCode { get; }
    TimeSpan Runtime { get; }
    bool HasChildProcesses { get; }

    void BeginRead();
    void Write(ReadOnlySpan<byte> data);
    void Resize(short cols, short rows);
    string ExecutablePath();

    /// <summary>The shell's current directory, when the platform can read it from the child.</summary>
    bool TryGetCurrentDirectory(out string directory);
}

/// <summary>Starts a child process in the platform's pseudoterminal.</summary>
public interface IPtyFactory
{
    IPtyProcess Start(string commandLine, short cols, short rows, string? workingDirectory,
        IReadOnlyList<(string Name, string Value)>? environment, string term, bool inheritCursor);
}

/// <summary>Synchronous text clipboard for OSC 52 and the kitty clipboard protocol.</summary>
public interface ITerminalClipboard
{
    bool TryReadText(out string text);
    bool TryWriteText(string text);
    bool TryClear();
}

/// <summary>Decodes a PNG payload into straight RGBA pixels for the Kitty graphics protocol.</summary>
public interface IPngDecoder
{
    bool TryDecode(byte[] png, out byte[] rgba, out int width, out int height);
}

/// <summary>Opens a URL or file with the OS association, or starts a process.</summary>
public interface IFileLauncher
{
    void Open(string target, string scope, Action? onError = null);
    void Start(ProcessStartInfo info, string scope, Action? onError = null);
    void Start(string fileName, string arguments, string scope, Action? onError = null);
}

/// <summary>Straight-alpha BGRA pixels of an extracted shell icon.</summary>
public sealed class IconPixels
{
    public required byte[] Pixels;
    public required int Width;
    public required int Height;
}

/// <summary>Extracts the icon the OS supplies for an executable.</summary>
public interface IShellIconProvider
{
    Task<IconPixels?> GetAsync(string executable);
}

/// <summary>Registers system-wide hotkey chords.</summary>
public interface IGlobalHotkeyRegistry
{
    IDisposable? Register(string chord, Action callback, out string failure);
}

/// <summary>Crash dump setup for the current platform.</summary>
public interface ICrashDumpService
{
    bool Enable();
    string DumpFolder { get; }
}

/// <summary>The OS app light/dark appearance probe.</summary>
public interface ISystemAppearance
{
    bool UsesLightTheme { get; }

    /// <summary>Raised when the OS appearance changes; may arrive on a worker thread.</summary>
    event Action? Changed;

    /// <summary>Starts reporting live OS appearance changes through <see cref="Changed"/>.</summary>
    void StartListening();
}

/// <summary>Platform shell discovery and command-path resolution.</summary>
public interface IShellCatalog
{
    string DefaultShellPath();
    string PreferredShellPath(string command);
    string PreferGitBash(string command);
}

/// <summary>
/// The platform services a <see cref="GuiCoreTerminalSession"/> needs. A UI composes one of these
/// for its OS and passes it to every session; Gui.Core itself has no OS implementation.
/// </summary>
public interface ITerminalPlatform
{
    IPtyFactory PtyFactory { get; }
    ITerminalClipboard Clipboard { get; }
    IPngDecoder PngDecoder { get; }
    IShellCatalog Shells { get; }
    IFileLauncher Launcher { get; }
    IShellIconProvider Icons { get; }
    IGlobalHotkeyRegistry GlobalHotkeys { get; }
    ICrashDumpService CrashDumps { get; }
    ISystemAppearance SystemAppearance { get; }
}
