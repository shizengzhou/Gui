using System;

namespace Gui.Term;

/// <summary>Opens URL and file targets through ShellExecute.</summary>
internal sealed class WindowsFileLauncher : IFileLauncher
{
    public void Open(string target, string scope, Action? onError = null) =>
        ShellLaunch.Open(target, scope, onError);
}
