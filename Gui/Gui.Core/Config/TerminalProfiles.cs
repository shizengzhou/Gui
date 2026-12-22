using System;
using System.Collections.Generic;
using System.IO;
using System.Text;

namespace Gui.Term;

/// <summary>
/// One named way to start a shell: what the settings page edits and the new-tab menus launch.
/// <see cref="Id"/> is the profile's file name under the profiles directory; a built-in or a
/// legacy inline entry has none until it is saved.
/// </summary>
public sealed record TerminalProfile(string Name, string Command, string WorkingDirectory, bool Administrator)
{
    public string Id { get; init; } = string.Empty;
}

/// <summary>
/// The "profile" entries. The config carries only ids:
///
///     profile = 6f1c2d9a-4b7e-4f0d-8a3c-5e1b2d4f6a8c
///
/// and each id names a key = value file in the "profiles" folder beside the config:
///
///     name = Command Prompt
///     command = cmd.exe
///     working-directory = %USERPROFILE%
///     administrator = false
///
/// "profile = none" is how an emptied list is stored, so the built-ins do not come back.
/// </summary>
internal static class TerminalProfiles
{
    public const string Key = "profile";

    /// <summary>The value that stands for "the user removed every profile".</summary>
    public const string NoneMarker = "none";

    /// <summary>
    /// The built-ins. Their ids are fixed so "new-tab-profile" can name one before the list
    /// has ever been saved to the profiles folder.
    /// </summary>
    public const string WindowsPowerShellId = "627fff6d-cf1b-4145-a5c3-031b22dd34cf";

    public static IReadOnlyList<TerminalProfile> Defaults { get; } = new[]
    {
        new TerminalProfile("Command Prompt", "cmd.exe", string.Empty, false)
            { Id = "32c080c0-4e4a-445b-8505-18fc3a6231d1" },
        new TerminalProfile("Windows PowerShell", "powershell.exe", string.Empty, false)
            { Id = WindowsPowerShellId },
        new TerminalProfile("PowerShell", "pwsh.exe", string.Empty, false)
            { Id = "3598fa6a-6ebd-4f3e-9eb8-81fa31e03aac" },
        new TerminalProfile("WSL", "wsl.exe", string.Empty, false)
            { Id = "da300899-5b3e-4808-993c-7488ff79aab0" },
        new TerminalProfile("Command Prompt (Administrator)", "cmd.exe", string.Empty, true)
            { Id = "212f171c-5bd1-45a7-9ece-fb34f66a8707" },
        new TerminalProfile("Windows PowerShell (Administrator)", "powershell.exe", string.Empty, true)
            { Id = "e0f11131-6913-4417-8055-cf31817fe615" },
        new TerminalProfile("PowerShell (Administrator)", "pwsh.exe", string.Empty, true)
            { Id = "51eca836-03b5-48bc-8f4f-fdf7600a857d" },
    };

    /// <summary>The "profiles" folder beside a config file.</summary>
    public static string DirectoryFor(string configFile)
    {
        try
        {
            string directory = configFile.Length > 0
                ? Path.GetDirectoryName(Path.GetFullPath(configFile)) ?? string.Empty
                : Path.GetDirectoryName(Config.ConfigFile()) ?? string.Empty;
            return directory.Length == 0 ? string.Empty : Path.Combine(directory, "profiles");
        }
        catch
        {
            return string.Empty;
        }
    }

    /// <summary>The configured profiles, or the built-in pair when the key is absent.</summary>
    public static List<TerminalProfile> Load(IReadOnlyDictionary<string, List<string>> values, string directory)
    {
        if (!values.TryGetValue(Key, out List<string>? lines) || lines.Count == 0)
            return new List<TerminalProfile>(Defaults);

        var profiles = new List<TerminalProfile>(lines.Count);
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        bool cleared = false;

        foreach (string raw in lines)
        {
            string line = raw.Trim();
            if (line.Equals(NoneMarker, StringComparison.OrdinalIgnoreCase))
            {
                cleared = true;
                continue;
            }

            if (!IsId(line))
            {
                Diag.Warn("profile", "not a profile id: " + line);
                continue;
            }

            if (!seen.Add(line)) continue;
            if (TryReadProfile(Path.Combine(directory, line), out TerminalProfile? stored))
                profiles.Add(stored! with { Id = line });
            else
                Diag.Warn("profile", "profile file missing or unreadable: " + line);
        }

        // A key that only holds malformed ids is treated like an unset one, so a hand-edited
        // typo still leaves a usable shell.
        if (profiles.Count > 0) return profiles;
        return cleared ? new List<TerminalProfile>() : new List<TerminalProfile>(Defaults);
    }

    /// <summary>
    /// Writes one file per profile under <paramref name="directory"/>, drops files the list no
    /// longer references, and returns the profiles with their ids filled in. The config lines
    /// are the caller's job: see <see cref="Lines"/>.
    /// </summary>
    public static List<TerminalProfile> Save(IReadOnlyList<TerminalProfile> profiles, string directory)
    {
        var saved = new List<TerminalProfile>(profiles.Count);
        if (directory.Length == 0) return saved;

        try
        {
            Directory.CreateDirectory(directory);
        }
        catch (Exception error)
        {
            Diag.Warn("profile", "cannot create the profiles directory: " + error.Message);
            return saved;
        }

        var ids = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (TerminalProfile profile in profiles)
        {
            string id = IsId(profile.Id) && ids.Add(profile.Id) ? profile.Id : NewId(ids);
            try
            {
                WriteProfile(Path.Combine(directory, id), profile);
                saved.Add(profile with { Id = id });
            }
            catch (Exception error)
            {
                Diag.Warn("profile", "cannot write profile " + id + ": " + error.Message);
            }
        }

        // Only files this list manages are removed: a name that is not a profile id (a note,
        // a user's own file) is left alone.
        try
        {
            foreach (string file in Directory.EnumerateFiles(directory))
            {
                string name = Path.GetFileName(file);
                if (IsId(name) && !ids.Contains(name)) File.Delete(file);
            }
        }
        catch (Exception error)
        {
            Diag.Warn("profile", "cannot prune the profiles directory: " + error.Message);
        }

        return saved;
    }

    /// <summary>The config lines for a saved list: one id per profile, or the cleared marker.</summary>
    public static List<string> Lines(IReadOnlyList<TerminalProfile> profiles)
    {
        if (profiles.Count == 0) return new List<string> { NoneMarker };
        var lines = new List<string>(profiles.Count);
        foreach (TerminalProfile profile in profiles) lines.Add(profile.Id);
        return lines;
    }

    private static bool IsId(string value) => Guid.TryParseExact(value, "D", out _);

    private static string NewId(HashSet<string> used)
    {
        string id;
        do id = Guid.NewGuid().ToString("D");
        while (!used.Add(id));
        return id;
    }

    private static bool TryReadProfile(string path, out TerminalProfile? profile)
    {
        profile = null;
        string text;
        try
        {
            text = File.ReadAllText(path, Encoding.UTF8);
        }
        catch
        {
            return false;
        }

        string name = string.Empty;
        string command = string.Empty;
        string directory = string.Empty;
        bool administrator = false;

        foreach (string raw in text.Split('\n'))
        {
            string line = raw.Trim().Trim('\uFEFF');
            if (line.Length == 0 || line[0] == '#') continue;
            int separator = line.IndexOf('=');
            if (separator < 0) continue;
            string key = line[..separator].Trim().ToLowerInvariant();
            string value = line[(separator + 1)..].Trim();
            switch (key)
            {
                case "name":
                    name = value;
                    break;
                case "command":
                    command = value;
                    break;
                case "working-directory":
                case "cwd":
                    directory = value;
                    break;
                case "administrator":
                    administrator = IsTrue(value);
                    break;
            }
        }

        if (name.Length == 0 || command.Length == 0) return false;
        profile = new TerminalProfile(name, command, directory, administrator);
        return true;
    }

    private static void WriteProfile(string path, TerminalProfile profile)
    {
        var text = new StringBuilder();
        text.Append("name = ").Append(OneLine(profile.Name)).Append('\n');
        text.Append("command = ").Append(OneLine(profile.Command)).Append('\n');
        text.Append("working-directory = ").Append(OneLine(profile.WorkingDirectory)).Append('\n');
        text.Append("administrator = ").Append(profile.Administrator ? "true" : "false").Append('\n');
        File.WriteAllText(path, text.ToString(), new UTF8Encoding(false));
    }

    /// <summary>A value has to stay on its one line; a line break becomes a space.</summary>
    private static string OneLine(string value) => value.Replace('\r', ' ').Replace('\n', ' ').Trim();

    private static bool IsTrue(string value) =>
        value == "1" ||
        value.Equals("true", StringComparison.OrdinalIgnoreCase) ||
        value.Equals("yes", StringComparison.OrdinalIgnoreCase);
}
