using System.Runtime.InteropServices;

namespace Gui.Term.Native;

/// <summary>Status codes returned by the guicore C ABI (mirrors GuiStatus in gui_core.h).</summary>
public static class GuiCoreStatus
{
    public const int Ok = 0;
    public const int Empty = 1;
    public const int BufferTooSmall = 2;
    public const int InvalidArg = 3;
    public const int InvalidHandle = 4;
    public const int Unsupported = 5;
    public const int Io = 6;
    public const int Panic = 7;
    public const int Ghostty = 8;
    public const int Pending = 9;
}

/// <summary>Bit flags and small numeric constants defined by gui_core.h.</summary>
public static class GuiCoreConstants
{
    public const uint AbiVersion = 1;
    public const ulong HandleNone = ulong.MaxValue;
    public static readonly nuint ConfigIndexLast = nuint.MaxValue;

    public const uint ThemeFlagCursor = 1u << 0;
    public const uint ThemeFlagSelectionBg = 1u << 1;
    public const uint ThemeFlagSelectionFg = 1u << 2;

    public const int CursorStyleDefault = 0;
    public const int CursorStyleBar = 1;
    public const int CursorStyleBlock = 2;
    public const int CursorStyleUnderline = 3;
    public const int CursorStyleBlockHollow = 4;

    public const uint CursorVisible = 1u << 0;
    public const uint CursorInViewport = 1u << 1;
    public const uint CursorWideTail = 1u << 2;
    public const uint CursorBlinking = 1u << 3;
    public const uint CursorHasColor = 1u << 4;
    public const uint CursorPasswordInput = 1u << 5;

    public const uint RowWrap = 1u << 0;
    public const uint RowWrapContinuation = 1u << 1;
    public const uint RowSelected = 1u << 2;
    public const uint RowPrompt = 1u << 3;

    public const uint CellBold = 1u << 0;
    public const uint CellItalic = 1u << 1;
    public const uint CellFaint = 1u << 2;
    public const uint CellBlink = 1u << 3;
    public const uint CellInvisible = 1u << 4;
    public const uint CellStrikethrough = 1u << 5;
    public const uint CellOverline = 1u << 6;
    public const uint CellUnderlineMask = 7u << 8;
    public const int CellUnderlineShift = 8;
    public const uint CellHasBg = 1u << 11;
    public const uint CellHasFg = 1u << 12;
    public const uint CellHasUnderlineColor = 1u << 13;
    public const uint CellSelected = 1u << 14;
    public const uint CellSearchMatch = 1u << 15;
    public const uint CellSearchSelected = 1u << 16;
    public const uint CellHasLink = 1u << 17;
    public const uint CellInverseResolved = 1u << 18;

    public const int ModifierCtrl = 0;
    public const int ModifierAlt = 1;
    public const int ModifierShift = 2;
    public const int ModifierSuper = 3;

    public const int QuotePosixShell = 0;
    public const int QuoteWindowsDouble = 1;

    public const uint KeyActionRelease = 0;
    public const uint KeyActionPress = 1;
    public const uint KeyActionRepeat = 2;

    public const int WideNarrow = 0;
    public const int WideWide = 1;
    public const int WideSpacerTail = 2;
    public const int WideSpacerHead = 3;
    public const int WIDE_NARROW = 0;
    public const int WIDE_WIDE = 1;
    public const int WIDE_SPACER_TAIL = 2;
    public const int WIDE_SPACER_HEAD = 3;

    public const int MODS_SHIFT = 1 << 0;
    public const int MODS_CTRL = 1 << 1;
    public const int MODS_ALT = 1 << 2;
    public const int MODS_SUPER = 1 << 3;
    public const int MODS_CAPS_LOCK = 1 << 4;
    public const int MODS_NUM_LOCK = 1 << 5;

    public const int KITTY_KEY_REPORT_EVENTS = 1 << 1;
    public const int KITTY_KEY_REPORT_ALL = 1 << 3;

    public const int MOUSE_ACTION_PRESS = 0;
    public const int MOUSE_ACTION_RELEASE = 1;
    public const int MOUSE_ACTION_MOTION = 2;
    public const int MOUSE_BUTTON_LEFT = 1;
    public const int MOUSE_BUTTON_RIGHT = 2;
    public const int MOUSE_BUTTON_MIDDLE = 3;
    public const int MOUSE_BUTTON_FOUR = 4;
    public const int MOUSE_BUTTON_FIVE = 5;

    public const int KEY_ACTION_RELEASE = 0;
    public const int KEY_ACTION_PRESS = 1;
    public const int KEY_ACTION_REPEAT = 2;
    public const int FORMAT_PLAIN = 0;
    public const int FORMAT_VT = 1;
    public const int ImageLayerBelowBackground = 0;
    public const int ImageLayerBelowText = 1;
    public const int ImageLayerAboveText = 2;

    public const uint EventOutputDirty = 1;
    public const uint EventTitleChanged = 2;
    public const uint EventPwdChanged = 3;
    public const uint EventBell = 4;
    public const uint EventExited = 5;
    public const uint EventSemanticPrompt = 6;
    public const uint EventClipboardWrite = 7;
    public const uint EventCommandFinished = 8;
    public const uint EventProgress = 9;
    public const uint EventDesktopNotification = 10;
    public const uint EventProgramStatus = 11;
    public const uint EventResizeWindow = 12;
    public const uint EventReset = 14;

    public const uint FormatPlain = 0;
    public const uint FormatVt = 1;
}

[StructLayout(LayoutKind.Sequential)]
public unsafe struct GuiTheme
{
    public uint StructSize;
    public uint Fg;
    public uint Bg;
    public uint Cursor;
    public uint Flags;
    public uint SelectionBg;
    public uint SelectionFg;
    public fixed uint Palette[256];

    public static GuiTheme Create() => new() { StructSize = (uint)sizeof(GuiTheme) };
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiScrollbar
{
    public ulong Total;
    public ulong Offset;
    public ulong Len;
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiFrameRow
{
    public int ViewportY;
    public uint Dirty;
    public uint Flags;
    public uint Reserved;
    public ulong RowId;
    public ulong Hash;
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiFrameCell
{
    public uint GraphemeOffset;
    public uint GraphemeLen;
    public uint FgRgb;
    public uint BgRgb;
    public uint UnderlineRgb;
    public uint StyleFlags;
    public uint CellWidth;
    public uint HyperlinkId;
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiImagePlacement
{
    public ulong ImageId;
    public ulong Generation;
    public uint Protocol;
    public uint Layer;
    public int Z;
    public uint PlacementId;
    public int KittyKind;
    public int ViewportCol;
    public int ViewportRow;
    public uint GridCols;
    public uint GridRows;
    public uint OffsetX;
    public uint OffsetY;
    public uint PixelW;
    public uint PixelH;
    public uint SourceX;
    public uint SourceY;
    public uint SourceW;
    public uint SourceH;
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiFrameView
{
    public uint StructSize;
    public uint AbiVersion;
    public uint Dirty;
    public uint Flags;
    public ushort Cols;
    public ushort Rows;
    public ushort CursorX;
    public ushort CursorY;
    public uint CursorStyle;
    public uint CursorFlags;
    public uint DefaultBg;
    public uint DefaultFg;
    public uint CursorColor;
    public ulong ScrollbarTotal;
    public ulong ScrollbarOffset;
    public ulong ScrollbarLen;
    public ulong Revision;
    public ulong SelectionHash;
    public ulong SearchTotal;
    public ulong SearchSelected;
    public nuint RowCount;
    public nuint CellCount;
    public nuint StringsLen;
    public nuint ImageCount;
    public nint RowsPtr;
    public nint CellsPtr;
    public nint StringsPtr;
    public nint ImagesPtr;
}

[StructLayout(LayoutKind.Sequential)]
internal struct GuiEvent
{
    public uint Kind;
    public uint Flags;
    public long A;
    public long B;
    public uint TitleOffset;
    public uint TitleLen;
    public uint BodyOffset;
    public uint BodyLen;
}

[StructLayout(LayoutKind.Sequential)]
internal struct GuiEventsView
{
    public uint StructSize;
    public uint Count;
    public ulong Dropped;
    public nuint StringsLen;
    public nint EventsPtr;
    public nint StringsPtr;
}

[StructLayout(LayoutKind.Sequential)]
internal struct GuiCallbacks
{
    public uint StructSize;
    public uint Version;
    public nint Userdata;
    public nint OnWake;
    public nint WriteOutput;
}

[StructLayout(LayoutKind.Sequential)]
internal unsafe struct GuiPngDecoder
{
    public uint StructSize;
    public nint Userdata;
    public nint Decode;
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiFitRect
{
    public float X;
    public float Y;
    public float Width;
    public float Height;
}
