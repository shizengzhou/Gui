using System;
using System.Runtime.InteropServices;
using Gui.Term.Native;

namespace Gui.CoreNativeSmoke;

/// <summary>
/// Expected sizes and field offsets derived independently with
/// `clang -Xclang -fdump-record-layouts-complete` on native/include/gui_core.h
/// (64-bit LP64/LLP64 ABI: size_t and pointers are 8 bytes, align 8).
/// </summary>
internal static class LayoutChecks
{
    public static void VerifyAll()
    {
        Require(IntPtr.Size == 8, "Layout smoke table expects a 64-bit process.");

        Size<GuiTheme>(1052);
        Off<GuiTheme>(nameof(GuiTheme.StructSize), 0);
        Off<GuiTheme>(nameof(GuiTheme.Fg), 4);
        Off<GuiTheme>(nameof(GuiTheme.Bg), 8);
        Off<GuiTheme>(nameof(GuiTheme.Cursor), 12);
        Off<GuiTheme>(nameof(GuiTheme.Flags), 16);
        Off<GuiTheme>(nameof(GuiTheme.SelectionBg), 20);
        Off<GuiTheme>(nameof(GuiTheme.SelectionFg), 24);
        Off<GuiTheme>(nameof(GuiTheme.Palette), 28);

        Size<GuiScrollbar>(24);
        Off<GuiScrollbar>(nameof(GuiScrollbar.Total), 0);
        Off<GuiScrollbar>(nameof(GuiScrollbar.Offset), 8);
        Off<GuiScrollbar>(nameof(GuiScrollbar.Len), 16);

        Size<GuiFrameRow>(32);
        Off<GuiFrameRow>(nameof(GuiFrameRow.ViewportY), 0);
        Off<GuiFrameRow>(nameof(GuiFrameRow.Dirty), 4);
        Off<GuiFrameRow>(nameof(GuiFrameRow.Flags), 8);
        Off<GuiFrameRow>(nameof(GuiFrameRow.Reserved), 12);
        Off<GuiFrameRow>(nameof(GuiFrameRow.RowId), 16);
        Off<GuiFrameRow>(nameof(GuiFrameRow.Hash), 24);

        Size<GuiFrameCell>(32);
        Off<GuiFrameCell>(nameof(GuiFrameCell.GraphemeOffset), 0);
        Off<GuiFrameCell>(nameof(GuiFrameCell.GraphemeLen), 4);
        Off<GuiFrameCell>(nameof(GuiFrameCell.FgRgb), 8);
        Off<GuiFrameCell>(nameof(GuiFrameCell.BgRgb), 12);
        Off<GuiFrameCell>(nameof(GuiFrameCell.UnderlineRgb), 16);
        Off<GuiFrameCell>(nameof(GuiFrameCell.StyleFlags), 20);
        Off<GuiFrameCell>(nameof(GuiFrameCell.CellWidth), 24);
        Off<GuiFrameCell>(nameof(GuiFrameCell.HyperlinkId), 28);

        Size<GuiImagePlacement>(88);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.ImageId), 0);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.Generation), 8);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.Protocol), 16);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.Layer), 20);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.Z), 24);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.PlacementId), 28);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.KittyKind), 32);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.ViewportCol), 36);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.ViewportRow), 40);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.GridCols), 44);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.GridRows), 48);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.OffsetX), 52);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.OffsetY), 56);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.PixelW), 60);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.PixelH), 64);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.SourceX), 68);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.SourceY), 72);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.SourceW), 76);
        Off<GuiImagePlacement>(nameof(GuiImagePlacement.SourceH), 80);

        Size<GuiFrameView>(168);
        Off<GuiFrameView>(nameof(GuiFrameView.StructSize), 0);
        Off<GuiFrameView>(nameof(GuiFrameView.AbiVersion), 4);
        Off<GuiFrameView>(nameof(GuiFrameView.Dirty), 8);
        Off<GuiFrameView>(nameof(GuiFrameView.Flags), 12);
        Off<GuiFrameView>(nameof(GuiFrameView.Cols), 16);
        Off<GuiFrameView>(nameof(GuiFrameView.Rows), 18);
        Off<GuiFrameView>(nameof(GuiFrameView.CursorX), 20);
        Off<GuiFrameView>(nameof(GuiFrameView.CursorY), 22);
        Off<GuiFrameView>(nameof(GuiFrameView.CursorStyle), 24);
        Off<GuiFrameView>(nameof(GuiFrameView.CursorFlags), 28);
        Off<GuiFrameView>(nameof(GuiFrameView.DefaultBg), 32);
        Off<GuiFrameView>(nameof(GuiFrameView.DefaultFg), 36);
        Off<GuiFrameView>(nameof(GuiFrameView.CursorColor), 40);
        Off<GuiFrameView>(nameof(GuiFrameView.ScrollbarTotal), 48);
        Off<GuiFrameView>(nameof(GuiFrameView.ScrollbarOffset), 56);
        Off<GuiFrameView>(nameof(GuiFrameView.ScrollbarLen), 64);
        Off<GuiFrameView>(nameof(GuiFrameView.Revision), 72);
        Off<GuiFrameView>(nameof(GuiFrameView.SelectionHash), 80);
        Off<GuiFrameView>(nameof(GuiFrameView.SearchTotal), 88);
        Off<GuiFrameView>(nameof(GuiFrameView.SearchSelected), 96);
        Off<GuiFrameView>(nameof(GuiFrameView.RowCount), 104);
        Off<GuiFrameView>(nameof(GuiFrameView.CellCount), 112);
        Off<GuiFrameView>(nameof(GuiFrameView.StringsLen), 120);
        Off<GuiFrameView>(nameof(GuiFrameView.ImageCount), 128);
        Off<GuiFrameView>(nameof(GuiFrameView.RowsPtr), 136);
        Off<GuiFrameView>(nameof(GuiFrameView.CellsPtr), 144);
        Off<GuiFrameView>(nameof(GuiFrameView.StringsPtr), 152);
        Off<GuiFrameView>(nameof(GuiFrameView.ImagesPtr), 160);

        Size<GuiEvent>(40);
        Off<GuiEvent>(nameof(GuiEvent.Kind), 0);
        Off<GuiEvent>(nameof(GuiEvent.Flags), 4);
        Off<GuiEvent>(nameof(GuiEvent.A), 8);
        Off<GuiEvent>(nameof(GuiEvent.B), 16);
        Off<GuiEvent>(nameof(GuiEvent.TitleOffset), 24);
        Off<GuiEvent>(nameof(GuiEvent.TitleLen), 28);
        Off<GuiEvent>(nameof(GuiEvent.BodyOffset), 32);
        Off<GuiEvent>(nameof(GuiEvent.BodyLen), 36);

        Size<GuiEventsView>(40);
        Off<GuiEventsView>(nameof(GuiEventsView.StructSize), 0);
        Off<GuiEventsView>(nameof(GuiEventsView.Count), 4);
        Off<GuiEventsView>(nameof(GuiEventsView.Dropped), 8);
        Off<GuiEventsView>(nameof(GuiEventsView.StringsLen), 16);
        Off<GuiEventsView>(nameof(GuiEventsView.EventsPtr), 24);
        Off<GuiEventsView>(nameof(GuiEventsView.StringsPtr), 32);

        Size<GuiCallbacks>(32);
        Off<GuiCallbacks>(nameof(GuiCallbacks.StructSize), 0);
        Off<GuiCallbacks>(nameof(GuiCallbacks.Version), 4);
        Off<GuiCallbacks>(nameof(GuiCallbacks.Userdata), 8);
        Off<GuiCallbacks>(nameof(GuiCallbacks.OnWake), 16);
        Off<GuiCallbacks>(nameof(GuiCallbacks.WriteOutput), 24);

        Size<GuiPngDecoder>(24);
        Off<GuiPngDecoder>(nameof(GuiPngDecoder.StructSize), 0);
        Off<GuiPngDecoder>(nameof(GuiPngDecoder.Userdata), 8);
        Off<GuiPngDecoder>(nameof(GuiPngDecoder.Decode), 16);

        Size<GuiFitRect>(16);
        Off<GuiFitRect>(nameof(GuiFitRect.X), 0);
        Off<GuiFitRect>(nameof(GuiFitRect.Y), 4);
        Off<GuiFitRect>(nameof(GuiFitRect.Width), 8);
        Off<GuiFitRect>(nameof(GuiFitRect.Height), 12);
    }

    private static void Size<T>(int expected) where T : struct
    {
        int actual = Marshal.SizeOf<T>();
        Require(expected == actual, $"sizeof({typeof(T).Name}): expected {expected}, got {actual}.");
    }

    private static void Off<T>(string fieldName, int expected) where T : struct
    {
        int actual = Marshal.OffsetOf<T>(fieldName).ToInt32();
        Require(expected == actual, $"offset {typeof(T).Name}.{fieldName}: expected {expected}, got {actual}.");
    }

    internal static void Require(bool condition, string message)
    {
        if (!condition) throw new InvalidOperationException(message);
    }
}
