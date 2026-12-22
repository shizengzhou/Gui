using System;
using System.Diagnostics;
using System.Threading.Tasks;

namespace Gui.Term;

/// <summary>
/// Starts external programs without blocking the UI thread. ShellExecute on a cold start can
/// hold the dispatcher for over a second; when a command was picked with Enter from the
/// palette, that stall lets the key auto-repeat into the shell once the palette is hidden.
/// </summary>
internal static class ShellLaunch
{
    /// <summary>
    /// Starts <paramref name="info"/> on a worker thread. Failures are logged under
    /// <paramref name="scope"/>; <paramref name="onError"/> runs on that worker thread too.
    /// </summary>
    public static void Start(ProcessStartInfo info, string scope, Action? onError = null)
    {
        _ = Task.Run(() =>
        {
            try
            {
                Process.Start(info);
            }
            catch (Exception error)
            {
                Diag.LogException(scope, error);
                onError?.Invoke();
            }
        });
    }

    /// <summary>Lets the OS open a file, folder or URL through its association.</summary>
    public static void Open(string target, string scope, Action? onError = null) =>
        Start(new ProcessStartInfo(target) { UseShellExecute = true }, scope, onError);

    /// <summary>Starts a program with the given command line through ShellExecute.</summary>
    public static void Start(string fileName, string arguments, string scope, Action? onError = null) =>
        Start(new ProcessStartInfo(fileName, arguments) { UseShellExecute = true }, scope, onError);
}
