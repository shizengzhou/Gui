namespace Gui.Term;

/// <summary>The Windows implementation of the services a terminal session needs.</summary>
public sealed class WindowsTerminalPlatform : ITerminalPlatform
{
    public IPtyFactory PtyFactory { get; } = new WindowsPtyFactory();
    public ITerminalClipboard Clipboard { get; } = new WindowsClipboard();
    public IPngDecoder PngDecoder { get; } = new WindowsPngDecoder();
    public IShellCatalog Shells { get; } = new WindowsShellCatalog();
    public IFileLauncher Launcher { get; } = new WindowsFileLauncher();
    public IShellIconProvider Icons { get; } = new WindowsShellIconProvider();
    public IGlobalHotkeyRegistry GlobalHotkeys { get; } = new WindowsGlobalHotkeys();
    public ICrashDumpService CrashDumps { get; } = new WindowsCrashDumps();
    public ISystemAppearance SystemAppearance { get; } = new WindowsSystemAppearance();
}
