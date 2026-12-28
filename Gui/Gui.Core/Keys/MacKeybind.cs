using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace Gui.Term;

/// <summary>A trigger key: a physical Ghostty key, a Unicode codepoint or catch_all.</summary>
public sealed class MacKeybindTriggerKey
{
    public string Kind { get; set; } = "physical";
    public uint Value { get; set; }

    public static MacKeybindTriggerKey Physical(int key) => new() { Kind = "physical", Value = (uint)key };
    public static MacKeybindTriggerKey Unicode(uint codepoint) => new() { Kind = "unicode", Value = codepoint };
    public static MacKeybindTriggerKey CatchAll() => new() { Kind = "catchAll", Value = 0 };

    public MacKeybindTriggerKey Clone() => new() { Kind = Kind, Value = Value };

    public bool SameAs(MacKeybindTriggerKey other) =>
        Kind == other.Kind && Value == other.Value;
}

/// <summary>One chord of a keybind trigger (modifiers + key).</summary>
public sealed class MacKeybindTrigger
{
    public int Mods { get; set; }
    public MacKeybindTriggerKey Key { get; set; } = new();

    public MacKeybindTrigger Clone() => new() { Mods = Mods, Key = Key.Clone() };

    public bool SameAs(MacKeybindTrigger other) =>
        Mods == other.Mods && Key.SameAs(other.Key);

    public static bool SequenceEquals(IReadOnlyList<MacKeybindTrigger>? first,
        IReadOnlyList<MacKeybindTrigger>? second)
    {
        if (ReferenceEquals(first, second)) return true;
        if (first is null || second is null || first.Count != second.Count) return false;
        for (int i = 0; i < first.Count; i++)
            if (!first[i].SameAs(second[i])) return false;
        return true;
    }
}

/// <summary>A parsed keybind action ("new_tab", "text:hi", "csi:A", ...).</summary>
public sealed class MacKeybindAction
{
    public string Kind { get; set; } = "named";
    public string Name { get; set; } = string.Empty;
    public string? Parameter { get; set; }
    /// <summary>Base64 of the decoded bytes for a "text:" action.</summary>
    public string? TextBase64 { get; set; }

    public MacKeybindAction Clone() => new()
    {
        Kind = Kind,
        Name = Name,
        Parameter = Parameter,
        TextBase64 = TextBase64,
    };
}

public sealed class MacKeybindFlags
{
    public bool Consumed { get; set; } = true;
    public bool All { get; set; }
    public bool Global { get; set; }
    public bool Performable { get; set; }

    public MacKeybindFlags Clone() => new()
    {
        Consumed = Consumed,
        All = All,
        Global = Global,
        Performable = Performable,
    };
}

/// <summary>One bound leaf in the flat keybind table.</summary>
public sealed class MacKeybindLeaf
{
    public List<MacKeybindTrigger> Triggers { get; set; } = new();
    public List<MacKeybindAction> Actions { get; set; } = new();
    public MacKeybindFlags Flags { get; set; } = new();
    public ulong Order { get; set; }

    public MacKeybindLeaf Clone() => new()
    {
        Triggers = Triggers.Select(t => t.Clone()).ToList(),
        Actions = Actions.Select(a => a.Clone()).ToList(),
        Flags = Flags.Clone(),
        Order = Order,
    };
}

public sealed class MacKeybindIssue
{
    public string Severity { get; set; } = "error";
    public string Message { get; set; } = string.Empty;
}

/// <summary>The serializable state of a macOS keybind table.</summary>
public sealed class MacKeybindState
{
    public List<MacKeybindLeaf> Leaves { get; set; } = new();
    public ulong NextOrder { get; set; } = 1;
    public List<MacKeybindTrigger>? ChainTarget { get; set; }

    public MacKeybindState Clone() => new()
    {
        Leaves = Leaves.Select(l => l.Clone()).ToList(),
        NextOrder = NextOrder,
        ChainTarget = ChainTarget?.Select(t => t.Clone()).ToList(),
    };
}

public sealed class MacKeybindResult
{
    public MacKeybindState State { get; set; } = new();
    public List<MacKeybindIssue> Issues { get; set; } = new();
}

public sealed class MacKeybindTriggersResult
{
    public List<MacKeybindTrigger>? Triggers { get; set; }
}

public sealed class MacKeybindKeyResult
{
    public MacKeybindTriggerKey? Key { get; set; }
}

public sealed class MacKeybindTriggerResult
{
    public MacKeybindTrigger? Trigger { get; set; }
}

/// <summary>
/// macOS keybind parser: flags, trigger sequences, action validation, chains, key tables
/// and the default macOS bindings. Matching and menu shortcuts stay in the Swift UI layer.
/// </summary>
public static class MacKeybinds
{
    private static readonly string[] DefaultSpecs = BuildDefaultSpecs();

    private static string[] BuildDefaultSpecs()
    {
        var specs = new List<string>
        {
            "super+n=new_window",
            "super+t=new_tab",
            "super+shift+w=close_tab:this",
            "super+w=close_surface",
            "super+d=new_split:right",
            "super+shift+d=new_split:down",
            "super+[=goto_split:previous",
            "super+]=goto_split:next",
            "super+shift+enter=toggle_split_zoom",
            "super+ctrl+==equalize_splits",
            "super+==increase_font_size:1",
            "super+plus=increase_font_size:1",
            "super+-=decrease_font_size:1",
            "super+0=reset_font_size",
            "super+c=copy_to_clipboard",
            "super+v=paste_from_clipboard",
            "super+a=select_all",
            "super+k=clear_screen",
            "super+f=start_search",
            "super+,=open_config",
            "super+shift+,=reload_config",
            "super+shift+p=toggle_command_palette",
            "super+shift+space=toggle_quick_terminal",
            "super+q=quit",
        };
        for (int slot = 1; slot <= 8; slot++)
        {
            specs.Add($"super+digit_{slot}=goto_tab:{slot}");
            specs.Add($"super+{slot}=goto_tab:{slot}");
        }
        specs.AddRange(new[]
        {
            "super+g=navigate_search:next",
            "super+shift+g=navigate_search:previous",
            "super+e=search_selection",
            "performable:super+shift+f=end_search",
            "performable:escape=end_search",
            "performable:super+j=scroll_to_selection",
            "shift+home=scroll_to_top",
            "shift+end=scroll_to_bottom",
            "shift+page_up=scroll_page_up",
            "shift+page_down=scroll_page_down",
            "super+home=scroll_to_top",
            "super+end=scroll_to_bottom",
            "super+page_up=scroll_page_up",
            "super+page_down=scroll_page_down",
            "super+shift+arrow_up=jump_to_prompt:-1",
            "super+shift+arrow_down=jump_to_prompt:1",
            "super+alt+arrow_up=goto_split:up",
            "super+alt+arrow_down=goto_split:down",
            "super+alt+arrow_left=goto_split:left",
            "super+alt+arrow_right=goto_split:right",
            "super+ctrl+arrow_up=resize_split:up,10",
            "super+ctrl+arrow_down=resize_split:down,10",
            "super+ctrl+arrow_left=resize_split:left,10",
            "super+ctrl+arrow_right=resize_split:right,10",
            "super+ctrl+f=toggle_fullscreen",
        });
        return specs.ToArray();
    }

    public static MacKeybindState CreateDefaults()
    {
        var state = new MacKeybindState();
        foreach (string spec in DefaultSpecs)
            state = Apply(state, spec).State;
        return state;
    }

    // ---------------- triggers ----------------

    public static List<MacKeybindTrigger>? ParseTriggers(string input, string separator = ">")
    {
        if (input.Length == 0) return null;
        var parts = new List<string>();
        if (separator.Length == 1)
        {
            var current = new System.Text.StringBuilder();
            foreach (char ch in input)
            {
                if (ch == separator[0])
                {
                    parts.Add(current.ToString());
                    current.Clear();
                }
                else
                {
                    current.Append(ch);
                }
            }
            parts.Add(current.ToString());
        }
        else
        {
            parts.Add(input);
        }

        var triggers = new List<MacKeybindTrigger>();
        foreach (string part in parts)
        {
            MacKeybindTrigger? trigger = ParseTrigger(part);
            if (trigger == null) return null;
            triggers.Add(trigger);
        }
        return triggers.Count == 0 ? null : triggers;
    }

    public static MacKeybindTrigger? ParseTrigger(string input)
    {
        if (input.Length == 0) return null;
        int mods = 0;
        MacKeybindTriggerKey? key = null;
        string rem = input;
        while (rem.Length > 0)
        {
            int idx = rem.IndexOf('+');
            string part;
            if (idx < 0)
            {
                part = rem;
                rem = string.Empty;
            }
            else
            {
                part = rem[..idx];
                rem = rem[(idx + 1)..];
            }

            int? mod = ParseModifier(part);
            if (mod != null)
            {
                if ((mods & mod.Value) != 0) return null;
                mods |= mod.Value;
                continue;
            }
            if (key != null) return null;
            key = MacKeybindKeyNames.ParseKey(part);
            if (key == null) return null;
        }
        if (key == null) return null;
        return new MacKeybindTrigger { Mods = mods, Key = key };
    }

    private static int? ParseModifier(string token) => token switch
    {
        "shift" => MacKeybindKeyNames.ModShift,
        "ctrl" or "control" => MacKeybindKeyNames.ModCtrl,
        "alt" or "opt" or "option" => MacKeybindKeyNames.ModAlt,
        "super" or "cmd" or "command" => MacKeybindKeyNames.ModSuper,
        _ => null,
    };

    // ---------------- state tree operations on flat leaves ----------------

    private static bool IsPrefix(IReadOnlyList<MacKeybindTrigger> prefix,
        IReadOnlyList<MacKeybindTrigger> sequence)
    {
        if (prefix.Count > sequence.Count) return false;
        for (int i = 0; i < prefix.Count; i++)
            if (!prefix[i].SameAs(sequence[i])) return false;
        return true;
    }

    private static MacKeybindLeaf? LeafAt(MacKeybindState state, IReadOnlyList<MacKeybindTrigger> triggers)
    {
        foreach (MacKeybindLeaf leaf in state.Leaves)
            if (MacKeybindTrigger.SequenceEquals(leaf.Triggers, triggers)) return leaf;
        return null;
    }

    private static void RemoveLeaves(MacKeybindState state, IReadOnlyList<MacKeybindTrigger> triggers)
    {
        state.Leaves.RemoveAll(leaf => IsPrefix(triggers, leaf.Triggers));
    }

    private static void InsertLeaf(MacKeybindState state, List<MacKeybindTrigger> triggers, MacKeybindLeaf leaf)
    {
        state.Leaves.RemoveAll(existing =>
            IsPrefix(existing.Triggers, triggers) || IsPrefix(triggers, existing.Triggers));
        state.Leaves.Add(leaf);
    }

    private static void RemoveWithPhysicalCounterpart(MacKeybindState state, List<MacKeybindTrigger> triggers)
    {
        RemoveLeaves(state, triggers);
        if (triggers.Count == 0) return;
        MacKeybindTrigger last = triggers[^1];
        MacKeybindTriggerKey? alternateKey = null;
        if (last.Key.Kind == "unicode")
        {
            int? physical = PhysicalKeyForFoldedCodepoint(last.Key.Value);
            if (physical != null) alternateKey = MacKeybindTriggerKey.Physical(physical.Value);
        }
        else if (last.Key.Kind == "physical")
        {
            string? character = MacKeybindKeyNames.UsLayoutCharacter((int)last.Key.Value);
            if (character != null && MacKeybindKeyNames.TrySingleScalar(character, out uint scalar))
                alternateKey = MacKeybindTriggerKey.Unicode(MacKeybindKeyNames.Fold(scalar));
        }
        if (alternateKey != null)
        {
            var alternate = new List<MacKeybindTrigger>(triggers.Count);
            for (int i = 0; i < triggers.Count - 1; i++) alternate.Add(triggers[i]);
            alternate.Add(new MacKeybindTrigger { Mods = last.Mods, Key = alternateKey });
            RemoveLeaves(state, alternate);
        }
    }

    private static int? PhysicalKeyForFoldedCodepoint(uint codepoint)
    {
        if (codepoint > 0x10FFFF || (codepoint >= 0xD800 && codepoint <= 0xDFFF)) return null;
        string text = char.ConvertFromUtf32((int)codepoint);
        foreach (int key in MacKeybindKeyNames.UsLayoutKeys)
            if (MacKeybindKeyNames.UsLayoutCharacter(key) == text) return key;
        return null;
    }

    // ---------------- apply config lines ----------------

    public static MacKeybindResult Apply(MacKeybindState? baseState, string rawValue)
    {
        MacKeybindState state = baseState?.Clone() ?? new MacKeybindState();
        var issues = new List<MacKeybindIssue>();

        string value = rawValue.Trim();
        if (value.Length >= 2 && value.StartsWith("\"", StringComparison.Ordinal) &&
            value.EndsWith("\"", StringComparison.Ordinal))
        {
            value = value[1..^1];
        }

        if (value.Length == 0)
        {
            return new MacKeybindResult { State = CreateDefaults(), Issues = issues };
        }
        if (value == "clear")
        {
            state.Leaves.Clear();
            state.ChainTarget = null;
            return new MacKeybindResult { State = state, Issues = issues };
        }

        int firstEq = value.IndexOf('=');
        string beforeEq = firstEq < 0 ? value : value[..firstEq];
        int slash = beforeEq.IndexOf('/');
        if (slash >= 0)
        {
            string tableName = beforeEq[..slash];
            if (tableName.Length > 0 && !tableName.Contains('+') && !tableName.Contains('>'))
            {
                issues.Add(new MacKeybindIssue
                {
                    Severity = "warning",
                    Message = $"unsupported keybind key table \"{tableName}\": key tables are not implemented by Gui",
                });
                return new MacKeybindResult { State = state, Issues = issues };
            }
        }

        if (value.StartsWith("chain=", StringComparison.Ordinal))
            return ApplyChain(state, value);

        var (flagsOk, flags, consumed, flagIssue) = ParseFlags(value);
        if (!flagsOk)
        {
            state.ChainTarget = null;
            issues.Add(flagIssue!);
            return new MacKeybindResult { State = state, Issues = issues };
        }

        string input = value[consumed..];
        if (input.StartsWith("chain=", StringComparison.Ordinal))
        {
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": chain cannot be combined with prefixes",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }

        int eqIndex = -1;
        int index = 0;
        while (index < input.Length)
        {
            if (input[index] == '=')
            {
                char? next = index + 1 < input.Length ? input[index + 1] : null;
                if (next == '+' || next == '=')
                {
                    index++;
                    continue;
                }
                eqIndex = index;
                break;
            }
            index++;
        }
        if (eqIndex < 0)
        {
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": expected \"trigger=action\"",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }

        string triggerPart = input[..eqIndex];
        string actionPart = input[(eqIndex + 1)..];
        if (triggerPart.Length == 0)
        {
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": missing trigger before \"=\"",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }
        List<MacKeybindTrigger>? triggers = ParseTriggers(triggerPart);
        if (triggers == null)
        {
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": invalid trigger \"{triggerPart}\"",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }
        if ((flags.Global || flags.All) && triggers.Count > 1)
        {
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": global:/all: bindings cannot be key sequences",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }

        (MacKeybindAction? action, MacKeybindIssue? actionIssue) = MacKeybindActionParser.Parse(actionPart);
        if (action == null)
        {
            state.ChainTarget = null;
            issues.Add(actionIssue!);
            return new MacKeybindResult { State = state, Issues = issues };
        }

        if (action.Kind == "unbind")
        {
            RemoveWithPhysicalCounterpart(state, triggers);
            state.ChainTarget = null;
            return new MacKeybindResult { State = state, Issues = issues };
        }

        if (flags.Global)
        {
            state.ChainTarget = null;
            issues.Add(new MacKeybindIssue
            {
                Severity = "warning",
                Message = $"unsupported keybind \"{value}\": global: bindings require global event monitoring, which is not implemented by Gui",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }
        if (action.Kind == "named" && MacKeybindActionParser.RecognizedButUnsupported.Contains(action.Name))
        {
            state.ChainTarget = null;
            issues.Add(new MacKeybindIssue
            {
                Severity = "warning",
                Message = $"unsupported keybind action \"{action.Name}\": not implemented by Gui",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }

        ulong order = state.NextOrder;
        state.NextOrder = unchecked(state.NextOrder + 1);
        var leaf = new MacKeybindLeaf
        {
            Triggers = triggers,
            Actions = new List<MacKeybindAction> { action },
            Flags = flags,
            Order = order,
        };
        InsertLeaf(state, triggers, leaf);
        state.ChainTarget = triggers.Select(t => t.Clone()).ToList();
        return new MacKeybindResult { State = state, Issues = issues };
    }

    private static MacKeybindResult ApplyChain(MacKeybindState state, string value)
    {
        var issues = new List<MacKeybindIssue>();
        int eq = value.IndexOf('=');
        if (eq < 0)
        {
            state.ChainTarget = null;
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": expected \"chain=action\"",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }

        string actionPart = value[(eq + 1)..];
        (MacKeybindAction? action, MacKeybindIssue? actionIssue) = MacKeybindActionParser.Parse(actionPart);
        if (action == null)
        {
            state.ChainTarget = null;
            issues.Add(actionIssue!);
            return new MacKeybindResult { State = state, Issues = issues };
        }
        if (action.Kind == "unbind")
        {
            state.ChainTarget = null;
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": unbind cannot be chained",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }
        if (action.Kind == "named" && MacKeybindActionParser.RecognizedButUnsupported.Contains(action.Name))
        {
            state.ChainTarget = null;
            issues.Add(new MacKeybindIssue
            {
                Severity = "warning",
                Message = $"unsupported keybind action \"{action.Name}\": not implemented by Gui",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }

        List<MacKeybindTrigger>? target = state.ChainTarget;
        MacKeybindLeaf? leaf = target != null ? LeafAt(state, target) : null;
        if (target == null || leaf == null)
        {
            state.ChainTarget = null;
            issues.Add(new MacKeybindIssue
            {
                Severity = "error",
                Message = $"invalid keybind \"{value}\": chain has no preceding keybind",
            });
            return new MacKeybindResult { State = state, Issues = issues };
        }

        leaf.Actions.Add(action);
        ulong order = state.NextOrder;
        state.NextOrder = unchecked(state.NextOrder + 1);
        leaf.Order = order;
        state.ChainTarget = target.Select(t => t.Clone()).ToList();
        return new MacKeybindResult { State = state, Issues = issues };
    }

    private static (bool Ok, MacKeybindFlags Flags, int Consumed, MacKeybindIssue? Issue) ParseFlags(string raw)
    {
        var flags = new MacKeybindFlags();
        int consumed = 0;
        int restIndex = 0;
        while (true)
        {
            int colon = raw.IndexOf(':', restIndex);
            if (colon < 0) break;
            string prefix = raw[restIndex..colon];
            switch (prefix)
            {
                case "all":
                    if (flags.All) return (false, flags, consumed, Error($"invalid keybind \"{raw}\": duplicate all: prefix"));
                    flags.All = true;
                    break;
                case "global":
                    if (flags.Global) return (false, flags, consumed, Error($"invalid keybind \"{raw}\": duplicate global: prefix"));
                    flags.Global = true;
                    break;
                case "unconsumed":
                    if (!flags.Consumed) return (false, flags, consumed, Error($"invalid keybind \"{raw}\": duplicate unconsumed: prefix"));
                    flags.Consumed = false;
                    break;
                case "performable":
                    if (flags.Performable) return (false, flags, consumed, Error($"invalid keybind \"{raw}\": duplicate performable: prefix"));
                    flags.Performable = true;
                    break;
                default:
                    return (true, flags, consumed, null);
            }
            consumed += (colon - restIndex) + 1;
            restIndex = colon + 1;
        }
        return (true, flags, consumed, null);
    }

    private static MacKeybindIssue Error(string message) => new() { Severity = "error", Message = message };
    private static MacKeybindIssue Warning(string message) => new() { Severity = "warning", Message = message };

    // ---------------- action parsing ----------------

    private static class MacKeybindActionParser
    {
        private static readonly HashSet<string> SupportedVoidActions = new(StringComparer.Ordinal)
        {
            "reset", "paste_from_clipboard", "paste_from_selection", "copy_url_to_clipboard",
            "copy_title_to_clipboard", "reset_font_size", "search_selection", "start_search",
            "end_search", "clear_screen", "select_all", "scroll_to_top", "scroll_to_bottom",
            "scroll_to_selection", "scroll_page_up", "scroll_page_down", "new_window",
            "new_tab", "previous_tab", "next_tab", "last_tab", "move_tab_to_new_window",
            "prompt_surface_title", "prompt_tab_title", "prompt_window_title",
            "toggle_split_zoom", "toggle_readonly",
            "equalize_splits", "reset_window_size", "reload_config", "close_surface",
            "close_window", "close_all_windows", "toggle_maximize", "toggle_fullscreen",
            "toggle_window_float_on_top", "toggle_mouse_reporting", "toggle_command_palette",
            "toggle_quick_terminal", "toggle_visibility", "end_key_sequence", "quit",
            "toggle_sidebar", "change_theme", "toggle_compact", "toggle_pane_header",
            "open_config_file",
        };

        public static readonly HashSet<string> RecognizedButUnsupported = new(StringComparer.Ordinal)
        {
            "undo", "redo", "inspector", "show_gtk_inspector", "show_on_screen_keyboard",
            "set_window_theme", "toggle_window_decorations", "toggle_secure_input",
            "toggle_background_opacity", "check_for_updates", "crash", "toggle_tab_overview",
            "activate_key_table", "activate_key_table_once", "deactivate_key_table",
            "deactivate_all_key_tables",
        };

        private sealed class VoidDefaultable
        {
            public string? Invalid { get; init; }
            public string DefaultParam { get; init; } = string.Empty;
            public string Canonical { get; init; } = string.Empty;
            public string[] Allowed { get; init; } = Array.Empty<string>();
        }

        private static readonly Dictionary<string, VoidDefaultable> VoidDefaultables = new(StringComparer.Ordinal)
        {
            ["copy_to_clipboard"] = new()
            {
                Invalid = "expected plain, vt, html, or mixed",
                DefaultParam = "mixed",
                Canonical = "copy_to_clipboard",
                Allowed = new[] { "plain", "vt", "html", "mixed" },
            },
            ["open_config"] = new()
            {
                Invalid = "expected os_open or new_window",
                DefaultParam = "os_open",
                Canonical = "open_config",
                Allowed = new[] { "os_open", "new_window" },
            },
            ["close_tab"] = new()
            {
                Invalid = "expected this, other, or right",
                DefaultParam = "this",
                Canonical = "close_tab:this",
                Allowed = new[] { "this", "other", "right" },
            },
            ["new_split"] = new()
            {
                Invalid = "expected right, down, left, up, or auto",
                DefaultParam = "auto",
                Canonical = "new_split:auto",
                Allowed = new[] { "right", "down", "left", "up", "auto" },
            },
        };

        private static readonly Dictionary<string, string[]> EnumActions = new(StringComparer.Ordinal)
        {
            ["navigate_search"] = new[] { "previous", "next" },
            ["goto_split"] = new[] { "previous", "next", "up", "left", "down", "right", "top", "bottom" },
            ["goto_window"] = new[] { "previous", "next" },
            ["adjust_selection"] = new[]
            {
                "left", "right", "up", "down", "page_up", "page_down", "home", "end",
                "beginning_of_line", "end_of_line",
            },
        };

        private sealed class IntSpec
        {
            public long Min { get; init; }
            public long Max { get; init; }
            public bool Signed { get; init; }
        }

        private static readonly Dictionary<string, IntSpec> IntActions = new(StringComparer.Ordinal)
        {
            ["jump_to_prompt"] = new() { Min = -32768, Max = 32767, Signed = true },
            ["scroll_page_lines"] = new() { Min = -32768, Max = 32767, Signed = true },
            ["move_tab"] = new() { Min = long.MinValue, Max = long.MaxValue, Signed = true },
            ["scroll_to_row"] = new() { Min = 0, Max = long.MaxValue, Signed = false },
            ["goto_tab"] = new() { Min = 0, Max = long.MaxValue, Signed = false },
        };

        private static readonly HashSet<string> FloatActions = new(StringComparer.Ordinal)
        {
            "increase_font_size", "decrease_font_size", "set_font_size", "scroll_page_fractional",
        };

        private static readonly HashSet<string> StringActions = new(StringComparer.Ordinal)
        {
            "search", "set_surface_title", "set_tab_title", "set_window_title",
        };

        private static readonly HashSet<string> WriteActions = new(StringComparer.Ordinal)
        {
            "write_screen_file", "write_scrollback_file", "write_selection_file",
        };

        public static (MacKeybindAction? Action, MacKeybindIssue? Issue) Parse(string input)
        {
            int colon = input.IndexOf(':');
            string name = colon < 0 ? input : input[..colon];
            bool hasParam = colon >= 0;
            string? rawParam = colon < 0 ? null : input[(colon + 1)..];

            if (name.Length == 0)
                return Fail(Error($"invalid keybind action \"{input}\": missing action name"));

            switch (name)
            {
                case "ignore":
                    if (hasParam) return Fail(Error($"invalid action \"{input}\": ignore takes no parameter"));
                    return Ok(new MacKeybindAction { Kind = "ignore", Name = "ignore" });
                case "unbind":
                    if (hasParam) return Fail(Error($"invalid action \"{input}\": unbind takes no parameter"));
                    return Ok(new MacKeybindAction { Kind = "unbind", Name = "unbind" });
                case "text":
                {
                    if (rawParam == null)
                        return Fail(Error($"invalid action \"{input}\": text requires a parameter"));
                    if (!ConfigString.TryParseBytes(rawParam, out byte[] bytes, out _))
                        return Fail(Error($"invalid action \"{input}\": invalid string escape in text action"));
                    return Ok(new MacKeybindAction
                    {
                        Kind = "text",
                        Name = "text",
                        Parameter = rawParam,
                        TextBase64 = Convert.ToBase64String(bytes),
                    });
                }
                case "csi":
                    if (rawParam == null)
                        return Fail(Error($"invalid action \"{input}\": csi requires a parameter"));
                    return Ok(new MacKeybindAction { Kind = "csi", Name = "csi", Parameter = rawParam });
                case "esc":
                    if (rawParam == null)
                        return Fail(Error($"invalid action \"{input}\": esc requires a parameter"));
                    return Ok(new MacKeybindAction { Kind = "esc", Name = "esc", Parameter = rawParam });
                case "cursor_key":
                    return Fail(Error("invalid action \"cursor_key\": cursor_key cannot be set"));
            }

            if (RecognizedButUnsupported.Contains(name))
            {
                if (name.StartsWith("activate_key_table", StringComparison.Ordinal) ||
                    name.StartsWith("deactivate_", StringComparison.Ordinal))
                {
                    return Fail(Warning($"unsupported keybind action \"{name}\": key tables are not implemented by Gui"));
                }
                return Fail(Warning($"unsupported keybind action \"{name}\": not implemented by Gui"));
            }

            if (SupportedVoidActions.Contains(name))
            {
                if (hasParam)
                    return Fail(Error($"invalid action \"{input}\": {name} takes no parameter"));
                return Ok(Named(name));
            }

            if (VoidDefaultables.TryGetValue(name, out VoidDefaultable? spec))
            {
                if (rawParam != null)
                {
                    if (!spec.Allowed.Contains(rawParam, StringComparer.Ordinal))
                        return Fail(Error($"invalid action \"{input}\": {spec.Invalid ?? "invalid parameter"}"));
                    if (name == "copy_to_clipboard" && rawParam == "mixed")
                        return Ok(Named(name));
                    if (name == "open_config" && rawParam == "os_open")
                        return Ok(Named("open_config_file"));
                    return Ok(Named(name, rawParam));
                }
                if (name == "open_config") return Ok(Named("open_config"));
                return Ok(Named(spec.Canonical));
            }

            if (EnumActions.TryGetValue(name, out string[]? enumValues))
            {
                if (rawParam == null)
                    return Fail(Error($"invalid action \"{input}\": {name} requires a parameter"));
                if (!enumValues.Contains(rawParam, StringComparer.Ordinal))
                    return Fail(Error($"invalid action \"{input}\": invalid value \"{rawParam}\" for {name}"));
                string canonical = rawParam;
                if (name == "goto_split")
                {
                    if (rawParam == "top") canonical = "up";
                    if (rawParam == "bottom") canonical = "down";
                }
                return Ok(Named(name, canonical));
            }

            if (IntActions.TryGetValue(name, out IntSpec? intSpec))
            {
                if (rawParam == null)
                    return Fail(Error($"invalid action \"{input}\": {name} requires an integer parameter"));
                if (!intSpec.Signed && rawParam.StartsWith("-", StringComparison.Ordinal))
                    return Fail(Error($"invalid action \"{input}\": invalid integer \"{rawParam}\" for {name}"));
                if (!long.TryParse(rawParam, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture,
                        out long value) || value < intSpec.Min || value > intSpec.Max)
                {
                    return Fail(Error($"invalid action \"{input}\": invalid integer \"{rawParam}\" for {name}"));
                }
                return Ok(Named(name, value.ToString(CultureInfo.InvariantCulture)));
            }

            if (FloatActions.Contains(name))
            {
                if (rawParam == null)
                    return Fail(Error($"invalid action \"{input}\": {name} requires a number parameter"));
                const NumberStyles styles = NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint |
                                            NumberStyles.AllowExponent;
                if (!double.TryParse(rawParam, styles, CultureInfo.InvariantCulture, out double value) ||
                    !double.IsFinite(value))
                {
                    return Fail(Error($"invalid action \"{input}\": invalid number \"{rawParam}\" for {name}"));
                }
                return Ok(Named(name, NormalizeDouble(value)));
            }

            if (StringActions.Contains(name))
            {
                if (rawParam == null)
                    return Fail(Error($"invalid action \"{input}\": {name} requires a parameter"));
                return Ok(Named(name, rawParam));
            }

            if (WriteActions.Contains(name))
            {
                if (rawParam == null)
                    return Fail(Error($"invalid action \"{input}\": {name} requires copy, paste, or open"));
                string[] parts = rawParam.Split(',');
                if (parts.Length != 1 && parts.Length != 2)
                    return Fail(Error($"invalid action \"{input}\": too many parameters for {name}"));
                string mode = parts[0];
                string format = parts.Length > 1 ? parts[1] : "plain";
                if (mode is not ("copy" or "paste" or "open"))
                    return Fail(Error($"invalid action \"{input}\": expected copy, paste, or open"));
                if (format is not ("plain" or "vt" or "html"))
                    return Fail(Error($"invalid action \"{input}\": expected plain, vt, or html format"));
                string canonical = WriteCanonical(name, rawParam);
                int separator = canonical.IndexOf(':');
                string? parameterPart = separator >= 0 ? canonical[(separator + 1)..] : null;
                return Ok(Named(name, parameterPart));
            }

            if (name == "resize_split")
            {
                if (rawParam == null)
                    return Fail(Error($"invalid action \"{input}\": resize_split requires a direction and amount"));
                string[] parts = rawParam.Split(',');
                string direction = parts.Length > 0 ? parts[0] : string.Empty;
                if (direction is not ("up" or "down" or "left" or "right"))
                    return Fail(Error($"invalid action \"{input}\": expected up, down, left, or right"));
                if (parts.Length == 1)
                    return Ok(Named("resize_split", direction));
                if (parts.Length != 2 || !ushort.TryParse(parts[1], NumberStyles.None,
                        CultureInfo.InvariantCulture, out ushort amount))
                    return Fail(Error($"invalid action \"{input}\": invalid resize_split amount"));
                return Ok(Named("resize_split", $"{direction},{amount}"));
            }

            if (name == "close_all_windows") return Ok(Named(name));

            return Fail(Error($"unknown action \"{name}\" in keybind"));
        }

        private static MacKeybindAction Named(string name, string? parameter = null) => new()
        {
            Kind = "named",
            Name = name,
            Parameter = parameter,
        };

        private static (MacKeybindAction? Action, MacKeybindIssue? Issue) Ok(MacKeybindAction action) =>
            (action, null);

        private static (MacKeybindAction? Action, MacKeybindIssue? Issue) Fail(MacKeybindIssue issue) =>
            (null, issue);

        private static MacKeybindIssue Error(string message) => new() { Severity = "error", Message = message };
        private static MacKeybindIssue Warning(string message) => new() { Severity = "warning", Message = message };

        public static string WriteCanonical(string name, string? parameter)
        {
            if (parameter == null) return name;
            string[] parts = parameter.Split(',');
            string mode = parts.Length > 0 ? parts[0] : parameter;
            string format = parts.Length > 1 ? parts[1] : "plain";
            if (format == "plain") return $"{name}:{mode}";
            return $"{name}:{mode},{format}";
        }

        private static string NormalizeDouble(double value)
        {
            if (value == Math.Round(value) && Math.Abs(value) < 1e15)
                return ((long)value).ToString(CultureInfo.InvariantCulture);
            return value.ToString(CultureInfo.InvariantCulture);
        }
    }
}
