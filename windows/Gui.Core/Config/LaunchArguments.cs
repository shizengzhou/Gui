using System;
using System.Collections.Generic;

namespace Gui.Term;

/// <summary>
/// Launch arguments understood by the app. "gui +new-tab" passes the command and working
/// directory when it had to start the app itself; "gui --key=value" passes config overrides.
/// Every other argument (the UI toolkit passes its own) is ignored.
/// </summary>
public sealed class LaunchArguments
{
    public string? Command { get; init; }
    public string? Directory { get; init; }
    public IReadOnlyList<string> Overrides { get; init; } = Array.Empty<string>();
    public IReadOnlyList<string> ConfigFiles { get; init; } = Array.Empty<string>();
    public bool DefaultFiles { get; init; } = true;
    public bool NoSessionSave { get; init; }

    public static LaunchArguments Parse(string[] args)
    {
        string? command = null;
        string? directory = null;
        var overrides = new List<string>();
        var configFiles = new List<string>();
        bool defaultFiles = true;
        bool noSessionSave = false;

        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i];
            if (arg is "-e" or "--command")
            {
                if (i + 1 < args.Length) command = args[++i];
            }
            else if (arg.StartsWith("--command=", StringComparison.Ordinal))
            {
                command = arg["--command=".Length..];
            }
            else if (arg.StartsWith("--working-directory=", StringComparison.Ordinal))
            {
                directory = arg["--working-directory=".Length..];
            }
            else if (arg == "--no-session-save")
            {
                // Internal switch the CLI adds when it starts a second instance: that window
                // set is scratch and must not replace the running instance's saved session.
                noSessionSave = true;
            }
            else if (arg.StartsWith("--config-file=", StringComparison.Ordinal))
            {
                // Ghostty's pair for choosing the config itself: a file to read instead of (or
                // after) %APPDATA%\gui\config, and whether that default file is read at all.
                configFiles.Add(arg["--config-file=".Length..]);
            }
            else if (arg.StartsWith("--config-default-files=", StringComparison.Ordinal) &&
                bool.TryParse(arg["--config-default-files=".Length..], out bool flag))
            {
                defaultFiles = flag;
            }
            else if (arg.StartsWith("--", StringComparison.Ordinal) && arg.IndexOf('=') > 2)
            {
                string key = arg[2..arg.IndexOf('=')];
                if (ConfigSchema.IsKnown(key)) overrides.Add(arg[2..]);
            }
        }

        return new LaunchArguments
        {
            Command = command,
            Directory = directory,
            Overrides = overrides,
            ConfigFiles = configFiles,
            DefaultFiles = defaultFiles,
            NoSessionSave = noSessionSave,
        };
    }
}
