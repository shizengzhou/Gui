using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

namespace Gui.Term;

/// <summary>
/// The process-wide font state, shared by the terminal renderer and the settings font picker.
/// Both go through DirectWrite's system collection (the call Windows Terminal makes) instead of
/// Win2D's font-set snapshot: a font cache left stale by removed fonts then only makes a probe
/// fail, which is logged and answered from the registry, instead of taking the process down
/// with a WinRT access violation.
/// </summary>
internal static class FontCache
{
    private const uint FR_PRIVATE = 0x10;

    private static readonly string[] BundledFontFiles =
    {
        "JetBrainsMonoNerdFont-Regular.ttf",
        "JetBrainsMonoNerdFont-Bold.ttf",
        "JetBrainsMonoNerdFont-Italic.ttf",
        "JetBrainsMonoNerdFont-BoldItalic.ttf",
    };

    private static readonly object Gate = new();
    private static bool _fontsRegistered;
    private static List<string>? _monospaceFamilies;
    private static Task<IReadOnlyList<string>>? _pendingFamilies;

    /// <summary>
    /// Registers the bundled Nerd Font faces with the process. GDI sees them even though
    /// DirectWrite's system collection does not, and the registration is idempotent.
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

            // The private registration is visible to DirectWrite's system collection once it
            // re-checks the font table; without this, Win2D keeps the collection it cached at
            // startup and silently substitutes another family for the bundled faces.
            DirectWriteFonts.Refresh();
        }
    }

    /// <summary>
    /// Every family DirectWrite marks as monospaced, sorted by name, plus the bundled default.
    /// A cache left stale by removed fonts is a tolerated, logged failure here, never a
    /// process crash, and the registry still answers when the collection cannot be read.
    /// </summary>
    internal static IReadOnlyList<string> MonospaceFamilies(string bundledFamily)
    {
        lock (Gate)
        {
            if (_monospaceFamilies is null)
            {
                var names = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (var family in DirectWriteFonts.Families())
                {
                    if (family.Monospaced) names.Add(family.Family);
                }

                // DirectWrite could not be enumerated at all: the registry still lists what
                // Windows has installed, so the picker never ends up empty.
                if (names.Count == 0)
                {
                    foreach (FontFamilyInfo family in FontCatalog.FromRegistry())
                        names.Add(family.Name);
                }

                names.Add(bundledFamily);
                _monospaceFamilies = names.ToList();
            }
            return _monospaceFamilies;
        }
    }

    /// <summary>
    /// Ensures the family list is ready without blocking the caller's thread. Used by the
    /// settings page so its first build never enumerates fonts on the UI thread; concurrent
    /// callers share one background probe. Returns immediately when the list is cached.
    /// </summary>
    internal static Task<IReadOnlyList<string>> EnsureMonospaceAsync(string bundledFamily)
    {
        lock (Gate)
        {
            if (_monospaceFamilies is not null)
                return Task.FromResult<IReadOnlyList<string>>(_monospaceFamilies);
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
