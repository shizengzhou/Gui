using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

namespace Gui.Term;

/// <summary>
/// The process-wide font state, shared by the terminal renderer and the settings font picker.
/// Both go through <see cref="DirectWriteFonts"/>, which merges the system fonts with the
/// bundled faces into one DirectWrite collection: a font cache left stale by removed fonts then
/// only makes a probe fail, which is logged and answered from the registry, instead of taking
/// the process down with a WinRT access violation.
/// </summary>
internal static class FontCache
{
    private const uint FR_PRIVATE = 0x10;

    /// <summary>The bundled monospace text face, also the default "font-family".</summary>
    internal const string BundledFamily = "JetBrains Mono";

    /// <summary>
    /// The bundled icon face. It is appended to every family chain so Nerd Font glyphs a text
    /// face does not carry still draw, and it is kept out of the settings font picker because
    /// it has no letters.
    /// </summary>
    internal const string SymbolsFamily = "Symbols Nerd Font";

    private static readonly string[] BundledFontFiles =
    {
        "JetBrainsMono-Regular.ttf",
        "JetBrainsMono-Bold.ttf",
        "JetBrainsMono-Italic.ttf",
        "JetBrainsMono-BoldItalic.ttf",
        "SymbolsNerdFont-Regular.ttf",
    };

    private static readonly object Gate = new();
    private static bool _fontsRegistered;
    private static List<FontFamilyChoice>? _monospaceFamilies;
    private static Task<IReadOnlyList<FontFamilyChoice>>? _pendingFamilies;

    /// <summary>
    /// Registers the bundled faces with the process. GDI sees them even though DirectWrite's
    /// system collection does not, and the registration is idempotent.
    /// </summary>
    internal static void RegisterBundledFonts()
    {
        lock (Gate)
        {
            if (_fontsRegistered) return;
            _fontsRegistered = true;

            string directory = Path.Combine(AppContext.BaseDirectory, "Assets", "Fonts");
            foreach (string name in BundledFontFiles)
            {
                string file = Path.Combine(directory, name);
                if (File.Exists(file)) AddFontResourceEx(file, FR_PRIVATE, IntPtr.Zero);
            }

            // Rebuild the merged collection so the bundled files are part of the next probe.
            DirectWriteFonts.Refresh();
        }
    }

    /// <summary>
    /// Every family DirectWrite marks as monospaced, sorted by name, plus the bundled default.
    /// A cache left stale by removed fonts is a tolerated, logged failure here, never a
    /// process crash, and the registry still answers when the collection cannot be read.
    /// </summary>
    /// <summary>
    /// A picker entry: <paramref name="Name"/> is the en-us family name a config stores and the
    /// renderer resolves, <paramref name="DisplayName"/> is the localized name shown for it.
    /// </summary>
    internal readonly record struct FontFamilyChoice(string Name, string DisplayName);

    /// <summary>
    /// Every family DirectWrite marks as monospaced, sorted by its localized name the way
    /// Windows Terminal sorts its font list, plus the bundled default.
    /// A cache left stale by removed fonts is a tolerated, logged failure here, never a
    /// process crash, and the registry still answers when the collection cannot be read.
    /// </summary>
    internal static IReadOnlyList<FontFamilyChoice> MonospaceFamilies(string bundledFamily)
    {
        lock (Gate)
        {
            if (_monospaceFamilies is null)
            {
                var seen = new HashSet<string>(StringComparer.Ordinal);
                var choices = new List<FontFamilyChoice>();
                foreach (var family in DirectWriteFonts.Families())
                {
                    if (!family.Monospaced) continue;
                    // The bundled icon face reports itself monospaced but has no letters, so
                    // choosing it would draw nothing.
                    if (string.Equals(family.Family, SymbolsFamily, StringComparison.OrdinalIgnoreCase))
                        continue;
                    if (!seen.Add(family.Family)) continue;
                    choices.Add(new FontFamilyChoice(family.Family, family.LocalizedName));
                }

                // DirectWrite could not be enumerated at all: the registry still lists what
                // Windows has installed, so the picker never ends up empty.
                if (choices.Count == 0)
                {
                    foreach (FontFamilyInfo family in FontCatalog.FromRegistry())
                    {
                        if (seen.Add(family.Name))
                            choices.Add(new FontFamilyChoice(family.Name, family.Name));
                    }
                }

                if (seen.Add(bundledFamily))
                    choices.Add(new FontFamilyChoice(bundledFamily, bundledFamily));

                choices.Sort((a, b) => string.CompareOrdinal(a.DisplayName, b.DisplayName));
                _monospaceFamilies = choices;
            }
            return _monospaceFamilies;
        }
    }

    /// <summary>
    /// Ensures the family list is ready without blocking the caller's thread. Used by the
    /// settings page so its first build never enumerates fonts on the UI thread; concurrent
    /// callers share one background probe. Returns immediately when the list is cached.
    /// </summary>
    internal static Task<IReadOnlyList<FontFamilyChoice>> EnsureMonospaceAsync(string bundledFamily)
    {
        lock (Gate)
        {
            if (_monospaceFamilies is not null)
                return Task.FromResult<IReadOnlyList<FontFamilyChoice>>(_monospaceFamilies);
            return _pendingFamilies ??= Task.Run(() => MonospaceFamilies(bundledFamily));
        }
    }

    /// <summary>
    /// Drops the cached collection and family list so the next probe re-enumerates. Called on a
    /// config reload, the way Windows Terminal invalidates its FontCache when settings change.
    /// </summary>
    internal static void Invalidate()
    {
        lock (Gate)
        {
            DirectWriteFonts.Reset();
            _monospaceFamilies = null;
            _pendingFamilies = null;
        }
    }

    [DllImport("gdi32.dll")]
    private static extern int AddFontResourceEx(string file, uint flags, IntPtr reserved);
}
