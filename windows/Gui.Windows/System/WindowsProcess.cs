using System;
using System.Runtime.InteropServices;

namespace Gui.Term;

/// <summary>Process privilege queries for the current process.</summary>
internal static class WindowsProcess
{
    private const uint TokenQuery = 0x0008;
    private const int TokenElevationInformation = 20;

    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);

    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool GetTokenInformation(IntPtr token, int infoClass, out int info,
        int length, out int lengthNeeded);

    [DllImport("kernel32.dll")]
    private static extern IntPtr GetCurrentProcess();

    /// <summary>
    /// True when this process runs elevated. Windows Terminal badges the tabs of an
    /// elevated window with a shield, and the profile launcher opens such a window for a
    /// profile marked "run as administrator".
    /// </summary>
    public static bool IsElevated()
    {
        if (!OpenProcessToken(GetCurrentProcess(), TokenQuery, out IntPtr token)) return false;
        try
        {
            // TOKEN_ELEVATION is a single DWORD.
            return GetTokenInformation(token, TokenElevationInformation, out int elevated, 4, out _) &&
                elevated != 0;
        }
        finally
        {
            Win32.CloseHandle(token);
        }
    }
}
