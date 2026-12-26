using System.Runtime.InteropServices;

namespace Gui.Term;

/// <summary>Process-wide Windows shell identity helpers.</summary>
internal static class WindowsAppIdentity
{
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern int SetCurrentProcessExplicitAppUserModelID(string appUserModelId);

    public static void SetAppUserModelId(string appUserModelId) =>
        SetCurrentProcessExplicitAppUserModelID(appUserModelId);
}
