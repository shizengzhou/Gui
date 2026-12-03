using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Gui.Term;

/// <summary>
/// Enumerates the installed families through DirectWrite, the engine the terminal draws with,
/// and asks it whether a face is monospaced. The walk goes through the factory's system font
/// collection rather than a Win2D snapshot: that is the call Windows Terminal makes, so a font
/// cache left stale by removed fonts stays a tolerated failure instead of a process crash.
/// DirectWrite is reached without a wrapper because the CLI ships no packages: the factory is
/// created by DWriteCreateFactory and the few methods needed are called through the vtable.
/// </summary>
internal static class DirectWriteFonts
{
    private static readonly Guid FactoryId = new("b859ee5a-d838-4b5b-a2e8-1adc7d93db48");
    private static readonly Guid FontFace1Id = new("a71efdb4-9fdb-4838-ad90-cfc3be8c3daf");

    private const int SharedFactory = 0;
    private const int WeightNormal = 400;
    private const int StretchNormal = 5;
    private const int StyleNormal = 0;

    /// <summary>
    /// Every family DirectWrite knows, with the monospaced answer for its regular face and the
    /// weight/slant of each face in the family.
    /// </summary>
    public static List<(string Family, bool Monospaced, List<(int Weight, int Style)> Faces)> Families()
    {
        var families = new List<(string, bool, List<(int, int)>)>();
        IntPtr factory = IntPtr.Zero;
        try
        {
            Guid iid = FactoryId;
            if (DWriteCreateFactory(SharedFactory, ref iid, out factory) < 0 || factory == IntPtr.Zero)
                return families;

            IntPtr collection = IntPtr.Zero;
            if (Call<GetSystemFontCollectionFn>(factory, 3)(factory, out collection, 0) < 0 ||
                collection == IntPtr.Zero)
                return families;

            try
            {
                int count = Call<GetCountFn>(collection, 3)(collection);
                for (int i = 0; i < count; i++)
                {
                    IntPtr family = IntPtr.Zero;
                    if (Call<GetFontFamilyFn>(collection, 4)(collection, i, out family) < 0 ||
                        family == IntPtr.Zero)
                        continue;

                    try
                    {
                        string name = FamilyName(family);
                        if (name.Length == 0) continue;
                        families.Add((name, IsMonospaced(family), Faces(family)));
                    }
                    catch (Exception error)
                    {
                        // One family a stale cache cannot resolve costs only that family.
                        Diag.Warn("fonts.dwrite", $"{error.GetType().Name}: {error.Message}");
                    }
                    finally
                    {
                        Marshal.Release(family);
                    }
                }
            }
            finally
            {
                Marshal.Release(collection);
            }
        }
        catch (Exception error)
        {
            // A DirectWrite that cannot be reached leaves an empty list; the caller falls back.
            Diag.Warn("fonts.dwrite", $"{error.GetType().Name}: {error.Message}");
        }
        finally
        {
            if (factory != IntPtr.Zero) Marshal.Release(factory);
        }

        return families;
    }

    /// <summary>The weight and slant of each face the family lists.</summary>
    private static List<(int Weight, int Style)> Faces(IntPtr family)
    {
        var faces = new List<(int, int)>();
        int count = Call<GetCountFn>(family, 4)(family);
        for (int i = 0; i < count; i++)
        {
            IntPtr font = IntPtr.Zero;
            if (Call<GetFontFn>(family, 5)(family, i, out font) < 0 || font == IntPtr.Zero) continue;
            try
            {
                int weight = Call<GetValueFn>(font, 4)(font);
                int style = Call<GetValueFn>(font, 6)(font);
                if (!faces.Contains((weight, style))) faces.Add((weight, style));
            }
            finally
            {
                Marshal.Release(font);
            }
        }
        return faces;
    }

    private static string FamilyName(IntPtr family)
    {
        IntPtr strings = IntPtr.Zero;
        if (Call<GetFamilyNamesFn>(family, 6)(family, out strings) < 0 || strings == IntPtr.Zero)
            return string.Empty;

        try
        {
            int count = Call<GetCountFn>(strings, 3)(strings);
            if (count <= 0) return string.Empty;

            int index = 0;
            if (Call<FindLocaleNameFn>(strings, 4)(strings, "en-us", out int found, out int exists) >= 0 &&
                exists != 0)
                index = found;

            if (Call<GetStringLengthFn>(strings, 7)(strings, index, out int length) < 0) return string.Empty;

            var buffer = new StringBuilder(length + 1);
            if (Call<GetStringFn>(strings, 8)(strings, index, buffer, buffer.Capacity) < 0)
                return string.Empty;
            return buffer.ToString();
        }
        finally
        {
            Marshal.Release(strings);
        }
    }

    /// <summary>
    /// Whether the family's regular face declares itself monospaced. IDWriteFontFace1 answers
    /// from the font itself, which is why it counts Nerd Font builds GDI calls proportional.
    /// </summary>
    private static bool IsMonospaced(IntPtr family)
    {
        IntPtr font = IntPtr.Zero;
        if (Call<GetFirstMatchingFontFn>(family, 7)(family, WeightNormal, StretchNormal, StyleNormal,
                out font) < 0 || font == IntPtr.Zero)
            return false;

        try
        {
            IntPtr face = IntPtr.Zero;
            if (Call<CreateFontFaceFn>(font, 13)(font, out face) < 0 || face == IntPtr.Zero)
                return false;

            try
            {
                Guid iid = FontFace1Id;
                if (Marshal.QueryInterface(face, in iid, out IntPtr face1) < 0 || face1 == IntPtr.Zero)
                    return false;

                try
                {
                    // IDWriteFontFace1::IsMonospacedFont: base IDWriteFontFace has fifteen
                    // methods (through ReleaseFontTable), so the fifth IDWriteFontFace1 method
                    // lands on slot 22.
                    return Call<IsMonospacedFontFn>(face1, 22)(face1) != 0;
                }
                finally
                {
                    Marshal.Release(face1);
                }
            }
            finally
            {
                Marshal.Release(face);
            }
        }
        finally
        {
            Marshal.Release(font);
        }
    }

    private static T Call<T>(IntPtr instance, int slot) where T : Delegate
    {
        IntPtr vtable = Marshal.ReadIntPtr(instance);
        IntPtr method = Marshal.ReadIntPtr(vtable, slot * IntPtr.Size);
        return Marshal.GetDelegateForFunctionPointer<T>(method);
    }

    // ---- one cached collection behind the renderer's family/face/glyph probes ----
    //
    // The renderer used to ask Win2D's font set for these answers. Going through the same
    // cached DirectWrite collection Windows Terminal keeps means a damaged font cache can only
    // make a probe fail, never take the process down with a WinRT access violation.

    private static readonly object Gate = new();
    private static IntPtr _collection;

    private static IntPtr Collection()
    {
        lock (Gate)
        {
            if (_collection != IntPtr.Zero) return _collection;
            _collection = CreateCollection(0);
            return _collection;
        }
    }

    /// <summary>
    /// Re-reads the installed fonts. The collection is created with checkForUpdates set, so the
    /// shared DirectWrite factory (the one Win2D's text formats read) notices fonts registered
    /// after it started: the bundled faces become usable without a restart.
    /// </summary>
    public static void Refresh()
    {
        lock (Gate)
        {
            if (_collection != IntPtr.Zero)
            {
                Marshal.Release(_collection);
                _collection = IntPtr.Zero;
            }
            _collection = CreateCollection(1);
        }
    }

    private static IntPtr CreateCollection(int checkForUpdates)
    {
        IntPtr factory = IntPtr.Zero;
        IntPtr collection = IntPtr.Zero;
        try
        {
            Guid iid = FactoryId;
            if (DWriteCreateFactory(SharedFactory, ref iid, out factory) < 0 || factory == IntPtr.Zero)
                return IntPtr.Zero;
            if (Call<GetSystemFontCollectionFn>(factory, 3)(factory, out collection, checkForUpdates) < 0)
                collection = IntPtr.Zero;
            return collection;
        }
        catch (Exception error)
        {
            Diag.Warn("fonts.dwrite", $"{error.GetType().Name}: {error.Message}");
            return IntPtr.Zero;
        }
        finally
        {
            // The factory is shared; only the collection is handed out.
            if (factory != IntPtr.Zero) Marshal.Release(factory);
        }
    }

    /// <summary>Drops the cached collection so the next probe re-reads the installed fonts.</summary>
    public static void Reset()
    {
        lock (Gate)
        {
            if (_collection == IntPtr.Zero) return;
            Marshal.Release(_collection);
            _collection = IntPtr.Zero;
        }
    }

    /// <summary>
    /// Whether the system knows the family. A collection that cannot be read answers true, so
    /// the renderer keeps the configured name, which is what it did when the probe threw.
    /// </summary>
    public static bool FamilyExists(string family)
    {
        try
        {
            IntPtr collection = Collection();
            if (collection == IntPtr.Zero) return true;
            if (Call<FindFamilyNameFn>(collection, 5)(collection, family, out _, out int exists) < 0)
                return true;
            return exists != 0;
        }
        catch (Exception)
        {
            return true;
        }
    }

    /// <summary>Whether the family has a real face of exactly this weight and slant.</summary>
    public static bool FaceExists(string family, ushort weight, bool italic)
    {
        IntPtr familyPtr = IntPtr.Zero;
        try
        {
            familyPtr = FindFamily(family);
            if (familyPtr == IntPtr.Zero) return false;
            IntPtr font = FindExactFont(familyPtr, weight, italic);
            if (font == IntPtr.Zero) return false;
            Marshal.Release(font);
            return true;
        }
        catch (Exception)
        {
            return true;
        }
        finally
        {
            if (familyPtr != IntPtr.Zero) Marshal.Release(familyPtr);
        }
    }

    /// <summary>
    /// Whether the face's font has a glyph for a codepoint. Null means the question could not
    /// be asked: unknown family, no face after the regular/bold fallbacks, or a failed probe.
    /// </summary>
    public static bool? HasGlyph(string family, ushort weight, bool italic, int codepoint)
    {
        IntPtr familyPtr = IntPtr.Zero;
        try
        {
            familyPtr = FindFamily(family);
            if (familyPtr == IntPtr.Zero) return null;
            IntPtr font = FindFaceFont(familyPtr, weight, italic);
            if (font == IntPtr.Zero) return null;
            try
            {
                if (Call<HasCharacterFn>(font, 12)(font, (uint)codepoint, out int exists) < 0)
                    return null;
                return exists != 0;
            }
            finally
            {
                Marshal.Release(font);
            }
        }
        catch (Exception)
        {
            return null;
        }
        finally
        {
            if (familyPtr != IntPtr.Zero) Marshal.Release(familyPtr);
        }
    }

    /// <summary>
    /// Ink width of a glyph in em units, or null when the glyph or its metrics cannot be read.
    /// The renderer uses it to shrink Nerd Font icons that draw wider than one cell.
    /// </summary>
    public static float? GlyphInkEm(string family, ushort weight, bool italic, int codepoint)
    {
        IntPtr familyPtr = IntPtr.Zero;
        IntPtr font = IntPtr.Zero;
        IntPtr face = IntPtr.Zero;
        try
        {
            familyPtr = FindFamily(family);
            if (familyPtr == IntPtr.Zero) return null;
            font = FindFaceFont(familyPtr, weight, italic);
            if (font == IntPtr.Zero) return null;
            if (Call<CreateFontFaceFn>(font, 13)(font, out face) < 0 || face == IntPtr.Zero) return null;

            var glyphs = new ushort[1];
            if (Call<GetGlyphIndicesFn>(face, 11)(face, new[] { (uint)codepoint }, 1, glyphs) < 0)
                return null;
            if (glyphs[0] == 0) return null;

            var glyphMetrics = new GlyphMetrics[1];
            if (Call<GetDesignGlyphMetricsFn>(face, 10)(face, glyphs, 1, glyphMetrics, 0) < 0)
                return null;
            Call<GetFaceMetricsFn>(face, 8)(face, out FontMetrics metrics);
            if (metrics.DesignUnitsPerEm == 0) return null;

            GlyphMetrics glyph = glyphMetrics[0];
            int inkUnits = (int)glyph.AdvanceWidth - glyph.LeftSideBearing - glyph.RightSideBearing;
            return inkUnits / (float)metrics.DesignUnitsPerEm;
        }
        catch (Exception)
        {
            return null;
        }
        finally
        {
            if (face != IntPtr.Zero) Marshal.Release(face);
            if (font != IntPtr.Zero) Marshal.Release(font);
            if (familyPtr != IntPtr.Zero) Marshal.Release(familyPtr);
        }
    }

    private static IntPtr FindFamily(string family)
    {
        IntPtr collection = Collection();
        if (collection == IntPtr.Zero) return IntPtr.Zero;
        if (Call<FindFamilyNameFn>(collection, 5)(collection, family, out int index, out int exists) < 0 ||
            exists == 0)
            return IntPtr.Zero;

        return Call<GetFontFamilyFn>(collection, 4)(collection, index, out IntPtr familyPtr) < 0
            ? IntPtr.Zero
            : familyPtr;
    }

    /// <summary>The family's face of exactly this weight and slant, as a font object.</summary>
    private static IntPtr FindExactFont(IntPtr family, int weight, bool italic)
    {
        int count = Call<GetCountFn>(family, 4)(family);
        for (int i = 0; i < count; i++)
        {
            IntPtr font = IntPtr.Zero;
            if (Call<GetFontFn>(family, 5)(family, i, out font) < 0 || font == IntPtr.Zero) continue;

            int faceWeight = Call<GetValueFn>(font, 4)(font);
            int faceStyle = Call<GetValueFn>(font, 6)(font);
            if (faceWeight == weight && (faceStyle != 0) == italic) return font;
            Marshal.Release(font);
        }
        return IntPtr.Zero;
    }

    /// <summary>
    /// The font the renderer's face fallback resolves to: the requested weight and slant, then
    /// regular, then bold — the same order the Win2D probe used.
    /// </summary>
    private static IntPtr FindFaceFont(IntPtr family, int weight, bool italic)
    {
        IntPtr font = FindExactFont(family, weight, italic);
        if (font != IntPtr.Zero) return font;
        font = FindExactFont(family, WeightNormal, false);
        return font != IntPtr.Zero ? font : FindExactFont(family, 700, false);
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct GlyphMetrics
    {
        public int LeftSideBearing;
        public uint AdvanceWidth;
        public int RightSideBearing;
        public int TopSideBearing;
        public uint AdvanceHeight;
        public int BottomSideBearing;
        public int VerticalOriginY;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct FontMetrics
    {
        public ushort DesignUnitsPerEm;
        public ushort Ascent;
        public ushort Descent;
        public ushort LineGap;
        public ushort CapHeight;
        public ushort XHeight;
        public short UnderlinePosition;
        public ushort UnderlineThickness;
        public short StrikethroughPosition;
        public ushort StrikethroughThickness;
    }

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int FindFamilyNameFn(IntPtr self, [MarshalAs(UnmanagedType.LPWStr)] string familyName,
        out int index, out int exists);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int HasCharacterFn(IntPtr self, uint unicodeValue, out int exists);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetGlyphIndicesFn(IntPtr self, [In] uint[] codePoints, uint codePointCount,
        [Out] ushort[] glyphIndices);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetDesignGlyphMetricsFn(IntPtr self, [In] ushort[] glyphIndices, uint glyphCount,
        [Out] GlyphMetrics[] glyphMetrics, int isSideways);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate void GetFaceMetricsFn(IntPtr self, out FontMetrics metrics);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetSystemFontCollectionFn(IntPtr self, out IntPtr collection, int checkForUpdates);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetCountFn(IntPtr self);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetFontFamilyFn(IntPtr self, int index, out IntPtr family);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetFontFn(IntPtr self, int index, out IntPtr font);

    /// <summary>A zero-argument method that returns an enum value (weight, stretch, style).</summary>
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetValueFn(IntPtr self);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetFamilyNamesFn(IntPtr self, out IntPtr strings);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetFirstMatchingFontFn(IntPtr self, int weight, int stretch, int style,
        out IntPtr font);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int CreateFontFaceFn(IntPtr self, out IntPtr face);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int FindLocaleNameFn(IntPtr self, [MarshalAs(UnmanagedType.LPWStr)] string locale,
        out int index, out int exists);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetStringLengthFn(IntPtr self, int index, out int length);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetStringFn(IntPtr self, int index,
        [MarshalAs(UnmanagedType.LPWStr)] StringBuilder buffer, int size);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int IsMonospacedFontFn(IntPtr self);

    [DllImport("dwrite.dll")]
    private static extern int DWriteCreateFactory(int factoryType, ref Guid iid, out IntPtr factory);
}
