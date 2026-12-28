using System;
using System.Collections.Generic;

namespace Gui.Term;

/// <summary>
/// Where an action applies. "all:" and "global:" run a surface action once per pane and a
/// window action once.
/// </summary>
public enum ActionScope
{
    Window,
    Surface,
}

/// <summary>The state a "performable:" binding asks about before the action may run.</summary>
public enum ActionPrecondition
{
    None,
    Selection,
    SearchActive,
    SecondTab,
    SecondPane,
    ScrollUp,
    ScrollDown,
    TabSlot,
}

/// <summary>The shortcut page's groups, in display order.</summary>
public enum ActionGroup
{
    Tabs,
    Panes,
    Terminal,
    Clipboard,
    Search,
    Window,
    App,
}

/// <summary>What a label may depend on: the tab rail's edge changes the move-tab wording.</summary>
public readonly record struct ActionLabelContext(bool VerticalTabs);

/// <summary>
/// One action a "keybind" line can name. This table is the single definition of the action:
/// the palette builds its rows from it, the shortcut page groups it, the dispatcher keys its
/// handler by it, and "all:" / "performable:" read its scope and precondition.
/// </summary>
public sealed record ActionInfo(
    string Id,
    Func<ActionLabelContext, string> Label,
    ActionGroup? Group,
    ActionScope Scope = ActionScope.Window,
    ActionPrecondition Precondition = ActionPrecondition.None,
    bool InPalette = true,
    string Hint = "");

public static class ActionCatalog
{
    private static readonly Dictionary<string, ActionInfo> ById = new(StringComparer.Ordinal);

    /// <summary>Every action, in the order the shortcut page lists them.</summary>
    public static IReadOnlyList<ActionInfo> All { get; } = Define();

    /// <summary>The shortcut page's groups and titles, in display order.</summary>
    public static IReadOnlyList<(ActionGroup Group, string Title)> Groups { get; } = new[]
    {
        (ActionGroup.Tabs, Strings.SettingsKeysGroupTabs),
        (ActionGroup.Panes, Strings.SettingsKeysGroupPanes),
        (ActionGroup.Terminal, Strings.SettingsKeysGroupTerminal),
        (ActionGroup.Clipboard, Strings.SettingsKeysGroupClipboard),
        (ActionGroup.Search, Strings.SettingsKeysGroupSearch),
        (ActionGroup.Window, Strings.SettingsKeysGroupWindow),
        (ActionGroup.App, Strings.SettingsKeysGroupApp),
    };

    public static ActionInfo? Find(string id) =>
        ById.TryGetValue(id, out ActionInfo? info) ? info : null;

    /// <summary>
    /// True when "all:" runs the action once per pane. The parameterized byte senders have no
    /// fixed id, so their surface scope is answered by prefix.
    /// </summary>
    public static bool IsSurface(string action)
    {
        if (ById.TryGetValue(action, out ActionInfo? info)) return info.Scope == ActionScope.Surface;

        return action.StartsWith("text:", StringComparison.Ordinal)
            || action.StartsWith("csi:", StringComparison.Ordinal)
            || action.StartsWith("esc:", StringComparison.Ordinal)
            || action.StartsWith("cursor_key:", StringComparison.Ordinal);
    }

    private static IReadOnlyList<ActionInfo> Define()
    {
        var all = new List<ActionInfo>();

        // Hint is the shortcut the palette shows when the action has no default chord; an
        // action with defaults takes its label from the live key map instead.
        ActionInfo A(string id, Func<ActionLabelContext, string> label, ActionGroup? group,
            ActionScope scope = ActionScope.Window,
            ActionPrecondition precondition = ActionPrecondition.None,
            bool inPalette = true, string hint = "")
        {
            var info = new ActionInfo(id, label, group, scope, precondition, inPalette, hint);
            ById.Add(id, info);
            all.Add(info);
            return info;
        }

        const ActionScope Surface = ActionScope.Surface;
        const ActionPrecondition Selection = ActionPrecondition.Selection;
        const ActionPrecondition SearchActive = ActionPrecondition.SearchActive;
        const ActionPrecondition SecondTab = ActionPrecondition.SecondTab;
        const ActionPrecondition SecondPane = ActionPrecondition.SecondPane;
        const ActionPrecondition ScrollUp = ActionPrecondition.ScrollUp;
        const ActionPrecondition ScrollDown = ActionPrecondition.ScrollDown;
        const ActionPrecondition TabSlot = ActionPrecondition.TabSlot;

        // ---- tabs ----
        A("new_tab", _ => Strings.NewTab, ActionGroup.Tabs);
        A("next_tab", _ => Strings.NextTab, ActionGroup.Tabs, precondition: SecondTab);
        A("previous_tab", _ => Strings.PreviousTab, ActionGroup.Tabs, precondition: SecondTab);
        A("last_tab", _ => Strings.LastTab, ActionGroup.Tabs, precondition: SecondTab);
        A("move_tab:-1",
            ctx => ctx.VerticalTabs ? Strings.MoveTabUp : Strings.MoveTabLeft,
            ActionGroup.Tabs, precondition: SecondTab);
        A("move_tab:1",
            ctx => ctx.VerticalTabs ? Strings.MoveTabDown : Strings.MoveTabRight,
            ActionGroup.Tabs, precondition: SecondTab);
        A("move_tab_to_new_window", _ => Strings.MoveTabToNewWindow, ActionGroup.Tabs);
        for (int slot = 1; slot <= 8; slot++)
        {
            int captured = slot;
            A($"goto_tab:{captured}", _ => Strings.GoToTab(captured), ActionGroup.Tabs,
                precondition: TabSlot, inPalette: false);
        }
        A("close_tab:this", _ => Strings.CloseTab, ActionGroup.Tabs);
        A("close_tab:other", _ => Strings.CloseOtherTabs, ActionGroup.Tabs);
        A("close_tab:right", _ => Strings.CloseTabsToTheRight, ActionGroup.Tabs);

        // ---- panes ----
        A("new_split:right", _ => Strings.SplitRight, ActionGroup.Panes);
        A("new_split:down", _ => Strings.SplitDown, ActionGroup.Panes);
        A("new_split:left", _ => Strings.SplitLeft, ActionGroup.Panes);
        A("new_split:up", _ => Strings.SplitUp, ActionGroup.Panes);
        A("goto_split:previous", _ => Strings.FocusSplitPrevious, ActionGroup.Panes, precondition: SecondPane);
        A("goto_split:next", _ => Strings.FocusSplitNext, ActionGroup.Panes, precondition: SecondPane);
        A("goto_split:left", _ => Strings.FocusSplitLeft, ActionGroup.Panes, precondition: SecondPane);
        A("goto_split:right", _ => Strings.FocusSplitRight, ActionGroup.Panes, precondition: SecondPane);
        A("goto_split:up", _ => Strings.FocusSplitUp, ActionGroup.Panes, precondition: SecondPane);
        A("goto_split:down", _ => Strings.FocusSplitDown, ActionGroup.Panes, precondition: SecondPane);
        A("resize_split:left", _ => Strings.ResizeSplitLeft, ActionGroup.Panes, precondition: SecondPane);
        A("resize_split:right", _ => Strings.ResizeSplitRight, ActionGroup.Panes, precondition: SecondPane);
        A("resize_split:up", _ => Strings.ResizeSplitUp, ActionGroup.Panes, precondition: SecondPane);
        A("resize_split:down", _ => Strings.ResizeSplitDown, ActionGroup.Panes, precondition: SecondPane);
        A("toggle_split_zoom", _ => Strings.ToggleZoom, ActionGroup.Panes, precondition: SecondPane);
        A("toggle_readonly", _ => Strings.ToggleReadOnly, ActionGroup.Panes, Surface);
        A("equalize_splits", _ => Strings.EqualizeSplits, ActionGroup.Panes);
        A("close_surface", _ => Strings.CloseTerminal, ActionGroup.Panes, Surface);

        // ---- terminal ----
        A("increase_font_size:1", _ => Strings.IncreaseFontSize, ActionGroup.Terminal, Surface);
        A("decrease_font_size:1", _ => Strings.DecreaseFontSize, ActionGroup.Terminal, Surface);
        A("reset_font_size", _ => Strings.ResetFontSize, ActionGroup.Terminal, Surface);
        A("scroll_to_top", _ => Strings.ScrollToTop, ActionGroup.Terminal, Surface, ScrollUp);
        A("scroll_to_bottom", _ => Strings.ScrollToBottom, ActionGroup.Terminal, Surface, ScrollDown);
        A("scroll_to_selection", _ => Strings.ScrollToSelection, ActionGroup.Terminal, Surface, Selection);
        A("scroll_page_up", _ => Strings.ScrollPageUp, ActionGroup.Terminal, Surface, ScrollUp);
        A("scroll_page_down", _ => Strings.ScrollPageDown, ActionGroup.Terminal, Surface, ScrollDown);
        A("jump_to_prompt:-1", _ => Strings.JumpToPreviousPrompt, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("jump_to_prompt:1", _ => Strings.JumpToNextPrompt, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("select_all", _ => Strings.SelectAll, ActionGroup.Terminal, Surface);
        A("adjust_selection:left", _ => Strings.AdjustSelectionLeft, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:right", _ => Strings.AdjustSelectionRight, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:up", _ => Strings.AdjustSelectionUp, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:down", _ => Strings.AdjustSelectionDown, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:page_up", _ => Strings.AdjustSelectionPageUp, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:page_down", _ => Strings.AdjustSelectionPageDown, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:home", _ => Strings.AdjustSelectionHome, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:end", _ => Strings.AdjustSelectionEnd, ActionGroup.Terminal, Surface,
            Selection, inPalette: false);
        A("adjust_selection:beginning_of_line", _ => Strings.AdjustSelectionLineStart, ActionGroup.Terminal,
            Surface, Selection, inPalette: false);
        A("adjust_selection:end_of_line", _ => Strings.AdjustSelectionLineEnd, ActionGroup.Terminal,
            Surface, Selection, inPalette: false);
        A("scroll_page_fractional:0.5", _ => Strings.ScrollDownHalfPage, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("scroll_page_fractional:-0.5", _ => Strings.ScrollUpHalfPage, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("scroll_page_lines:1", _ => Strings.ScrollDownOneLine, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("scroll_page_lines:-1", _ => Strings.ScrollUpOneLine, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("scroll_to_row:0", _ => Strings.ScrollToRow0, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("set_font_size:14", _ => Strings.SetFontSize14, ActionGroup.Terminal, Surface,
            inPalette: false);
        A("clear_screen", _ => Strings.ClearScreen, ActionGroup.Terminal, Surface);
        A("reset", _ => Strings.ResetTerminal, ActionGroup.Terminal, Surface);

        // ---- clipboard ----
        A("copy_to_clipboard", _ => Strings.CopyToClipboard, ActionGroup.Clipboard, Surface, Selection);
        A("copy_to_clipboard:plain", _ => Strings.CopySelectionPlain, ActionGroup.Clipboard, Surface,
            Selection, hint: "Ctrl+Shift+C");
        A("copy_to_clipboard:vt", _ => Strings.CopySelectionAnsi, ActionGroup.Clipboard, Surface, Selection);
        A("copy_to_clipboard:html", _ => Strings.CopySelectionHtml, ActionGroup.Clipboard, Surface, Selection);
        A("copy_url_to_clipboard", _ => Strings.CopyUrl, ActionGroup.Clipboard, Surface);
        A("copy_title_to_clipboard", _ => Strings.CopyTitle, ActionGroup.Clipboard, Surface);
        A("paste_from_clipboard", _ => Strings.PasteFromClipboard, ActionGroup.Clipboard, Surface);
        A("paste_from_selection", _ => Strings.PasteFromSelection, ActionGroup.Clipboard, Surface, Selection);
        A("write_screen_file:copy", _ => Strings.WriteScreenFile("copy", string.Empty),
            ActionGroup.Clipboard, Surface);
        A("write_screen_file:paste", _ => Strings.WriteScreenFile("paste", string.Empty),
            ActionGroup.Clipboard, Surface);
        A("write_screen_file:open", _ => Strings.WriteScreenFile("open", string.Empty),
            ActionGroup.Clipboard, Surface);
        A("write_scrollback_file:copy", _ => Strings.WriteScrollbackFileCopy, ActionGroup.Clipboard, Surface);
        A("write_scrollback_file:paste", _ => Strings.WriteScrollbackFilePaste, ActionGroup.Clipboard, Surface);
        A("write_scrollback_file:open", _ => Strings.WriteScrollbackFileOpen, ActionGroup.Clipboard, Surface);
        A("write_selection_file:copy", _ => Strings.WriteSelectionFileCopy, ActionGroup.Clipboard, Surface);
        A("write_selection_file:paste", _ => Strings.WriteSelectionFilePaste, ActionGroup.Clipboard, Surface);
        A("write_selection_file:open", _ => Strings.WriteSelectionFileOpen, ActionGroup.Clipboard, Surface);

        // ---- search ----
        A("start_search", _ => Strings.StartSearch, ActionGroup.Search, Surface);
        A("search_selection", _ => Strings.SearchSelection, ActionGroup.Search, Surface, Selection);
        A("end_search", _ => Strings.EndSearch, ActionGroup.Search, Surface, SearchActive, hint: "Esc");
        A("navigate_search:next", _ => Strings.NextSearchResult, ActionGroup.Search, Surface,
            SearchActive, hint: "Enter");
        A("navigate_search:previous", _ => Strings.PreviousSearchResult, ActionGroup.Search, Surface,
            SearchActive, hint: "Shift+Enter");

        // ---- window ----
        A("new_window", _ => Strings.NewWindow, ActionGroup.Window);
        A("toggle_sidebar", _ => Strings.ToggleSidebar, ActionGroup.Window);
        A("toggle_maximize", _ => Strings.ToggleMaximize, ActionGroup.Window);
        A("toggle_fullscreen", _ => Strings.ToggleFullscreen, ActionGroup.Window);
        A("toggle_window_float_on_top", _ => Strings.ToggleFloatOnTop, ActionGroup.Window);
        A("reset_window_size", _ => Strings.ResetWindowSize, ActionGroup.Window);
        A("show_on_screen_keyboard", _ => Strings.ShowOnScreenKeyboard, ActionGroup.Window);
        A("toggle_mouse_reporting", _ => Strings.ToggleMouseReporting, ActionGroup.Window, Surface);
        A("prompt_surface_title", _ => Strings.ChangeTerminalTitle, ActionGroup.Window, Surface);
        A("prompt_tab_title", _ => Strings.ChangeTabTitle, ActionGroup.Window);
        A("prompt_window_title", _ => Strings.ChangeWindowTitle, ActionGroup.Window);
        A("close_window", _ => Strings.CloseWindowCommand, ActionGroup.Window);
        A("close_all_windows", _ => Strings.CloseAllWindows, ActionGroup.Window);
        A("change_theme", _ => Strings.ChangeTheme, ActionGroup.Window);
        A("toggle_compact", _ => Strings.ToggleCompact, ActionGroup.Window);
        A("toggle_pane_header", _ => Strings.TogglePaneHeader, ActionGroup.Window);
        A("goto_window:previous", _ => Strings.GotoWindowPrevious, ActionGroup.Window);
        A("goto_window:next", _ => Strings.GotoWindowNext, ActionGroup.Window);
        A("toggle_visibility", _ => Strings.ToggleWindowVisibility, ActionGroup.Window);

        // ---- app ----
        A("toggle_command_palette", _ => Strings.CommandPalette, ActionGroup.App, inPalette: false);
        A("open_config", _ => Strings.Settings, ActionGroup.App);
        A("open_config:new_window", _ => Strings.OpenConfigNewWindow, ActionGroup.App);
        A("open_config_file", _ => Strings.OpenConfigOs, ActionGroup.App);
        A("reload_config", _ => Strings.ReloadConfig, ActionGroup.App);
        A("quit", _ => Strings.Quit, ActionGroup.App);

        // The quick terminal's chord is user-added and the shortcut page leaves it to the
        // "Other" group once it is bound, like it did before the table existed.
        A("toggle_quick_terminal", _ => Strings.ToggleQuickTerminal, null);

        return all;
    }
}
