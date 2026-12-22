using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;

namespace Gui.Term;

/// <summary>
/// Extracts the shell executable's own icon (PowerShell blue icon, cmd icon, ...) with the
/// Windows shell/GDI APIs. The icon is used exactly as Windows supplies it: a theme change
/// must not recolor or re-render it. Pixels are cached per executable; turning them into a
/// XAML image source is the UI's job.
/// </summary>
internal sealed class WindowsShellIconProvider : IShellIconProvider
{
    private static readonly Lock Gate = new();
    private static readonly Dictionary<string, IconPixels?> PixelCache = new();

    /// <summary>
    /// Extraction in flight per executable. Two panes of the same shell ask at the same time,
    /// so the second caller must await the first one's result instead of reading a
    /// "not extracted yet" null and giving up on the icon.
    /// </summary>
    private static readonly Dictionary<string, Task<IconPixels?>> Pending = new();

    public async Task<IconPixels?> GetAsync(string executable)
    {
        if (string.IsNullOrEmpty(executable)) return null;

        string key = executable.ToLowerInvariant();
        Task<IconPixels?> extraction;
        bool owner = false;
        lock (Gate)
        {
            if (!PixelCache.TryGetValue(key, out IconPixels? known))
            {
                if (!Pending.TryGetValue(key, out extraction!))
                {
                    extraction = Task.Run(() => Extract(executable));
                    Pending[key] = extraction;
                    owner = true;
                }
            }
            else
            {
                extraction = Task.FromResult(known);
            }
        }

        IconPixels? pixels = await extraction;
        if (owner)
        {
            lock (Gate)
            {
                PixelCache[key] = pixels;
                Pending.Remove(key);
            }
        }
        return pixels;
    }

    private static IconPixels? Extract(string executable)
    {
        // A command line may carry a forward-slash path ("C:/Program Files/Git/bin/bash.exe");
        // ExtractIconEx and SHGetFileInfo only accept the Win32 spelling.
        executable = executable.Replace('/', '\\');

        IntPtr icon = IntPtr.Zero;
        IntPtr small = IntPtr.Zero;

        // ExtractIconEx reads the image's own resources and is the reliable path for packaged
        // executables; SHGetFileInfo can answer with an empty handle in some shells.
        if (ExtractIconEx(executable, 0, out IntPtr large, out small, 1) > 0 && large != IntPtr.Zero)
        {
            icon = large;
            if (small != IntPtr.Zero) DestroyIcon(small);
        }
        else
        {
            var info = new SHFILEINFO();
            if (SHGetFileInfo(executable, FILE_ATTRIBUTE_NORMAL, ref info, (uint)Marshal.SizeOf<SHFILEINFO>(),
                    SHGFI_ICON | SHGFI_LARGEICON) != IntPtr.Zero && info.hIcon != IntPtr.Zero)
            {
                icon = info.hIcon;
            }
        }
        if (icon == IntPtr.Zero)
        {
            Diag.Warn("shell-icon", $"no icon handle for '{executable}'");
            return null;
        }

        IntPtr colorBitmap = IntPtr.Zero;
        IntPtr maskBitmap = IntPtr.Zero;
        IntPtr dc = IntPtr.Zero;
        try
        {
            if (!GetIconInfo(icon, out ICONINFO iconInfo) || iconInfo.hbmColor == IntPtr.Zero)
            {
                Diag.Warn("shell-icon", "GetIconInfo returned no color bitmap");
                return null;
            }
            colorBitmap = iconInfo.hbmColor;
            maskBitmap = iconInfo.hbmMask;

            var bitmap = new BITMAP();
            if (GetObject(colorBitmap, Marshal.SizeOf<BITMAP>(), ref bitmap) == 0)
            {
                Diag.Warn("shell-icon", "GetObject failed on the icon bitmap");
                return null;
            }

            int width = bitmap.bmWidth;
            int height = bitmap.bmHeight;
            if (width <= 0 || height <= 0 || width > 512 || height > 512)
            {
                Diag.Warn("shell-icon", $"unexpected icon size {width}x{height}");
                return null;
            }

            var pixels = new byte[width * height * 4];
            var header = new BITMAPINFO
            {
                bmiHeader = new BITMAPINFOHEADER
                {
                    biSize = (uint)Marshal.SizeOf<BITMAPINFOHEADER>(),
                    biWidth = width,
                    biHeight = -height, // top-down
                    biPlanes = 1,
                    biBitCount = 32,
                    biCompression = BI_RGB,
                },
            };

            dc = CreateCompatibleDC(IntPtr.Zero);
            if (dc == IntPtr.Zero) return null;
            if (GetDIBits(dc, colorBitmap, 0, (uint)height, pixels, ref header, DIB_RGB_COLORS) == 0)
            {
                Diag.Warn("shell-icon", "GetDIBits failed");
                return null;
            }

            bool anyAlpha = false;
            for (int i = 3; i < pixels.Length; i += 4)
            {
                if (pixels[i] != 0) { anyAlpha = true; break; }
            }

            if (!anyAlpha && maskBitmap != IntPtr.Zero)
            {
                // 1bpp mask: transparent where the mask is set.
                var mask = new byte[width * height * 4];
                var maskHeader = header;
                if (GetDIBits(dc, maskBitmap, 0, (uint)height, mask, ref maskHeader, DIB_RGB_COLORS) != 0)
                {
                    for (int i = 0; i < pixels.Length; i += 4)
                    {
                        bool transparent = mask[i] != 0 || mask[i + 1] != 0 || mask[i + 2] != 0;
                        pixels[i + 3] = (byte)(transparent ? 0 : 255);
                    }
                }
            }

            return new IconPixels { Pixels = pixels, Width = width, Height = height };
        }
        catch
        {
            return null;
        }
        finally
        {
            if (colorBitmap != IntPtr.Zero) DeleteObject(colorBitmap);
            if (maskBitmap != IntPtr.Zero) DeleteObject(maskBitmap);
            if (dc != IntPtr.Zero) DeleteDC(dc);
            DestroyIcon(icon);
        }
    }

    private const uint FILE_ATTRIBUTE_NORMAL = 0x80;
    private const uint SHGFI_ICON = 0x000000100;
    private const uint SHGFI_LARGEICON = 0x000000000;
    private const uint DIB_RGB_COLORS = 0;
    private const uint BI_RGB = 0;

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct SHFILEINFO
    {
        public IntPtr hIcon;
        public int iIcon;
        public uint dwAttributes;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
        public string szDisplayName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)]
        public string szTypeName;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ICONINFO
    {
        public int fIcon;
        public uint xHotspot;
        public uint yHotspot;
        public IntPtr hbmMask;
        public IntPtr hbmColor;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct BITMAP
    {
        public int bmType;
        public int bmWidth;
        public int bmHeight;
        public int bmWidthBytes;
        public ushort bmPlanes;
        public ushort bmBitsPixel;
        public IntPtr bmBits;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct BITMAPINFOHEADER
    {
        public uint biSize;
        public int biWidth;
        public int biHeight;
        public ushort biPlanes;
        public ushort biBitCount;
        public uint biCompression;
        public uint biSizeImage;
        public int biXPelsPerMeter;
        public int biYPelsPerMeter;
        public uint biClrUsed;
        public uint biClrImportant;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct BITMAPINFO
    {
        public BITMAPINFOHEADER bmiHeader;
        public uint bmiColors;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SHGetFileInfo(string path, uint attributes, ref SHFILEINFO info, uint infoSize, uint flags);

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern uint ExtractIconEx(string file, int index, out IntPtr large, out IntPtr small, uint count);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetIconInfo(IntPtr icon, out ICONINFO info);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DestroyIcon(IntPtr icon);

    [DllImport("gdi32.dll", SetLastError = true)]
    private static extern int GetObject(IntPtr handle, int size, ref BITMAP bitmap);

    [DllImport("gdi32.dll", SetLastError = true)]
    private static extern IntPtr CreateCompatibleDC(IntPtr dc);

    [DllImport("gdi32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DeleteDC(IntPtr dc);

    [DllImport("gdi32.dll", SetLastError = true)]
    private static extern int GetDIBits(IntPtr dc, IntPtr bitmap, uint start, uint lines, byte[] bits, ref BITMAPINFO info, uint usage);

    [DllImport("gdi32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DeleteObject(IntPtr handle);
}
