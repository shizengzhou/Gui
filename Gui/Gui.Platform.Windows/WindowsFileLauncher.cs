using System;
using System.Diagnostics;

namespace Gui.Term;

/// <summary>Opens URL and file targets, and starts processes, through ShellExecute.</summary>
internal sealed class WindowsFileLauncher : IFileLauncher
{
    public void Open(string target, string scope, Action? onError = null) =>
        ShellLaunch.Open(target, scope, onError);

    public void Start(ProcessStartInfo info, string scope, Action? onError = null) =>
        ShellLaunch.Start(info, scope, onError);

    public void Start(string fileName, string arguments, string scope, Action? onError = null) =>
        ShellLaunch.Start(fileName, arguments, scope, onError);
}
