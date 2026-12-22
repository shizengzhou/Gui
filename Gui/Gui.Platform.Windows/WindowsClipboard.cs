namespace Gui.Term;

/// <summary>Terminal clipboard backed by the Win32 clipboard implementation.</summary>
internal sealed class WindowsClipboard : ITerminalClipboard
{
    public bool TryReadText(out string text) => ClipboardAccess.TryReadText(out text);
    public bool TryWriteText(string text) => ClipboardAccess.TryWriteText(text);
    public bool TryClear() => ClipboardAccess.TryClear();
}
