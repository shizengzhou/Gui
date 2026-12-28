using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Gui.Term.Native;

/// <summary>Blittable UTF-8 slice matching GuiTextSlice in gui_core_text_theme.h.</summary>
[StructLayout(LayoutKind.Sequential)]
internal unsafe struct GuiTextSliceNative
{
    public byte* Data;
    public nuint Len;
}

internal static unsafe partial class GuiCoreNative
{
    // ---- wave-3 Text & Theme ----

    [LibraryImport(LibName, EntryPoint = "gui_text_surrogates_join")]
    public static partial int gui_text_surrogates_join(ushort* units, nuint units_len, ushort pending,
        ushort* out_pending, ushort* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_text_emoji_asks")]
    public static partial int gui_text_emoji_asks(byte* text, nuint text_len, int* out_asks);

    [LibraryImport(LibName, EntryPoint = "gui_text_wide_is_wide")]
    public static partial int gui_text_wide_is_wide(ushort* units, nuint units_len, int* out_wide);

    [LibraryImport(LibName, EntryPoint = "gui_text_wide_span")]
    public static partial int gui_text_wide_span(int kind, int x, int* out_start, int* out_end);

    [LibraryImport(LibName, EntryPoint = "gui_text_wide_step")]
    public static partial int gui_text_wide_step(int kind, int x, int direction, int* out_step);

    [LibraryImport(LibName, EntryPoint = "gui_text_font_style_parse")]
    public static partial int gui_text_font_style_parse(byte* value, nuint value_len,
        int bold, int italic, int* out_disabled, ushort* out_weight, int* out_italic);

    [LibraryImport(LibName, EntryPoint = "gui_text_font_locale_for_fallback")]
    public static partial int gui_text_font_locale_for_fallback(GuiTextSliceNative* languages,
        nuint languages_len, byte* otherwise, nuint otherwise_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_theme_names_equal")]
    public static partial int gui_theme_names_equal(byte* configured, nuint configured_len,
        byte* name, nuint name_len, int* out_equal);

    [LibraryImport(LibName, EntryPoint = "gui_theme_backdrop_resolve")]
    public static partial int gui_theme_backdrop_resolve(byte* wanted, nuint wanted_len,
        int windows11, int mica_supported, int acrylic_supported, int* out_kind,
        byte* dst, nuint cap, nuint* out_len);
}

/// <summary>
/// Idiomatic C# facade over guicore's wave-3 pure Text and Theme rules.
/// </summary>
public static unsafe class GuiCoreTextTheme
{
    public const int WideNarrow = 0;
    public const int WideWide = 1;
    public const int WideSpacerTail = 2;
    public const int WideSpacerHead = 3;

    /// <summary>Exact UTF-16 form of Surrogates.Join; preserves lone surrogates in the output.</summary>
    public static ushort[] SurrogatesJoinUtf16(ReadOnlySpan<ushort> units, ref ushort pending)
    {
        GuiCoreNative.EnsureInitialized();
        nuint needed = 0;
        ushort nextPending = pending;
        int status;
        fixed (ushort* input = units)
        {
            status = GuiCoreNative.gui_text_surrogates_join(input, (nuint)units.Length,
                pending, &nextPending, null, 0, &needed);
        }
        GuiCoreNative.ThrowIfError(status);

        ushort[] buffer = new ushort[(int)needed];
        nuint written = 0;
        fixed (ushort* input = units)
        fixed (ushort* dst = buffer)
        {
            status = GuiCoreNative.gui_text_surrogates_join(input, (nuint)units.Length,
                pending, &nextPending, dst, (nuint)buffer.Length, &written);
        }
        GuiCoreNative.ThrowIfError(status);
        pending = nextPending;

        int count = (int)written;
        if (count != buffer.Length)
            Array.Resize(ref buffer, count);
        return buffer;
    }

    public static string SurrogatesJoin(string? text, ref char pending)
    {
        ushort nextPending = pending;
        string result;
        fixed (char* input = text)
        {
            var span = text == null ? ReadOnlySpan<ushort>.Empty : new ReadOnlySpan<ushort>((ushort*)input, text.Length);
            ushort[] joined = SurrogatesJoinUtf16(span, ref nextPending);
            pending = (char)nextPending;
            fixed (ushort* p = joined)
            {
                result = joined.Length == 0 ? string.Empty : new string((char*)p, 0, joined.Length);
            }
        }
        return result;
    }

    public static bool EmojiPresentationAsks(string? grapheme)
    {
        GuiCoreNative.EnsureInitialized();
        byte[] utf8 = GuiCoreNative.Utf8Bytes(grapheme);
        int asks = 0;
        fixed (byte* p = utf8)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_text_emoji_asks(p, (nuint)utf8.Length, &asks));
        }
        return asks != 0;
    }

    public static bool WideTextIsWide(string? text)
    {
        if (string.IsNullOrEmpty(text)) return false;
        fixed (char* p = text)
            return WideTextIsWideUtf16(new ReadOnlySpan<ushort>((ushort*)p, text.Length));
    }

    public static bool WideTextIsWideUtf16(ReadOnlySpan<ushort> units)
    {
        GuiCoreNative.EnsureInitialized();
        int wide = 0;
        fixed (ushort* p = units)
        {
            GuiCoreNative.ThrowIfError(
                GuiCoreNative.gui_text_wide_is_wide(p, (nuint)units.Length, &wide));
        }
        return wide != 0;
    }

    public static (int Start, int End) WideTextSpan(int kind, int x)
    {
        GuiCoreNative.EnsureInitialized();
        int start = 0, end = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_text_wide_span(kind, x, &start, &end));
        return (start, end);
    }

    public static int WideTextStep(int kind, int x, int direction)
    {
        GuiCoreNative.EnsureInitialized();
        int result = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_text_wide_step(kind, x, direction, &result));
        return result;
    }

    public static FaceStyle FontStyleParse(string? value, bool bold, bool italic)
    {
        GuiCoreNative.EnsureInitialized();
        byte[] utf8 = GuiCoreNative.Utf8Bytes(value);
        int disabled = 0, italicOut = 0;
        ushort weight = 0;
        fixed (byte* p = utf8)
        {
            byte* input = value == null ? null : p;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_text_font_style_parse(
                input, (nuint)utf8.Length, bold ? 1 : 0, italic ? 1 : 0,
                &disabled, &weight, &italicOut));
        }
        return new FaceStyle(disabled != 0, weight, italicOut != 0);
    }

    public static string FontLocaleForGlyphFallback(IEnumerable<string?>? languages, string otherwise)
    {
        GuiCoreNative.EnsureInitialized();
        var byteArrays = new List<byte[]>();
        if (languages != null)
        {
            foreach (string? language in languages)
                byteArrays.Add(GuiCoreNative.Utf8Bytes(language));
        }

        byte[] fallback = GuiCoreNative.Utf8Bytes(otherwise);
        var handles = new List<GCHandle>();
        GCHandle slicesHandle = default;
        GCHandle fallbackHandle = default;
        try
        {
            var slices = new GuiTextSliceNative[byteArrays.Count];
            for (int i = 0; i < byteArrays.Count; i++)
            {
                GCHandle h = GCHandle.Alloc(byteArrays[i], GCHandleType.Pinned);
                handles.Add(h);
                slices[i] = new GuiTextSliceNative
                {
                    Data = (byte*)h.AddrOfPinnedObject().ToPointer(),
                    Len = (nuint)byteArrays[i].Length,
                };
            }
            slicesHandle = GCHandle.Alloc(slices, GCHandleType.Pinned);
            fallbackHandle = GCHandle.Alloc(fallback, GCHandleType.Pinned);

            GuiTextSliceNative* slicePtr = slices.Length == 0
                ? null
                : (GuiTextSliceNative*)slicesHandle.AddrOfPinnedObject().ToPointer();
            byte* fallbackPtr = (byte*)fallbackHandle.AddrOfPinnedObject().ToPointer();

            nuint needed = 0;
            int status = GuiCoreNative.gui_text_font_locale_for_fallback(
                slicePtr, (nuint)slices.Length, fallbackPtr, (nuint)fallback.Length, null, 0, &needed);
            GuiCoreNative.ThrowIfError(status);

            byte[] buffer = new byte[(int)needed];
            nuint written = 0;
            fixed (byte* dst = buffer)
            {
                status = GuiCoreNative.gui_text_font_locale_for_fallback(
                    slicePtr, (nuint)slices.Length, fallbackPtr, (nuint)fallback.Length,
                    dst, (nuint)buffer.Length, &written);
            }
            GuiCoreNative.ThrowIfError(status);
            int count = (int)written;
            return Encoding.UTF8.GetString(buffer, 0, Math.Min(count, buffer.Length));
        }
        finally
        {
            if (fallbackHandle.IsAllocated) fallbackHandle.Free();
            if (slicesHandle.IsAllocated) slicesHandle.Free();
            foreach (GCHandle h in handles)
                if (h.IsAllocated) h.Free();
        }
    }

    public static bool ThemeNamesEqual(string? configured, string? name)
    {
        GuiCoreNative.EnsureInitialized();
        byte[] left = GuiCoreNative.Utf8Bytes(configured);
        byte[] right = GuiCoreNative.Utf8Bytes(name);
        int equal = 0;
        fixed (byte* lp = left)
        fixed (byte* rp = right)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_theme_names_equal(
                lp, (nuint)left.Length, rp, (nuint)right.Length, &equal));
        }
        return equal != 0;
    }

    public static (BackdropKind? Kind, string? Warning) BackdropResolve(
        string? wanted, bool windows11, bool micaSupported, bool acrylicSupported)
    {
        GuiCoreNative.EnsureInitialized();
        byte[] wantedBytes = GuiCoreNative.Utf8Bytes(wanted);
        int kind = -1;
        nuint needed = 0;
        int status;
        fixed (byte* wp = wantedBytes)
        {
            status = GuiCoreNative.gui_theme_backdrop_resolve(
                wp, (nuint)wantedBytes.Length, windows11 ? 1 : 0, micaSupported ? 1 : 0,
                acrylicSupported ? 1 : 0, &kind, null, 0, &needed);
        }
        BackdropKind? backdrop = kind switch
        {
            0 => BackdropKind.Acrylic,
            1 => BackdropKind.Mica,
            2 => BackdropKind.MicaAlt,
            -1 => null,
            _ => throw new InvalidOperationException($"Unexpected backdrop kind {kind}."),
        };
        if (status == GuiCoreStatus.Empty)
            return (backdrop, null);

        GuiCoreNative.ThrowIfError(status);
        byte[] buffer = new byte[(int)needed];
        nuint written = 0;
        fixed (byte* wp = wantedBytes)
        fixed (byte* dst = buffer)
        {
            status = GuiCoreNative.gui_theme_backdrop_resolve(
                wp, (nuint)wantedBytes.Length, windows11 ? 1 : 0, micaSupported ? 1 : 0,
                acrylicSupported ? 1 : 0, &kind, dst, (nuint)buffer.Length, &written);
        }
        GuiCoreNative.ThrowIfError(status);
        int count = Math.Min((int)written, buffer.Length);
        return (backdrop, Encoding.UTF8.GetString(buffer, 0, count));
    }
}
