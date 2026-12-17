using System;
using System.Numerics;
using System.Runtime.InteropServices;
using Microsoft.Graphics.Canvas;
using Vortice.Direct2D1;
using Vortice.DirectWrite;
using Vortice.Mathematics;
using WinRT;

namespace Gui.Term;

/// <summary>
/// DirectWrite text layout and drawing. Layouts are created against the collection in
/// <see cref="DirectWriteFonts"/>, so the bundled faces participate in shaping, ligatures and
/// fallback; drawing reuses Win2D's own Direct2D device context through the interop interface
/// Win2D exposes for custom effects, which keeps the terminal's single canvas, its clipping
/// and its DPI handling intact instead of introducing a second surface.
/// </summary>
internal static class DirectWriteText
{
    /// <summary>
    /// A run is never width-constrained: the terminal places every run on its own grid, and a
    /// layout's measured width is what the renderer uses for cell metrics.
    /// </summary>
    private const float Unbounded = 100000f;

    private static IDWriteFactory? _factory;

    /// <summary>The shared DirectWrite factory, the same instance the font probes use.</summary>
    private static IDWriteFactory Factory =>
        _factory ??= DWrite.DWriteCreateFactory<IDWriteFactory>(Vortice.DirectWrite.FactoryType.Shared);

    /// <summary>Builds a no-wrap format for the family, or null when DirectWrite rejects it.</summary>
    internal static IDWriteTextFormat? TryCreateFormat(string family, float size, ushort weight,
        bool italic, Windows.UI.Text.FontStretch stretch, string locale)
    {
        IntPtr collection = DirectWriteFonts.AddCollectionReference();
        if (collection == IntPtr.Zero) return null;

        try
        {
            // The projection owns the reference AddCollectionReference handed out.
            using IDWriteFontCollection fonts = new(collection);
            IDWriteTextFormat format = Factory.CreateTextFormat(
                family,
                fonts,
                (FontWeight)weight,
                italic ? FontStyle.Italic : FontStyle.Normal,
                (Vortice.DirectWrite.FontStretch)(int)stretch,
                size,
                locale);
            format.WordWrapping = WordWrapping.NoWrap;
            return format;
        }
        catch (Exception error)
        {
            Diag.Warn("text.dwrite", $"{family}: {error.GetType().Name}: {error.Message}");
            return null;
        }
    }

    /// <summary>Lays a run out with the format's face; null when the layout cannot be created.</summary>
    internal static IDWriteTextLayout? TryCreateLayout(string text, IDWriteTextFormat format)
    {
        if (text.Length == 0) return null;
        try
        {
            return Factory.CreateTextLayout(text, format, Unbounded, Unbounded);
        }
        catch (Exception error)
        {
            Diag.Debug("text.dwrite", $"{error.GetType().Name}: {error.Message}");
            return null;
        }
    }

    /// <summary>An empty typography object for "font-feature"; null when DirectWrite is unavailable.</summary>
    internal static IDWriteTypography? TryCreateTypography()
    {
        try
        {
            return Factory.CreateTypography();
        }
        catch (Exception error)
        {
            Diag.Debug("text.dwrite", $"{error.GetType().Name}: {error.Message}");
            return null;
        }
    }
}

/// <summary>
/// Draws DirectWrite text onto the Direct2D device context behind a Win2D drawing session.
/// Win2D exposes that context through ICanvasResourceWrapperNative, the same interop path its
/// own custom-effect samples use, so the text lands in the frame Win2D is composing.
/// </summary>
internal sealed partial class TextDrawSession : IDisposable
{
    /// <summary>ICanvasResourceWrapperNative, from Win2D's Microsoft.Graphics.Canvas.native.h.</summary>
    private static readonly Guid ResourceWrapperId = new("5F10688D-EA55-4D55-A3B0-4DDB55C0C20A");

    /// <summary>ID2D1DeviceContext, the interface Win2D's drawing session wraps.</summary>
    private static readonly Guid DeviceContextId = new("e8f7fe7a-191c-466d-ad95-975678bda998");

    private readonly ID2D1DeviceContext _context;
    private readonly ID2D1SolidColorBrush _brush;
    private Color4 _color;
    private bool _hasColor;

    private TextDrawSession(ID2D1DeviceContext context, ID2D1SolidColorBrush brush)
    {
        _context = context;
        _brush = brush;
    }

    /// <summary>
    /// Attaches to the session's device context, or returns null when the interop is not
    /// available (the caller then keeps Win2D's own text path as a fallback).
    /// </summary>
    public static TextDrawSession? TryCreate(CanvasDrawingSession session)
    {
        IntPtr wrapper = IntPtr.Zero;
        try
        {
            if (session is not IWinRTObject winrt) return null;

            // NativeObject is borrowed; QueryInterface takes its own reference below.
            IntPtr inspectable = winrt.NativeObject.ThisPtr;
            Guid wrapperId = ResourceWrapperId;
            if (Marshal.QueryInterface(inspectable, in wrapperId, out wrapper) < 0)
                return null;

            Guid contextId = DeviceContextId;
            if (GetNativeResource(wrapper, IntPtr.Zero, 0f, ref contextId, out IntPtr context) < 0 ||
                context == IntPtr.Zero)
                return null;

            // The wrapper owns the reference GetNativeResource handed out.
            var deviceContext = new ID2D1DeviceContext(context);
            try
            {
                ID2D1SolidColorBrush brush = deviceContext.CreateSolidColorBrush(
                    new Color4(0f, 0f, 0f, 1f), null);
                return new TextDrawSession(deviceContext, brush);
            }
            catch
            {
                deviceContext.Dispose();
                throw;
            }
        }
        catch (Exception error)
        {
            Diag.Warn("text.d2d", $"{error.GetType().Name}: {error.Message}");
            return null;
        }
        finally
        {
            if (wrapper != IntPtr.Zero) Marshal.Release(wrapper);
        }
    }

    /// <summary>Draws a laid-out run at a DIP position, in the given colour.</summary>
    public void Draw(IDWriteTextLayout layout, float x, float y, Windows.UI.Color color)
    {
        SetColor(color);
        _context.DrawTextLayout(new Vector2(x, y), layout, _brush, DrawTextOptions.EnableColorFont);
    }

    /// <summary>Draws a laid-out run under a D2D world transform, for glyphs fitted to a cell.</summary>
    public void Draw(IDWriteTextLayout layout, Matrix3x2 transform, Windows.UI.Color color)
    {
        SetColor(color);
        Matrix3x2 previous = _context.Transform;
        _context.Transform = transform;
        try
        {
            _context.DrawTextLayout(Vector2.Zero, layout, _brush, DrawTextOptions.EnableColorFont);
        }
        finally
        {
            _context.Transform = previous;
        }
    }

    private void SetColor(Windows.UI.Color color)
    {
        var value = new Color4(color.R / 255f, color.G / 255f, color.B / 255f, color.A / 255f);
        if (_hasColor && value.R == _color.R && value.G == _color.G &&
            value.B == _color.B && value.A == _color.A)
            return;
        _brush.Color = value;
        _color = value;
        _hasColor = true;
    }

    public void Dispose()
    {
        _brush.Dispose();
        _context.Dispose();
    }

    /// <summary>ICanvasResourceWrapperNative::GetNativeResource, slot 3 after IUnknown.</summary>
    private static int GetNativeResource(IntPtr wrapper, IntPtr device, float dpi, ref Guid iid,
        out IntPtr resource) =>
        Call<GetNativeResourceFn>(wrapper, 3)(wrapper, device, dpi, ref iid, out resource);

    private static T Call<T>(IntPtr instance, int slot) where T : Delegate
    {
        IntPtr vtable = Marshal.ReadIntPtr(instance);
        IntPtr method = Marshal.ReadIntPtr(vtable, slot * IntPtr.Size);
        return Marshal.GetDelegateForFunctionPointer<T>(method);
    }

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetNativeResourceFn(IntPtr self, IntPtr device, float dpi, ref Guid iid,
        out IntPtr resource);
}
