using System;
using System.Collections.Generic;
using System.Linq;

namespace Gui.Term;

/// <summary>Modifier ids used by the macOS key-remap table.</summary>
public static class MacKeyRemapModifier
{
    public const int Shift = 0;
    public const int Ctrl = 1;
    public const int Alt = 2;
    public const int Super = 3;
}

/// <summary>One remap entry: From acts as To; side flags distinguish left/right.</summary>
public sealed class MacKeyRemapEntry
{
    public int From { get; set; }
    public bool FromRight { get; set; }
    public int To { get; set; }
    public bool ToRight { get; set; }

    public MacKeyRemapEntry Clone() => new()
    {
        From = From,
        FromRight = FromRight,
        To = To,
        ToRight = ToRight,
    };
}

public sealed class MacKeyRemapParseResult
{
    public List<MacKeyRemapEntry> Entries { get; set; } = new();
    public string? Error { get; set; }
}

/// <summary>A complete modifier state including lock keys and modifier sides.</summary>
public struct MacKeyModState
{
    public bool Shift;
    public bool Ctrl;
    public bool Alt;
    public bool Super;
    public bool CapsLock;
    public bool NumLock;
    public bool ShiftRight;
    public bool CtrlRight;
    public bool AltRight;
    public bool SuperRight;
}

/// <summary>
/// macOS "key-remap = from=to" parsing and one-way, non-transitive remapping.
/// Ported from Gui.macOS/Sources/Gui/Models/Keybind.swift.
/// </summary>
public static class MacKeyRemaps
{
    public static MacKeyRemapParseResult ApplyConfig(IReadOnlyList<MacKeyRemapEntry>? existing, string rawValue)
    {
        var entries = existing?.Select(e => e.Clone()).ToList() ?? new List<MacKeyRemapEntry>();
        if (rawValue.Length == 0)
        {
            return new MacKeyRemapParseResult { Entries = new List<MacKeyRemapEntry>(), Error = null };
        }

        int eq = rawValue.IndexOf('=');
        if (eq < 0)
        {
            return new MacKeyRemapParseResult
            {
                Entries = entries,
                Error = $"invalid key-remap \"{rawValue}\": expected \"from=to\"",
            };
        }

        string fromRaw = rawValue[..eq];
        string toRaw = rawValue[(eq + 1)..];
        (int Modifier, bool? Right)? from = ParseSlot(fromRaw);
        if (from == null)
        {
            return new MacKeyRemapParseResult
            {
                Entries = entries,
                Error = $"invalid key-remap \"{rawValue}\": unknown modifier \"{fromRaw}\"",
            };
        }
        (int Modifier, bool? Right)? to = ParseSlot(toRaw);
        if (to == null)
        {
            return new MacKeyRemapParseResult
            {
                Entries = entries,
                Error = $"invalid key-remap \"{rawValue}\": unknown modifier \"{toRaw}\"",
            };
        }

        bool toRight = to.Value.Right ?? false;
        if (from.Value.Right != null)
        {
            Put(entries, new MacKeyRemapEntry
            {
                From = from.Value.Modifier,
                FromRight = from.Value.Right.Value,
                To = to.Value.Modifier,
                ToRight = toRight,
            });
        }
        else
        {
            Put(entries, new MacKeyRemapEntry
            {
                From = from.Value.Modifier,
                FromRight = false,
                To = to.Value.Modifier,
                ToRight = toRight,
            });
            Put(entries, new MacKeyRemapEntry
            {
                From = from.Value.Modifier,
                FromRight = true,
                To = to.Value.Modifier,
                ToRight = toRight,
            });
        }

        return new MacKeyRemapParseResult { Entries = entries, Error = null };
    }

    private static void Put(List<MacKeyRemapEntry> entries, MacKeyRemapEntry entry)
    {
        int index = entries.FindIndex(existing =>
            existing.From == entry.From && existing.FromRight == entry.FromRight);
        if (index >= 0) entries[index] = entry;
        else entries.Add(entry);

        // Right-sided sources must be attempted before generic/left ones.
        List<MacKeyRemapEntry> sorted = entries.Where(e => e.FromRight)
            .Concat(entries.Where(e => !e.FromRight)).ToList();
        entries.Clear();
        entries.AddRange(sorted);
    }

    private static (int Modifier, bool? Right)? ParseSlot(string token)
    {
        bool? side = null;
        string modToken = token;
        int underscore = token.IndexOf('_');
        if (underscore >= 0)
        {
            string sideToken = token[..underscore];
            if (sideToken == "left") side = false;
            else if (sideToken == "right") side = true;
            else return null;
            modToken = token[(underscore + 1)..];
        }

        int? modifier = modToken switch
        {
            "shift" => MacKeyRemapModifier.Shift,
            "ctrl" or "control" => MacKeyRemapModifier.Ctrl,
            "alt" or "opt" or "option" => MacKeyRemapModifier.Alt,
            "super" or "cmd" or "command" => MacKeyRemapModifier.Super,
            _ => null,
        };
        if (modifier == null) return null;
        return (modifier.Value, side);
    }

    /// <summary>Applies the first matching remap exactly once (remaps are not transitive).</summary>
    public static MacKeyModState Apply(IReadOnlyList<MacKeyRemapEntry>? entries, MacKeyModState state)
    {
        if (entries == null || entries.Count == 0) return state;
        foreach (MacKeyRemapEntry entry in entries)
        {
            if (!GetModifier(state, entry.From)) continue;
            bool fromRight = GetSide(state, entry.From);
            if (entry.FromRight != fromRight) continue;

            MacKeyModState result = state;
            SetModifier(ref result, entry.From, false);
            SetSide(ref result, entry.From, false);
            SetModifier(ref result, entry.To, true);
            SetSide(ref result, entry.To, entry.ToRight);
            return result;
        }
        return state;
    }

    private static bool GetModifier(in MacKeyModState state, int modifier) => modifier switch
    {
        MacKeyRemapModifier.Shift => state.Shift,
        MacKeyRemapModifier.Ctrl => state.Ctrl,
        MacKeyRemapModifier.Alt => state.Alt,
        MacKeyRemapModifier.Super => state.Super,
        _ => false,
    };

    private static void SetModifier(ref MacKeyModState state, int modifier, bool value)
    {
        switch (modifier)
        {
            case MacKeyRemapModifier.Shift: state.Shift = value; break;
            case MacKeyRemapModifier.Ctrl: state.Ctrl = value; break;
            case MacKeyRemapModifier.Alt: state.Alt = value; break;
            case MacKeyRemapModifier.Super: state.Super = value; break;
        }
    }

    private static bool GetSide(in MacKeyModState state, int modifier) => modifier switch
    {
        MacKeyRemapModifier.Shift => state.ShiftRight,
        MacKeyRemapModifier.Ctrl => state.CtrlRight,
        MacKeyRemapModifier.Alt => state.AltRight,
        MacKeyRemapModifier.Super => state.SuperRight,
        _ => false,
    };

    private static void SetSide(ref MacKeyModState state, int modifier, bool value)
    {
        switch (modifier)
        {
            case MacKeyRemapModifier.Shift: state.ShiftRight = value; break;
            case MacKeyRemapModifier.Ctrl: state.CtrlRight = value; break;
            case MacKeyRemapModifier.Alt: state.AltRight = value; break;
            case MacKeyRemapModifier.Super: state.SuperRight = value; break;
        }
    }
}
