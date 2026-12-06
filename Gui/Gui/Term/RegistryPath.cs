using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Text;
using Microsoft.Win32;

namespace Gui.Term;

/// <summary>
/// Refreshes PATH from the registry the way Windows Terminal's til::env::regenerate()
/// does. A process only inherits the environment its launcher had, so a tool installed
/// after Gui started would otherwise be missing from every shell until a restart.
/// The read order matches Windows Terminal: machine, user, volatile, session-volatile.
/// </summary>
internal static class RegistryPath
{
    private const string MachineKey = @"SYSTEM\CurrentControlSet\Control\Session Manager\Environment";
    private const string UserKey = "Environment";
    private const string VolatileKey = "Volatile Environment";

    /// <summary>
    /// PATH values read from the registry in Windows Terminal's order, each already
    /// expanded against the variables known at that point.
    /// </summary>
    internal static IReadOnlyList<string> Read()
    {
        // Variables used for expansion are seeded from the process, minus the path
        // variables: those are rebuilt from the registry rather than inherited.
        var variables = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (DictionaryEntry entry in System.Environment.GetEnvironmentVariables())
        {
            if (entry.Key is string name && !IsPath(name))
                variables[name] = entry.Value as string ?? string.Empty;
        }

        var paths = new List<string>();
        foreach ((RegistryKey root, string subkey) in Sources())
            AddFromKey(root, subkey, variables, paths);
        return paths;
    }

    /// <summary>
    /// Combines the inherited value with freshly read registry entries. Entries keep their
    /// first position, so a tool installed later is appended without reordering what the
    /// user already had. Duplicate entries (case-insensitive) collapse.
    /// </summary>
    internal static string Merge(string? inherited, IReadOnlyList<string> registryPaths)
    {
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var entries = new List<string>();
        AddEntries(inherited, seen, entries);
        foreach (string path in registryPaths)
            AddEntries(path, seen, entries);
        return string.Join(";", entries);
    }

    /// <summary>
    /// Expands %NAME% against the variables collected so far. An unknown name is left
    /// untouched, the same way Windows Terminal's expand_environment_strings does.
    /// </summary>
    internal static string Expand(string value, IDictionary<string, string> variables)
    {
        var result = new StringBuilder(value.Length);
        int index = 0;
        while (index < value.Length)
        {
            if (value[index] == '%')
            {
                int end = value.IndexOf('%', index + 1);
                if (end > index + 1 &&
                    variables.TryGetValue(value.Substring(index + 1, end - index - 1), out string? replacement))
                {
                    result.Append(replacement);
                    index = end + 1;
                    continue;
                }
            }
            result.Append(value[index++]);
        }
        return result.ToString();
    }

    /// <summary>Reads PATH from the registry and merges it into the inherited value.</summary>
    internal static string Rebuild(string? inherited)
    {
        string path = Merge(inherited, Read());
        Diag.Debug("pty.path", "refreshed PATH from registry");
        return path;
    }

    private static IEnumerable<(RegistryKey Root, string Subkey)> Sources()
    {
        yield return (Registry.LocalMachine, MachineKey);
        yield return (Registry.CurrentUser, UserKey);
        yield return (Registry.CurrentUser, VolatileKey);
        yield return (Registry.CurrentUser, VolatileKey + @"\" + Process.GetCurrentProcess().SessionId);
    }

    private static void AddFromKey(RegistryKey root, string subkey,
        IDictionary<string, string> variables, ICollection<string> paths)
    {
        using RegistryKey? key = root.OpenSubKey(subkey);
        if (key is null) return;

        // Plain variables first so a PATH entry can expand %NAME% from the same key.
        foreach (string name in key.GetValueNames())
        {
            if (key.GetValue(name) is string text && !IsPath(name))
                variables[name] = Expand(text, variables);
        }
        foreach (string name in key.GetValueNames())
        {
            if (key.GetValue(name) is not string text || !IsPath(name)) continue;

            // Windows Terminal treats Path even when stored as REG_SZ as expandable.
            string expanded = Expand(text, variables);
            variables.TryGetValue(name, out string? earlier);
            variables[name] = string.IsNullOrEmpty(earlier) ? expanded : earlier.TrimEnd(';') + ";" + expanded;
            paths.Add(expanded);
        }
    }

    private static void AddEntries(string? path, HashSet<string> seen, List<string> entries)
    {
        if (string.IsNullOrEmpty(path)) return;
        foreach (string raw in path.Split(';'))
        {
            string entry = raw.Trim();
            if (entry.Length > 0 && seen.Add(entry)) entries.Add(entry);
        }
    }

    private static bool IsPath(string name) =>
        name.Equals("Path", StringComparison.OrdinalIgnoreCase) ||
        name.Equals("LibPath", StringComparison.OrdinalIgnoreCase) ||
        name.Equals("Os2LibPath", StringComparison.OrdinalIgnoreCase);
}
