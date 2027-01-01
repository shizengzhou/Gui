using System;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

namespace Gui.Term.Native;

/// <summary>
/// Stateless helpers backed by guicore's pure Rust modules (contrast, kitty fit, key remap,
/// clipboard transforms). Colors are packed <c>0x00RRGGBB</c>.
/// </summary>
public static unsafe class GuiCorePure
{
    private static GCHandle s_pngDecoderHandle;

    public static uint AbiVersion()
    {
        GuiCoreNative.EnsureInitialized();
        return GuiCoreNative.gui_core_abi_version();
    }

    public static string GhosttyVersion()
    {
        return GuiCoreNative.ReadUtf8(static (byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_core_ghostty_version(dst, cap, outLen));
    }

    public static uint PackRgb(byte r, byte g, byte b) => (uint)((r << 16) | (g << 8) | b);
    public static byte Red(uint rgb) => (byte)((rgb >> 16) & 0xFF);
    public static byte Green(uint rgb) => (byte)((rgb >> 8) & 0xFF);
    public static byte Blue(uint rgb) => (byte)(rgb & 0xFF);

    public static uint RaiseContrast(uint fgRgb, uint bgRgb, float minimum)
    {
        GuiCoreNative.EnsureInitialized();
        uint result = fgRgb;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_contrast_raise(fgRgb & 0x00FFFFFFu, bgRgb & 0x00FFFFFFu, minimum, &result));
        return result & 0x00FFFFFFu;
    }

    public static double ContrastRatio(uint fgRgb, uint bgRgb)
    {
        GuiCoreNative.EnsureInitialized();
        double ratio = 1.0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_contrast_ratio(fgRgb & 0x00FFFFFFu, bgRgb & 0x00FFFFFFu, &ratio));
        return ratio;
    }

    public static GuiFitRect KittyImageFit(float boxX, float boxY, float boxW, float boxH,
        float srcW, float srcH, float scale)
    {
        GuiCoreNative.EnsureInitialized();
        GuiFitRect rect = default;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_kitty_image_fit(boxX, boxY, boxW, boxH, srcW, srcH, scale, &rect));
        return rect;
    }

    /// <summary>
    /// Evaluates newline-separated "from=to" rules for one physical modifier. Returns null
    /// when no rule applies (or native EMPTY); otherwise returns the effective modifier index.
    /// </summary>
    public static int? KeyRemapMatch(string rules, int fromModifier, bool right)
    {
        GuiCoreNative.EnsureInitialized();
        byte[] bytes = GuiCoreNative.Utf8Bytes(rules);
        fixed (byte* p = bytes)
        {
            int mapped = -1;
            int status = GuiCoreNative.gui_key_remap_match(p, (nuint)bytes.Length, fromModifier, right ? 1 : 0, &mapped);
            if (status == GuiCoreStatus.Empty) return null;
            GuiCoreNative.ThrowIfError(status);
            return mapped < 0 ? null : mapped;
        }
    }

    public static string HtmlFromPlain(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        byte[] input = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = input)
        {
            nint addr = (nint)p;
            nuint len = (nuint)input.Length;
            return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_clipboard_html_from_plain((byte*)addr, len, dst, cap, outLen));
        }
    }

    public static string TrimTrailingSpaces(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        byte[] input = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = input)
        {
            nint addr = (nint)p;
            nuint len = (nuint)input.Length;
            return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_clipboard_trim_trailing_spaces((byte*)addr, len, dst, cap, outLen));
        }
    }

    public static bool IsUnsafePaste(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        byte[] input = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = input)
        {
            int unsafePaste = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_clipboard_is_unsafe_paste(p, (nuint)input.Length, &unsafePaste));
            return unsafePaste != 0;
        }
    }

    public static string QuotePath(string path, int style)
    {
        ArgumentNullException.ThrowIfNull(path);
        byte[] input = GuiCoreNative.Utf8Bytes(path);
        fixed (byte* p = input)
        {
            nint addr = (nint)p;
            nuint len = (nuint)input.Length;
            return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_clipboard_quote_path((byte*)addr, len, style, dst, cap, outLen));
        }
    }

    public static string QuotePosixPath(string path) => QuotePath(path, GuiCoreConstants.QuotePosixShell);
    public static string QuoteWindowsPath(string path) => QuotePath(path, GuiCoreConstants.QuoteWindowsDouble);

    /// <summary>
    /// Installs a managed PNG decoder for Kitty image loading. Passing null unregisters it.
    /// The native decoder callback queries required RGBA length first (BUFFER_TOO_SMALL)
    /// and then writes pixels into the supplied buffer.
    /// </summary>
    public static void SetPngDecoder(IPngDecoder? decoder)
    {
        GuiCoreNative.EnsureInitialized();
        if (decoder == null)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_sys_set_png_decoder(null));
            if (s_pngDecoderHandle.IsAllocated) s_pngDecoderHandle.Free();
            return;
        }

        if (s_pngDecoderHandle.IsAllocated) s_pngDecoderHandle.Free();
        s_pngDecoderHandle = GCHandle.Alloc(decoder);
        var spec = new GuiPngDecoder
        {
            StructSize = (uint)sizeof(GuiPngDecoder),
            Userdata = GCHandle.ToIntPtr(s_pngDecoderHandle),
            Decode = (nint)(delegate* unmanaged[Cdecl]<nint, nint, nuint, uint*, uint*, byte*, nuint, nuint*, int>)&DecodePngCallback,
        };

        int status = GuiCoreNative.gui_sys_set_png_decoder(&spec);
        if (status != GuiCoreStatus.Ok)
        {
            s_pngDecoderHandle.Free();
            GuiCoreNative.ThrowIfError(status);
        }
    }

    [UnmanagedCallersOnly(CallConvs = new[] { typeof(CallConvCdecl) })]
    private static int DecodePngCallback(nint userdata, nint png, nuint pngLen,
        uint* outW, uint* outH, byte* rgbaDst, nuint rgbaCap, nuint* outRgbaLen)
    {
        try
        {
            if (userdata == 0 || png == 0 || pngLen > int.MaxValue) return GuiCoreStatus.InvalidArg;
            if (GCHandle.FromIntPtr(userdata).Target is not IPngDecoder decoder) return GuiCoreStatus.InvalidArg;

            byte[] pngBytes = new byte[(int)pngLen];
            new ReadOnlySpan<byte>((void*)png, (int)pngLen).CopyTo(pngBytes);
            if (!decoder.TryDecode(pngBytes, out byte[] rgba, out int width, out int height) ||
                rgba == null || width <= 0 || height <= 0)
                return GuiCoreStatus.Io;

            if (outW != null) *outW = (uint)width;
            if (outH != null) *outH = (uint)height;
            if (outRgbaLen != null) *outRgbaLen = (nuint)rgba.Length;

            if (rgbaDst == null || rgbaCap < (nuint)rgba.Length)
                return GuiCoreStatus.BufferTooSmall;

            new ReadOnlySpan<byte>(rgba).CopyTo(new Span<byte>(rgbaDst, rgba.Length));
            return GuiCoreStatus.Ok;
        }
        catch
        {
            return GuiCoreStatus.Io;
        }
    }
}
