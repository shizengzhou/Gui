using System;
using System.Runtime.InteropServices;
using System.Threading;

namespace Gui.Term;

/// <summary>
/// Process-wide PNG decoder for the Kitty graphics protocol. libghostty-vt stores images
/// itself but delegates PNG decoding to the embedder; the callback has to hand back RGBA
/// pixels allocated through the allocator the library passes in. The actual decoding is the
/// platform's <see cref="IPngDecoder"/>.
/// </summary>
internal static class KittyGraphics
{
    private static readonly Lock Gate = new();
    private static GhosttyNative.DecodePngFn? _decodePng;
    private static IPngDecoder? _decoder;
    private static bool _installed;

    /// <summary>
    /// Installs the PNG decoder once per process. The library reads the callback during
    /// <c>ghostty_terminal_vt_write</c>, so it must be set before any terminal is created.
    /// </summary>
    public static unsafe void Install(IPngDecoder decoder)
    {
        lock (Gate)
        {
            if (_installed) return;
            _installed = true;
            _decoder = decoder;

            byte kitty = 0;
            if (GhosttyNative.ghostty_build_info(GhosttyNative.BUILD_INFO_KITTY_GRAPHICS, &kitty)
                != GhosttyNative.SUCCESS || kitty == 0)
            {
                return;
            }

            _decodePng = DecodePng;
            IntPtr function = Marshal.GetFunctionPointerForDelegate(_decodePng);
            if (GhosttyNative.ghostty_sys_set(GhosttyNative.SYS_OPT_DECODE_PNG, (void*)function)
                != GhosttyNative.SUCCESS)
            {
                _decodePng = null;
                _decoder = null;
            }
        }
    }

    /// <summary>
    /// Decodes a PNG payload for the native library. The output struct starts zeroed; on
    /// success its pixel buffer is owned by the library and freed with the same allocator.
    /// </summary>
    [return: MarshalAs(UnmanagedType.U1)]
    private static unsafe bool DecodePng(IntPtr userdata, IntPtr allocator, IntPtr data, nuint dataLen,
        IntPtr output)
    {
        if (data == IntPtr.Zero || dataLen == 0 || dataLen > int.MaxValue || output == IntPtr.Zero)
            return false;

        byte[] png = new byte[(int)dataLen];
        Marshal.Copy(data, png, 0, png.Length);

        try
        {
            if (_decoder is null ||
                !_decoder.TryDecode(png, out byte[] rgba, out int width, out int height) ||
                width <= 0 || height <= 0)
            {
                return false;
            }

            // ghostty_alloc, not managed memory: the library frees this buffer itself.
            byte* pixels = (byte*)GhosttyNative.ghostty_alloc(allocator, (nuint)rgba.Length);
            if (pixels == null) return false;
            Marshal.Copy(rgba, 0, (IntPtr)pixels, rgba.Length);

            var result = (GhosttyNative.GhosttySysImage*)output;
            result->Width = (uint)width;
            result->Height = (uint)height;
            result->Data = (IntPtr)pixels;
            result->DataLen = (nuint)rgba.Length;
            return true;
        }
        catch (Exception error)
        {
            Diag.LogException("kitty.png", error);
            return false;
        }
    }
}
