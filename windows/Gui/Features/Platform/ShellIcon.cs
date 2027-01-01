using System;
using System.Collections.Generic;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Threading.Tasks;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;

namespace Gui.Term;

/// <summary>
/// WinUI image source for the shell executable's own icon (PowerShell blue icon, cmd icon,
/// ...) for the pane header and the tab chip. The OS supplies the pixels through the injected
/// platform <see cref="IShellIconProvider"/>; a theme change must not recolor or re-render
/// them. Turning pixels into a XAML image source is UI-thread affine.
/// </summary>
internal static class ShellIcon
{
    // ImageSource instances are UI-thread affine, so this cache has no lock.
    private static readonly Dictionary<string, ImageSource?> SourceCache = new();

    /// <summary>
    /// The icon if this process already decoded it. A pane whose icon finished before its tab
    /// chip existed has no notification left to send, so the chip asks for the cached one
    /// instead of falling back to the generic glyph.
    /// </summary>
    public static ImageSource? TryGetCached(string executable)
    {
        if (string.IsNullOrEmpty(executable)) return null;
        return SourceCache.TryGetValue(executable.ToLowerInvariant(), out ImageSource? cached) ? cached : null;
    }

    public static async Task<ImageSource?> GetAsync(string executable)
    {
        if (string.IsNullOrEmpty(executable)) return null;

        string key = executable.ToLowerInvariant();
        if (SourceCache.TryGetValue(key, out ImageSource? cached)) return cached;

        IconPixels? pixels = await App.Platform.Icons.GetAsync(executable);
        if (pixels is null) return null;

        ImageSource? source = CreateSource(pixels);
        SourceCache[key] = source;
        return source;
    }

    /// <summary>Must run on the UI thread.</summary>
    ///
    /// Copies the premultiplied pixels straight into a WriteableBitmap. Native AOT fails fast
    /// inside the SoftwareBitmap → BitmapEncoder → BitmapImage.SetSourceAsync chain, and none
    /// of it is needed to show a 32-bit icon.
    private static ImageSource? CreateSource(IconPixels pixels)
    {
        try
        {
            // XAML's WriteableBitmap takes premultiplied BGRA, so premultiply the icon.
            var premultiplied = new byte[pixels.Pixels.Length];
            for (int i = 0; i < pixels.Pixels.Length; i += 4)
            {
                int a = pixels.Pixels[i + 3];
                premultiplied[i] = (byte)(pixels.Pixels[i] * a / 255);
                premultiplied[i + 1] = (byte)(pixels.Pixels[i + 1] * a / 255);
                premultiplied[i + 2] = (byte)(pixels.Pixels[i + 2] * a / 255);
                premultiplied[i + 3] = (byte)a;
            }

            var bitmap = new WriteableBitmap(pixels.Width, pixels.Height);
            WindowsRuntimeBufferExtensions.CopyTo(premultiplied, bitmap.PixelBuffer);
            bitmap.Invalidate();
            return bitmap;
        }
        catch (Exception error)
        {
            Diag.LogException("ShellIcon.Encode", error);
            return null;
        }
    }
}
