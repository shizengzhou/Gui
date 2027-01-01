using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using Gui.Term;
using Gui.Term.Native;

namespace Gui.CoreNativeSmoke;

public static class KeysWave3Tests
{
    private static int _checks;

    private static void Check(bool condition, string message)
    {
        if (!condition) throw new InvalidOperationException("KeysWave3: " + message);
        _checks++;
    }

    private static void RequireEq(string? expected, string? actual, string what)
    {
        Check(string.Equals(expected, actual, StringComparison.Ordinal),
            $"{what}: expected '{expected}', got '{actual}'");
    }

    private static void RequireSeq(IEnumerable<string> expected, IEnumerable<string> actual, string what)
    {
        string[] e = expected.ToArray();
        string[] a = actual.ToArray();
        Check(e.SequenceEqual(a, StringComparer.Ordinal),
            $"{what}: expected [{string.Join(", ", e)}], got [{string.Join(", ", a)}]");
    }

    public static void Run()
    {
        Check(Marshal.SizeOf<GuiActionRowMeta>() == 16, "GuiActionRowMeta size must be 16");
        Check(Marshal.SizeOf<GuiKeybindOutcome>() == 32, "GuiKeybindOutcome size must be 32");

        TestKeyMap();
        TestActionCatalog();

        string dir = Path.Combine(Path.GetTempPath(), "gui-keys-wave3-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(dir);
        try
        {
            TestKeybindEdit();
            TestKeybindStaticHelpers();
            TestKeybindScenarios(dir);
            TestRandomKeybinds(dir);
            TestInvalidHandles();
        }
        finally
        {
            try { Directory.Delete(dir, recursive: true); } catch { }
        }
    }

    private static void TestKeyMap()
    {
        // External oracle: libghostty key/event.h codes (GHOSTTY_KEY_A = 20, GHOSTTY_KEY_BACKQUOTE = 1).
        Check((int)TerminalKey.A == 20 && (int)TerminalKey.Backquote == 1 && (int)TerminalKey.F1 == 121,
            "TerminalKey ghostty constants sanity failed");
        for (int key = -20; key <= 250; key++)
        {
            Check(KeyMap.IsTextKey(key) == GuiCoreKeys.IsTextKey(key), $"IsTextKey({key}) mismatch");
            Check(KeyMap.IsModifierKey(key) == GuiCoreKeys.IsModifierKey(key), $"IsModifierKey({key}) mismatch");
            Check(KeyMap.FromTerminalKey((TerminalKey)key) == GuiCoreKeys.KeyToGhostty(key), $"FromTerminalKey({key}) mismatch");
            Check(GuiCoreKeys.TerminalKeyFromGhostty(key) == key, $"TerminalKeyFromGhostty({key}) mismatch");
        }
        foreach (int value in Enum.GetValues<TerminalKey>().Cast<TerminalKey>().Select(k => (int)k))
            Check(KeyMap.FromTerminalKey((TerminalKey)value) == GuiCoreKeys.KeyToGhostty(value), $"enum key {value}");
    }

    private static void TestActionCatalog()
    {
        Strings.Use(Language.English);
        Check(GuiCoreKeys.ActionCatalogCount == ActionCatalog.All.Count, "ActionCatalog count mismatch");

        var hctx = new ActionLabelContext(false);
        var vctx = new ActionLabelContext(true);
        for (int i = 0; i < ActionCatalog.All.Count; i++)
        {
            ActionInfo info = ActionCatalog.All[i];
            GuiActionRowMeta meta = GuiCoreKeys.ActionMeta(i);
            Check(meta.Group == ((int?)info.Group ?? -1), $"row {i} ({info.Id}) group mismatch");
            Check(meta.Scope == (int)info.Scope, $"row {i} ({info.Id}) scope mismatch");
            Check(meta.Precondition == (int)info.Precondition, $"row {i} ({info.Id}) precondition mismatch");
            Check(meta.InPalette == (info.InPalette ? 1 : 0), $"row {i} ({info.Id}) in_palette mismatch");
            RequireEq(info.Id, GuiCoreKeys.ActionId(i), $"row {i} id");
            RequireEq(Strings.InEnglish(() => info.Label(hctx)), GuiCoreKeys.ActionLabel(i, false), $"row {i} label horizontal");
            RequireEq(Strings.InEnglish(() => info.Label(vctx)), GuiCoreKeys.ActionLabel(i, true), $"row {i} label vertical");
            RequireEq(info.Hint, GuiCoreKeys.ActionHint(i), $"row {i} hint");

            Check(GuiCoreKeys.TryFindAction(info.Id, out int foundIdx) && foundIdx == i, $"TryFindAction({info.Id}) index {foundIdx} != {i}");
            Check(ActionCatalog.Find(info.Id) != null, $"legacy Find({info.Id}) null");
        }

        foreach (string missing in new[] { "New_Tab", "no_such_action", "", "new_tab ", "TEXT:hi" })
            Check(GuiCoreKeys.TryFindAction(missing, out _) == (ActionCatalog.Find(missing) != null), $"Find parity for '{missing}'");

        (int Group, string Title)[] groups = GuiCoreKeys.ActionGroups();
        Check(groups.Length == ActionCatalog.Groups.Count, "Groups count mismatch");
        for (int i = 0; i < groups.Length; i++)
        {
            Check(groups[i].Group == (int)ActionCatalog.Groups[i].Group, $"group {i} id mismatch");
            RequireEq(Strings.InEnglish(() => ActionCatalog.Groups[i].Title), groups[i].Title, $"group {i} title");
        }

        var surfaceCandidates = new List<string>(ActionCatalog.All.Select(a => a.Id))
        {
            "text:ls\n", "csi:1", "esc:c", "cursor_key:up", "TEXT:x", "text", "cursor_key:", "esc:", "csi:", "new_tab", "quit", "no_such_action",
        };
        foreach (string action in surfaceCandidates)
            Check(ActionCatalog.IsSurface(action) == GuiCoreKeys.IsSurface(action), $"IsSurface({action}) mismatch");
    }

    private static void TestKeybindEdit()
    {
        // All KeybindEditTests scenarios, differentially.
        var fixedCases = new (string[] Lines, string Action, string? Old, string? Chord)[]
        {
            (new[] { "ctrl+insert=copy_to_clipboard", "ctrl+shift+c=copy_to_clipboard", "ctrl+shift+p=toggle_command_palette" }, "copy_to_clipboard", "ctrl+insert", "ctrl+alt+c"),
            (new[] { "ctrl+insert=copy_to_clipboard", "ctrl+shift+c=copy_to_clipboard" }, "copy_to_clipboard", "ctrl+insert", null),
            (Array.Empty<string>(), "new_tab", null, "ctrl+alt+n"),
            (Array.Empty<string>(), "new_tab", "ctrl+shift+t", "ctrl+alt+n"),
            (new[] { "ctrl+shift+c=copy_to_clipboard" }, "copy_to_clipboard", "ctrl+insert", "ctrl+shift+c"),
            (new[] { "performable:ctrl+insert=copy_to_clipboard" }, "copy_to_clipboard", "ctrl+insert", "ctrl+alt+c"),
            (new[] { "foo/ctrl+a=new_tab" }, "new_tab", "ctrl+a", "ctrl+alt+n"),
            (new[] { "clear" }, "new_tab", null, "ctrl+alt+n"),
            (new[] { "ctrl+alt+c=copy_to_clipboard" }, "copy_to_clipboard", "ctrl+alt+c", "ctrl+alt+d"),
            (new[] { "ctrl+alt+c=copy_to_clipboard" }, "copy_to_clipboard", "ctrl+alt+c", null),
            (new[] { "ctrl+shift+t=new_tab" }, "new_tab", "ctrl+shift+t", "ctrl+shift+t"),
            (new[] { "ctrl+shift+t=", "ctrl+shift+o=" }, "new_tab", null, "ctrl+shift+t"),
            (new[] { "shift+alt+plus=copy_to_clipboard", "shift+alt+plus=" }, "copy_to_clipboard", "shift+alt+plus", null),
            (new[] { "shift+alt+plus=focus_split_left", "shift+alt+plus=" }, "focus_split_left", "shift+alt+plus", "ctrl+alt+f"),
            (new[] { "shift+alt+plus=", "shift+alt+plus=", "ctrl+t=" }, "new_tab", null, "ctrl+alt+n"),
            (new[] { "  global : Performable : ctrl+shift+t = new_tab " }, "new_tab", "ctrl+shift+t", "ctrl+x"),
            (new[] { "all:unconsumed:ctrl+t=" }, "new_tab", null, "ctrl+t"),
        };

        foreach (var c in fixedCases)
        {
            List<string> expected = KeybindEdit.SetBinding(c.Lines, c.Action, c.Old, c.Chord);
            string[] actual = GuiCoreKeys.KeybindEditSetBinding(c.Lines, c.Action, c.Old, c.Chord);
            RequireSeq(expected, actual, $"SetBinding({string.Join("|", c.Lines)})");
        }

        RequireSeq(KeybindEdit.StealBinding(Array.Empty<string>(), "new_tab", "close_surface", null, "ctrl+shift+t"),
            GuiCoreKeys.KeybindEditStealBinding(Array.Empty<string>(), "new_tab", "close_surface", null, "ctrl+shift+t"),
            "StealBinding fixed default case");

        var rng = new Random(0x57E3);
        string[] pool =
        {
            "ctrl+shift+t", "ctrl+insert", "ctrl+shift+c", "ctrl+a", "ctrl+alt+n", "alt+1", "foo/ctrl+a", "ctrl+a>n",
        };
        string[] actions = { "new_tab", "copy_to_clipboard", "close_surface", "toggle_command_palette", "custom_act" };
        string[] prefixes = { "", "", "performable:", "global:", "all:", "physical:", "unconsumed:", " global : all: " };
        for (int i = 0; i < 2000; i++)
        {
            var lines = new List<string>();
            int count = rng.Next(0, 8);
            for (int j = 0; j < count; j++)
            {
                string chord = pool[rng.Next(pool.Length)];
                int form = rng.Next(5);
                string line = form switch
                {
                    0 => prefixes[rng.Next(prefixes.Length)] + chord + "=" + actions[rng.Next(actions.Length)],
                    1 => chord + "=",
                    2 => "  " + chord + " = unbind ",
                    3 => prefixes[rng.Next(prefixes.Length)] + chord + " = " + actions[rng.Next(actions.Length)],
                    _ => rng.Next(4) == 0 ? "clear" : "foo/" + chord + "=" + actions[rng.Next(actions.Length)],
                };
                lines.Add(line);
            }

            string action = actions[rng.Next(actions.Length)];
            string? oldChord = rng.Next(4) == 0 ? null : pool[rng.Next(pool.Length)];
            string? newChord = rng.Next(4) == 0 ? null : pool[rng.Next(pool.Length)];

            List<string> expSet = KeybindEdit.SetBinding(lines, action, oldChord, newChord);
            string[] actSet = GuiCoreKeys.KeybindEditSetBinding(lines, action, oldChord, newChord);
            RequireSeq(expSet, actSet, $"random SetBinding #{i}");

            string owner = actions[rng.Next(actions.Length)];
            string stealChord = pool[rng.Next(pool.Length)];
            List<string> expSteal = KeybindEdit.StealBinding(lines, owner, action, oldChord, stealChord);
            string[] actSteal = GuiCoreKeys.KeybindEditStealBinding(lines, owner, action, oldChord, stealChord);
            RequireSeq(expSteal, actSteal, $"random StealBinding #{i}");
        }
    }

    private static void TestKeybindStaticHelpers()
    {
        // Format over every named key, unmapped keys, and a wide range of codepoints (oracle: C# FoldCodepoint/ToLowerInvariant).
        int[] modsValues = Enumerable.Range(0, 32).Concat(new[] { 64, 255, -1 }).ToArray();
        var keyValues = Enum.GetValues<TerminalKey>().Cast<int>().Concat(new[] { -1, 17, 52, 57, 110, 119, 999 }).Distinct().ToArray();
        uint[] fixedCodepoints = { 0, 1, 0x20, 0x61, 0x41, 0xC4, 0xE4, 0x130, 0x131, 0x3A0, 0x3C0, 0x212A, 0x1E9E, 0xDF, 0x17F, 0xD7FF, 0xD800, 0xDFFF, 0xE000, 0x10400, 0x1F600, 0x10FFFF, 0x110000, 0xFFFFFFFF };
        foreach (int key in keyValues)
        {
            foreach (int mods in new[] { 0, 1, 2, 3, 15 })
            {
                uint cp = fixedCodepoints[(key + 10) % fixedCodepoints.Length];
                RequireEq(Keybinds.Format(mods, (TerminalKey)key, cp), GuiCoreKeys.Format(mods, key, cp), $"Format mods={mods} key={key} cp={cp:X}");
            }
        }

        // Exhaustive BMP codepoint fold sweep (plus supplementary sample) via Format fallback.
        for (uint cp = 1; cp <= 0x2000; cp++)
            RequireEq(Keybinds.Format(3, (TerminalKey)(-5), cp), GuiCoreKeys.Format(3, -5, cp), $"Format codepoint U+{cp:X4}");

        // Oracle: Unicode 15.1 UnicodeData.txt field 14 leaves all 75 of these post-15.1
        // characters unfolded (identity); OS ICU versions differ, so pin both facades to it.
        uint[] postUnicode151Identity =
        {
            0x1C89, 0xA7CB, 0xA7CC, 0xA7CE, 0xA7D2, 0xA7D4, 0xA7DA, 0xA7DC,
            0xA7DD, 0xA7E2, 0xAB6C, 0xAB6D, 0x10D50, 0x10D51, 0x10D52, 0x10D53,
            0x10D54, 0x10D55, 0x10D56, 0x10D57, 0x10D58, 0x10D59, 0x10D5A, 0x10D5B,
            0x10D5C, 0x10D5D, 0x10D5E, 0x10D5F, 0x10D60, 0x10D61, 0x10D62, 0x10D63,
            0x10D64, 0x10D65, 0x16EA0, 0x16EA1, 0x16EA2, 0x16EA3, 0x16EA4, 0x16EA5,
            0x16EA6, 0x16EA7, 0x16EA8, 0x16EA9, 0x16EAA, 0x16EAB, 0x16EAC, 0x16EAD,
            0x16EAE, 0x16EAF, 0x16EB0, 0x16EB1, 0x16EB2, 0x16EB3, 0x16EB4, 0x16EB5,
            0x16EB6, 0x16EB7, 0x16EB8, 0x1DF40, 0x1DF48, 0x1DF4A, 0x1DF4D, 0x1DF51,
            0x1DF68, 0x1DF6A, 0x1DF6C, 0x1DF6E, 0x1DF72, 0x1DF74, 0x1DF76, 0x1DF78,
            0x1DF7A, 0x1DF7C, 0x1DF7E,
        };
        foreach (uint cp in postUnicode151Identity)
        {
            string expected = $"ctrl+shift+u+{cp:x4}";
            RequireEq(expected, Keybinds.Format(3, (TerminalKey)(-5), cp), $"C# Format post-15.1 U+{cp:X4}");
            RequireEq(expected, GuiCoreKeys.Format(3, -5, cp), $"Native Format post-15.1 U+{cp:X4}");
        }

        var rng = new Random(12345);
        for (int i = 0; i < 15000; i++)
        {
            uint cp = (uint)rng.Next(1, 0x110000);
            RequireEq(Keybinds.Format(0, (TerminalKey)(-5), cp), GuiCoreKeys.Format(0, -5, cp), $"random Format codepoint U+{cp:X}");
            int m = rng.Next(0, 32);
            int k = rng.Next(-10, 160);
            RequireEq(Keybinds.Format(m, (TerminalKey)k, 0), GuiCoreKeys.Format(m, k, 0), $"random Format mods={m} key={k}");
        }

        // Display over diverse triggers.
        string[] displayPool =
        {
            "ctrl+a", "ctrl+shift+t", "ctrl+a > shift+n", "alt+f4", "super+ctrl+shift+left", "ctrl+plus", "+", "++", "ctrl++",
            "ctrl+u+03c0", "u+1f600", "u+0000", "u+abcd", "u+ABCD", "esc", "grave_accent", "pgup", "arrowleft",
            "unknown", "weird key", "", "  ", "ctrl+?", "ctrl+π", "f13", "kp_7", "a>b>c", "ctrl+>a", "ctrl+alt+",
        };
        foreach (string chord in displayPool)
            RequireEq(Keybinds.Display(chord), GuiCoreKeys.Display(chord), $"Display('{chord}')");

        string[] atoms = { "ctrl", "shift", "alt", "super", "a", "plus", "minus", "enter", "u+03c0", "u+1F600", "f1", "kp_1", "bogus", "" };
        for (int i = 0; i < 3000; i++)
        {
            string c = string.Join("+", Enumerable.Range(0, rng.Next(1, 5)).Select(_ => atoms[rng.Next(atoms.Length)]));
            if (rng.Next(3) == 0) c = c + ">" + atoms[rng.Next(atoms.Length)];
            // Avoid C# ConvertFromUtf32 throwing on surrogate u+d800/u+dfxx only in crafted atoms (none in pool above).
            RequireEq(Keybinds.Display(c), GuiCoreKeys.Display(c), $"random Display('{c}')");
        }

        foreach (string chord in new[] { "ctrl+shift+t", "Ctrl+Shift+T", "ctrl+insert", "alt+f4", "not-a-chord", "ctrl+u+03c0" })
            Check(Keybinds.IsDefaultChord(chord) == GuiCoreKeys.IsDefaultChord(chord), $"IsDefaultChord({chord})");
    }

    private static (Keybinds Legacy, GuiCoreKeybinds Native, List<string> Values) LoadPair(string dir, params string[] keybindConfigLines)
    {
        string path = Path.Combine(dir, "config");
        File.WriteAllText(path, string.Join("\r\n", keybindConfigLines) + "\r\n");
        Config config = Config.LoadRaw(path);
        List<string> values = config.Values.TryGetValue("keybind", out List<string>? list) ? list : new List<string>();
        return (new Keybinds(config), GuiCoreKeys.CreateKeybinds(values), values);
    }

    private static void CompareKeybinds(Keybinds legacy, GuiCoreKeybinds native, List<Probe> probes, string label)
    {
        Check(legacy.HasCodepoints == native.HasCodepoints, $"{label}: HasCodepoints");
        Check(legacy.Cleared == native.Cleared, $"{label}: Cleared");
        Check(legacy.HasAll == native.HasAll, $"{label}: HasAll");
        Check(legacy.HasPerformable == native.HasPerformable, $"{label}: HasPerformable");

        foreach (string tableName in new[] { "foo", "bar", "inner", "outer", "my tab", "missing", "", "t1" })
            Check(legacy.HasTable(tableName) == native.HasTable(tableName), $"{label}: HasTable('{tableName}')");

        RequireSeq(legacy.Effective().Select(e => e.Chord + "\u0001" + e.Action),
            native.Effective().Select(e => e.Chord + "\u0001" + e.Action), $"{label}: Effective()");
        RequireSeq(legacy.Global().Select(e => e.Chord + "\u0001" + e.Action),
            native.Global().Select(e => e.Chord + "\u0001" + e.Action), $"{label}: Global()");

        var legacyDefaults = Keybinds.DefaultActionIds.ToHashSet(StringComparer.Ordinal);
        string[] rustDefaults = GuiCoreKeys.DefaultActionIds();
        Check(legacyDefaults.SetEquals(rustDefaults) && rustDefaults.Length == legacyDefaults.Count, $"{label}: DefaultActionIds");

        var actionIds = ActionCatalog.All.Select(a => a.Id).Concat(new[] { "open_directory", "no_such_action", "" });
        foreach (string id in actionIds)
        {
            RequireEq(legacy.Label(id, "fallback"), native.Label(id, "fallback"), $"{label}: Label('{id}')");
            RequireSeq(legacy.CanonicalChords(id), native.CanonicalChords(id), $"{label}: CanonicalChords('{id}')");
            RequireSeq(legacy.Chords(id), native.Chords(id), $"{label}: Chords('{id}')");
        }

        foreach (string chord in new[] { "ctrl+shift+t", "ctrl+insert", "ctrl+alt+y", "all:ctrl+shift+t", "foo/ctrl+a", "ctrl+a" })
            RequireEq(legacy.ActionForChord(chord), native.ActionForChord(chord), $"{label}: ActionForChord('{chord}')");
        foreach (string chord in new[] { "ctrl+shift+t", "ctrl+insert", "alt+1", "ctrl+alt+y", "Ctrl+Shift+T" })
            Check(Keybinds.IsDefaultChord(chord) == GuiCoreKeys.IsDefaultChord(chord), $"{label}: IsDefaultChord('{chord}')");

        foreach (Probe p in probes)
        {
            Func<string, bool>? can = p.CanMode switch
            {
                0 => null,
                1 => _ => true,
                2 => _ => false,
                3 => a => p.CanSet!.Contains(a),
                _ => throw new InvalidOperationException("bad can mode"),
            };
            IReadOnlyList<string>? tables = p.Tables?.ToArray();

            KeybindMatch em = legacy.Resolve(p.Mods, (TerminalKey)p.Key, out string? ea, p.Codepoint, tables, out KeybindMatchInfo ei, can);
            GuiCoreKeybindMatch am = native.Resolve(p.Mods, p.Key, p.Codepoint, p.Tables, p.CanMode, p.CanList);
            Check((int)em == am.Match, $"{label}: Resolve({p.Mods},{p.Key},{p.Codepoint}) kind expected {em}, got {am.Match}");
            RequireEq(ea, am.Action, $"{label}: Resolve action");
            RequireEq(ei.Table, am.Table, $"{label}: Resolve info.Table");
            Check(ei.Performable == am.Performable && ei.All == am.All && ei.Unconsumed == am.Unconsumed,
                $"{label}: Resolve info flags mismatch");

            KeybindStep es = legacy.Step(p.Pending, p.Mods, (TerminalKey)p.Key, out string? esa, out string enext,
                p.Codepoint, tables, out KeybindMatchInfo esi, can);
            GuiCoreKeybindStep as2 = native.Step(p.Pending, p.Mods, p.Key, p.Codepoint, p.Tables, p.CanMode, p.CanList);
            Check((int)es == as2.Step, $"{label}: Step(pending={p.Pending ?? "<null>"},mods={p.Mods},key={p.Key}) kind expected {es}, got {as2.Step}");
            RequireEq(esa, as2.Action, $"{label}: Step action");
            RequireEq(enext, as2.Next, $"{label}: Step next");
            RequireEq(esi.Table, as2.Table, $"{label}: Step info.Table");
            Check(esi.Performable == as2.Performable && esi.All == as2.All && esi.Unconsumed == as2.Unconsumed,
                $"{label}: Step info flags mismatch");
        }
    }

    private sealed class Probe
    {
        public string? Pending;
        public int Mods;
        public int Key;
        public uint Codepoint;
        public List<string>? Tables;
        public int CanMode;
        public List<string>? CanList;
        public HashSet<string>? CanSet;
    }

    private static List<Probe> BuildProbes(Random rng, int count)
    {
        int[] keys = { 0, 1, 2, 5, 16, 20, 21, 22, 26, 39, 45, 46, 47, 48, 49, 50, 53, 58, 63, 64, 68, 69, 71, 72, 73, 74, 75, 76, 77, 78, 80, 89, 90, 95, 96, 104, 107, 120, 121, 132, 144, 52, 17 };
        int[] modsPool = { 0, 1, 2, 4, 8, 3, 5, 6, 7, 9, 12, 15, 16, 18, 255, -1 };
        uint[] cps = { 0, 0, 0, 0x3C0, 0x3A0, 0xE4, 0xC4, 0x3F, 0x61, 0x41, 0x1F600, 0x1F601 };
        string[] tablePool = { "foo", "bar", "inner", "outer", "unknown", "my tab" };
        string?[] pendings = { null, "", "ctrl+a", "ctrl+a>ctrl+b", "ctrl+shift+t", "foo", "u+03c0" };
        string[] canPool = { "new_tab", "copy_to_clipboard", "close_window", "open_directory", "close_surface" };

        var probes = new List<Probe>(count);
        for (int i = 0; i < count; i++)
        {
            var p = new Probe
            {
                Pending = pendings[rng.Next(pendings.Length)],
                Mods = modsPool[rng.Next(modsPool.Length)],
                Key = keys[rng.Next(keys.Length)],
                Codepoint = cps[rng.Next(cps.Length)],
            };
            if (rng.Next(3) == 0)
            {
                int n = rng.Next(0, 4);
                p.Tables = new List<string>();
                for (int j = 0; j < n; j++) p.Tables.Add(tablePool[rng.Next(tablePool.Length)]);
            }
            p.CanMode = rng.Next(0, 4);
            if (p.CanMode == 3)
            {
                p.CanList = canPool.Where(_ => rng.Next(2) == 0).ToList();
                p.CanSet = new HashSet<string>(p.CanList, StringComparer.Ordinal);
            }
            probes.Add(p);
        }
        return probes;
    }

    private static void TestKeybindScenarios(string dir)
    {
        Random rng = new Random(77);
        var scenarios = new string[][]
        {
            Array.Empty<string>(),
            new[] { "keybind = ctrl+shift+y=new_tab" },
            new[] { "keybind = ctrl+shift+t=" },
            new[] { "keybind = clear", "keybind = ctrl+shift+t=new_tab" },
            new[] { "keybind = clear", "keybind =" },
            new[] { "keybind = ctrl+plus=increase_font_size:1" },
            new[] { "keybind = ctrl+equal=increase_font_size:1" },
            new[] { "keybind = physical:control+shift+t=new_tab" },
            new[] { "keybind = ctrl+a>n=new_tab" },
            new[] { "keybind = ctrl+a>ctrl+b>c=close_window" },
            new[] { "keybind = ctrl+a=new_window", "keybind = ctrl+a>n=new_tab" },
            new[] { "keybind = ctrl+a>n=new_tab", "keybind = ctrl+a=new_window" },
            new[] { "keybind = ctrl+a>n=" },
            new[] { "keybind = global:ctrl+shift+y=new_tab", "keybind = ctrl+shift+z=open_directory" },
            new[] { "keybind = global:ctrl+a>n=new_tab" },
            new[] { "keybind = ctrl+a>n=open_directory" },
            new[] { "keybind = ctrl+π=open_directory" },
            new[] { "keybind = Ä=open_directory", "keybind = ä=close_window" },
            new[] { "keybind = 😀=open_directory" },
            new[] { "keybind = ctrl+?=open_directory" },
            new[] { "keybind = π>n=open_directory" },
            new[] { "keybind = ctrl+a=open_directory", "keybind = ctrl+π=close_window" },
            new[] { "keybind = ctrl+a>π=open_directory" },
            new[] { "keybind = foo/ctrl+a=new_window" },
            new[] { "keybind = ctrl+a=open_directory", "keybind = outer/ctrl+a=close_window", "keybind = inner/ctrl+a=new_tab" },
            new[] { "keybind = ctrl+a=open_directory", "keybind = inner/ctrl+a=" },
            new[] { "keybind = foo/ctrl+a>n=new_tab" },
            new[] { "keybind = foo/ctrl+a=new_window", "keybind = foo/" },
            new[] { "keybind = foo/ctrl+a=new_window", "keybind = foo/=" },
            new[] { "keybind = a+b/ctrl+a=new_window", "keybind = /ctrl+a=new_tab", "keybind = foo/global:ctrl+a=close_window" },
            new[] { "keybind = performable:ctrl+a=copy_to_clipboard" },
            new[] { "keybind = ctrl+a=open_directory", "keybind = foo/performable:ctrl+a=copy_to_clipboard" },
            new[] { "keybind = performable:ctrl+a>n=copy_to_clipboard" },
            new[] { "keybind = performable:ctrl+shift+y=open_directory" },
            new[] { "keybind = all:ctrl+a=new_window" },
            new[] { "keybind = global:ctrl+a=new_window" },
            new[] { "keybind = all:performable:ctrl+a=copy_to_clipboard" },
            new[] { "keybind = physical:ctrl+a=new_window" },
            new[] { "keybind = physical:ctrl+π=new_window", "keybind = physical:ctrl+?=new_window" },
            new[] { "keybind = all:physical:ctrl+a=new_window" },
            new[] { "keybind = unconsumed:ctrl+a=new_window" },
            new[] { "keybind = all:unconsumed:ctrl+a=new_window" },
            new[] { "keybind = physical:unconsumed:ctrl+a=new_window" },
            new[] { "keybind = ctrl+a=ignore" },
            new[] { "keybind = ctrl+a=new_tab", "keybind = ctrl+a=unbind" },
            new[] { "keybind = ctrl+a=new_tab", "keybind = ctrl+a=UNBIND" },
            new[] { "keybind = ctrl+a=open_directory", "keybind = foo/ctrl+a=unbind" },
            new[] { "keybind = ctrl+shift+t=", "keybind = ctrl+shift+y=new_tab", "keybind = ctrl+shift+y=close_window", "keybind = ctrl+shift+z=new_tab" },
            new[] { "keybind = my tab/ctrl+k>my tab/ctrl+x=new_tab", "keybind = my tab/", "keybind = my tab/c=open_directory" },
            new[] { "keybind = foo/b=one", "keybind = bar/a=two", "keybind = foo/a=three", "keybind = clear" },
            new[] { "keybind = ctrl+a>>b=new_tab", "keybind = f01=quit", "keybind = kp_3=quit", "keybind = ctrl++=quit" },
        };

        for (int i = 0; i < scenarios.Length; i++)
        {
            (Keybinds legacy, GuiCoreKeybinds native, _) = LoadPair(dir, scenarios[i]);
            using (native)
            {
                CompareKeybinds(legacy, native, BuildProbes(rng, 120), $"scenario#{i}");
            }
        }

        // Test retain/release refcounts and native lifetime via wrapper Retain/Release.
        (Keybinds l2, GuiCoreKeybinds n2, _) = LoadPair(dir, "keybind = ctrl+shift+y=new_tab");
        using (n2)
        {
            n2.Retain();
            n2.Release();
            Check(n2.Resolve(3, (int)TerminalKey.Y).Match == 1, "handle still valid after retain/release pair");
        }
    }

    private static void TestRandomKeybinds(string dir)
    {
        var rng = new Random(20261225);
        string[] prefixes =
        {
            "", "", "", "global:", "performable:", "all:", "physical:", "unconsumed:",
            "global:performable:", "all:unconsumed:", "physical:unconsumed:", "GLOBAL:", "Performable:All:",
            "global:all:unconsumed:physical:", "performable:global:physical:",
        };
        string[] tables = { "", "", "", "", "foo/", "bar/", "inner/", "outer/", "my tab/", "a+b/", "/", "t1/" };
        string[] keys =
        {
            "ctrl+a", "ctrl+shift+t", "ctrl+b", "n", "c", "x", "alt+f4", "shift+insert", "ctrl+plus", "ctrl+equal",
            "ctrl+minus", "+", "ctrl++", "esc", "return", "grave", "pgup", "pgdn", "del", "ins", "arrowleft",
            "arrowright", "kp_0", "kp_9", "f1", "f12", "f24", "f25", "f01", "π", "Π", "Ä", "ä", "😀", "?", ";",
            "u+03c0", "ctrl+π", "super+cmd+win+t", "control+opt+option+alt+a", "invalid key", "", "ctrl+", ">",
        };
        string[] actions =
        {
            "new_tab", "close_window", "open_directory", "copy_to_clipboard", "close_surface", "quit",
            "new_window", "toggle_fullscreen", "unbind", "UNBIND", "ignore", "", "text:ls -la", "custom:1",
        };
        string[] fullLines =
        {
            "keybind = clear", "keybind =", "keybind = foo/", "keybind = foo/=", "keybind = bar/",
            "keybind = my tab/", "keybind = invalid line without equals", "keybind = a+b/", "keybind = tableonly/",
        };

        int totalTriggerLines = 0;
        int totalProbes = 0;
        for (int cfgIndex = 0; cfgIndex < 260; cfgIndex++)
        {
            var configLines = new List<string>();
            int lineCount = rng.Next(0, 20);
            for (int j = 0; j < lineCount; j++)
            {
                if (rng.Next(8) == 0)
                {
                    configLines.Add(fullLines[rng.Next(fullLines.Length)]);
                    continue;
                }
                string table = tables[rng.Next(tables.Length)];
                string trigger = string.Join(">", Enumerable.Range(0, rng.Next(1, 4)).Select(_ => keys[rng.Next(keys.Length)]));
                string line = table + prefixes[rng.Next(prefixes.Length)] + trigger + "=" + actions[rng.Next(actions.Length)];
                if (rng.Next(10) == 0) line = "  " + line + "  ";
                configLines.Add("keybind = " + line);
                totalTriggerLines++;
            }

            (Keybinds legacy, GuiCoreKeybinds native, List<string> values) = LoadPair(dir, configLines.ToArray());
            using (native)
            {
                // Verify Rust saw the exact Config.Values["keybind"] strings: Effective + Label parity checks above.
                var probes = BuildProbes(rng, 60);
                CompareKeybinds(legacy, native, probes, $"randomCfg#{cfgIndex}");
                totalProbes += probes.Count * 2;
            }
        }

        Check(totalTriggerLines >= 2000, $"expected >=2000 random trigger lines, got {totalTriggerLines}");
        Check(totalProbes >= 10000, $"expected >=10000 random Resolve/Step probes, got {totalProbes}");
        Console.WriteLine($"  KeysWave3 random differential: {totalTriggerLines} trigger lines, {totalProbes} Resolve/Step probes passed.");
    }

    private static unsafe void TestInvalidHandles()
    {
        int status = GuiCoreNative.gui_keybinds_release(987654321UL);
        Check(status == GuiCoreStatus.InvalidHandle, $"release invalid handle expected InvalidHandle, got {status}");
        status = GuiCoreNative.gui_keybinds_retain(987654321UL);
        Check(status == GuiCoreStatus.InvalidHandle, $"retain invalid handle expected InvalidHandle, got {status}");

        GuiActionRowMeta meta;
        Check(GuiCoreNative.gui_action_catalog_meta(9999, &meta) == GuiCoreStatus.InvalidArg, "out-of-range meta must be INVALID_ARG");
    }
}
