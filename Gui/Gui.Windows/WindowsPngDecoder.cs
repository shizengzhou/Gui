using System;
using System.Threading.Tasks;
using Windows.Graphics.Imaging;
using Windows.Storage.Streams;

namespace Gui.Term;

/// <summary>PNG decoding through the Windows imaging stack for the Kitty graphics protocol.</summary>
internal sealed class WindowsPngDecoder : IPngDecoder
{
    public bool TryDecode(byte[] png, out byte[] rgba, out int width, out int height)
    {
        (byte[] Rgba, int Width, int Height)? decoded = Task
            .Run(() => DecodeAsync(png))
            .GetAwaiter()
            .GetResult();
        if (decoded is not { } image || image.Width <= 0 || image.Height <= 0)
        {
            rgba = System.Array.Empty<byte>();
            width = 0;
            height = 0;
            return false;
        }

        rgba = image.Rgba;
        width = image.Width;
        height = image.Height;
        return true;
    }

    /// <summary>
    /// Runs on the thread pool so the UI thread that is inside <c>vt_write</c> never has to
    /// pump the WinRT operation. The result is straight RGBA, row-major, four bytes per pixel.
    /// </summary>
    private static async Task<(byte[] Rgba, int Width, int Height)?> DecodeAsync(byte[] png)
    {
        try
        {
            using var stream = new InMemoryRandomAccessStream();
            using (IOutputStream output = stream.GetOutputStreamAt(0))
            using (var writer = new DataWriter(output))
            {
                writer.WriteBytes(png);
                await writer.StoreAsync();
                writer.DetachStream();
            }
            stream.Seek(0);

            BitmapDecoder decoder = await BitmapDecoder.CreateAsync(stream);
            using SoftwareBitmap bitmap = await decoder.GetSoftwareBitmapAsync(
                BitmapPixelFormat.Rgba8,
                BitmapAlphaMode.Straight,
                new BitmapTransform(),
                ExifOrientationMode.IgnoreExifOrientation,
                ColorManagementMode.DoNotColorManage);

            int width = bitmap.PixelWidth;
            int height = bitmap.PixelHeight;
            long length = (long)width * height * 4;
            if (length <= 0 || length > int.MaxValue) return null;

            var buffer = new Windows.Storage.Streams.Buffer((uint)length);
            bitmap.CopyToBuffer(buffer);
            using var reader = DataReader.FromBuffer(buffer);
            var rgba = new byte[(int)length];
            reader.ReadBytes(rgba);
            return (rgba, width, height);
        }
        catch (System.Exception error)
        {
            Diag.Warn("kitty.png", $"{error.GetType().Name}: {error.Message}");
            return null;
        }
    }
}
