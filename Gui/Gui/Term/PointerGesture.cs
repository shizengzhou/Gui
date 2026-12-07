using System;

namespace Gui.Term;

/// <summary>
/// The pointer state a press starts: Ghostty's click-repeat rule (a press on the same cell
/// inside "click-repeat-interval" continues a double or triple click) and the drag flag a
/// release reads (a press the pointer left must not open a link). No WinRT types, so the
/// rules are covered by tests/Gui.LogicTests.
/// </summary>
public sealed class PointerGesture
{
    /// <summary>Ghostty's non-macOS default for "click-repeat-interval".</summary>
    public const int DefaultRepeatIntervalMs = 500;

    private long _time;
    private int _x = int.MinValue;
    private int _y = int.MinValue;
    private int _count;

    private int _anchorX;
    private int _anchorY;
    private bool _dragged;

    /// <summary>The count of the last press, 1..3.</summary>
    public int ClickCount => _count;

    /// <summary>True once the pointer left the press cell while the press is held.</summary>
    public bool Dragged => _dragged;

    /// <summary>
    /// Records a press on a cell and returns how many clicks the press continues: 2 selects
    /// the word under the pointer and 3 or later the line. A press after the interval or on
    /// another cell starts over at 1; a non-positive interval means the 500 ms default.
    /// </summary>
    public int Press(long nowMs, int cellX, int cellY, int intervalMs)
    {
        int interval = intervalMs > 0 ? intervalMs : DefaultRepeatIntervalMs;
        bool repeat = _count > 0 && nowMs - _time <= interval && cellX == _x && cellY == _y;
        _count = repeat ? Math.Min(3, _count + 1) : 1;
        _time = nowMs;
        _x = cellX;
        _y = cellY;
        return _count;
    }

    /// <summary>Starts the drag check for a selection press on a cell.</summary>
    public void BeginDrag(int cellX, int cellY)
    {
        _anchorX = cellX;
        _anchorY = cellY;
        _dragged = false;
    }

    /// <summary>
    /// Returns true once the pointer has left the press cell. Motion inside that cell is not
    /// a drag; leaving the surface always is, even when the clamped cell still reads as the
    /// anchor, because the pointer is outside the text the press started on.
    /// </summary>
    public bool DragTo(int cellX, int cellY, bool outside)
    {
        if (_dragged) return true;
        if (!outside && cellX == _anchorX && cellY == _anchorY) return false;
        _dragged = true;
        return true;
    }
}
