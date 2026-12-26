using System;
using System.Collections.Generic;
using System.Linq;
using Microsoft.Win32;

namespace Gui.Term;

/// <summary>Windows' installed font registry, the fallback when DirectWrite cannot enumerate.</summary>
internal static class WindowsFontCatalog
{
    /// <summary>
    /// The families Windows has installed, from the machine and the per-user font keys. Only
    /// scalable faces are kept: the bitmap "Modern"/"Roman"/"Script" entries are not fonts a
    /// terminal can draw with.
    /// </summary>
    public static List<FontFamilyInfo> FromRegistry()
    {
        var families = new Dictionary<string, FontFamilyInfo>(StringComparer.OrdinalIgnoreCase);
        foreach (string key in new[]
                 {
                     @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts",
                 })
        {
            ReadKey(Registry.LocalMachine, key, families);
            ReadKey(Registry.CurrentUser, key, families);
        }

        return families.Values
            .Where(family => family.Faces.Count > 0)
            .OrderBy(family => family.Name, StringComparer.OrdinalIgnoreCase)
            .ToList();
    }

    private static void ReadKey(RegistryKey root, string path, Dictionary<string, FontFamilyInfo> into)
    {
        try
        {
            using RegistryKey? key = root.OpenSubKey(path);
            if (key is null) return;

            foreach (string valueName in key.GetValueNames())
            {
                string file = key.GetValue(valueName) as string ?? string.Empty;
                string extension = System.IO.Path.GetExtension(file).ToLowerInvariant();
                // "Modern (All res)" and friends resolve to .fon/.fnt system bitmaps.
                if (extension is ".fon" or ".fnt" or "") continue;

                foreach ((string familyName, string style) in FontCatalog.SplitInstalledNames(valueName))
                {
                    if (!into.TryGetValue(familyName, out FontFamilyInfo? family))
                    {
                        family = new FontFamilyInfo { Name = familyName };
                        into[familyName] = family;
                    }

                    // "Arial Bold" and "Arial Bold (TrueType)" can both be listed; the face only
                    // has to exist once.
                    if (family.Faces.Any(f => string.Equals(f.Style, style, StringComparison.OrdinalIgnoreCase)))
                        continue;

                    family.Faces.Add(new FontFace(style, FontCatalog.WeightOf(style),
                        FontCatalog.IsItalic(style), ResolveFile(file)));
                }
            }
        }
        catch (Exception error)
        {
            // An unreadable key is not worth failing a listing over.
            Diag.Warn("fonts.registry", $"{error.GetType().Name}: {error.Message} (path={path})");
        }
    }

    /// <summary>
    /// The registry names a file without a directory for machine-wide fonts ("consola.ttf") and
    /// with one for fonts installed per user; both are turned into a path the preview can show.
    /// </summary>
    private static string ResolveFile(string file)
    {
        if (file.Length == 0) return string.Empty;
        if (System.IO.Path.IsPathRooted(file)) return file;

        string windir = Environment.GetEnvironmentVariable("WINDIR") ?? @"C:\Windows";
        return System.IO.Path.Combine(windir, "Fonts", file);
    }
}
