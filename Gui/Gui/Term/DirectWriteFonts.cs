using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace Gui.Term;

/// <summary>
/// The process-wide DirectWrite font state: one shared factory and a font collection that
/// merges the system fonts with the face bundled under Assets\Fonts (the Symbols Nerd Font icon
/// face). DirectWrite's own system collection cannot see a face
/// registered with AddFontResourceEx(FR_PRIVATE), which is why Win2D drew the bundled faces as
/// Cascadia Mono; a collection built from a font set is the supported way to hand those files to
/// DirectWrite. The system set is merged in as well, so the fallback DirectWrite picks for a
/// script the bundled face does not cover still resolves inside this collection.
/// DirectWrite is reached without a wrapper because the CLI ships no packages: the factory is
/// created by DWriteCreateFactory and the few methods needed are called through the vtable.
/// </summary>
internal static class DirectWriteFonts
{
    private static readonly Guid FactoryId = new("b859ee5a-d838-4b5b-a2e8-1adc7d93db48");
    private static readonly Guid Factory3Id = new("9A1B41C3-D3BB-466A-87FC-FE67556A3B65");
    private static readonly Guid Font1Id = new("acd16696-8c14-4f5d-877e-fe3fc1d32738");
    private static readonly Guid FontSetBuilder1Id = new("3FF7715F-3CDC-4DC6-9B72-EC5621DCCAFD");

    private const int SharedFactory = 0;
    private const int WeightNormal = 400;
    private const int WeightBold = 700;
    private const int StretchNormal = 5;
    private const int StyleNormal = 0;

    private static readonly string[] BundledFontFiles =
    {
        "SymbolsNerdFont-Regular.ttf",
    };

    /// <summary>
    /// Every family DirectWrite knows, with its en-us name (the value a config stores), its
    /// localized name (what the picker shows), the monospaced answer for its regular face and
    /// the weight/slant of each face in the family.
    /// </summary>
    public static List<(string Family, string LocalizedName, bool Monospaced,
        List<(int Weight, int Style)> Faces)> Families()
    {
        var families = new List<(string, string, bool, List<(int, int)>)>();
        IntPtr collection = Collection();
        if (collection == IntPtr.Zero) return families;

        // The list is built on a worker thread while a config reload can drop the cached
        // collection, so hold a reference for the walk.
        Marshal.AddRef(collection);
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
                    (string name, string localized) = FamilyNames(family);
                    if (name.Length == 0) continue;
                    families.Add((name, localized, IsMonospaced(family), Faces(family)));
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
        catch (Exception error)
        {
            // A DirectWrite that cannot be reached leaves an empty list; the caller falls back.
            Diag.Warn("fonts.dwrite", $"{error.GetType().Name}: {error.Message}");
        }
        finally
        {
            Marshal.Release(collection);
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

    /// <summary>
    /// A family's names the way Windows Terminal's font list takes them: the en-us name is the
    /// identity a config stores, the name in the user's locale is what the picker shows (en-us,
    /// then the first name, when that locale is missing).
    /// </summary>
    private static (string Name, string LocalizedName) FamilyNames(IntPtr family)
    {
        IntPtr strings = IntPtr.Zero;
        if (Call<GetFamilyNamesFn>(family, 6)(family, out strings) < 0 || strings == IntPtr.Zero)
            return (string.Empty, string.Empty);

        try
        {
            if (Call<GetCountFn>(strings, 3)(strings) <= 0) return (string.Empty, string.Empty);

            string name = ReadString(strings, IndexForLocale(strings, "en-us"));
            string localized = ReadString(strings, IndexForLocale(strings, UserLocale()));
            if (localized.Length == 0) localized = name;
            if (name.Length == 0) name = localized;
            return (name, localized);
        }
        finally
        {
            Marshal.Release(strings);
        }
    }

    /// <summary>The first name with that locale, or index 0 when the family has none.</summary>
    private static int IndexForLocale(IntPtr strings, string locale)
    {
        if (Call<FindLocaleNameFn>(strings, 4)(strings, locale, out int index, out int exists) >= 0 &&
            exists != 0)
            return index;
        return 0;
    }

    private static string ReadString(IntPtr strings, int index)
    {
        if (Call<GetStringLengthFn>(strings, 7)(strings, index, out int length) < 0) return string.Empty;

        var buffer = new StringBuilder(length + 1);
        if (Call<GetStringFn>(strings, 8)(strings, index, buffer, buffer.Capacity) < 0)
            return string.Empty;
        return buffer.ToString();
    }

    /// <summary>The locale Windows Terminal asks DirectWrite for the displayed name.</summary>
    private static string UserLocale()
    {
        var buffer = new StringBuilder(85);
        return GetUserDefaultLocaleName(buffer, buffer.Capacity) > 0 ? buffer.ToString() : "en-us";
    }

    /// <summary>
    /// Whether the family's regular face declares itself monospaced, asked through
    /// IDWriteFont1::IsMonospacedFont the way Windows Terminal's font list asks it.
    /// </summary>
    private static bool IsMonospaced(IntPtr family)
    {
        IntPtr font = IntPtr.Zero;
        if (Call<GetFirstMatchingFontFn>(family, 7)(family, WeightNormal, StretchNormal, StyleNormal,
                out font) < 0 || font == IntPtr.Zero)
            return false;

        try
        {
            Guid iid = Font1Id;
            if (Marshal.QueryInterface(font, in iid, out IntPtr font1) < 0 || font1 == IntPtr.Zero)
                return false;

            try
            {
                // IDWriteFont has eleven methods (through CreateFontFace), so the fourth
                // IDWriteFont1 method, IsMonospacedFont, lands on slot 17.
                return Call<IsMonospacedFontFn>(font1, 17)(font1) != 0;
            }
            finally
            {
                Marshal.Release(font1);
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

    private static readonly Lock Gate = new();
    private static IntPtr _factory;
    private static IntPtr _collection;

    /// <summary>
    /// The shared DirectWrite factory every probe goes through. It is created once for the
    /// process and never released: the shared factory is the one Win2D's own text stack uses,
    /// so there is one font cache instead of two.
    /// </summary>
    private static IntPtr Factory()
    {
        lock (Gate)
        {
            if (_factory != IntPtr.Zero) return _factory;
            Guid iid = FactoryId;
            if (DWriteCreateFactory(SharedFactory, ref iid, out IntPtr factory) < 0 || factory == IntPtr.Zero)
                return IntPtr.Zero;
            _factory = factory;
            return _factory;
        }
    }

    /// <summary>The system fonts plus the bundled faces, built lazily and rebuilt on Refresh.</summary>
    private static IntPtr Collection()
    {
        lock (Gate)
        {
            if (_collection == IntPtr.Zero) _collection = BuildCollection();
            return _collection;
        }
    }

    /// <summary>
    /// Re-reads the font files. The bundled faces are picked up again from disk and the system
    /// set is re-snapshotted, which is what a config reload needs after fonts were installed
    /// while the app was running.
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
            _collection = BuildCollection();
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
    /// An owned reference to the merged collection, for the app's text layer: wrapping the
    /// pointer in a COM projection takes ownership, so the reference it releases has to be its
    /// own rather than the one behind the cache.
    /// </summary>
    internal static IntPtr AddCollectionReference()
    {
        IntPtr collection = Collection();
        if (collection == IntPtr.Zero) return IntPtr.Zero;
        Marshal.AddRef(collection);
        return collection;
    }

    /// <summary>
    /// Builds the collection from a font set: the system set first, then the bundled files. A
    /// file that cannot be read costs only that face; the rest still load. The system collection
    /// is asked to re-check the font table first, which is what Windows Terminal's font list does
    /// ("GetFresh"), so a font installed since the last build is part of the snapshot.
    /// </summary>
    private static IntPtr BuildCollection()
    {
        IntPtr factory = Factory();
        if (factory == IntPtr.Zero) return IntPtr.Zero;

        IntPtr factory3 = IntPtr.Zero;
        IntPtr systemSet = IntPtr.Zero;
        IntPtr builder = IntPtr.Zero;
        IntPtr builder1 = IntPtr.Zero;
        IntPtr fontSet = IntPtr.Zero;
        try
        {
            // IDWriteFactory::GetSystemFontCollection is slot 3; the collection itself is not
            // used, only the check-for-updates side effect.
            if (Call<GetSystemFontCollectionFn>(factory, 3)(factory, out IntPtr refreshed, 1) >= 0 &&
                refreshed != IntPtr.Zero)
                Marshal.Release(refreshed);

            Guid factory3Id = Factory3Id;
            if (Marshal.QueryInterface(factory, in factory3Id, out factory3) < 0 || factory3 == IntPtr.Zero)
                return IntPtr.Zero;

            // IDWriteFactory3: GetSystemFontSet is slot 35, CreateFontSetBuilder slot 36 and
            // CreateFontCollectionFromFontSet slot 37 (IDWriteFactory2 ends at slot 30).
            if (Call<OutPtrFn>(factory3, 35)(factory3, out systemSet) < 0 || systemSet == IntPtr.Zero)
                return IntPtr.Zero;

            if (Call<OutPtrFn>(factory3, 36)(factory3, out builder) < 0 || builder == IntPtr.Zero)
                return IntPtr.Zero;

            // IDWriteFontSetBuilder::AddFontSet is slot 5.
            if (Call<IntPtrArgFn>(builder, 5)(builder, systemSet) < 0)
                Diag.Debug("fonts.dwrite", "the system font set could not be merged");

            Guid builder1Id = FontSetBuilder1Id;
            if (Marshal.QueryInterface(builder, in builder1Id, out builder1) >= 0 && builder1 != IntPtr.Zero)
                AddBundledFiles(factory, builder1);

            // IDWriteFontSetBuilder::CreateFontSet is slot 6.
            if (Call<OutPtrFn>(builder, 6)(builder, out fontSet) < 0 || fontSet == IntPtr.Zero)
                return IntPtr.Zero;

            if (Call<CreateFontCollectionFromFontSetFn>(factory3, 37)(factory3, fontSet, out IntPtr collection) < 0)
                return IntPtr.Zero;
            return collection;
        }
        catch (Exception error)
        {
            Diag.Warn("fonts.dwrite", $"{error.GetType().Name}: {error.Message}");
            return IntPtr.Zero;
        }
        finally
        {
            if (fontSet != IntPtr.Zero) Marshal.Release(fontSet);
            if (builder1 != IntPtr.Zero) Marshal.Release(builder1);
            if (builder != IntPtr.Zero) Marshal.Release(builder);
            if (systemSet != IntPtr.Zero) Marshal.Release(systemSet);
            if (factory3 != IntPtr.Zero) Marshal.Release(factory3);
        }
    }

    private static void AddBundledFiles(IntPtr factory, IntPtr builder1)
    {
        string directory = Path.Combine(AppContext.BaseDirectory, "Assets", "Fonts");
        foreach (string name in BundledFontFiles)
        {
            string file = Path.Combine(directory, name);
            if (!File.Exists(file)) continue;

            IntPtr fontFile = IntPtr.Zero;
            try
            {
                // IDWriteFactory::CreateFontFileReference is slot 7.
                if (Call<CreateFontFileReferenceFn>(factory, 7)(factory, file, IntPtr.Zero, out fontFile) < 0 ||
                    fontFile == IntPtr.Zero)
                {
                    Diag.Debug("fonts.dwrite", $"{name}: the file could not be referenced");
                    continue;
                }
                // IDWriteFontSetBuilder1::AddFontFile is slot 7. A face the system set already
                // carries is a tolerated failure: the family still resolves from the merge.
                int hr = Call<IntPtrArgFn>(builder1, 7)(builder1, fontFile);
                if (hr < 0) Diag.Debug("fonts.dwrite", $"{name}: AddFontFile 0x{hr:X8}");
            }
            catch (Exception error)
            {
                Diag.Warn("fonts.dwrite", $"{name}: {error.GetType().Name}: {error.Message}");
            }
            finally
            {
                if (fontFile != IntPtr.Zero) Marshal.Release(fontFile);
            }
        }
    }

    /// <summary>
    /// Whether the system knows the family. A collection that cannot be read answers true, so
    /// the configured name is kept, which is what it did when the probe threw.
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

    /// <summary>Ink bounds of one glyph in em units, y up from the baseline.</summary>
    public readonly record struct GlyphInkBox(float Left, float Right, float Top, float Bottom);

    /// <summary>
    /// Ink width of a glyph in em units, or null when the glyph or its metrics cannot be read.
    /// The renderer uses it to shrink Nerd Font icons that draw wider than one cell.
    /// </summary>
    public static float? GlyphInkEm(string family, ushort weight, bool italic, int codepoint)
    {
        return GlyphInkBoxEm(family, weight, italic, codepoint) is { } box
            ? box.Right - box.Left
            : null;
    }

    /// <summary>
    /// Ink bounds of a glyph in em units, or null when the glyph or its metrics cannot be read.
    /// </summary>
    public static GlyphInkBox? GlyphInkBoxEm(string family, ushort weight, bool italic, int codepoint)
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
            float upm = metrics.DesignUnitsPerEm;
            float left = glyph.LeftSideBearing / upm;
            float right = ((int)glyph.AdvanceWidth - glyph.RightSideBearing) / upm;
            float top = (glyph.VerticalOriginY - glyph.TopSideBearing) / upm;
            float bottom = top - ((int)glyph.AdvanceHeight - glyph.TopSideBearing -
                                  glyph.BottomSideBearing) / upm;
            return new GlyphInkBox(left, right, top, bottom);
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

    /// <summary>
    /// Ink height of a run in em units, measured from the face's own design metrics, or null
    /// when nothing in the run has a glyph. Win2D used to report this as
    /// CanvasTextLayout.DrawBounds; both the fallback scale and the icon centring need it, and
    /// a DirectWrite layout no longer measures ink itself.
    /// </summary>
    public static float? InkHeightEm(string family, ushort weight, bool italic, string text)
    {
        if (text.Length == 0) return null;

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

            var codepoints = new List<uint>(text.Length);
            for (int i = 0; i < text.Length; i += char.IsHighSurrogate(text[i]) && i + 1 < text.Length ? 2 : 1)
                codepoints.Add((uint)char.ConvertToUtf32(text, i));

            var glyphs = new ushort[codepoints.Count];
            if (Call<GetGlyphIndicesFn>(face, 11)(face, codepoints.ToArray(), (uint)glyphs.Length, glyphs) < 0)
                return null;

            var glyphMetrics = new GlyphMetrics[glyphs.Length];
            if (Call<GetDesignGlyphMetricsFn>(face, 10)(face, glyphs, (uint)glyphs.Length, glyphMetrics, 0) < 0)
                return null;
            Call<GetFaceMetricsFn>(face, 8)(face, out FontMetrics faceMetrics);
            if (faceMetrics.DesignUnitsPerEm == 0) return null;

            float top = float.NegativeInfinity;
            float bottom = float.PositiveInfinity;
            for (int i = 0; i < glyphs.Length; i++)
            {
                if (glyphs[i] == 0) continue;

                GlyphMetrics glyph = glyphMetrics[i];
                // Top side bearing is measured from the vertical origin, which itself sits
                // verticalOriginY above the baseline; the black box then runs down by the
                // advance height minus both side bearings.
                float glyphTop = glyph.VerticalOriginY - glyph.TopSideBearing;
                float glyphBottom = glyphTop - ((int)glyph.AdvanceHeight - glyph.TopSideBearing -
                                               glyph.BottomSideBearing);
                if (glyphTop > top) top = glyphTop;
                if (glyphBottom < bottom) bottom = glyphBottom;
            }

            if (float.IsInfinity(top) || float.IsInfinity(bottom)) return null;
            return (top - bottom) / faceMetrics.DesignUnitsPerEm;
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
        return font != IntPtr.Zero ? font : FindExactFont(family, WeightBold, false);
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

    // ---- font-set building, used once per refresh to merge the bundled faces in ----

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetSystemFontCollectionFn(IntPtr self, out IntPtr collection, int checkForUpdates);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int OutPtrFn(IntPtr self, out IntPtr value);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int IntPtrArgFn(IntPtr self, IntPtr value);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int CreateFontCollectionFromFontSetFn(IntPtr self, IntPtr fontSet,
        out IntPtr collection);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int CreateFontFileReferenceFn(IntPtr self,
        [MarshalAs(UnmanagedType.LPWStr)] string filePath, IntPtr lastWriteTime, out IntPtr fontFile);

    [DllImport("dwrite.dll")]
    private static extern int DWriteCreateFactory(int factoryType, ref Guid iid, out IntPtr factory);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetUserDefaultLocaleName(StringBuilder localeName, int localeNameLength);
}
