using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.UI.Input;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Windows.ApplicationModel.DataTransfer;
using Windows.Foundation;
using Windows.System;
using Windows.UI.Core;
using Gui.Term.Native;

namespace Gui.Term;

public sealed partial class TerminalPane
{
    // ---------------- input ----------------

    /// <summary>True when a toggled key (Caps Lock, Num Lock) is currently latched.</summary>
    private static bool IsLocked(VirtualKey key)
    {
        CoreVirtualKeyStates state = InputKeyboardSource.GetKeyStateForCurrentThread(key);
        return (state & CoreVirtualKeyStates.Locked) == CoreVirtualKeyStates.Locked;
    }

    private int CurrentMods()
    {
        int mods = WindowsModifierKeys.Chord(_config.KeyRemaps);
        // The kitty protocol reports the latched locks in its modifier field; the encoder
        // only forwards these bits and never treats them as a chord.
        if (IsLocked(VirtualKey.CapitalLock)) mods |= GuiCoreConstants.MODS_CAPS_LOCK;
        if (IsLocked(VirtualKey.NumberKeyLock)) mods |= GuiCoreConstants.MODS_NUM_LOCK;
        return mods;
    }

    public bool KeyDown(KeyRoutedEventArgs args)
    {
        if (!_ready || _session is null) return false;
        if (ReadOnly) return true;
        // Keybindings already ran in the workspace, so KAM only swallows what would have
        // reached the shell, matching Ghostty's order.
        if (KamBlocksKeyboard()) return true;

        int mods = CurrentMods();
        bool ctrl = (mods & GuiCoreConstants.MODS_CTRL) != 0;
        bool alt = (mods & GuiCoreConstants.MODS_ALT) != 0;

        int key = WindowsKeyMap.FromVirtualKey(args.Key);
        if (key == KeyMap.Unidentified) return false;

        int kitty = _session.KittyKeyboardFlags();
        bool reportAll = (kitty & GuiCoreConstants.KITTY_KEY_REPORT_ALL) != 0;
        bool reportEvents = (kitty & GuiCoreConstants.KITTY_KEY_REPORT_EVENTS) != 0;

        // A modifier key is only a key event of its own under "report all keys".
        if (KeyMap.IsModifierKey(key) && !reportAll) return false;

        // Plain typing stays with the IME sink, which owns composition and dead keys. When
        // the kitty protocol asks for every key as an escape code, the character the IME
        // types is turned back into a key event in CommitText; a composition drops the
        // pending key instead (see CancelPendingTextKey).
        if (KeyMap.IsTextKey(key) && !ctrl && !alt)
        {
            if (reportAll)
            {
                string typed = WindowsKeyMap.Text(args.Key);
                if (typed.Length > 0)
                {
                    _pendingText = new PendingText
                    {
                        Pressed = args.Key,
                        Key = key,
                        Mods = mods,
                        Unshifted = WindowsKeyMap.UnshiftedCodepoint(args.Key),
                        Text = typed,
                        Repeat = args.KeyStatus.WasKeyDown,
                    };
                }
                else if (reportEvents)
                {
                    // A dead key has no character of its own; its release still counts.
                    RememberKey(args.Key, key, mods, WindowsKeyMap.UnshiftedCodepoint(args.Key));
                }
            }
            else if (reportEvents)
            {
                // Its release is still reported when "report event types" is on.
                RememberKey(args.Key, key, mods, WindowsKeyMap.UnshiftedCodepoint(args.Key));
            }
            return false;
        }

        uint unshifted = 0;
        byte[]? utf8 = null;
        if (KeyMap.IsTextKey(key))
        {
            unshifted = WindowsKeyMap.UnshiftedCodepoint(args.Key);
            string text = ctrl && !alt && key >= KeyMap.KeyA && key <= KeyMap.KeyZ
                ? ((char)('a' + (key - KeyMap.KeyA))).ToString()
                : WindowsKeyMap.Text(args.Key);
            // A dead key has no text of its own: leave the composition to the IME.
            if (text.Length == 0) return false;
            utf8 = System.Text.Encoding.UTF8.GetBytes(text);
        }

        ClearSelectionOnTyping();
        HidePointer();
        ClearBellState();

        int action = _sentKeys.ContainsKey(args.Key) || args.KeyStatus.WasKeyDown
            ? GuiCoreConstants.KEY_ACTION_REPEAT
            : GuiCoreConstants.KEY_ACTION_PRESS;

        _session.SendKey(key, mods, utf8, action, unshifted);
        if (reportEvents) RememberKey(args.Key, key, mods, unshifted);
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
        return true;
    }

    /// <summary>True while a key table is active on this surface.</summary>
    public bool HasKeyTables => _keyTables.Count > 0;

    /// <summary>The active table names, innermost last. Empty when none is active.</summary>
    public IReadOnlyList<string> KeyTableNames => _keyTableNames;

    /// <summary>
    /// Pushes a named table onto the surface's stack. Ghostty ignores an activation past
    /// eight levels and one that names the table already on top, so the stack stays a real
    /// nesting instead of an unbounded list.
    /// </summary>
    public void ActivateKeyTable(string name, bool once)
    {
        if (_keyTables.Count >= MaxKeyTables) return;
        if (_keyTables.Count > 0 && _keyTables[^1].Name == name) return;

        _keyTables.Add((name, once));
        SyncKeyTableNames();
    }

    /// <summary>Pops the innermost table; the one below it becomes active again.</summary>
    public void DeactivateKeyTable()
    {
        if (_keyTables.Count == 0) return;
        _keyTables.RemoveAt(_keyTables.Count - 1);
        SyncKeyTableNames();
    }

    /// <summary>Drops every active table.</summary>
    public void DeactivateAllKeyTables()
    {
        if (_keyTables.Count == 0) return;
        _keyTables.Clear();
        SyncKeyTableNames();
    }

    /// <summary>
    /// Drops a "once" table after a binding from it ran. Ghostty only pops while that table
    /// is still the innermost one: an action that pushed another table leaves it in place
    /// until the stack comes back out to it.
    /// </summary>
    public void CompleteKeyTable(string name)
    {
        if (_keyTables.Count == 0) return;
        (string Name, bool Once) top = _keyTables[^1];
        if (top.Name == name && top.Once) DeactivateKeyTable();
    }

    private void SyncKeyTableNames()
    {
        if (_keyTables.Count == 0)
        {
            _keyTableNames = Array.Empty<string>();
            return;
        }

        var names = new string[_keyTables.Count];
        for (int i = 0; i < names.Length; i++) names[i] = _keyTables[i].Name;
        _keyTableNames = names;
    }

    /// <summary>
    /// Writes raw bytes to the shell as one request. The "text:", "csi:" and "esc:" keybind
    /// actions use this: splitting a sequence across writes would let the shell read the
    /// parts as literals.
    /// </summary>
    public void SendRaw(ReadOnlySpan<byte> bytes)
    {
        if (!_ready || _session is null || bytes.IsEmpty) return;

        _session.WriteInput(bytes);
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
    }

    /// <summary>
    /// Encodes a key the workspace held as a trigger-sequence prefix and sends it after the
    /// next key proved the sequence was not meant. The user did press these keys, they were
    /// only delayed, so the typing side effects apply as if they had gone straight through.
    /// </summary>
    public void SendBufferedKey(VirtualKey pressed, int mods)
    {
        if (!_ready || _session is null) return;
        if (ReadOnly) return;
        if (KamBlocksKeyboard()) return;

        int key = WindowsKeyMap.FromVirtualKey(pressed);
        if (key == KeyMap.Unidentified) return;

        int kitty = _session.KittyKeyboardFlags();
        bool reportAll = (kitty & GuiCoreConstants.KITTY_KEY_REPORT_ALL) != 0;
        if (KeyMap.IsModifierKey(key) && !reportAll) return;

        bool ctrl = (mods & GuiCoreConstants.MODS_CTRL) != 0;
        bool alt = (mods & GuiCoreConstants.MODS_ALT) != 0;

        uint unshifted = 0;
        byte[]? utf8 = null;
        if (KeyMap.IsTextKey(key))
        {
            unshifted = WindowsKeyMap.UnshiftedCodepoint(pressed);
            string text = ctrl && !alt && key >= KeyMap.KeyA && key <= KeyMap.KeyZ
                ? ((char)('a' + (key - KeyMap.KeyA))).ToString()
                : WindowsKeyMap.Text(pressed);
            if (text.Length == 0) return;
            utf8 = System.Text.Encoding.UTF8.GetBytes(text);
        }

        ClearSelectionOnTyping();
        HidePointer();
        ClearBellState();
        _session.SendKey(key, mods, utf8, GuiCoreConstants.KEY_ACTION_PRESS, unshifted);
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
    }

    /// <summary>
    /// "report event types": the kitty protocol wants the release of every key whose press
    /// reached the shell, including the plain text keys the IME typed.
    /// </summary>
    public void KeyUp(KeyRoutedEventArgs args)
    {
        // The IME reports its character on a later turn than the key release. Keep the
        // release with the pending press so the protocol stays press -> release.
        if (_pendingText is { } pending && pending.Pressed == args.Key)
        {
            _sentKeys.Remove(args.Key);
            pending.ReleasePending = true;
            _pendingText = pending;
            return;
        }

        if (!_sentKeys.Remove(args.Key, out SentKey pressed)) return;
        if (!_ready || _session is null) return;
        if ((_session.KittyKeyboardFlags() & GuiCoreConstants.KITTY_KEY_REPORT_EVENTS) == 0) return;

        _session.SendKey(pressed.Key, pressed.Mods, null,
            GuiCoreConstants.KEY_ACTION_RELEASE, pressed.Unshifted);
    }

    /// <summary>Forgets the press bookkeeping when the pane goes away.</summary>
    private void ClearSentKeys()
    {
        _sentKeys.Clear();
        _pendingText = null;
        _pendingSurrogate = '\0';
    }

    private void RememberKey(VirtualKey pressed, int key, int mods, uint unshifted)
    {
        _sentKeys[pressed] = new SentKey { Key = key, Mods = mods, Unshifted = unshifted };
    }

    public void CommitText(string text)
    {
        if (!_ready || _session is null) return;
        if (ReadOnly) return;
        // IME commits are keyboard input too ("vt-kam-allowed").
        if (KamBlocksKeyboard()) return;

        // The two halves of a surrogate pair arrive as two commits; joining them here keeps
        // the shell from seeing U+FFFD where the pair should have been.
        text = Surrogates.Join(text, ref _pendingSurrogate);
        if (text.Length == 0) return;

        HidePointer();
        ClearBellState();
        ClearSelectionOnTyping();

        // "report all keys": the character the IME typed for a single key press is sent as
        // that key's escape code instead of raw text, keeping the protocol byte-identical
        // whether an IME is installed or not.
        if (TrySendPendingText(text)) return;

        _session.WriteInput(System.Text.Encoding.UTF8.GetBytes(text));
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
    }

    /// <summary>
    /// A composition started: the pending text key belongs to the IME, so its character is
    /// not a key event and the composition commit has to be sent as text.
    /// </summary>
    public void CancelPendingTextKey() => _pendingText = null;

    private bool TrySendPendingText(string text)
    {
        PendingText? pending = _pendingText;
        _pendingText = null;
        if (pending is not { } keys) return false;
        // A batched TextChanged or a composition commit no longer maps to one key.
        if (!string.Equals(keys.Text, text, StringComparison.Ordinal)) return false;

        int kitty = _session!.KittyKeyboardFlags();
        if ((kitty & GuiCoreConstants.KITTY_KEY_REPORT_ALL) == 0) return false;

        int action = keys.Repeat
            ? GuiCoreConstants.KEY_ACTION_REPEAT
            : GuiCoreConstants.KEY_ACTION_PRESS;

        _session.SendKey(keys.Key, keys.Mods, System.Text.Encoding.UTF8.GetBytes(text),
            action, keys.Unshifted);

        bool reportEvents = (kitty & GuiCoreConstants.KITTY_KEY_REPORT_EVENTS) != 0;
        if (keys.ReleasePending)
        {
            // The key was already released; do not hold a record for a future release.
            if (reportEvents)
                _session.SendKey(keys.Key, keys.Mods, null,
                    GuiCoreConstants.KEY_ACTION_RELEASE, keys.Unshifted);
        }
        else if (reportEvents)
        {
            RememberKey(keys.Pressed, keys.Key, keys.Mods, keys.Unshifted);
        }
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
        return true;
    }

    private bool KamBlocksKeyboard() =>
        _config.VtKamAllowed && _session is not null && _session.KeyboardActionMode();

    private void ClearSelectionOnTyping()
    {
        if (!_config.SelectionClearOnTyping) return;
        if (!_session.HasSelection()) return;
        StopSelectionScroll();
        _keyboardSelecting = false;
        _keyboardSelectingFromCursor = false;
        _session.ClearSelection();
        Redraw();
    }

    public void CopySelection()
    {
        StopSelectionScroll();
        byte[] text = _session.CopySelection();
        if (text.Length == 0) return;

        string value = System.Text.Encoding.UTF8.GetString(text);
        if (_config.ClipboardCodepointMap.Count > 0) value = _config.ApplyClipboardCodepointMap(value);
        if (_config.ClipboardTrimTrailingSpaces) value = ClipboardText.TrimTrailingSpaces(value);
        App.Platform.Clipboard.TryWriteText(value);
        ClearSelectionAfterCopy();
    }

    /// <summary>
    /// "Copy to Clipboard": the selection when there is one, otherwise the whole screen.
    /// </summary>
    public void CopyToClipboard()
    {
        if (_session.HasSelection())
        {
            CopySelection();
            return;
        }

        StopSelectionScroll();
        byte[] text = _session.Format(false, GuiCoreConstants.FORMAT_PLAIN);
        if (text.Length == 0) return;
        App.Platform.Clipboard.TryWriteText(System.Text.Encoding.UTF8.GetString(text));
    }

    /// <summary>Copies the selection with colors as ANSI sequences.</summary>
    public void CopySelectionAnsi()
    {
        StopSelectionScroll();
        byte[] text = _session.Format(true, GuiCoreConstants.FORMAT_VT);
        if (text.Length == 0) return;
        App.Platform.Clipboard.TryWriteText(System.Text.Encoding.UTF8.GetString(text));
        ClearSelectionAfterCopy();
    }

    /// <summary>Copies the selection as a minimal HTML document.</summary>
    public void CopySelectionHtml()
    {
        StopSelectionScroll();
        byte[] text = _session.Format(true, GuiCoreConstants.FORMAT_PLAIN);
        if (text.Length == 0) return;

        string plain = System.Text.Encoding.UTF8.GetString(text);
        try
        {
            var package = new DataPackage();
            package.SetText(plain);
            package.SetHtmlFormat(HtmlFormatHelper.CreateHtmlFormat(ClipboardText.HtmlFromPlain(plain)));
            Clipboard.SetContent(package);
        }
        catch
        {
            // Clipboard unavailable.
        }
        ClearSelectionAfterCopy();
    }

    private void ClearSelectionAfterCopy()
    {
        if (!_config.SelectionClearOnCopy || !_session.HasSelection()) return;
        _keyboardSelecting = false;
        _keyboardSelectingFromCursor = false;
        _session.ClearSelection();
        Redraw();
    }


    /// <summary>Scrolls the viewport to the oldest row ("scroll_to_top").</summary>
    public void ScrollToTop() => _session.ScrollTo(0);

    /// <summary>Scrolls the viewport to the newest row ("scroll_to_bottom").</summary>
    public void ScrollToBottom() => _session.ScrollToBottom();

    /// <summary>Scrolls the viewport by one window ("scroll_page_up/down").</summary>
    public void ScrollPage(bool up) => _session.ScrollPage(up);

    /// <summary>Scrolls by a fraction of the grid ("scroll_page_fractional").</summary>
    public void ScrollPageFractional(double fraction) => _session.ScrollPageFractional(fraction);

    /// <summary>Scrolls by exact rows ("scroll_page_lines").</summary>
    public void ScrollLines(int lines) => _session.ScrollLines(lines);

    /// <summary>Scrolls to an absolute scrollback row ("scroll_to_row").</summary>
    public void ScrollToRow(ulong row) => _session.ScrollToRow(row);

    /// <summary>DECCKM: the running program wants application cursor keys.</summary>
    public bool CursorKeysApplication => _ready && _session is not null && _session.CursorKeysApplication;

    /// <summary>True when the scrollback holds rows above the viewport.</summary>
    public bool CanScrollBack => _session is not null &&
        _session.Scrollbar(out _, out ulong offset, out _) && offset > 0;

    /// <summary>True when the viewport sits away from the bottom of the scrollback.</summary>
    public bool ScrolledBack => _session is not null &&
        _session.Scrollbar(out ulong total, out ulong offset, out ulong len) && offset + len < total;

    /// <summary>Jumps to the previous (-1) or next (+1) shell prompt.</summary>
    public void JumpToPrompt(int delta) => _session.JumpToPrompt(delta);

    /// <summary>Selects the whole viewport ("select_all").</summary>
    public void SelectAll()
    {
        if (_cols == 0 || _rows == 0) return;
        if (!_session.SetSelection(0, 0, (ushort)(_cols - 1), (ushort)(_rows - 1))) return;

        _keyboardSelecting = false;
        _keyboardSelectingFromCursor = false;
        _session.UpdateRenderState();
        Redraw();
    }

    /// <summary>
    /// Extends the selection from the text cursor by one cell ("adjust_selection"). When a
    /// terminal selection already exists it grows from that selection's moving endpoint;
    /// otherwise it starts at the text cursor. A selection started from the cursor forwards
    /// the same unmodified arrow key to the running program so its real cursor moves with
    /// the endpoint and later plain arrow keys continue from the same place.
    /// The anchor is kept in screen coordinates so scrolling does not move it.
    /// </summary>
    /// <summary>
    /// Applies libghostty's native adjust_selection direction (GHOSTTY_SELECTION_ADJUST_*, 0..9).
    /// Resets the local cell-by-cell keyboard selection state so later arrow keys re-anchor cleanly.
    /// </summary>
    public bool AdjustSelectionDirection(int adjustment)
    {
        if (!_ready) return false;
        _keyboardSelecting = false;
        _keyboardSelectingFromCursor = false;
        bool changed = _session.AdjustSelection(adjustment);
        _session.UpdateRenderState();
        UpdateScrollbar();
        Redraw();
        return changed;
    }

    public bool AdjustSelection(int dx, int dy)
    {
        if (!_ready) return false;
        if (!_session.Scrollbar(out ulong total, out ulong offset, out ulong len)) return false;
        if (total == 0 || _cols == 0) return false;

        bool hasSelection = _session.HasSelection();
        if (!_keyboardSelecting || !hasSelection)
        {
            if (hasSelection)
            {
                if (!_session.SelectionScreenCells(out ushort selStartX, out uint selStartY,
                        out ushort selEndX, out uint selEndY))
                {
                    return false;
                }
                _keyboardSelecting = true;
                _keyboardSelectingFromCursor = false;
                _selectAnchorX = selStartX;
                _selectAnchorY = selStartY;
                _selectEndX = selEndX;
                _selectEndY = selEndY;
            }
            else
            {
                if (!_session.CursorCell(out ushort cursorX, out ushort cursorY)) return false;
                long cursorRow = (long)offset + cursorY;
                _keyboardSelecting = true;
                _keyboardSelectingFromCursor = true;
                _selectAnchorBoundary = Math.Clamp(cursorRow, 0, (long)total - 1) * _cols + cursorX;
                _selectEndBoundary = _selectAnchorBoundary;
                _selectAnchorX = cursorX;
                _selectAnchorY = (uint)Math.Clamp(cursorRow, 0, (long)total - 1);
                _selectEndX = cursorX;
                _selectEndY = _selectAnchorY;
            }
        }

        if (_keyboardSelectingFromCursor)
        {
            long boundary = _selectEndBoundary;
            if (dy != 0)
            {
                long row = Math.Clamp(boundary / _cols + dy, 0, (long)total - 1);
                int col = (int)(boundary % _cols);
                boundary = row * _cols + col;
            }
            if (dx != 0)
            {
                boundary = KeyboardSelection.MoveBoundaryHorizontal(boundary, dx, _cols,
                    (long)total, CellKindAtScreenRow);
            }
            _selectEndBoundary = boundary;

            (ushort cursorCellX, uint cursorCellRow) = KeyboardSelection.BoundaryCell(boundary, _cols);
            _selectEndX = cursorCellX;
            _selectEndY = cursorCellRow;

            if (KeyboardSelection.TrySelectionCells(_selectAnchorBoundary, boundary,
                    out long startCell, out long endCell))
            {
                long selFirstRow = startCell / _cols;
                int selFirstX = (int)(startCell % _cols);
                long selLastRow = endCell / _cols;
                int selLastX = (int)(endCell % _cols);
                ushort selStartX = (ushort)selFirstX;
                ushort selEndX = (ushort)selLastX;
                SnapWideSelection(offset, (uint)selFirstRow, (uint)selLastRow, ref selStartX, ref selEndX);
                if (!_session.SetSelectionScreen(selStartX, (uint)selFirstRow, selEndX, (uint)selLastRow))
                    return false;
                ScrollSelectionEndpointIntoView(offset, len);
            }
            else
            {
                _session.ClearSelection();
            }

            if (KeyboardSelection.CursorSyncKey(dx, dy, true) is { } cursorSyncKey)
                SendSelectionCursorKey(cursorSyncKey);

            _session.UpdateRenderState();
            UpdateScrollbar();
            Redraw();
            return true;
        }

        long maxRow = (long)total - 1;
        long endRow = _selectEndY;
        long endX = _selectEndX;

        if (dy != 0) endRow = Math.Clamp(endRow + dy, 0, maxRow);
        if (dx != 0)
        {
            // Move across the row, wrapping so the selection can span line breaks. A wide
            // glyph owns both of its cells, so the endpoint steps over the whole glyph
            // instead of stopping on either half of it.
            long flat = KeyboardSelection.MoveHorizontal(endRow * _cols + endX, dx, _cols, (long)total,
                CellKindAtScreenRow);
            endRow = flat / _cols;
            endX = flat % _cols;
        }

        _selectEndX = (ushort)Math.Clamp(endX, 0, _cols - 1);
        _selectEndY = (uint)endRow;

        ushort anchor = _selectAnchorX;
        ushort cursor = _selectEndX;
        SnapWideSelection(offset, _selectAnchorY, _selectEndY, ref anchor, ref cursor);
        if (!_session.SetSelectionScreen(anchor, _selectAnchorY, cursor, _selectEndY))
        {
            return false;
        }
        ScrollSelectionEndpointIntoView(offset, len);

        if (KeyboardSelection.CursorSyncKey(dx, dy, _keyboardSelectingFromCursor) is { } syncKey)
            SendSelectionCursorKey(syncKey);

        _session.UpdateRenderState();
        UpdateScrollbar();
        Redraw();
        return true;
    }

    private void ScrollSelectionEndpointIntoView(ulong offset, ulong len)
    {
        if (KeyboardSelection.ScrollTarget(_selectEndY, offset, len) is ulong target)
            _session.ScrollTo(target);
    }

    private void SendSelectionCursorKey(TerminalKey key)
    {
        if (!_ready || ReadOnly || KamBlocksKeyboard()) return;
        int mapped = KeyMap.FromTerminalKey(key);
        if (mapped == KeyMap.Unidentified) return;
        _session.SendKey(mapped, 0, null, GuiCoreConstants.KEY_ACTION_PRESS, 0);
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
    }

    private int CellKindAtScreenRow(long screenRow, int x)
    {
        if (!_session.Scrollbar(out _, out ulong offset, out _)) return GuiCoreConstants.WIDE_NARROW;
        long viewportY = screenRow - (long)offset;
        if (viewportY < 0 || viewportY >= _rows) return GuiCoreConstants.WIDE_NARROW;
        return _session.CellKind((int)viewportY, x);
    }

    /// <summary>Clears the screen and the scrollback ("clear_screen").</summary>
    public void ClearScreen()
    {
        _session.ClearScreen();
        Redraw();
    }

    /// <summary>
    /// Copies the link under the pointer ("copy_url_to_clipboard"). Like Ghostty this needs
    /// an active link hover, which is the Ctrl-held state, and copies the matched text rather
    /// than a resolved path.
    /// </summary>
    public void CopyUrlAtPointer()
    {
        if (string.IsNullOrEmpty(_hoverUrl)) return;
        App.Platform.Clipboard.TryWriteText(_hoverUrl);
    }

    /// <summary>Pins the pane title; null returns it to the shell's own reports.</summary>
    public void SetTitleOverride(string? title)
    {
        _titleOverride = string.IsNullOrWhiteSpace(title) ? null : title.Trim();
        Title = _titleOverride ?? _baseTitle;
        if (Title.Length > 0) OnTitle?.Invoke(this);
    }

    /// <summary>Formats the selection (or the whole terminal) for the file export commands.</summary>
    public byte[] FormatTerminal(bool selectionOnly, int emit) => _session.Format(selectionOnly, emit);

    /// <summary>Formats scrollback history only ("write_scrollback_file").</summary>
    public byte[] FormatHistoryTerminal(int emit) => _session.FormatHistory(emit);

    public bool HasSelection() => _session.HasSelection();

    /// <summary>True while the running program owns selection keys (full-screen app).</summary>
    public bool ProgramManagesSelection => _ready && _session is not null && _session.ProgramManagesSelection;

    /// <summary>Pastes a string as terminal input, honouring bracketed paste.</summary>
    public void PasteString(string text)
    {
        if (ReadOnly || text.Length == 0) return;
        _session.PasteText(System.Text.Encoding.UTF8.GetBytes(text));
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
    }

    /// <summary>Pastes the current selection back into the shell ("paste_from_selection").</summary>
    public void PasteSelection()
    {
        if (ReadOnly) return;
        byte[] text = _session.CopySelection();
        if (text.Length == 0) return;
        _session.PasteText(text);
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
    }

    /// <summary>
    /// Enters a directory by typing a cd command into the running shell. Both cmd and
    /// PowerShell accept a double-quoted path, and a Windows file name cannot contain a
    /// double quote.
    /// </summary>
    public void ChangeDirectory(string directory)
    {
        if (!_ready || _session is null || ReadOnly || directory.Length == 0) return;
        _session.WriteInput(System.Text.Encoding.UTF8.GetBytes($"cd \"{directory}\"\r"));
        if (_config.ScrollToBottomKeystroke) _session.ScrollToBottom();
    }

    /// <summary>Resets the terminal state ("Reset Terminal").</summary>
    public void ResetTerminal()
    {
        _session.Reset();
        Redraw();
    }

    /// <summary>Scrolls the viewport so the selection starts at its top edge.</summary>
    public void ScrollToSelection()
    {
        if (_session.SelectedRow(out ulong row)) _session.ScrollTo(row);
    }


    /// <summary>An empty bracketed paste: a program that reads the clipboard takes it as one.</summary>
    private static readonly byte[] EmptyBracketedPaste = "\u001b[200~\u001b[201~"u8.ToArray();

    public void PasteFromClipboard()
    {
        if (ReadOnly) return;
        _ = PasteAsync();
    }

    private async Task PasteAsync()
    {
        try
        {
            var view = Clipboard.GetContent();

            // Copied files take precedence over clipboard text, like Ghostty: paste each
            // path as one shell-safe token joined with spaces, so "ls <pasted>" works.
            if (view.Contains(StandardDataFormats.StorageItems))
            {
                var paths = new List<string>();
                try
                {
                    var items = await view.GetStorageItemsAsync();
                    foreach (var item in items)
                    {
                        if (!string.IsNullOrEmpty(item.Path)) paths.Add(item.Path);
                    }
                }
                catch (Exception error)
                {
                    // A clipboard can advertise StorageItems but fail to hand them over
                    // (e.g. a virtual file or a source that released the data). Fall through
                    // to the text path instead of losing the paste entirely.
                    Diag.LogException("pane.pasteFiles", error);
                }
                if (paths.Count > 0)
                {
                    string files = ClipboardPaths.Join(paths);
                    _session.PasteText(System.Text.Encoding.UTF8.GetBytes(files));
                    return;
                }
            }

            string text = view.Contains(StandardDataFormats.Text) ? await view.GetTextAsync() : string.Empty;
            if (text.Length == 0)
            {
                // Nothing to type, but the clipboard may hold an image. Programs that read
                // the clipboard themselves (Claude Code, codebuddy) take an empty bracketed
                // paste as "paste what you have" and read it on their own; VS Code's terminal
                // sends it for the same reason. Without bracketed paste the program never asked.
                if (view.AvailableFormats.Count > 0 && _session.BracketedPaste())
                    _session.WriteInput(EmptyBracketedPaste);
                return;
            }

            if (!await ConfirmPasteAsync(text, _session.BracketedPaste())) return;

            // ConPTY expects bare newlines; CRLF would submit twice.
            var normalized = new System.Text.StringBuilder(text.Length);
            for (int i = 0; i < text.Length; i++)
            {
                if (text[i] == '\r' && i + 1 < text.Length && text[i + 1] == '\n') continue;
                normalized.Append(text[i]);
            }
            _session.PasteText(System.Text.Encoding.UTF8.GetBytes(normalized.ToString()));
        }
        catch (Exception error)
        {
            // Clipboard unavailable.
            Diag.LogException("pane.paste", error);
        }
    }

    /// <summary>
    /// "clipboard-paste-protection": asks before pasting text that could run commands
    /// (multiple lines or control characters). "clipboard-paste-bracketed-safe" skips the
    /// prompt for bracketed pastes, which the running program has opted into.
    /// </summary>
    private async Task<bool> ConfirmPasteAsync(string text, bool bracketed)
    {
        if (!_config.PasteProtection) return true;
        if (bracketed && _config.PasteBracketedSafe) return true;
        if (!ClipboardText.IsUnsafePaste(text)) return true;

        XamlRoot? root = _canvas.XamlRoot;
        if (root is null) return true;

        var dialog = new ContentDialog
        {
            XamlRoot = root,
            RequestedTheme = Theme.Light ? ElementTheme.Light : ElementTheme.Dark,
            Title = Strings.PasteWarningTitle,
            Content = new TextBlock
            {
                Text = Strings.PasteWarningBody,
                TextWrapping = TextWrapping.Wrap,
                MaxWidth = 420,
            },
            PrimaryButtonText = Strings.PasteAnyway,
            CloseButtonText = Strings.Cancel,
            DefaultButton = ContentDialogButton.Primary,
        };
        // The window-level preview handler would otherwise mark Enter handled and send it to
        // the shell, so "Paste anyway" could never be activated with the keyboard.
        OnModalDialog?.Invoke(true);
        try
        {
            return await dialog.ShowAsync() == ContentDialogResult.Primary;
        }
        finally
        {
            OnModalDialog?.Invoke(false);
        }
    }


    private bool CellAt(Point point, out ushort x, out ushort y)
    {
        x = 0;
        y = 0;
        CellMetrics metrics = _renderer.CellMetrics;
        if (metrics.Width == 0 || metrics.Height == 0) return false;

        int cx = Math.Clamp((int)(point.X / _renderer.CellAdvanceX), 0, Math.Max(0, _cols - 1));
        int cy = Math.Clamp((int)(point.Y / metrics.Height), 0, Math.Max(0, _rows - 1));
        x = (ushort)cx;
        y = (ushort)cy;
        return true;
    }

    private void OnPointerWheel(object sender, PointerRoutedEventArgs args)
    {
        if (!_ready) return;
        ShowPointer();

        PointerPoint point = args.GetCurrentPoint(_canvas);
        int delta = point.Properties.MouseWheelDelta;
        if (delta == 0) return;

        // A program in a mouse tracking mode receives the wheel as buttons 4/5.
        int mods = PointerMods();
        int wheelButton = delta > 0 ? GuiCoreConstants.MOUSE_BUTTON_FOUR : GuiCoreConstants.MOUSE_BUTTON_FIVE;
        if (TryReportMouse(GuiCoreConstants.MOUSE_ACTION_PRESS, wheelButton, mods, point))
        {
            TryReportMouse(GuiCoreConstants.MOUSE_ACTION_RELEASE, wheelButton, mods, point);
            args.Handled = true;
            return;
        }

        // mouse-scroll-multiplier is the discrete-wheel row count (Ghostty's default is 3).
        int step = Math.Max(1, (int)Math.Round(_config.MouseScrollMultiplier));

        // A full-screen program on the alternate screen leaves no scrollback to move, so the
        // wheel reaches it as cursor keys instead (xterm's alternate scroll).
        if (_session.ScrollAlternateScreen(delta > 0, step))
        {
            args.Handled = true;
            return;
        }

        _session.Scroll(delta > 0 ? -step : step);
        // The cached viewport match list moves with the rows.
        if (_searchActive) _searchTimer?.Start();
        // The text under the pointer changed without pointer motion.
        RefreshLinkHover();
        args.Handled = true;
    }

    private void OnPointerPressed(object sender, PointerRoutedEventArgs args)
    {
        if (!_ready) return;

        // A held surface closes on the next click, the same as on the next key.
        if (HoldingAfterExit)
        {
            args.Handled = true;
            CloseFromHold();
            return;
        }

        _keyboardSelecting = false;
        _keyboardSelectingFromCursor = false;
        ShowPointer();
        ClearBellState();
        OnFocus?.Invoke(this);

        PointerPoint point = args.GetCurrentPoint(_canvas);
        int mods = PointerMods();
        _pointerInside = true;

        // A left press goes to the program when it requested mouse tracking.
        if (point.Properties.IsLeftButtonPressed &&
            TryReportMouse(GuiCoreConstants.MOUSE_ACTION_PRESS, GuiCoreConstants.MOUSE_BUTTON_LEFT,
                mods, point))
        {
            _mouseReportedPress = true;
            _anyMouseButton = true;
            args.Handled = true;
            return;
        }

        if (!CellAt(point.Position, out ushort x, out ushort y)) return;

        if (point.Properties.IsMiddleButtonPressed)
        {
            args.Handled = true;
            // Windows has no primary selection, so both paste values use the clipboard;
            // "ignore" keeps middle-click inert.
            if (_config.MiddleClickAction != "ignore") PasteFromClipboard();
            return;
        }

        if (point.Properties.IsRightButtonPressed)
        {
            // A program in a mouse-tracking mode gets the button. Otherwise acting on
            // press would let the pending right-button release light-dismiss the menu we
            // open (and the IME sink also sees the press), so the configured action runs
            // from RightTapped, which fires after the press/release pair.
            if (TryReportMouse(GuiCoreConstants.MOUSE_ACTION_PRESS, GuiCoreConstants.MOUSE_BUTTON_RIGHT,
                    mods, point))
            {
                _mouseReportedRight = true;
                _anyMouseButton = true;
            }
            args.Handled = true;
            return;
        }

        if (!point.Properties.IsLeftButtonPressed) return;

        _anyMouseButton = true;

        // "click-repeat-interval": clicks on the same cell inside the interval count as a
        // repeat; 0 means Ghostty's 500 ms default on non-macOS platforms.
        int clickCount = _gestures.Press(Environment.TickCount64, x, y, _config.ClickRepeatInterval);

        if (clickCount >= 2)
        {
            StopSelectionScroll();
            _selecting = false;
            if (clickCount >= 3) SelectLineAt(y);
            else SelectWordAt(x, y);
            args.Handled = true;
            return;
        }

        StopSelectionScroll();
        _selecting = true;
        _gestures.BeginDrag(x, y);
        _anchorX = x;
        _anchorY = y;
        _anchorScreenY = ScreenRow(y);
        _selectPointerX = point.Position.X;
        _selectPointerY = point.Position.Y;
        _canvas.CapturePointer(args.Pointer);
        _session.ClearSelection();
        Redraw();
        args.Handled = true;
    }

    private void OnPointerMoved(object sender, PointerRoutedEventArgs args)
    {
        ShowPointer();

        PointerPoint point = args.GetCurrentPoint(_canvas);
        int mods = PointerMods();

        if (_selecting)
        {
            _selectPointerX = point.Position.X;
            _selectPointerY = point.Position.Y;

            // Dragging past the top or bottom edge scrolls the viewport on a timer; the
            // selection endpoint stays pinned to the visible edge while it runs.
            if (_selectPointerY < 0) SetSelectionScroll(-1);
            else if (_selectPointerY >= _canvas.ActualHeight) SetSelectionScroll(1);
            else SetSelectionScroll(0);

            bool outside = _selectPointerY < 0 || _selectPointerY >= _canvas.ActualHeight;
            if (!CellAt(point.Position, out ushort x, out ushort y)) return;

            // A click that turns into a drag never opens a link, and the preview must not
            // linger over the anchor while the text under the pointer changes.
            if (!_gestures.DragTo(x, y, outside)) return;
            SetHoverUrl(null);
            ExtendSelection(x, y);
            args.Handled = true;
            return;
        }

        // Hover feedback for links (with Ctrl held) and motion for mouse-aware programs.
        UpdateLinkHover(point.Position, mods);
        int heldButton = _mouseReportedRight
            ? GuiCoreConstants.MOUSE_BUTTON_RIGHT
            : _anyMouseButton ? GuiCoreConstants.MOUSE_BUTTON_LEFT : 0;
        TryReportMouse(GuiCoreConstants.MOUSE_ACTION_MOTION, heldButton, mods, point);
    }

    private void OnPointerReleased(object sender, PointerRoutedEventArgs args)
    {
        PointerPoint point = args.GetCurrentPoint(_canvas);

        // The right-click action runs on release, not press: a flyout opened during the
        // press is light-dismissed by the release that follows it.
        if (point.Properties.PointerUpdateKind == PointerUpdateKind.RightButtonReleased)
        {
            args.Handled = true;
            if (_mouseReportedRight)
            {
                _mouseReportedRight = false;
                _anyMouseButton = false;
                TryReportMouse(GuiCoreConstants.MOUSE_ACTION_RELEASE,
                    GuiCoreConstants.MOUSE_BUTTON_RIGHT, PointerMods(), point);
                return;
            }
            ApplyRightClickAction(point.Position);
            return;
        }

        if (_mouseReportedPress)
        {
            _mouseReportedPress = false;
            _anyMouseButton = false;
            TryReportMouse(GuiCoreConstants.MOUSE_ACTION_RELEASE, GuiCoreConstants.MOUSE_BUTTON_LEFT,
                PointerMods(), point);
            args.Handled = true;
            return;
        }

        _anyMouseButton = false;
        if (!_selecting) return;
        _selecting = false;
        StopSelectionScroll();
        _canvas.ReleasePointerCapture(args.Pointer);
        args.Handled = true;

        // Ghostty opens a link on release, after confirming the press was a click and not a
        // drag, and before copy-on-select. Recompute the link here so a scroll or a redraw
        // between press and release cannot open stale text.
        if (!_gestures.Dragged && TryOpenLinkAt(point.Position)) return;

        if (_config.CopyOnSelect && _session.HasSelection()) CopySelection();
    }

    /// <summary>
    /// Opens the OSC 8 or URL/path link under <paramref name="position"/> when Ctrl is held
    /// and the terminal is not handing the pointer to a mouse-aware program.
    /// </summary>
    private bool TryOpenLinkAt(Point position)
    {
        int mods = PointerMods();
        if (!LinkHoverAllowed(mods)) return false;
        if (LinkMods(mods) != GuiCoreConstants.MODS_CTRL) return false;
        if (!CellAt(position, out ushort x, out ushort y)) return false;

        LinkTarget? link = LinkAt(x, y);
        if (link is null) return false;

        _session.ClearSelection();
        Redraw();
        OpenLink(link.Value.Osc8 || link.Value.IsUrl
            ? link.Value.Text
            : ResolveForOpening(link.Value.Text));
        return true;
    }
}
