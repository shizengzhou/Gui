using System;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Threading;

namespace Gui.Term.Native;

/// <summary>
/// Process-wide PNG decoder installed into the Rust core for the Kitty graphics protocol.
/// The platform supplies <see cref="IPngDecoder"/>; this bridge adapts it to the C ABI.
/// </summary>
internal static unsafe class GuiCorePngDecoder
{
    private static readonly Lock Gate = new();
    private static IPngDecoder? _decoder;
    private static bool _installed;

    public static void Install(IPngDecoder decoder)
    {
        lock (Gate)
        {
            if (_installed) return;
            _installed = true;
            _decoder = decoder;

            var registration = new GuiPngDecoder
            {
                StructSize = (uint)sizeof(GuiPngDecoder),
                Userdata = 0,
                Decode = (nint)(delegate* unmanaged[Cdecl]<nint, byte*, nuint, uint*, uint*, byte*, nuint, nuint*, int>)&DecodeCallback,
            };
            try
            {
                GuiCoreNative.ThrowIfError(GuiCoreNative.gui_sys_set_png_decoder(&registration));
            }
            catch
            {
                _installed = false;
                _decoder = null;
                throw;
            }
        }
    }

    [UnmanagedCallersOnly(CallConvs = new[] { typeof(CallConvCdecl) })]
    private static int DecodeCallback(
        nint userdata,
        byte* png,
        nuint pngLen,
        uint* outW,
        uint* outH,
        byte* rgbaDst,
        nuint rgbaCap,
        nuint* outRgbaLen)
    {
        if (png == null || pngLen == 0 || pngLen > int.MaxValue || outW == null || outH == null || outRgbaLen == null)
            return 3;
        if (_decoder is null) return 6;

        try
        {
            byte[] input = new byte[(int)pngLen];
            new ReadOnlySpan<byte>(png, input.Length).CopyTo(input);
            if (!_decoder.TryDecode(input, out byte[] rgba, out int width, out int height) ||
                width <= 0 || height <= 0)
            {
                return 6;
            }

            long byteCount = (long)width * height * 4;
            if (byteCount <= 0 || byteCount > int.MaxValue || rgba.Length < byteCount)
                return 6;
            *outW = (uint)width;
            *outH = (uint)height;
            *outRgbaLen = (nuint)byteCount;
            if (rgbaDst == null) return 0;
            if (rgbaCap < (nuint)byteCount) return 2;
            Marshal.Copy(rgba, 0, (IntPtr)rgbaDst, (int)byteCount);
            return 0;
        }
        catch (Exception error)
        {
            Diag.LogException("kitty.png", error);
            return 6;
        }
    }
}
