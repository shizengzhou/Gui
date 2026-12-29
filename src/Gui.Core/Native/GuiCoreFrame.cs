using System;
using System.Text;
using System.Threading;

namespace Gui.Term.Native;

/// <summary>
/// An immutable terminal frame snapshot independent of the session's lifetime. Disposing the
/// session does not invalidate already acquired frames, but the frame itself must stay alive
/// for as long as any span or row/cell view read from it is used.
/// </summary>
public sealed unsafe class GuiCoreFrame : IDisposable
{
    private ulong _handle;
    private bool _hasView;
    private GuiFrameView _view;

    internal GuiCoreFrame(ulong handle)
    {
        _handle = handle;
    }

    public ulong NativeHandle => Volatile.Read(ref _handle);

    /// <summary>
    /// Raw view pointers are scoped to this frame's lifetime and are only
    /// exposed to in-repository consumers that keep the frame alive while
    /// drawing. External callers read copied values through Rows/Cells/Strings.
    /// </summary>
    internal GuiFrameView View
    {
        get
        {
            EnsureView();
            return _view;
        }
    }

    public ushort Cols { get { EnsureView(); return _view.Cols; } }
    public ushort RowCount { get { EnsureView(); return _view.Rows; } }
    public ushort CursorX { get { EnsureView(); return _view.CursorX; } }
    public ushort CursorY { get { EnsureView(); return _view.CursorY; } }
    public uint CursorStyle { get { EnsureView(); return _view.CursorStyle; } }
    public uint CursorFlags { get { EnsureView(); return _view.CursorFlags; } }
    public ulong Revision { get { EnsureView(); return _view.Revision; } }
    public ulong SelectionHash { get { EnsureView(); return _view.SelectionHash; } }
    public ulong SearchTotal { get { EnsureView(); return _view.SearchTotal; } }
    public ulong SearchSelected { get { EnsureView(); return _view.SearchSelected; } }
    public bool Dirty { get { EnsureView(); return _view.Dirty != 0; } }

    /// <summary>
    /// Read-only view over native row headers. Valid only while this frame is alive; copy with CopyRows() before storing or returning it.
    /// </summary>
    public ReadOnlySpan<GuiFrameRow> Rows
    {
        get
        {
            EnsureView();
            return _view.RowsPtr == 0 || _view.RowCount == 0
                ? ReadOnlySpan<GuiFrameRow>.Empty
                : new ReadOnlySpan<GuiFrameRow>((void*)_view.RowsPtr, checked((int)_view.RowCount));
        }
    }

    /// <summary>
    /// Read-only view over native cell records. Valid only while this frame is alive; copy with CopyCells() before storing or returning it.
    /// </summary>
    public ReadOnlySpan<GuiFrameCell> Cells
    {
        get
        {
            EnsureView();
            return _view.CellsPtr == 0 || _view.CellCount == 0
                ? ReadOnlySpan<GuiFrameCell>.Empty
                : new ReadOnlySpan<GuiFrameCell>((void*)_view.CellsPtr, checked((int)_view.CellCount));
        }
    }

    /// <summary>
    /// Read-only view over native image placements. Valid only while this frame is alive; copy with CopyImages() before storing or returning it.
    /// </summary>
    public ReadOnlySpan<GuiImagePlacement> Images
    {
        get
        {
            EnsureView();
            return _view.ImagesPtr == 0 || _view.ImageCount == 0
                ? ReadOnlySpan<GuiImagePlacement>.Empty
                : new ReadOnlySpan<GuiImagePlacement>((void*)_view.ImagesPtr, checked((int)_view.ImageCount));
        }
    }

    /// <summary>
    /// Read-only view over the frame's native UTF-8 string arena. Valid only while this frame is alive; use GetCellText()/GetText() for owned copies.
    /// </summary>
    public ReadOnlySpan<byte> Strings
    {
        get
        {
            EnsureView();
            return _view.StringsPtr == 0 || _view.StringsLen == 0
                ? ReadOnlySpan<byte>.Empty
                : new ReadOnlySpan<byte>((void*)_view.StringsPtr, checked((int)_view.StringsLen));
        }
    }

    /// <summary>Re-reads the frame view if the caller refreshed the snapshot on the native side.</summary>
    public void RefreshView() => EnsureView(force: true);

    private void EnsureView(bool force = false)
    {
        ulong h = NativeHandle;
        ObjectDisposedException.ThrowIf(h == 0, this);
        if (!force && _hasView) return;

        GuiFrameView view = default;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_frame_view(h, &view));
        _view = view;
        _hasView = true;
    }

    private int FindRowIndex(int y)
    {
        ReadOnlySpan<GuiFrameRow> rows = Rows;
        if (rows.Length == 0) throw new ArgumentOutOfRangeException(nameof(y), "Frame has no rows.");
        if (y >= 0 && y < rows.Length && rows[y].ViewportY == y) return y;

        for (int i = 0; i < rows.Length; i++)
        {
            if (rows[i].ViewportY == y) return i;
        }

        if (y >= 0 && y < rows.Length) return y;
        throw new ArgumentOutOfRangeException(nameof(y), $"No viewport row matches y={y}.");
    }

    /// <summary>Copies one row header out of the frame; the result owns no native pointer.</summary>
    public GuiFrameRow GetRow(int y) => Rows[FindRowIndex(y)];

    /// <summary>Copies one cell record out of the frame; the result owns no native pointer.</summary>
    public GuiFrameCell GetCell(int x, int y)
    {
        if (x < 0) throw new ArgumentOutOfRangeException(nameof(x));
        int rowIndex = FindRowIndex(y);
        int cols = Cols;
        ReadOnlySpan<GuiFrameCell> cells = Cells;
        int index = rowIndex * cols + x;
        if (index < 0 || index >= cells.Length)
            throw new ArgumentOutOfRangeException(nameof(x), $"Cell ({x},{y}) is outside cell_count={cells.Length} (cols={cols}).");
        return cells[index];
    }

    /// <summary>Copies one cell's UTF-8 grapheme cluster into a managed string.</summary>
    public string GetCellText(GuiFrameCell cell)
    {
        ReadOnlySpan<byte> strings = Strings;
        if (cell.GraphemeLen == 0 || strings.Length == 0) return string.Empty;
        long end = (long)cell.GraphemeOffset + cell.GraphemeLen;
        if (cell.GraphemeOffset >= (ulong)strings.Length || end > (long)strings.Length)
            return string.Empty;

        return Encoding.UTF8.GetString(strings.Slice(checked((int)cell.GraphemeOffset), checked((int)cell.GraphemeLen)));
    }

    public string GetRowText(int y)
    {
        int rowIndex = FindRowIndex(y);
        int cols = Cols;
        ReadOnlySpan<GuiFrameCell> cells = Cells;
        var sb = new StringBuilder(cols);
        int start = rowIndex * cols;
        for (int x = 0; x < cols && start + x < cells.Length; x++)
        {
            GuiFrameCell cell = cells[start + x];
            if (cell.GraphemeLen > 0)
                sb.Append(GetCellText(cell));
        }

        return sb.ToString();
    }

    /// <summary>Concatenates all viewport rows in order, one string per line.</summary>
    public string GetText(bool trimLineEnds = true)
    {
        int count = Rows.Length;
        var sb = new StringBuilder(count * (Cols + 1));
        for (int i = 0; i < count; i++)
        {
            string line = GetRowTextAtIndex(i);
            if (trimLineEnds) line = line.TrimEnd(' ', '\t');
            sb.Append(line);
            if (i + 1 < count) sb.Append('\n');
        }

        return sb.ToString();
    }

    private string GetRowTextAtIndex(int rowIndex)
    {
        int cols = Cols;
        ReadOnlySpan<GuiFrameCell> cells = Cells;
        var sb = new StringBuilder(cols);
        int start = rowIndex * cols;
        for (int x = 0; x < cols && start + x < cells.Length; x++)
        {
            GuiFrameCell cell = cells[start + x];
            if (cell.GraphemeLen > 0)
                sb.Append(GetCellText(cell));
        }

        return sb.ToString();
    }

    public GuiFrameRow[] CopyRows() => Rows.ToArray();
    public GuiFrameCell[] CopyCells() => Cells.ToArray();
    public GuiImagePlacement[] CopyImages() => Images.ToArray();

    public void Dispose()
    {
        ulong h = Interlocked.Exchange(ref _handle, 0);
        if (h != 0)
        {
            try { GuiCoreNative.gui_frame_release(h); } catch { }
        }

        GC.SuppressFinalize(this);
    }

    ~GuiCoreFrame()
    {
        ulong h = Interlocked.Exchange(ref _handle, 0);
        if (h != 0)
        {
            try { GuiCoreNative.gui_frame_release(h); } catch { }
        }
    }
}
