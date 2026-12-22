using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace Gui.Term;

/// <summary>Three-channel RGB color, laid out exactly like GhosttyColorRgb.</summary>
[StructLayout(LayoutKind.Sequential)]
public struct Rgb : IEquatable<Rgb>
{
    public byte R;
    public byte G;
    public byte B;

    public Rgb(byte r, byte g, byte b)
    {
        R = r;
        G = g;
        B = b;
    }

    public readonly bool Equals(Rgb other) => R == other.R && G == other.G && B == other.B;
    public override readonly bool Equals(object? obj) => obj is Rgb other && Equals(other);
    public override readonly int GetHashCode() => (R << 16) | (G << 8) | B;
    public static bool operator ==(Rgb a, Rgb b) => a.Equals(b);
    public static bool operator !=(Rgb a, Rgb b) => !a.Equals(b);
}

/// <summary>
/// Resolved terminal palette. <see cref="Custom"/> is false for the built-in design
/// dark/light palettes and true when a bundled Ghostty theme supplied the colors.
/// </summary>
public sealed class TerminalTheme
{
    public bool Custom;

    /// <summary>
    /// The built-in "Gui Light" / "Gui Dark" design palette. <see cref="Custom"/> stays false
    /// because the window chrome still follows the design tokens, but the terminal itself is
    /// given these colors: programs query them with OSC 10/11 (and the palette with OSC 4) to
    /// pick a light or dark UI, and a cleared palette would answer with the library's dark
    /// defaults on a white surface.
    /// </summary>
    public bool Design;

    public Rgb Background = new(7, 9, 14);
    public Rgb Foreground = new(245, 245, 247);
    public bool CursorSet;
    public Rgb Cursor;
    public bool SelectionBackgroundSet;
    public Rgb SelectionBackground;
    public bool SelectionForegroundSet;
    public Rgb SelectionForeground;
    public readonly Rgb[] Palette = new Rgb[256];

    /// <summary>The surface and text colors of "Gui Light" (true) or "Gui Dark" (false).</summary>
    public static TerminalTheme CreateDesign(bool light) => light
        ? new TerminalTheme
        {
            Design = true,
            Background = new Rgb(255, 255, 255),
            Foreground = new Rgb(36, 41, 47),
        }
        : new TerminalTheme
        {
            Design = true,
            Background = new Rgb(7, 9, 14),
            Foreground = new Rgb(245, 245, 247),
        };

    private static readonly Lock DesignPaletteGate = new();
    private static Rgb[]? _designLightPalette;
    private static Rgb[]? _designDarkPalette;

    /// <summary>
    /// The 256-color design palette. 0-15 are the design's ANSI colors; 16-255 come from
    /// libghostty-vt's generator so indexed colors stay consistent with the surface. Generated
    /// on demand because it calls into the library, which only the app (not the logic tests)
    /// has loaded.
    /// </summary>
    public static Rgb[] DesignPalette(bool light)
    {
        lock (DesignPaletteGate)
        {
            if (light)
            {
                if (_designLightPalette is not null) return _designLightPalette;

                var source = new Rgb[256];
                GhosttyNative.PaletteDefault(source);
                var lightBase = new Rgb[16]
                {
                    new(36, 41, 47), new(207, 34, 46), new(17, 99, 41), new(154, 103, 0),
                    new(9, 105, 218), new(130, 80, 223), new(27, 124, 131), new(110, 119, 129),
                    new(87, 96, 106), new(168, 25, 35), new(26, 127, 55), new(191, 135, 0),
                    new(33, 139, 255), new(164, 117, 249), new(49, 146, 170), new(36, 41, 47),
                };
                Array.Copy(lightBase, source, 16);

                var generated = new Rgb[256];
                GhosttyNative.PaletteGenerate(source, default, new Rgb(255, 255, 255),
                    new Rgb(36, 41, 47), false, generated);
                return _designLightPalette = generated;
            }

            if (_designDarkPalette is null)
            {
                var defaults = new Rgb[256];
                GhosttyNative.PaletteDefault(defaults);
                _designDarkPalette = defaults;
            }
            return _designDarkPalette;
        }
    }
}

/// <summary>Loads the bundled Ghostty themes shipped in Assets\Themes.</summary>
public static class TerminalThemes
{
    private static readonly (string Name, bool Light)[] Folders = { ("light", true), ("dark", false) };

    public static bool IsLight(Rgb background) => GhosttyNative.PaletteLuminance(background) > 0.5;

    /// <summary>Parses the #RGB / #RRGGBB / #RRGGBBAA colors used in Ghostty configs.</summary>
    public static bool ParseColor(string value, out Rgb color)
    {
        color = default;
        string text = value.Trim();
        if (text.Length != 4 && text.Length != 7 && text.Length != 9)
            return false;
        if (text[0] != '#')
            return false;

        static int Hex(char ch)
        {
            if (ch >= '0' && ch <= '9') return ch - '0';
            if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
            if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
            return -1;
        }

        if (text.Length == 4)
        {
            int r = Hex(text[1]), g = Hex(text[2]), b = Hex(text[3]);
            if (r < 0 || g < 0 || b < 0) return false;
            color = new Rgb((byte)(r * 17), (byte)(g * 17), (byte)(b * 17));
            return true;
        }

        int r1 = Hex(text[1]), r2 = Hex(text[2]);
        int g1 = Hex(text[3]), g2 = Hex(text[4]);
        int b1 = Hex(text[5]), b2 = Hex(text[6]);
        if (r1 < 0 || r2 < 0 || g1 < 0 || g2 < 0 || b1 < 0 || b2 < 0) return false;
        color = new Rgb((byte)(r1 * 16 + r2), (byte)(g1 * 16 + g2), (byte)(b1 * 16 + b2));
        return true; // #RRGGBBAA shares the same first six digits.
    }

    private static bool ValidName(string name)
    {
        if (string.IsNullOrEmpty(name) || name.Contains("..")) return false;
        return name.IndexOfAny(new[] { '\\', '/', ':', '*', '?', '"', '<', '>', '|' }) < 0;
    }

    private static string ThemeDirectory =>
        Path.Combine(AppContext.BaseDirectory, "Assets", "Themes");

    /// <summary>
    /// The "gui" folder under %APPDATA%, where the config file and the user's themes live. It
    /// lives here rather than in Config so the theme loader's own harnesses (the ABI and
    /// performance tests compile this file without the config parser) can still find it.
    /// </summary>
    public static string ConfigDirectory()
    {
        string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        return appData.Length == 0 ? string.Empty : Path.Combine(appData, "gui");
    }

    /// <summary>
    /// The user's own themes: the "themes" folder beside the config file, the directory
    /// Ghostty reads as "$XDG_CONFIG_HOME/ghostty/themes".
    /// </summary>
    public static string UserDirectory()
    {
        string directory = ConfigDirectory();
        return directory.Length == 0 ? string.Empty : Path.Combine(directory, "themes");
    }

    /// <summary>
    /// The light/dark split of a theme file, from its background: the perceived luminance
    /// Ghostty's own theme list uses. Plain managed math, so listing themes needs neither the
    /// native library nor a full palette.
    /// </summary>
    public static bool IsLightFile(string path)
    {
        try
        {
            foreach (string raw in File.ReadLines(path))
            {
                string line = raw.Trim();
                if (line.Length == 0 || line[0] == '#') continue;

                int equals = line.IndexOf('=');
                if (equals <= 0) continue;
                if (!line[..equals].Trim().Equals("background", StringComparison.OrdinalIgnoreCase))
                    continue;
                if (!ParseColor(line[(equals + 1)..].Trim(), out Rgb background)) return false;

                double luminance = 0.299 * (background.R / 255.0) +
                    0.587 * (background.G / 255.0) + 0.114 * (background.B / 255.0);
                return luminance > 0.5;
            }
        }
        catch (IOException)
        {
        }

        return false;
    }

    private static string? ThemeFile(string name)
    {
        if (!ValidName(name)) return null;

        // The user's folder is searched first, so a theme there replaces the bundled one of
        // the same name, the way Ghostty reads the config directory before its resources.
        string user = UserDirectory();
        if (user.Length > 0)
        {
            string mine = Path.Combine(user, name);
            if (File.Exists(mine)) return mine;
        }

        foreach (var folder in Folders)
        {
            string file = Path.Combine(ThemeDirectory, folder.Name, name);
            if (File.Exists(file)) return file;
        }
        return null;
    }

    /// <summary>
    /// Every theme the pickers offer, sorted case-insensitively: the user's folder first, then
    /// the bundled ones whose folder is the light/dark classification, so listing the menu never
    /// parses 890 files. A user theme is classified from its background, and shadows a bundled
    /// theme of the same name.
    /// </summary>
    public static List<(string Name, bool Light)> Available(string? userDirectory = null)
    {
        userDirectory ??= UserDirectory();
        var themes = new List<(string, bool)>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        if (!string.IsNullOrEmpty(userDirectory) && Directory.Exists(userDirectory))
        {
            foreach (string file in Directory.EnumerateFiles(userDirectory))
            {
                string name = Path.GetFileName(file);
                if (!ValidName(name) || !seen.Add(name)) continue;
                themes.Add((name, IsLightFile(file)));
            }
        }

        foreach (var folder in Folders)
        {
            string directory = Path.Combine(ThemeDirectory, folder.Name);
            if (!Directory.Exists(directory)) continue;

            foreach (string file in Directory.EnumerateFiles(directory))
            {
                string name = Path.GetFileName(file);
                if (!ValidName(name) || !seen.Add(name)) continue;
                themes.Add((name, folder.Light));
            }
        }

        themes.Sort((a, b) => string.Compare(a.Item1, b.Item1, StringComparison.OrdinalIgnoreCase));
        return themes;
    }

    public static bool Load(string name, out TerminalTheme theme)
    {
        theme = new TerminalTheme();
        string? file = ThemeFile(name);
        if (file is null) return false;

        string text;
        try
        {
            text = File.ReadAllText(file, Encoding.UTF8);
        }
        catch
        {
            return false;
        }
        if (text.Length == 0) return false;

        var result = new TerminalTheme { Custom = true };

        var baseColors = new Rgb[256];
        GhosttyNative.PaletteDefault(baseColors);
        var skip = new GhosttyNative.ColorPaletteMask();
        bool haveBackground = false;
        bool haveForeground = false;

        foreach (string rawLine in text.Split('\n'))
        {
            string line = rawLine.Trim();
            if (line.Length == 0 || line[0] == '#') continue;

            int equals = line.IndexOf('=');
            if (equals < 0) continue;

            string key = line[..equals].Trim().ToLowerInvariant();
            string value = line[(equals + 1)..].Trim();

            switch (key)
            {
                case "background":
                    if (ParseColor(value, out Rgb bg))
                    {
                        result.Background = bg;
                        haveBackground = true;
                    }
                    break;
                case "foreground":
                    if (ParseColor(value, out Rgb fg))
                    {
                        result.Foreground = fg;
                        haveForeground = true;
                    }
                    break;
                case "cursor-color":
                    result.CursorSet = ParseColor(value, out result.Cursor);
                    break;
                case "selection-background":
                    result.SelectionBackgroundSet = ParseColor(value, out result.SelectionBackground);
                    break;
                case "selection-foreground":
                    result.SelectionForegroundSet = ParseColor(value, out result.SelectionForeground);
                    break;
                case "palette":
                {
                    int split = value.IndexOf('=');
                    if (split < 0) continue;
                    string indexText = value[..split].Trim();
                    if (!int.TryParse(indexText, out int index) || index < 0 || index >= 256) continue;
                    if (ParseColor(value[(split + 1)..], out Rgb color))
                    {
                        baseColors[index] = color;
                        skip.Set(index);
                    }
                    break;
                }
            }
        }

        if (!haveBackground || !haveForeground) return false;

        var generated = new Rgb[256];
        GhosttyNative.PaletteGenerate(baseColors, skip, result.Background, result.Foreground, false, generated);
        Array.Copy(generated, result.Palette, 256);

        theme = result;
        return true;
    }
}
