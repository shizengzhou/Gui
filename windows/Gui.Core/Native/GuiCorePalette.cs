using System;
using System.Runtime.InteropServices;

namespace Gui.Term.Native;

/// <summary>
/// Blittable 256-bit palette mask matching GhosttyColorPaletteMask and the Rust
/// ColorPaletteMask layout: four little-endian 64-bit words.
/// </summary>
[StructLayout(LayoutKind.Sequential)]
public struct GuiCorePaletteMask
{
    public ulong Bits0;
    public ulong Bits1;
    public ulong Bits2;
    public ulong Bits3;

    public void Set(int index)
    {
        ulong bit = 1UL << (index & 63);
        switch (index >> 6)
        {
            case 0: Bits0 |= bit; break;
            case 1: Bits1 |= bit; break;
            case 2: Bits2 |= bit; break;
            default: Bits3 |= bit; break;
        }
    }
}

internal static unsafe partial class GuiCoreNative
{
    [LibraryImport(LibName, EntryPoint = "gui_theme_design_palette")]
    public static partial int gui_theme_design_palette(int light, Rgb* out_palette);

    [LibraryImport(LibName, EntryPoint = "gui_theme_palette_default")]
    public static partial int gui_theme_palette_default(Rgb* out_palette);

    [LibraryImport(LibName, EntryPoint = "gui_theme_palette_generate")]
    public static partial int gui_theme_palette_generate(Rgb* base_colors, ulong* skip_words,
        Rgb background, Rgb foreground, int harmonious, Rgb* out_palette);

    [LibraryImport(LibName, EntryPoint = "gui_theme_perceived_luminance")]
    public static partial double gui_theme_perceived_luminance(Rgb color);
}

/// <summary>
/// Palette constants and generation evaluated by the shared Rust core, so the design
/// palette and the Ghostty palette generator have one source for every front end.
/// </summary>
public static unsafe class GuiCorePalette
{
    public static void DesignPalette(bool light, Rgb[] output)
    {
        Validate(output, nameof(output));
        GuiCoreNative.EnsureInitialized();
        fixed (Rgb* palette = output)
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_theme_design_palette(light ? 1 : 0, palette));
    }

    public static void DefaultPalette(Rgb[] output)
    {
        Validate(output, nameof(output));
        GuiCoreNative.EnsureInitialized();
        fixed (Rgb* palette = output)
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_theme_palette_default(palette));
    }

    public static void Generate(Rgb[] baseColors, GuiCorePaletteMask skip, Rgb background,
        Rgb foreground, bool harmonious, Rgb[] output)
    {
        Validate(baseColors, nameof(baseColors));
        Validate(output, nameof(output));
        GuiCoreNative.EnsureInitialized();
        GuiCorePaletteMask local = skip;
        fixed (Rgb* basePtr = baseColors)
        fixed (Rgb* outPtr = output)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_theme_palette_generate(
                basePtr, (ulong*)&local, background, foreground, harmonious ? 1 : 0, outPtr));
        }
    }

    public static double PerceivedLuminance(Rgb color)
    {
        GuiCoreNative.EnsureInitialized();
        return GuiCoreNative.gui_theme_perceived_luminance(color);
    }

    private static void Validate(Rgb[] colors, string name)
    {
        ArgumentNullException.ThrowIfNull(colors, name);
        if (colors.Length < 256)
            throw new ArgumentException("a palette needs 256 entries", name);
    }
}
