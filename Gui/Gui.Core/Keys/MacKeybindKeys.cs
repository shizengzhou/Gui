using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace Gui.Term;

/// <summary>
/// macOS keybind key names (GhosttyKey spellings, legacy aliases and W3C codes).
/// Ported from Gui.macOS/Sources/Gui/Models/Keybind.swift so both front ends share one parser.
/// </summary>
public static class MacKeybindKeyNames
{
    public const int ModShift = 1;
    public const int ModCtrl = 2;
    public const int ModAlt = 4;
    public const int ModSuper = 8;

    private static readonly Dictionary<string, int> Table = new(StringComparer.Ordinal)
    {
        ["backquote"] = 1,
        ["backslash"] = 2,
        ["bracket_left"] = 3,
        ["bracket_right"] = 4,
        ["comma"] = 5,
        ["digit_0"] = 6,
        ["digit_1"] = 7,
        ["digit_2"] = 8,
        ["digit_3"] = 9,
        ["digit_4"] = 10,
        ["digit_5"] = 11,
        ["digit_6"] = 12,
        ["digit_7"] = 13,
        ["digit_8"] = 14,
        ["digit_9"] = 15,
        ["equal"] = 16,
        ["intl_backslash"] = 17,
        ["intl_ro"] = 18,
        ["intl_yen"] = 19,
        ["key_a"] = 20,
        ["key_b"] = 21,
        ["key_c"] = 22,
        ["key_d"] = 23,
        ["key_e"] = 24,
        ["key_f"] = 25,
        ["key_g"] = 26,
        ["key_h"] = 27,
        ["key_i"] = 28,
        ["key_j"] = 29,
        ["key_k"] = 30,
        ["key_l"] = 31,
        ["key_m"] = 32,
        ["key_n"] = 33,
        ["key_o"] = 34,
        ["key_p"] = 35,
        ["key_q"] = 36,
        ["key_r"] = 37,
        ["key_s"] = 38,
        ["key_t"] = 39,
        ["key_u"] = 40,
        ["key_v"] = 41,
        ["key_w"] = 42,
        ["key_x"] = 43,
        ["key_y"] = 44,
        ["key_z"] = 45,
        ["minus"] = 46,
        ["period"] = 47,
        ["quote"] = 48,
        ["semicolon"] = 49,
        ["slash"] = 50,
        ["alt_left"] = 51,
        ["alt_right"] = 52,
        ["backspace"] = 53,
        ["caps_lock"] = 54,
        ["context_menu"] = 55,
        ["control_left"] = 56,
        ["control_right"] = 57,
        ["enter"] = 58,
        ["meta_left"] = 59,
        ["meta_right"] = 60,
        ["shift_left"] = 61,
        ["shift_right"] = 62,
        ["space"] = 63,
        ["tab"] = 64,
        ["convert"] = 65,
        ["kana_mode"] = 66,
        ["non_convert"] = 67,
        ["delete"] = 68,
        ["end"] = 69,
        ["help"] = 70,
        ["home"] = 71,
        ["insert"] = 72,
        ["page_down"] = 73,
        ["page_up"] = 74,
        ["arrow_down"] = 75,
        ["arrow_left"] = 76,
        ["arrow_right"] = 77,
        ["arrow_up"] = 78,
        ["num_lock"] = 79,
        ["numpad_0"] = 80,
        ["numpad_1"] = 81,
        ["numpad_2"] = 82,
        ["numpad_3"] = 83,
        ["numpad_4"] = 84,
        ["numpad_5"] = 85,
        ["numpad_6"] = 86,
        ["numpad_7"] = 87,
        ["numpad_8"] = 88,
        ["numpad_9"] = 89,
        ["numpad_add"] = 90,
        ["numpad_backspace"] = 91,
        ["numpad_clear"] = 92,
        ["numpad_clear_entry"] = 93,
        ["numpad_comma"] = 94,
        ["numpad_decimal"] = 95,
        ["numpad_divide"] = 96,
        ["numpad_enter"] = 97,
        ["numpad_equal"] = 98,
        ["numpad_memory_add"] = 99,
        ["numpad_memory_clear"] = 100,
        ["numpad_memory_recall"] = 101,
        ["numpad_memory_store"] = 102,
        ["numpad_memory_subtract"] = 103,
        ["numpad_multiply"] = 104,
        ["numpad_paren_left"] = 105,
        ["numpad_paren_right"] = 106,
        ["numpad_subtract"] = 107,
        ["numpad_separator"] = 108,
        ["numpad_up"] = 109,
        ["numpad_down"] = 110,
        ["numpad_right"] = 111,
        ["numpad_left"] = 112,
        ["numpad_begin"] = 113,
        ["numpad_home"] = 114,
        ["numpad_end"] = 115,
        ["numpad_insert"] = 116,
        ["numpad_delete"] = 117,
        ["numpad_page_up"] = 118,
        ["numpad_page_down"] = 119,
        ["escape"] = 120,
        ["f1"] = 121,
        ["f2"] = 122,
        ["f3"] = 123,
        ["f4"] = 124,
        ["f5"] = 125,
        ["f6"] = 126,
        ["f7"] = 127,
        ["f8"] = 128,
        ["f9"] = 129,
        ["f10"] = 130,
        ["f11"] = 131,
        ["f12"] = 132,
        ["f13"] = 133,
        ["f14"] = 134,
        ["f15"] = 135,
        ["f16"] = 136,
        ["f17"] = 137,
        ["f18"] = 138,
        ["f19"] = 139,
        ["f20"] = 140,
        ["f21"] = 141,
        ["f22"] = 142,
        ["f23"] = 143,
        ["f24"] = 144,
        ["f25"] = 145,
        ["fn"] = 146,
        ["fn_lock"] = 147,
        ["print_screen"] = 148,
        ["scroll_lock"] = 149,
        ["pause"] = 150,
        ["browser_back"] = 151,
        ["browser_favorites"] = 152,
        ["browser_forward"] = 153,
        ["browser_home"] = 154,
        ["browser_refresh"] = 155,
        ["browser_search"] = 156,
        ["browser_stop"] = 157,
        ["eject"] = 158,
        ["launch_app_1"] = 159,
        ["launch_app_2"] = 160,
        ["launch_mail"] = 161,
        ["media_play_pause"] = 162,
        ["media_select"] = 163,
        ["media_stop"] = 164,
        ["media_track_next"] = 165,
        ["media_track_previous"] = 166,
        ["power"] = 167,
        ["sleep"] = 168,
        ["audio_volume_down"] = 169,
        ["audio_volume_mute"] = 170,
        ["audio_volume_up"] = 171,
        ["wake_up"] = 172,
        ["copy"] = 173,
        ["cut"] = 174,
        ["paste"] = 175,
    };

    private static readonly Dictionary<int, string> KeyToName = BuildReverse();

    private static readonly Dictionary<string, int> Aliases = new(StringComparer.Ordinal)
    {
        ["return"] = 58,
        ["esc"] = 120,
    };

    private static readonly Dictionary<string, MacKeybindTriggerKey> Legacy = new(StringComparer.Ordinal)
    {
        ["zero"] = MacKeybindTriggerKey.Unicode(48),
        ["one"] = MacKeybindTriggerKey.Unicode(49),
        ["two"] = MacKeybindTriggerKey.Unicode(50),
        ["three"] = MacKeybindTriggerKey.Unicode(51),
        ["four"] = MacKeybindTriggerKey.Unicode(52),
        ["five"] = MacKeybindTriggerKey.Unicode(53),
        ["six"] = MacKeybindTriggerKey.Unicode(54),
        ["seven"] = MacKeybindTriggerKey.Unicode(55),
        ["eight"] = MacKeybindTriggerKey.Unicode(56),
        ["nine"] = MacKeybindTriggerKey.Unicode(57),
        ["plus"] = MacKeybindTriggerKey.Unicode(43),
        ["apostrophe"] = MacKeybindTriggerKey.Unicode(39),
        ["grave_accent"] = MacKeybindTriggerKey.Physical(1),
        ["left_bracket"] = MacKeybindTriggerKey.Physical(3),
        ["right_bracket"] = MacKeybindTriggerKey.Physical(4),
        ["up"] = MacKeybindTriggerKey.Physical(78),
        ["down"] = MacKeybindTriggerKey.Physical(75),
        ["left"] = MacKeybindTriggerKey.Physical(76),
        ["right"] = MacKeybindTriggerKey.Physical(77),
        ["kp_0"] = MacKeybindTriggerKey.Physical(80),
        ["kp_1"] = MacKeybindTriggerKey.Physical(81),
        ["kp_2"] = MacKeybindTriggerKey.Physical(82),
        ["kp_3"] = MacKeybindTriggerKey.Physical(83),
        ["kp_4"] = MacKeybindTriggerKey.Physical(84),
        ["kp_5"] = MacKeybindTriggerKey.Physical(85),
        ["kp_6"] = MacKeybindTriggerKey.Physical(86),
        ["kp_7"] = MacKeybindTriggerKey.Physical(87),
        ["kp_8"] = MacKeybindTriggerKey.Physical(88),
        ["kp_9"] = MacKeybindTriggerKey.Physical(89),
        ["kp_add"] = MacKeybindTriggerKey.Physical(90),
        ["kp_subtract"] = MacKeybindTriggerKey.Physical(107),
        ["kp_multiply"] = MacKeybindTriggerKey.Physical(104),
        ["kp_divide"] = MacKeybindTriggerKey.Physical(96),
        ["kp_decimal"] = MacKeybindTriggerKey.Physical(95),
        ["kp_enter"] = MacKeybindTriggerKey.Physical(97),
        ["kp_equal"] = MacKeybindTriggerKey.Physical(98),
        ["kp_separator"] = MacKeybindTriggerKey.Physical(108),
        ["kp_left"] = MacKeybindTriggerKey.Physical(112),
        ["kp_right"] = MacKeybindTriggerKey.Physical(111),
        ["kp_up"] = MacKeybindTriggerKey.Physical(109),
        ["kp_down"] = MacKeybindTriggerKey.Physical(110),
        ["kp_page_up"] = MacKeybindTriggerKey.Physical(118),
        ["kp_page_down"] = MacKeybindTriggerKey.Physical(119),
        ["kp_home"] = MacKeybindTriggerKey.Physical(114),
        ["kp_end"] = MacKeybindTriggerKey.Physical(115),
        ["kp_insert"] = MacKeybindTriggerKey.Physical(116),
        ["kp_delete"] = MacKeybindTriggerKey.Physical(117),
        ["kp_begin"] = MacKeybindTriggerKey.Physical(113),
        ["left_shift"] = MacKeybindTriggerKey.Physical(61),
        ["right_shift"] = MacKeybindTriggerKey.Physical(62),
        ["left_control"] = MacKeybindTriggerKey.Physical(56),
        ["right_control"] = MacKeybindTriggerKey.Physical(57),
        ["left_alt"] = MacKeybindTriggerKey.Physical(51),
        ["right_alt"] = MacKeybindTriggerKey.Physical(52),
        ["left_super"] = MacKeybindTriggerKey.Physical(59),
        ["right_super"] = MacKeybindTriggerKey.Physical(60),
    };

    private static readonly Dictionary<string, int> PhysicalLegacy = new(StringComparer.Ordinal)
    {
        ["zero"] = 6,
        ["one"] = 7,
        ["two"] = 8,
        ["three"] = 9,
        ["four"] = 10,
        ["five"] = 11,
        ["six"] = 12,
        ["seven"] = 13,
        ["eight"] = 14,
        ["nine"] = 15,
        ["apostrophe"] = 48,
        ["grave_accent"] = 1,
        ["left_bracket"] = 3,
        ["right_bracket"] = 4,
        ["up"] = 78,
        ["down"] = 75,
        ["left"] = 76,
        ["right"] = 77,
        ["kp_0"] = 80,
        ["kp_1"] = 81,
        ["kp_2"] = 82,
        ["kp_3"] = 83,
        ["kp_4"] = 84,
        ["kp_5"] = 85,
        ["kp_6"] = 86,
        ["kp_7"] = 87,
        ["kp_8"] = 88,
        ["kp_9"] = 89,
        ["kp_add"] = 90,
        ["kp_subtract"] = 107,
        ["kp_multiply"] = 104,
        ["kp_divide"] = 96,
        ["kp_decimal"] = 95,
        ["kp_enter"] = 97,
        ["kp_equal"] = 98,
        ["kp_separator"] = 108,
        ["kp_left"] = 112,
        ["kp_right"] = 111,
        ["kp_up"] = 109,
        ["kp_down"] = 110,
        ["kp_page_up"] = 118,
        ["kp_page_down"] = 119,
        ["kp_home"] = 114,
        ["kp_end"] = 115,
        ["kp_insert"] = 116,
        ["kp_delete"] = 117,
        ["kp_begin"] = 113,
        ["left_shift"] = 61,
        ["right_shift"] = 62,
        ["left_control"] = 56,
        ["right_control"] = 57,
        ["left_alt"] = 51,
        ["right_alt"] = 52,
        ["left_super"] = 59,
        ["right_super"] = 60,
    };

    private static readonly Dictionary<int, string> UsLayoutCharacters = new()
    {
        [1] = "`",
        [2] = "\\",
        [3] = "[",
        [4] = "]",
        [5] = ",",
        [6] = "0",
        [7] = "1",
        [8] = "2",
        [9] = "3",
        [10] = "4",
        [11] = "5",
        [12] = "6",
        [13] = "7",
        [14] = "8",
        [15] = "9",
        [16] = "=",
        [20] = "a",
        [21] = "b",
        [22] = "c",
        [23] = "d",
        [24] = "e",
        [25] = "f",
        [26] = "g",
        [27] = "h",
        [28] = "i",
        [29] = "j",
        [30] = "k",
        [31] = "l",
        [32] = "m",
        [33] = "n",
        [34] = "o",
        [35] = "p",
        [36] = "q",
        [37] = "r",
        [38] = "s",
        [39] = "t",
        [40] = "u",
        [41] = "v",
        [42] = "w",
        [43] = "x",
        [44] = "y",
        [45] = "z",
        [46] = "-",
        [47] = ".",
        [48] = "'",
        [49] = ";",
        [50] = "/",
    };

    private static readonly Dictionary<string, int> CharacterToPhysicalKey = BuildCharacterToPhysical();

    public static readonly int[] UsLayoutKeys = new int[] { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50 };

    private static Dictionary<int, string> BuildReverse()
    {
        var result = new Dictionary<int, string>();
        foreach (KeyValuePair<string, int> entry in Table) result[entry.Value] = entry.Key;
        return result;
    }

    private static Dictionary<string, int> BuildCharacterToPhysical()
    {
        var result = new Dictionary<string, int>(StringComparer.Ordinal);
        foreach (KeyValuePair<int, string> entry in UsLayoutCharacters)
            result[entry.Value.ToLowerInvariant()] = entry.Key;
        return result;
    }

    public static string? GhosttyName(int key) => KeyToName.TryGetValue(key, out string? name) ? name : null;

    public static string? W3cName(int key)
    {
        if (!KeyToName.TryGetValue(key, out string? snake)) return null;
        var builder = new StringBuilder(snake.Length);
        bool upperNext = true;
        foreach (char ch in snake)
        {
            if (ch == '_') { upperNext = true; continue; }
            builder.Append(upperNext ? char.ToUpperInvariant(ch) : ch);
            upperNext = false;
        }
        return builder.ToString();
    }

    public static string? UsLayoutCharacter(int key) => UsLayoutCharacters.TryGetValue(key, out string? value) ? value : null;

    public static uint UsLayoutCodepoint(int key)
    {
        if (!UsLayoutCharacters.TryGetValue(key, out string? value) || value.Length == 0) return 0;
        return value[0];
    }

    public static bool IsWritingSystemKey(int key) => UsLayoutCharacters.ContainsKey(key);

    /// <summary>Resolves a key token the way Ghostty's Binding.Trigger.parse does.</summary>
    public static MacKeybindTriggerKey? ParseKey(string part)
    {
        if (part.Length == 0) return MacKeybindTriggerKey.Unicode(43);
        const string physicalPrefix = "physical:";
        if (part.StartsWith(physicalPrefix, StringComparison.Ordinal))
        {
            string rest = part[physicalPrefix.Length..];
            if (PhysicalLegacy.TryGetValue(rest, out int legacyKey)) return MacKeybindTriggerKey.Physical(legacyKey);
            if (Table.TryGetValue(rest, out int named) || Aliases.TryGetValue(rest, out named))
                return MacKeybindTriggerKey.Physical(named);
            if (FromW3C(rest) is int w3c) return MacKeybindTriggerKey.Physical(w3c);
            if (CharacterToPhysicalKey.TryGetValue(rest.ToLowerInvariant(), out int characterKey))
                return MacKeybindTriggerKey.Physical(characterKey);
            return null;
        }
        if (Table.TryGetValue(part, out int direct) || Aliases.TryGetValue(part, out direct))
            return MacKeybindTriggerKey.Physical(direct);
        if (FromW3C(part) is int w3cKey) return MacKeybindTriggerKey.Physical(w3cKey);
        if (Legacy.TryGetValue(part, out MacKeybindTriggerKey? legacy)) return legacy;
        if (part == "catch_all") return MacKeybindTriggerKey.CatchAll();
        if (TrySingleScalar(part, out uint scalar)) return MacKeybindTriggerKey.Unicode(Fold(scalar));
        if (Table.TryGetValue(part.ToLowerInvariant(), out int lower)) return MacKeybindTriggerKey.Physical(lower);
        return null;
    }

    private static int? FromW3C(string code)
    {
        if (Table.TryGetValue(code.ToLowerInvariant(), out int direct)) return direct;
        var builder = new StringBuilder();
        int index = 0;
        foreach (Rune rune in code.EnumerateRunes())
        {
            int v = rune.Value;
            if (v >= 97 && v <= 122)
            {
                builder.Append((char)v);
            }
            else if ((v >= 65 && v <= 90) || (v >= 48 && v <= 57))
            {
                if (index > 0) builder.Append('_');
                builder.Append((char)(v >= 65 && v <= 90 ? v + 32 : v));
            }
            else
            {
                return null;
            }
            index++;
        }
        return Table.TryGetValue(builder.ToString(), out int found) ? found : null;
    }

    public static uint Fold(uint codepoint)
    {
        if (codepoint >= 65 && codepoint <= 90) return codepoint + 32;
        if (codepoint > 0x10FFFF || (codepoint >= 0xD800 && codepoint <= 0xDFFF)) return codepoint;
        string lower;
        try { lower = char.ConvertFromUtf32((int)codepoint).ToLowerInvariant(); }
        catch { return codepoint; }
        if (TrySingleScalar(lower, out uint folded)) return folded;
        return codepoint;
    }

    public static bool TrySingleScalar(string text, out uint codepoint)
    {
        codepoint = 0;
        if (text.Length == 1 && !char.IsSurrogate(text[0]))
        {
            codepoint = text[0];
            return true;
        }
        if (text.Length == 2 && char.IsHighSurrogate(text[0]) && char.IsLowSurrogate(text[1]))
        {
            codepoint = (uint)char.ConvertToUtf32(text, 0);
            return true;
        }
        return false;
    }

    public static string CodepointText(uint codepoint)
    {
        if (codepoint > 0x10FFFF || (codepoint >= 0xD800 && codepoint <= 0xDFFF))
            return "U+" + codepoint.ToString("X4", CultureInfo.InvariantCulture);
        return char.ConvertFromUtf32((int)codepoint);
    }
}
