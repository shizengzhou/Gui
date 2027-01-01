using System;
using System.Collections.Generic;
using Windows.System;

namespace Gui.Term;

public sealed partial class Workspace
{
    private Keybinds _keybinds = null!;

    /// <summary>
    /// When nonzero, Ctrl+K was pressed and the next chord (Ctrl+O) opens a directory. Holds
    /// the tick count of the first key so a stale prefix expires instead of firing later.
    /// </summary>
    private long _openDirectoryChord;

    /// <summary>
    /// Cached once: "performable:" bindings ask this on every key press, and a method-group
    /// conversion would allocate a delegate each time.
    /// </summary>
    private Func<string, bool>? _canPerform;

    /// <summary>
    /// The pane an "all:" action is currently running for; ActivePane() answers it while
    /// the flag is set, so the shared action table targets each surface in turn.
    /// </summary>
    private TerminalPane? _surfaceTarget;

    /// <summary>The chords of the trigger sequence that is waiting for its next key.</summary>
    private string? _pendingSequence;

    /// <summary>The keys that built <see cref="_pendingSequence"/>, in press order.</summary>
    private readonly List<(int Mods, VirtualKey Key)> _pendingKeys = new();

    private void RefreshKeybinds()
    {
        _keybinds = new Keybinds(_config);
        ClearPendingSequence();

        // The pane headers read this instance from their action tooltips, which are looked up
        // when the tip opens: a keybind edit has to reach the panes, not just the window.
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.ApplyKeybinds(_keybinds));

        // The "global:" set is registered with the OS once per process, and only a real
        // window owns it: the quick terminal rebuilds its config from the file alone (no
        // launch overrides), so applying that would drop every hotkey the app registered.
        if (!_quickTerminal) App.GlobalKeys.Apply(_config);
    }

    /// <summary>Drops a sequence that is still waiting for its next key.</summary>
    private void ClearPendingSequence()
    {
        _pendingSequence = null;
        _pendingKeys.Clear();
    }

    /// <summary>
    /// Sends the held prefix to the shell because the key that followed it did not continue
    /// the sequence. Ghostty replays the whole sequence in that case, so "ctrl+a" then an
    /// unbound key still reaches the program as ^A and that key.
    /// </summary>
    private void ReplayPendingKeys()
    {
        if (_pendingKeys.Count == 0) return;

        TerminalPane? pane = ActivePane();
        if (pane is not null)
        {
            foreach ((int mods, VirtualKey key) in _pendingKeys)
                pane.SendBufferedKey(key, mods);
        }
        _pendingKeys.Clear();
    }

    private void RunKeybindAction(string? action, bool all = false)
    {
        if (action is null) return;

        // "all:" runs a surface action once per pane in the window. The action table only
        // ever reaches a pane through ActivePane(), so pointing that at each pane in turn is
        // enough — no second, pane-targeted copy of the table. A window- or app-level action
        // (new_tab, quit, splits...) runs once, which is Ghostty's rule for the prefix.
        if (all && ActionCatalog.IsSurface(action))
        {
            foreach (TerminalPane pane in PanesInWindow())
            {
                _surfaceTarget = pane;
                try
                {
                    RunKeybindActionCore(action);
                }
                finally
                {
                    _surfaceTarget = null;
                }
            }
            return;
        }

        RunKeybindActionCore(action);
    }

    /// <summary>ESC, the CSI introducer when asked for, and the body, as one write.</summary>
    private static byte[] Introduce(byte[] body, bool csi)
    {
        int prefix = csi ? 2 : 1;
        var sequence = new byte[prefix + body.Length];
        sequence[0] = 0x1B;
        if (csi) sequence[1] = (byte)'[';
        body.CopyTo(sequence, prefix);
        return sequence;
    }

    /// <summary>
    /// Runs a "global:" binding's action on this window, whichever window had the focus when
    /// the chord was pressed. "global:" implies "all:", so a surface action runs once per
    /// pane; window- and app-level actions run once.
    /// </summary>
    internal void RunGlobalAction(string action) => RunKeybindAction(action, all: true);

    /// <summary>A snapshot, because an "all:" action may close panes while it runs.</summary>
    private List<TerminalPane> PanesInWindow()
    {
        var panes = new List<TerminalPane>();
        foreach (Tab tab in _tabs) ForEachPane(tab, panes.Add);
        return panes;
    }

    /// <summary>The one action dispatch, with ActivePane() resolved by the caller.</summary>
    private void RunKeybindActionCore(string action)
    {
        // "ignore" is a real binding that does nothing: the key is consumed and nothing is
        // encoded. "unconsumed:ctrl+a=ignore" is the documented way to forward a key.
        if (string.Equals(action, "ignore", StringComparison.Ordinal)) return;

        // "text:" takes Zig string-literal escapes and is decoded when the binding runs, like
        // Ghostty; "csi:" and "esc:" take their value literally and only get the prefix.
        const string TextAction = "text:";
        const string CsiAction = "csi:";
        const string EscAction = "esc:";

        if (action.StartsWith(TextAction, StringComparison.Ordinal))
        {
            if (ActionText.TryDecode(action[TextAction.Length..], out byte[] text))
                ActivePane()?.SendRaw(text);
            else
                Diag.Warn("keybind", $"text binding has an invalid escape: '{action}'");
            return;
        }

        // "csi:" takes the sequence without the ESC [ header. Its value goes through the
        // same escape decoder as "text:", so csi:\x41 and csi:A send the same bytes.
        if (action.StartsWith(CsiAction, StringComparison.Ordinal))
        {
            if (ActionText.TryDecode(action[CsiAction.Length..], out byte[] body))
                ActivePane()?.SendRaw(Introduce(body, csi: true));
            else
                Diag.Warn("keybind", $"csi binding has an invalid escape: '{action}'");
            return;
        }

        // "cursor_key:<normal>,<application>" sends one of two sequences depending on DECCKM,
        // so a custom chord can behave like an arrow key in vim/less. Upstream defines the
        // action but cannot parse it from a config file, so the spelling here is ours.
        const string CursorKeyAction = "cursor_key:";
        if (action.StartsWith(CursorKeyAction, StringComparison.Ordinal))
        {
            if (!ActionText.TryDecodePair(action[CursorKeyAction.Length..], out byte[] normal, out byte[] application))
            {
                Diag.Warn("keybind", $"cursor_key needs 'normal,application': '{action}'");
                return;
            }

            TerminalPane? pane = ActivePane();
            if (pane is null) return;
            pane.SendRaw(pane.CursorKeysApplication && application.Length > 0 ? application : normal);
            return;
        }

        // "esc:" keeps its value literal, matching Ghostty's esc: action.
        if (action.StartsWith(EscAction, StringComparison.Ordinal))
        {
            byte[] body = System.Text.Encoding.UTF8.GetBytes(action[EscAction.Length..]);
            ActivePane()?.SendRaw(Introduce(body, csi: false));
            return;
        }

        // Key tables live on the surface that owns the keyboard, so the stack actions
        // always target the focused pane (or the one "all:" is currently pointing at).
        const string Activate = "activate_key_table:";
        const string ActivateOnce = "activate_key_table_once:";
        if (action.StartsWith(Activate, StringComparison.Ordinal))
        {
            ActivateKeyTable(action[Activate.Length..], once: false);
            return;
        }
        if (action.StartsWith(ActivateOnce, StringComparison.Ordinal))
        {
            ActivateKeyTable(action[ActivateOnce.Length..], once: true);
            return;
        }
        if (action == "deactivate_key_table")
        {
            ActivePane()?.DeactivateKeyTable();
            return;
        }
        if (action == "deactivate_all_key_tables")
        {
            ActivePane()?.DeactivateAllKeyTables();
            return;
        }

        // Parameterized Ghostty actions: catalog exemplars like set_font_size:14 are fixed ids,
        // but user keybinds may pass any valid parameter value.
        if (action.StartsWith("adjust_selection:", StringComparison.Ordinal))
        {
            RunSelectionDirection(action["adjust_selection:".Length..]);
            return;
        }
        if (action.StartsWith("set_font_size:", StringComparison.Ordinal) &&
            ActionParameterParser.TryParseFiniteDouble(action["set_font_size:".Length..], out double points))
        {
            ActivePane()?.SetFontSize(points);
            return;
        }
        if (action.StartsWith("scroll_page_fractional:", StringComparison.Ordinal) &&
            ActionParameterParser.TryParseFiniteDouble(action["scroll_page_fractional:".Length..], out double fraction))
        {
            ActivePane()?.ScrollPageFractional(fraction);
            return;
        }
        if (action.StartsWith("scroll_page_lines:", StringComparison.Ordinal) &&
            ActionParameterParser.TryParseInt(action["scroll_page_lines:".Length..], out int lines))
        {
            ActivePane()?.ScrollLines(lines);
            return;
        }
        if (action.StartsWith("scroll_to_row:", StringComparison.Ordinal) &&
            ActionParameterParser.TryParseRow(action["scroll_to_row:".Length..], out ulong row))
        {
            ActivePane()?.ScrollToRow(row);
            return;
        }
        const string WriteScreen = "write_screen_file:";
        const string WriteScrollback = "write_scrollback_file:";
        const string WriteSelection = "write_selection_file:";
        if (action.StartsWith(WriteScreen, StringComparison.Ordinal))
        {
            RunWriteFileAction(action[WriteScreen.Length..], "screen");
            return;
        }
        if (action.StartsWith(WriteScrollback, StringComparison.Ordinal))
        {
            RunWriteFileAction(action[WriteScrollback.Length..], "scrollback");
            return;
        }
        if (action.StartsWith(WriteSelection, StringComparison.Ordinal))
        {
            RunWriteFileAction(action[WriteSelection.Length..], "selection");
            return;
        }

        if (_keybindActions.TryGetValue(action, out Action? run))
        {
            run();
            return;
        }
        Diag.Log("keybind", $"no handler for action '{action}'");
    }

    private void RunWriteFileAction(string param, string kind)
    {
        if (ActionParameterParser.TryParseWriteAction(param, out string mode, out string format))
        {
            string emit = format == "plain" ? string.Empty : format;
            WriteTerminalFile(kind, emit, mode);
        }
        else
        {
            Diag.Warn("keybind", $"invalid write_{kind}_file parameter: '{param}'");
        }
    }

    /// <summary>
    /// Pushes a named table onto the focused surface. An unknown name is a no-op, which is
    /// what Ghostty does for a table the config never defined.
    /// </summary>
    private void ActivateKeyTable(string name, bool once)
    {
        TerminalPane? pane = ActivePane();
        if (pane is null) return;
        if (!_keybinds.HasTable(name))
        {
            Diag.Log("keybind", $"no key table '{name}'");
            return;
        }
        pane.ActivateKeyTable(name, once);
    }
}
