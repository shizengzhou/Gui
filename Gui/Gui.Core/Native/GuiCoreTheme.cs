namespace Gui.Term.Native;

/// <summary>Managed convenience wrapper for a terminal color scheme and 256-color palette.</summary>
public sealed class GuiCoreTheme
{
    public uint Fg { get; set; }
    public uint Bg { get; set; }
    public uint Cursor { get; set; }
    public uint Flags { get; set; }
    public uint SelectionBg { get; set; }
    public uint SelectionFg { get; set; }
    public uint[] Palette { get; } = new uint[256];

    public unsafe GuiTheme ToNative()
    {
        var native = GuiTheme.Create();
        native.Fg = Fg & 0x00FFFFFFu;
        native.Bg = Bg & 0x00FFFFFFu;
        native.Cursor = Cursor & 0x00FFFFFFu;
        native.Flags = Flags;
        native.SelectionBg = SelectionBg & 0x00FFFFFFu;
        native.SelectionFg = SelectionFg & 0x00FFFFFFu;
        for (int i = 0; i < 256; i++)
            native.Palette[i] = Palette[i] & 0x00FFFFFFu;
        return native;
    }
}

/// <summary>A managed copy of one native session event and its decoded strings.</summary>
public readonly record struct GuiCoreEventRecord(uint Kind, uint Flags, long A, long B, string Title, string Body);
