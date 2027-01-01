using System;
using System.Collections.Generic;
using System.Globalization;
using Microsoft.UI.Xaml;

namespace Gui.Term;

public sealed partial class Workspace
{
    /// <summary>
    /// Handlers keyed by the action ids "keybind" lines use. Filled in one place from the
    /// catalog's ids, so a bound action runs exactly the code its palette row runs.
    /// </summary>
    private readonly Dictionary<string, Action> _keybindActions = new(StringComparer.Ordinal);

    /// <summary>
    /// The "performable:" checks that are not always true, keyed by action id. Built from the
    /// catalog's preconditions, so the check lives next to the action it gates.
    /// </summary>
    private readonly Dictionary<string, Func<bool>> _actionPreconditions = new(StringComparer.Ordinal);

    /// <summary>The window state an action label may depend on.</summary>
    private ActionLabelContext LabelContext => new(_placement != TabPlacement.Top);

    private void RegisterActionHandlers()
    {
        _keybindActions.Clear();

        _keybindActions["new_tab"] = RequestNewTab;
        _keybindActions["next_tab"] = () => CycleTab(1);
        _keybindActions["previous_tab"] = () => CycleTab(-1);
        _keybindActions["last_tab"] = ActivateLastTab;
        _keybindActions["move_tab:-1"] = () => MoveTab(_active, _active - 1);
        _keybindActions["move_tab:1"] = () => MoveTab(_active, _active + 1);
        _keybindActions["move_tab_to_new_window"] = () =>
        {
            // Moving the only tab would just recreate the window; the tab menu disables it.
            if (_tabs.Count > 1) MoveTabToNewWindow(_tabs[_active]);
        };
        for (int slot = 1; slot <= 8; slot++)
        {
            int target = slot;
            _keybindActions[$"goto_tab:{target}"] = () =>
            {
                if (target <= _tabs.Count) Activate(target - 1);
            };
        }
        _keybindActions["close_tab:this"] = () =>
        {
            if (_tabs.Count > 0) CloseTab(_active);
        };
        _keybindActions["close_tab:other"] = () =>
        {
            if (_tabs.Count > 0) CloseOtherTabs(_tabs[_active]);
        };
        _keybindActions["close_tab:right"] = () =>
        {
            if (_tabs.Count > 0) CloseTabsToTheRight(_tabs[_active]);
        };

        _keybindActions["new_split:right"] = () => SplitFocused(SplitDirection.Right);
        _keybindActions["new_split:down"] = () => SplitFocused(SplitDirection.Down);
        _keybindActions["new_split:left"] = () => SplitFocused(SplitDirection.Left);
        _keybindActions["new_split:up"] = () => SplitFocused(SplitDirection.Up);
        _keybindActions["goto_split:previous"] = () => CyclePane(-1);
        _keybindActions["goto_split:next"] = () => CyclePane(1);
        _keybindActions["goto_split:left"] = () => FocusPaneTowards(-1, 0);
        _keybindActions["goto_split:right"] = () => FocusPaneTowards(1, 0);
        _keybindActions["goto_split:up"] = () => FocusPaneTowards(0, -1);
        _keybindActions["goto_split:down"] = () => FocusPaneTowards(0, 1);
        _keybindActions["resize_split:left"] = () => ResizeSplit(-1, 0);
        _keybindActions["resize_split:right"] = () => ResizeSplit(1, 0);
        _keybindActions["resize_split:up"] = () => ResizeSplit(0, -1);
        _keybindActions["resize_split:down"] = () => ResizeSplit(0, 1);
        _keybindActions["toggle_split_zoom"] = TogglePaneZoom;
        _keybindActions["toggle_readonly"] = ToggleReadOnlyMode;
        _keybindActions["equalize_splits"] = EqualizeSplits;
        _keybindActions["close_surface"] = CloseFocusedPane;

        _keybindActions["increase_font_size:1"] = () => ActivePane()?.AdjustFontSize(1.0f);
        _keybindActions["decrease_font_size:1"] = () => ActivePane()?.AdjustFontSize(-1.0f);
        _keybindActions["reset_font_size"] = () => ActivePane()?.ResetFontSize();
        _keybindActions["scroll_to_top"] = () => ActivePane()?.ScrollToTop();
        _keybindActions["scroll_to_bottom"] = () => ActivePane()?.ScrollToBottom();
        _keybindActions["scroll_to_selection"] = () => ActivePane()?.ScrollToSelection();
        _keybindActions["scroll_page_up"] = () => ActivePane()?.ScrollPage(true);
        _keybindActions["scroll_page_down"] = () => ActivePane()?.ScrollPage(false);
        _keybindActions["jump_to_prompt:-1"] = () => ActivePane()?.JumpToPrompt(-1);
        _keybindActions["jump_to_prompt:1"] = () => ActivePane()?.JumpToPrompt(1);
        _keybindActions["select_all"] = () => ActivePane()?.SelectAll();
        _keybindActions["adjust_selection:left"] = () => ActivePane()?.AdjustSelection(-1, 0);
        _keybindActions["adjust_selection:right"] = () => ActivePane()?.AdjustSelection(1, 0);
        _keybindActions["adjust_selection:up"] = () => ActivePane()?.AdjustSelection(0, -1);
        _keybindActions["adjust_selection:down"] = () => ActivePane()?.AdjustSelection(0, 1);
        _keybindActions["clear_screen"] = () => ActivePane()?.ClearScreen();
        _keybindActions["reset"] = () => ActivePane()?.ResetTerminal();

        _keybindActions["copy_to_clipboard"] = () => ActivePane()?.CopyToClipboard();
        _keybindActions["copy_to_clipboard:plain"] = () => ActivePane()?.CopySelection();
        _keybindActions["copy_to_clipboard:vt"] = () => ActivePane()?.CopySelectionAnsi();
        _keybindActions["copy_to_clipboard:html"] = () => ActivePane()?.CopySelectionHtml();
        _keybindActions["copy_url_to_clipboard"] = () => ActivePane()?.CopyUrlAtPointer();
        _keybindActions["copy_title_to_clipboard"] = CopyActiveTitle;
        _keybindActions["paste_from_clipboard"] = () => ActivePane()?.PasteFromClipboard();
        _keybindActions["paste_from_selection"] = () => ActivePane()?.PasteSelection();
        _keybindActions["write_screen_file:copy"] = () => WriteTerminalFile(false, string.Empty, "copy");
        _keybindActions["write_screen_file:paste"] = () => WriteTerminalFile(false, string.Empty, "paste");
        _keybindActions["write_screen_file:open"] = () => WriteTerminalFile(false, string.Empty, "open");
        _keybindActions["write_scrollback_file:copy"] = () => WriteTerminalFile("scrollback", string.Empty, "copy");
        _keybindActions["write_scrollback_file:paste"] = () => WriteTerminalFile("scrollback", string.Empty, "paste");
        _keybindActions["write_scrollback_file:open"] = () => WriteTerminalFile("scrollback", string.Empty, "open");
        _keybindActions["write_selection_file:copy"] = () => WriteTerminalFile(true, string.Empty, "copy");
        _keybindActions["write_selection_file:paste"] = () => WriteTerminalFile(true, string.Empty, "paste");
        _keybindActions["write_selection_file:open"] = () => WriteTerminalFile(true, string.Empty, "open");

        _keybindActions["start_search"] = () => ActivePane()?.ShowSearch();
        _keybindActions["search_selection"] = () => ActivePane()?.SearchSelection();
        _keybindActions["end_search"] = () => ActivePane()?.HideSearch();
        _keybindActions["navigate_search:next"] = () => ActivePane()?.SearchNext();
        _keybindActions["navigate_search:previous"] = () => ActivePane()?.SearchPrevious();

        _keybindActions["new_window"] = OpenNewWindow;
        _keybindActions["toggle_sidebar"] = ToggleSidebar;
        _keybindActions["toggle_maximize"] = ToggleMaximize;
        _keybindActions["toggle_fullscreen"] = ToggleFullscreen;
        _keybindActions["toggle_window_float_on_top"] = ToggleFloatOnTop;
        _keybindActions["reset_window_size"] = ResetWindowSize;
        _keybindActions["show_on_screen_keyboard"] = ShowOnScreenKeyboard;
        _keybindActions["toggle_mouse_reporting"] = ToggleMouseReportingMode;
        _keybindActions["prompt_surface_title"] = () => PromptSurfaceTitle();
        _keybindActions["prompt_tab_title"] = () =>
        {
            if (_tabs.Count == 0) return;
            PromptTabTitle(_tabs[_active]);
        };
        _keybindActions["prompt_window_title"] = () => PromptWindowTitle();
        _keybindActions["close_window"] = CloseWindow;
        _keybindActions["close_all_windows"] = QuitApplication;

        _keybindActions["toggle_command_palette"] = () =>
        {
            if (_paletteLayer is not null && _paletteLayer.Visibility == Visibility.Visible)
                HideCommandPalette();
            else
                ShowCommandPalette();
        };
        _keybindActions["open_config"] = ShowSettings;
        _keybindActions["open_config:new_window"] = OpenConfigInNewWindow;
        _keybindActions["open_config_file"] = OpenConfig;
        _keybindActions["reload_config"] = ReloadConfig;
        _keybindActions["quit"] = QuitApplication;

        _keybindActions["toggle_quick_terminal"] = QuickTerminal.Toggle;

        _keybindActions["change_theme"] = ShowThemePalette;
        _keybindActions["toggle_compact"] = () => SetDensity(!_config.Compact);
        _keybindActions["toggle_pane_header"] = () =>
            ApplyPaneHeaderChoice(_config.PaneHeader == "hidden" ? "show" : "hidden");
        _keybindActions["goto_window:previous"] = () => App.CycleWindows(-1);
        _keybindActions["goto_window:next"] = () => App.CycleWindows(1);
        _keybindActions["toggle_visibility"] = App.ToggleWindowsVisibility;

        // Remaining catalog exemplars for parameterized actions (inPalette: false). The same
        // helpers also serve arbitrary parameter values in RunKeybindActionCore.
        foreach (string dir in new[]
            { "left", "right", "up", "down", "home", "end", "page_up", "page_down", "beginning_of_line", "end_of_line" })
        {
            string captured = dir;
            _keybindActions[$"adjust_selection:{captured}"] = () => RunSelectionDirection(captured);
        }
        _keybindActions["scroll_page_fractional:0.5"] = () => ActivePane()?.ScrollPageFractional(0.5);
        _keybindActions["scroll_page_fractional:-0.5"] = () => ActivePane()?.ScrollPageFractional(-0.5);
        _keybindActions["scroll_page_lines:1"] = () => ActivePane()?.ScrollLines(1);
        _keybindActions["scroll_page_lines:-1"] = () => ActivePane()?.ScrollLines(-1);
        _keybindActions["scroll_to_row:0"] = () => ActivePane()?.ScrollToRow(0);
        _keybindActions["set_font_size:14"] = () => ActivePane()?.SetFontSize(14.0);

        // Ghostty's mixed copy spelling means the same as the plain action here.
        _keybindActions["copy_to_clipboard:mixed"] = _keybindActions["copy_to_clipboard"];

        RegisterActionPreconditions();

        foreach (ActionInfo info in ActionCatalog.All)
        {
            if (info.InPalette && !_keybindActions.ContainsKey(info.Id))
                Diag.Warn("action", $"no handler for palette action '{info.Id}'");
        }
    }

    private void RunSelectionDirection(string direction)
    {
        // Keep the existing cell-by-cell anchor rules for the four basic arrows; the other six
        // Ghostty directions delegate to libghostty's native selection adjust.
        switch (direction)
        {
            case "left": ActivePane()?.AdjustSelection(-1, 0); return;
            case "right": ActivePane()?.AdjustSelection(1, 0); return;
            case "up": ActivePane()?.AdjustSelection(0, -1); return;
            case "down": ActivePane()?.AdjustSelection(0, 1); return;
        }
        if (ActionParameterParser.TryParseSelectionAdjust(direction, out int adjustment))
            ActivePane()?.AdjustSelectionDirection(adjustment);
    }

    private void RegisterActionPreconditions()
    {
        _actionPreconditions.Clear();

        foreach (ActionInfo info in ActionCatalog.All)
        {
            if (info.Precondition == ActionPrecondition.None) continue;

            if (info.Precondition == ActionPrecondition.TabSlot)
            {
                int slot = int.Parse(info.Id["goto_tab:".Length..], CultureInfo.InvariantCulture);
                _actionPreconditions[info.Id] = () => slot <= _tabs.Count;
                continue;
            }

            ActionPrecondition precondition = info.Precondition;
            _actionPreconditions[info.Id] = () => Satisfies(precondition);
        }
    }

    private bool Satisfies(ActionPrecondition precondition) => precondition switch
    {
        ActionPrecondition.Selection => ActivePane()?.HasSelection() == true,
        ActionPrecondition.SearchActive => ActivePane()?.SearchActive == true,
        ActionPrecondition.SecondTab => _tabs.Count > 1,
        ActionPrecondition.SecondPane => ActiveTabPaneCount() > 1,
        ActionPrecondition.ScrollUp => ActivePane()?.CanScrollBack == true,
        ActionPrecondition.ScrollDown => ActivePane()?.ScrolledBack == true,
        _ => true,
    };

    /// <summary>How many panes the active tab holds, for the split actions.</summary>
    private int ActiveTabPaneCount()
    {
        if (_tabs.Count == 0) return 0;
        int count = 0;
        ForEachPane(_tabs[_active], _ => count++);
        return count;
    }

    /// <summary>
    /// The "performable:" prefix asks whether an action can do anything right now, so a
    /// binding that cannot run leaves the key to the program instead of swallowing it.
    /// </summary>
    private bool CanPerform(string action) =>
        !_actionPreconditions.TryGetValue(action, out Func<bool>? check) || check();

    /// <summary>Action id to the label the shortcut page and its search show for it.</summary>
    private Dictionary<string, string> KeybindActionLabels()
    {
        var labels = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (ActionInfo info in ActionCatalog.All)
            labels[info.Id] = info.Label(LabelContext);
        return labels;
    }
}
