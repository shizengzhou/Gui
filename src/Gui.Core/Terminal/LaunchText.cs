using System;
using System.IO;
using System.Text;

namespace Gui.Term;

/// <summary>Small pure helpers shared by new-tab and launch-command UI paths.</summary>
internal static class LaunchText
{
    /// <summary>
    /// Expands a profile's "~" and "%VAR%" working directory. Blank returns null.
    /// </summary>
    public static string? ExpandDirectory(string value)
    {
        string directory = value.Trim();
        if (directory.Length == 0) return null;

        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        if (directory == "~") directory = home;
        else if (directory.StartsWith("~/", StringComparison.Ordinal) ||
                 directory.StartsWith("~\\", StringComparison.Ordinal))
            directory = Path.Combine(home, directory[2..]);
        return Environment.ExpandEnvironmentVariables(directory);
    }

    /// <summary>
    /// Quotes one argument the way CommandLineToArgvW reads it back, so a path with spaces
    /// and a command that already carries quotes both reach the new process intact.
    /// </summary>
    public static string QuoteArgument(string value)
    {
        if (value.Length > 0 && value.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return value;

        var builder = new StringBuilder(value.Length + 8);
        builder.Append('"');
        int backslashes = 0;
        foreach (char c in value)
        {
            if (c == '\\')
            {
                backslashes++;
                continue;
            }
            if (c == '"')
            {
                builder.Append('\\', backslashes * 2 + 1);
                builder.Append('"');
                backslashes = 0;
                continue;
            }
            builder.Append('\\', backslashes);
            backslashes = 0;
            builder.Append(c);
        }
        builder.Append('\\', backslashes * 2);
        builder.Append('"');
        return builder.ToString();
    }

    /// <summary>
    /// Display name for a shell command or executable path. An auto-detected shell arrives
    /// as a full path that may contain spaces, so only tokenize when the whole string is
    /// not an existing executable.
    /// </summary>
    public static string ShellDisplayName(string command, string defaultShellPath)
    {
        string executable;
        if (string.IsNullOrEmpty(command))
        {
            executable = defaultShellPath;
        }
        else if (File.Exists(command))
        {
            executable = command;
        }
        else
        {
            executable = GuiCoreTerminalSession.FirstToken(command);
        }

        string stem;
        try
        {
            stem = Path.GetFileNameWithoutExtension(executable);
        }
        catch
        {
            stem = executable;
        }

        return stem.ToLowerInvariant() switch
        {
            "pwsh" => "PowerShell",
            "powershell" => "Windows PowerShell",
            "cmd" => "Command Prompt",
            _ => stem,
        };
    }
}
