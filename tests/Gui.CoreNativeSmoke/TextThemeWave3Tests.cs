using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using Gui.Term;
using Gui.Term.Native;

namespace Gui.CoreNativeSmoke;

/// <summary>
/// Differential checks for wave-3 Text &amp; Theme rules: legacy C# pure methods in
/// Gui.Core are compared directly against the Rust-backed GuiCoreTextTheme wrapper.
/// Self-contained assertions so the class can run standalone.
/// </summary>
public static class TextThemeWave3Tests
{
    private static void Require(bool condition, string message)
    {
        if (!condition) throw new InvalidOperationException("TextThemeWave3 FAIL: " + message);
    }

    private static string FromUnits(ushort[] units)
    {
        char[] chars = new char[units.Length];
        for (int i = 0; i < units.Length; i++) chars[i] = (char)units[i];
        return new string(chars);
    }

    public static void Run()
    {
        GuiCoreNative.EnsureInitialized();
        TestSurrogates();
        TestEmojiPresentation();
        TestWideText();
        TestFontStyleNames();
        TestFontLocale();
        TestThemeNames();
        TestBackdropChoice();
        TestFfiBufferContracts();
    }

    private static void TestSurrogates()
    {
        // LogicTests: SurrogatesTests
        char pending = '\0';
        Require(Surrogates.Join("\uD83D", ref pending) == string.Empty && pending == '\uD83D', "C# surrogate oracle sanity 1");
        pending = '\0';
        string r1 = GuiCoreTextTheme.SurrogatesJoin("\uD83D", ref pending);
        Require(r1 == string.Empty && pending == '\uD83D', "split high half held");
        string r2 = GuiCoreTextTheme.SurrogatesJoin("\uDE80", ref pending);
        Require(r2 == "\uD83D\uDE80" && pending == '\0', "split pair joined");

        pending = '\0';
        Require(GuiCoreTextTheme.SurrogatesJoin("ab\uD83D", ref pending) == "ab" && pending == '\uD83D', "text before high half kept");
        Require(GuiCoreTextTheme.SurrogatesJoin("x", ref pending) == "x" && pending == '\0', "orphan high half dropped");
        Require(GuiCoreTextTheme.SurrogatesJoin("\uDE80y", ref pending) == "y" && pending == '\0', "orphan low half dropped");
        Require(GuiCoreTextTheme.SurrogatesJoin(string.Empty, ref pending) == string.Empty, "empty untouched");

        var rng = new Random(90210);
        for (int i = 0; i < 30000; i++)
        {
            int len = rng.Next(0, 14);
            var units = new ushort[len];
            for (int j = 0; j < len; j++)
            {
                int pick = rng.Next(10);
                units[j] = pick switch
                {
                    0 or 1 or 2 => (ushort)rng.Next(0xD800, 0xDC00),
                    3 or 4 => (ushort)rng.Next(0xDC00, 0xE000),
                    5 => 0,
                    6 => (ushort)rng.Next(0x20, 0x7F),
                    7 => (ushort)rng.Next(0x4E00, 0x9FFF),
                    _ => (ushort)rng.Next(0, 0x10000),
                };
            }
            char cPending = rng.Next(5) switch
            {
                0 => '\0',
                1 or 2 => (char)rng.Next(0xD800, 0xDC00),
                3 => (char)rng.Next(0xDC00, 0xE000),
                _ => (char)rng.Next(0, 0x10000),
            };

            string input = FromUnits(units);
            char expectedPending = cPending;
            string expectedStr = Surrogates.Join(input, ref expectedPending);

            char actualPending = cPending;
            string actualStr = GuiCoreTextTheme.SurrogatesJoin(input, ref actualPending);
            Require(actualPending == expectedPending && string.Equals(actualStr, expectedStr, StringComparison.Ordinal),
                $"Surrogates.Join mismatch at case {i}: pending {actualPending:X4} vs {expectedPending:X4}");

            ushort uPending = cPending;
            ushort[] actualUnits = GuiCoreTextTheme.SurrogatesJoinUtf16(units, ref uPending);
            Require(uPending == (ushort)expectedPending, $"SurrogatesJoinUtf16 pending mismatch at case {i}");
            Require(actualUnits.Length == expectedStr.Length, $"SurrogatesJoinUtf16 length mismatch at case {i}");
            for (int j = 0; j < actualUnits.Length; j++)
            {
                Require(actualUnits[j] == (ushort)expectedStr[j], $"SurrogatesJoinUtf16 unit mismatch at case {i} idx {j}");
            }
        }
    }

    private static void TestEmojiPresentation()
    {
        Require(GuiCoreTextTheme.EmojiPresentationAsks("\u2764\uFE0F"), "heart emoji asks");
        Require(GuiCoreTextTheme.EmojiPresentationAsks("\u2708\uFE0F"), "airplane emoji asks");
        Require(!GuiCoreTextTheme.EmojiPresentationAsks("\u2764\uFE0E"), "text selector does not ask");
        Require(!GuiCoreTextTheme.EmojiPresentationAsks("\u2764"), "plain heart does not ask");
        Require(!GuiCoreTextTheme.EmojiPresentationAsks("\U0001F680"), "rocket without vs16 does not ask");
        Require(!GuiCoreTextTheme.EmojiPresentationAsks("a") && !GuiCoreTextTheme.EmojiPresentationAsks(string.Empty), "plain ascii");

        var rng = new Random(4242);
        for (int i = 0; i < 20000; i++)
        {
            var sb = new StringBuilder();
            int len = rng.Next(0, 8);
            for (int j = 0; j < len; j++)
            {
                int pick = rng.Next(8);
                if (pick < 2) sb.Append('\uFE0F');
                else if (pick < 4) sb.Append('\uFE0E');
                else if (pick < 6) sb.Append((char)rng.Next(0x2000, 0x3400));
                else sb.Append(char.ConvertFromUtf32(rng.Next(0x1F000, 0x1FB00)));
            }
            string s = sb.ToString();
            Require(GuiCoreTextTheme.EmojiPresentationAsks(s) == EmojiPresentation.Asks(s), $"EmojiPresentation mismatch at {i}");
        }
        // Dense sweep across FE00..FF00 boundary region.
        for (int cp = 0xFDF0; cp <= 0xFF20; cp++)
        {
            string s = ((char)cp).ToString();
            Require(GuiCoreTextTheme.EmojiPresentationAsks(s) == EmojiPresentation.Asks(s), $"EmojiPresentation boundary U+{cp:X4}");
        }
    }

    private static void TestWideText()
    {
        Require(!GuiCoreTextTheme.WideTextIsWide("a") && !GuiCoreTextTheme.WideTextIsWide("\u00e9"), "latin narrow");
        Require(GuiCoreTextTheme.WideTextIsWide("\u4f60") && GuiCoreTextTheme.WideTextIsWide("\uFF21") && GuiCoreTextTheme.WideTextIsWide("\u3000"), "cjk wide");
        Require(GuiCoreTextTheme.WideTextIsWide("\uD83D\uDE00"), "emoji wide");
        Require(!GuiCoreTextTheme.WideTextIsWide("") && !GuiCoreTextTheme.WideTextIsWide("e\u0301"), "empty and combining narrow");

        (int kind, int x)[] spanCases =
        {
            (0, 3), (1, 3), (2, 3), (3, 3), (2, 0), (1, -5), (3, int.MaxValue), (2, int.MinValue), (99, 7),
        };
        foreach ((int kind, int x) in spanCases)
        {
            Require(GuiCoreTextTheme.WideTextSpan(kind, x) == WideText.SpanOf(kind, x), $"SpanOf({kind}, {x})");
        }

        int[] kinds = { -1, 0, 1, 2, 3, 4, 99 };
        int[] xs = { int.MinValue, -2, -1, 0, 1, 3, int.MaxValue - 1, int.MaxValue };
        int[] dirs = { int.MinValue, -5, -1, 0, 1, 7, int.MaxValue };
        foreach (int k in kinds)
        foreach (int x in xs)
        foreach (int d in dirs)
        {
            Require(GuiCoreTextTheme.WideTextSpan(k, x) == WideText.SpanOf(k, x), $"SpanOf({k}, {x}) exhaustive");
            Require(GuiCoreTextTheme.WideTextStep(k, x, d) == WideText.Step(k, x, d), $"Step({k}, {x}, {d}) exhaustive");
        }

        var rng = new Random(777);
        for (int i = 0; i < 30000; i++)
        {
            ushort[] units;
            if (i % 3 == 0)
            {
                // Targeted boundary codepoints (BMP and supplementary).
                int cp = rng.Next(0x10E0, 0x10000);
                if (rng.Next(4) == 0) cp = rng.Next(0x1F200, 0x1FB00);
                if (rng.Next(4) == 0) cp = rng.Next(0x1FFE0, 0x20020);
                if (cp is >= 0xD800 and <= 0xDFFF) cp -= 0x800;
                string s = char.ConvertFromUtf32(cp);
                units = new ushort[s.Length];
                for (int j = 0; j < s.Length; j++) units[j] = s[j];
            }
            else
            {
                int len = rng.Next(0, 8);
                units = new ushort[len];
                for (int j = 0; j < len; j++)
                {
                    units[j] = rng.Next(4) switch
                    {
                        0 => (ushort)rng.Next(0xD800, 0xDC00),
                        1 => (ushort)rng.Next(0xDC00, 0xE000),
                        2 => (ushort)rng.Next(0x1000, 0x3400),
                        _ => (ushort)rng.Next(0, 0x10000),
                    };
                }
            }
            string str = FromUnits(units);
            Require(GuiCoreTextTheme.WideTextIsWide(str) == WideText.IsWide(str), $"WideText.IsWide mismatch at {i}");
            Require(GuiCoreTextTheme.WideTextIsWideUtf16(units) == WideText.IsWide(str), $"WideTextIsWideUtf16 mismatch at {i}");
        }
    }

    private static void TestFontStyleNames()
    {
        Require(GuiCoreTextTheme.FontStyleParse(null, false, false) == FontStyleNames.Parse(null, false, false), "style null default");
        Require(GuiCoreTextTheme.FontStyleParse("Heavy", false, false).Weight == 900, "Heavy 900");
        Require(GuiCoreTextTheme.FontStyleParse("Light", false, false).Weight == 300, "Light 300");
        Require(GuiCoreTextTheme.FontStyleParse("SemiBold Italic", false, false) == new FaceStyle(false, 600, true), "SemiBold Italic");
        Require(GuiCoreTextTheme.FontStyleParse("false", true, false).Disabled, "literal false disables");
        Require(GuiCoreTextTheme.FontStyleParse("UnknownStyle", true, false) == new FaceStyle(false, 700, false), "unknown style default");
        Require(GuiCoreTextTheme.FontStyleParse("350", false, true) == new FaceStyle(false, 350, true), "numeric 350");

        string[] tokens =
        {
            "thin", "hairline", "extralight", "ultralight", "light", "semilight", "demilight",
            "regular", "normal", "book", "medium", "semibold", "demibold", "bold", "extrabold",
            "ultrabold", "black", "heavy", "extrablack", "ultrablack", "italic", "oblique", "false",
            "FALSE", "Heavy", "SemiBold", "unknown", "100", "999", "1000", "0", "+450", "-0", "-10",
            "065535", "65535", "65536", "00000000000000000000600", "999999999999999999999999",
        };
        string[] separators = { " ", "-", "_", "  ", "--", "\t", " - ", "\n" };
        string[] wrappers = { "", " ", "\t", "\u00A0", "\u2003", " \u00A0 " };

        var rng = new Random(5150);
        for (int i = 0; i < 25000; i++)
        {
            string? input;
            int mode = rng.Next(12);
            if (mode == 0) input = null;
            else if (mode == 1) input = wrappers[rng.Next(wrappers.Length)];
            else if (mode == 2) input = rng.Next(2) == 0 ? "false" : "False";
            else if (mode == 3) input = tokens[rng.Next(tokens.Length)] + rng.Next(2).ToString(CultureInfo.InvariantCulture);
            else
            {
                int count = rng.Next(1, 5);
                var parts = new string[count];
                for (int p = 0; p < count; p++) parts[p] = tokens[rng.Next(tokens.Length)];
                string joined = string.Join(separators[rng.Next(separators.Length)], parts);
                input = wrappers[rng.Next(wrappers.Length)] + joined + wrappers[rng.Next(wrappers.Length)];
            }
            bool bold = rng.Next(2) == 1;
            bool italic = rng.Next(2) == 1;
            FaceStyle expected = FontStyleNames.Parse(input, bold, italic);
            FaceStyle actual = GuiCoreTextTheme.FontStyleParse(input, bold, italic);
            Require(actual == expected,
                $"FontStyleNames.Parse({input ?? "<null>"}, {bold}, {italic}) expected {expected}, got {actual}");
        }
    }

    private static void TestFontLocale()
    {
        Require(GuiCoreTextTheme.FontLocaleForGlyphFallback(new[] { "en-US", "zh-Hans-CN" }, "en-US") == "zh-Hans-CN", "zh-Hans-CN wins");
        Require(GuiCoreTextTheme.FontLocaleForGlyphFallback(new[] { "ja-JP", "zh-Hans-CN" }, "en-US") == "ja-JP", "ja-JP first");
        Require(GuiCoreTextTheme.FontLocaleForGlyphFallback(new[] { "en-US", "de-DE" }, "en-US") == "en-US", "fallback stays");
        Require(GuiCoreTextTheme.FontLocaleForGlyphFallback(new List<string>(), "en-US") == "en-US", "empty list");
        Require(GuiCoreTextTheme.FontLocaleForGlyphFallback(new[] { "zh-Hans" }, "en-US") == "zh-Hans", "zh-Hans script tag");
        Require(GuiCoreTextTheme.FontLocaleForGlyphFallback(new[] { "kok-IN", "zho" }, "en-US") == "en-US", "kok not ko");

        string[] pool =
        {
            "zh", "ZH", "zh-CN", "zh-Hans", "zh-Hant-TW", "ja", "JA", "ja-JP", "ko", "ko-KR", "Ko",
            "kok", "kok-IN", "zho", "jpn", "kor", "", "-", "-zh", "zh-", " zh", "zh ", "en-US", "de-DE",
            "zh\n-Hans", "x\ny", "en\0", "zh\0-CN", "fr-FR",
        };
        string[] fallbacks = { "en-US", "fr-FR", "", "default\0", "zh-TW" };
        var rng = new Random(6161);
        for (int i = 0; i < 15000; i++)
        {
            int count = rng.Next(0, 6);
            var list = new List<string>();
            for (int j = 0; j < count; j++) list.Add(pool[rng.Next(pool.Length)]);
            string otherwise = fallbacks[rng.Next(fallbacks.Length)];
            string expected = FontLocale.ForGlyphFallback(list, otherwise);
            string actual = GuiCoreTextTheme.FontLocaleForGlyphFallback(list, otherwise);
            Require(string.Equals(actual, expected, StringComparison.Ordinal), $"FontLocale mismatch at {i}: '{actual}' vs '{expected}'");
        }
        Require(GuiCoreTextTheme.FontLocaleForGlyphFallback(null, "en-US") == FontLocale.ForGlyphFallback(null!, "en-US"), "null language list");

        // FontFamilyChoice is a pure record struct (no logic), sanity check parity of its shape.
        var choice = new FontFamilyChoice("YaHei", "微软雅黑");
        Require(choice.Name == "YaHei" && choice.DisplayName == "微软雅黑", "FontFamilyChoice record sanity");
    }

    private static void TestThemeNames()
    {
        Require(GuiCoreTextTheme.ThemeNamesEqual("light", Config.LightThemeName), "light alias");
        Require(GuiCoreTextTheme.ThemeNamesEqual("dark", Config.DarkThemeName), "dark alias");
        Require(GuiCoreTextTheme.ThemeNamesEqual("LIGHT", " Gui Light "), "LIGHT trimmed");
        Require(!GuiCoreTextTheme.ThemeNamesEqual("light", "dark"), "light != dark");
        Require(!GuiCoreTextTheme.ThemeNamesEqual("Catppuccin Mocha", "Catppuccin Latte"), "mocha != latte");

        string[] pool =
        {
            "light", "Light", "LIGHT", " light ", "dark", "DARK", "\tdark\n", "Gui Light", "gui light",
            "GUI LIGHT", "Gui Dark", "gui dark", "Gui Light ", " Catppuccin Mocha ", "catppuccin mocha",
            "Catppuccin Latte", "", " ", "\u00A0light\u00A0", "\u2003dark\u2003", "light\n", "gui light\0",
        };
        var rng = new Random(8080);
        for (int i = 0; i < 25000; i++)
        {
            string a = pool[rng.Next(pool.Length)];
            string b = pool[rng.Next(pool.Length)];
            if (rng.Next(5) == 0) b = a.ToUpperInvariant();
            Require(GuiCoreTextTheme.ThemeNamesEqual(a, b) == ThemeNames.Equal(a, b), $"ThemeNames mismatch: '{a}' vs '{b}'");
        }

        // Unicode OrdinalIgnoreCase spot checks across non-ASCII case pairs.
        string[] unicodePairs =
        {
            "café|CAFÉ", "straße|STRASSE", "ß|ẞ", "σ|Σ", "ς|Σ", "i|İ", "ı|I", "é|É", "ñ|Ñ", "ø|Ø",
        };
        foreach (string pair in unicodePairs)
        {
            string[] parts = pair.Split('|');
            Require(GuiCoreTextTheme.ThemeNamesEqual(parts[0], parts[1]) == ThemeNames.Equal(parts[0], parts[1]),
                $"ThemeNames unicode pair mismatch: {pair}");
        }
    }

    private static void TestBackdropChoice()
    {
        // External enum oracle: C# BackdropKind declaration order is Acrylic=0, Mica=1, MicaAlt=2.
        Require((int)BackdropKind.Acrylic == 0 && (int)BackdropKind.Mica == 1 && (int)BackdropKind.MicaAlt == 2,
            "BackdropKind enum values changed");

        string[] wantedPool =
        {
            "acrylic", "mica", "micaalt", "Acrylic", "Mica", "MicaAlt", "MICAALT", "auto", "", "none",
            "mica ", " mica", "acrylic\0", "mica-alt",
        };
        foreach (string wanted in wantedPool)
        foreach (bool windows11 in new[] { false, true })
        foreach (bool micaSupported in new[] { false, true })
        foreach (bool acrylicSupported in new[] { false, true })
        {
            (BackdropKind? Kind, string? Warning) expected = BackdropChoice.Resolve(wanted, windows11, micaSupported, acrylicSupported);
            (BackdropKind? Kind, string? Warning) actual = GuiCoreTextTheme.BackdropResolve(wanted, windows11, micaSupported, acrylicSupported);
            Require(actual.Kind == expected.Kind && string.Equals(actual.Warning, expected.Warning, StringComparison.Ordinal),
                $"BackdropChoice.Resolve('{wanted}', {windows11}, {micaSupported}, {acrylicSupported}) mismatch");
        }

        // LogicTests explicit spot checks.
        Require(GuiCoreTextTheme.BackdropResolve("mica", true, true, true) == (BackdropKind.Mica, null), "Win11 mica");
        var fallback = GuiCoreTextTheme.BackdropResolve("mica", true, false, true);
        Require(fallback.Kind == BackdropKind.Acrylic && fallback.Warning != null && fallback.Warning.Contains("not available"), "Win11 fallback acrylic warning");
        var win10 = GuiCoreTextTheme.BackdropResolve("mica", false, false, true);
        Require(win10.Kind == BackdropKind.Acrylic && win10.Warning != null && win10.Warning.Contains("Windows 10"), "Win10 acrylic warning");
        Require(GuiCoreTextTheme.BackdropResolve("acrylic", false, false, false) == ((BackdropKind?)null, (string?)null), "Win10 no acrylic");
    }

    private static void TestFfiBufferContracts()
    {
        unsafe
        {
            // Two-phase UTF-16 query and BUFFER_TOO_SMALL reporting.
            ushort[] input = { 0x0061, 0xD83D };
            fixed (ushort* p = input)
            {
                ushort nextPending = 0;
                nuint outLen = 0;
                int status = GuiCoreNative.gui_text_surrogates_join(p, 2, 0, &nextPending, null, 0, &outLen);
                Require(status == GuiCoreStatus.Ok && outLen == 1 && nextPending == 0xD83D, "surrogates size query contract");

                ushort tiny = 0;
                nuint outLen2 = 0;
                status = GuiCoreNative.gui_text_surrogates_join(p, 2, 0, &nextPending, &tiny, 0, &outLen2);
                Require(status == GuiCoreStatus.BufferTooSmall && outLen2 == 1, "surrogates BUFFER_TOO_SMALL contract");
            }

            // Backdrop warning EMPTY still writes out_kind.
            byte[] wanted = Encoding.UTF8.GetBytes("acrylic");
            fixed (byte* wp = wanted)
            {
                int kind = -99;
                nuint outLen = 123;
                int status = GuiCoreNative.gui_theme_backdrop_resolve(wp, (nuint)wanted.Length, 1, 1, 1, &kind, null, 0, &outLen);
                Require(status == GuiCoreStatus.Empty && kind == 0 && outLen == 0, "backdrop EMPTY contract with kind written");
            }
        }
    }
}
