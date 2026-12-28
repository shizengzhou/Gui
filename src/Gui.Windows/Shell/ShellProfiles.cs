using System;
using System.IO;
using Microsoft.Win32;

namespace Gui.Term;

/// <summary>
/// Locates Git for Windows' own bash.exe. Windows resolves a bare "bash" to the WSL
/// launcher in System32 before it looks at PATH, so a profile that names bash would quietly
/// start WSL; shell resolution asks here first and points the command at the real file.
/// </summary>
internal static class ShellProfiles
{
    private const string GitKey = @"SOFTWARE\GitForWindows";

    /// <summary>
    /// Git for Windows' bash.exe, or null when it is not installed. The install path comes
    /// from the registry (the key Git's installer writes for Windows Terminal's fragment),
    /// falling back to the default Program Files location.
    /// </summary>
    internal static string? GitBashExecutable()
    {
        string? install = ReadString(Registry.LocalMachine, GitKey, "InstallPath")
            ?? ReadString(Registry.CurrentUser, GitKey, "InstallPath");
        if (string.IsNullOrEmpty(install))
        {
            install = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "Git");
        }

        string bash = Path.Combine(install, "bin", "bash.exe");
        return File.Exists(bash) ? bash : null;
    }

    private static string? ReadString(RegistryKey hive, string path, string value)
    {
        try
        {
            using RegistryKey? key = hive.OpenSubKey(path);
            return key?.GetValue(value) as string;
        }
        catch
        {
            return null;
        }
    }
}
