using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

namespace Gui.Term;

/// <summary>Windows shell discovery and executable-path resolution.</summary>
internal sealed class WindowsShellCatalog : IShellCatalog
{
    /// <summary>
    /// The executable a pane will run, resolved without starting it: the configured command
    /// when there is one, the default shell otherwise. A command word such as "pwsh" is looked
    /// up through PATH, because the pane's icon needs a file to read, not a command to run.
    /// </summary>
    public string PreferredShellPath(string command)
    {
        string path = string.IsNullOrEmpty(command)
            ? DefaultShellPath()
            : GuiCoreTerminalSession.ExecutableToken(PreferGitBash(command));
        return FollowAlias(ResolveExecutable(path));
    }

    /// <summary>
    /// Windows resolves a bare "bash" to the WSL launcher in System32 before it looks at
    /// PATH, so a profile that names bash would quietly start WSL. When Git for Windows is
    /// installed, the command is pointed at its bash.exe; everything after the shell word
    /// (flags, scripts) is kept as the user wrote it.
    /// </summary>
    public string PreferGitBash(string command)
    {
        string trimmed = command.Trim();
        string token = GuiCoreTerminalSession.FirstToken(trimmed);
        if (token.Length == 0) return command;
        if (token.IndexOf('\\') >= 0 || token.IndexOf('/') >= 0) return command;
        if (!Path.GetFileNameWithoutExtension(token).Equals("bash", StringComparison.OrdinalIgnoreCase))
            return command;
        // Only a leading, unquoted token is replaced; anything else is left alone.
        if (!trimmed.StartsWith(token, StringComparison.OrdinalIgnoreCase)) return command;
        if (ShellProfiles.GitBashExecutable() is not { } bash) return command;

        string rest = trimmed.Length > token.Length ? trimmed[token.Length..] : string.Empty;
        return "\"" + bash + "\"" + rest;
    }

    public string DefaultShellPath()
    {
        var buffer = new StringBuilder(1024);
        foreach (string name in new[] { "pwsh.exe", "powershell.exe" })
        {
            buffer.Clear();
            uint length = SearchPath(null, name, null, (uint)buffer.Capacity, buffer, out _);
            if (length > 0 && length < buffer.Capacity)
                return buffer.ToString(0, (int)length);
        }

        string? comspec = Environment.GetEnvironmentVariable("COMSPEC");
        if (!string.IsNullOrEmpty(comspec)) return comspec;
        return "cmd.exe";
    }

    private static string ResolveExecutable(string path)
    {
        if (path.Length == 0 || Path.IsPathRooted(path)) return path;

        // .exe is appended only when the name has no extension of its own, so "cmd" and
        // "cmd.exe" both land on the real file.
        var buffer = new StringBuilder(1024);
        uint length = SearchPath(null, path, ".exe", (uint)buffer.Capacity, buffer, out _);
        return length > 0 && length < buffer.Capacity ? buffer.ToString(0, (int)length) : path;
    }

    /// <summary>
    /// An app-execution alias ("%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe") is a
    /// zero-length stub that has no icon of its own: extracting from it yields the generic
    /// application icon. The alias names the real executable in its reparse data, so the icon
    /// comes from there; a restored tab would otherwise show the generic glyph until its shell
    /// started and reported the real path.
    /// </summary>
    private static string FollowAlias(string path)
    {
        if (path.Length == 0 || !File.Exists(path)) return path;
        try
        {
            if (new FileInfo(path).Length != 0) return path;
        }
        catch (Exception)
        {
            return path;
        }

        string? target = AliasTarget(path);
        return target is not null && File.Exists(target) ? target : path;
    }

    private const uint FSCTL_GET_REPARSE_POINT = 0x000900A8;
    private const uint IO_REPARSE_TAG_APPEXECLINK = 0x8000001B;
    private const uint FILE_FLAG_OPEN_REPARSE_POINT = 0x00200000;
    private const uint FILE_FLAG_BACKUP_SEMANTICS = 0x02000000;

    private static string? AliasTarget(string path)
    {
        IntPtr handle = CreateFileW(path, 0, 7, IntPtr.Zero, 3,
            FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, IntPtr.Zero);
        if (handle == new IntPtr(-1)) return null;

        try
        {
            var data = new byte[16 * 1024];
            if (!DeviceIoControl(handle, FSCTL_GET_REPARSE_POINT, IntPtr.Zero, 0, data, data.Length,
                    out int written, IntPtr.Zero))
                return null;

            if (written < 20 || BitConverter.ToUInt32(data, 0) != IO_REPARSE_TAG_APPEXECLINK) return null;

            // Header (4 tag + 2 length + 2 reserved), a 4-byte version, then NUL-terminated
            // UTF-16 strings; the executable's full path is the first rooted one.
            var text = new StringBuilder();
            for (int i = 16; i + 1 < written; i += 2)
            {
                char c = (char)(data[i] | (data[i + 1] << 8));
                if (c != '\0')
                {
                    text.Append(c);
                    continue;
                }

                string candidate = text.ToString();
                text.Clear();
                if (candidate.Length > 0 && Path.IsPathRooted(candidate)) return candidate;
            }

            return null;
        }
        finally
        {
            Win32.CloseHandle(handle);
        }
    }

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern uint SearchPath(string? path, string fileName, string? extension,
        uint bufferLength, StringBuilder buffer, out IntPtr filePart);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern IntPtr CreateFileW(string name, uint access, uint share, IntPtr attributes,
        uint disposition, uint flags, IntPtr template);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DeviceIoControl(IntPtr device, uint code, IntPtr input, uint inputSize,
        byte[] output, int outputSize, out int returned, IntPtr overlapped);
}
