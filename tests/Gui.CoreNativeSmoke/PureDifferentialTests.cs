using System;
using System.Collections.Generic;
using Gui.Term;
using Gui.Term.Native;

namespace Gui.CoreNativeSmoke;

/// <summary>
/// Random and edge-case differential checks comparing libguicore's pure Rust modules against
/// Gui.Core's C# implementations (Contrast, KittyImageFit, KeyRemapTable, ClipboardText/Paths).
/// </summary>
internal static class PureDifferentialTests
{
    public static void RunAll()
    {
        ContrastChecks();
        KittyFitChecks();
        KeyRemapChecks();
        ClipboardChecks();
    }

    private static void ContrastChecks()
    {
        LayoutChecks.Require(Math.Abs(GuiCorePure.ContrastRatio(0xFFFFFF, 0x000000) - 21.0) < 1e-9,
            "Black on white contrast ratio should be 21.");
        LayoutChecks.Require(Math.Abs(GuiCorePure.ContrastRatio(0, 0) - 1.0) < 1e-12,
            "Identical colors contrast ratio should be 1.");

        uint raisedBw = GuiCorePure.RaiseContrast(0x000000, 0xFFFFFF, 7f);
        double bwRatio = GuiCorePure.ContrastRatio(raisedBw, 0xFFFFFF);
        LayoutChecks.Require(bwRatio >= 6.99, $"Raised black on white should meet 7:1, got {bwRatio}.");

        var rng = new Random(0x5EED01);
        float[] minimums = { 1f, 1.5f, 2f, 3f, 4.5f, 7f, 10f, 21f };
        for (int i = 0; i < 500; i++)
        {
            byte fr = (byte)rng.Next(256), fg = (byte)rng.Next(256), fb = (byte)rng.Next(256);
            byte br = (byte)rng.Next(256), bg = (byte)rng.Next(256), bb = (byte)rng.Next(256);
            if (i < 32)
            {
                // Dense edge cases near the WCAG linearization breakpoint (10/255).
                fr = (byte)(9 + (i % 3)); fg = fr; fb = fr;
                br = (byte)(bg = bb = 0);
            }

            uint fgPacked = GuiCorePure.PackRgb(fr, fg, fb);
            uint bgPacked = GuiCorePure.PackRgb(br, bg, bb);
            float min = minimums[rng.Next(minimums.Length)];

            uint native = GuiCorePure.RaiseContrast(fgPacked, bgPacked, min);
            Rgb managed = Contrast.Raise(new Rgb(fr, fg, fb), new Rgb(br, bg, bb), min);

            // Contrast.Raise runs 12 bisection rounds over sRGB gamma Math.Pow; a 1-ULP
            // pow/luminance difference in Rust can shift one final 8-bit rounding step.
            int dr = Math.Abs(GuiCorePure.Red(native) - managed.R);
            int dg = Math.Abs(GuiCorePure.Green(native) - managed.G);
            int db = Math.Abs(GuiCorePure.Blue(native) - managed.B);
            if (dr > 1 || dg > 1 || db > 1)
            {
                throw new InvalidOperationException(
                    $"Contrast.Raise mismatch at #{fgPacked:X6} on #{bgPacked:X6} min={min}: native=#{native:X6} managed=({managed.R},{managed.G},{managed.B}).");
            }

            double nativeRatio = GuiCorePure.ContrastRatio(fgPacked, bgPacked);
            double managedRatio = Contrast.Ratio(new Rgb(fr, fg, fb), new Rgb(br, bg, bb));
            LayoutChecks.Require(Math.Abs(nativeRatio - managedRatio) < 1e-9,
                $"Contrast.Ratio mismatch: native={nativeRatio} managed={managedRatio}.");
        }
    }

    private static void KittyFitChecks()
    {
        var rng = new Random(0xC47F17);
        for (int i = 0; i < 500; i++)
        {
            float bx = rng.Next(-10, 200), by = rng.Next(-10, 200);
            float bw = rng.Next(0, 10) == 0 ? 0f : rng.Next(1, 600);
            float bh = rng.Next(0, 10) == 0 ? 0f : rng.Next(1, 600);
            float sw = rng.Next(0, 8) == 0 ? 0f : rng.Next(1, 2000);
            float sh = rng.Next(0, 8) == 0 ? 0f : rng.Next(1, 2000);
            float scale = new[] { 0f, 0.5f, 1f, 1.5f, 2f, 3f }[rng.Next(6)];

            GuiFitRect native = GuiCorePure.KittyImageFit(bx, by, bw, bh, sw, sh, scale);
            ImageFitRect managed = KittyImageFit.FitAtScale(bx, by, bw, bh, sw, sh, scale);

            LayoutChecks.Require(Math.Abs(native.X - managed.X) < 1e-4f &&
                                 Math.Abs(native.Y - managed.Y) < 1e-4f &&
                                 Math.Abs(native.Width - managed.Width) < 1e-3f &&
                                 Math.Abs(native.Height - managed.Height) < 1e-3f,
                $"KittyImageFit mismatch box=({bx},{by},{bw},{bh}) src=({sw},{sh}) scale={scale}: native=({native.X},{native.Y},{native.Width},{native.Height}) managed=({managed.X},{managed.Y},{managed.Width},{managed.Height}).");

            float factor = scale > 0f ? scale : 1f;
            if (bw <= 0f || bh <= 0f || sw <= 0f || sh <= 0f)
                LayoutChecks.Require(native.Width == 0f && native.Height == 0f, "Degenerate kitty fit must be empty.");
            else
            {
                LayoutChecks.Require(native.Width <= sw / factor + 0.01f && native.Height <= sh / factor + 0.01f,
                    "KittyImageFit must never magnify source pixels.");
            }
        }
    }

    private static void KeyRemapChecks()
    {
        // Non-transitivity oracle from Ghostty's key-remap specification: ctrl=super and
        // alt=ctrl means Alt acts as Ctrl (not Super).
        const string nonTransitive = "ctrl=super\nalt=ctrl";
        LayoutChecks.Require(GuiCorePure.KeyRemapMatch(nonTransitive, 1, false) == 0,
            "alt=ctrl with ctrl=super must map Alt to Ctrl, not Super.");
        LayoutChecks.Require(GuiCorePure.KeyRemapMatch(nonTransitive, 0, false) == 3,
            "ctrl=super must map Ctrl to Super.");

        string[] pool =
        {
            "ctrl=super", "alt=ctrl", "super=alt", "shift=ctrl",
            "left_ctrl=right_alt", "right_ctrl=left_super", "left_alt=ctrl",
            "right_alt=option", "left_super=cmd", "right_super=meta",
            "control=logo", "opt=win", "left_shift=super", "right_shift=alt",
        };

        var rng = new Random(0x9E3779);
        for (int iteration = 0; iteration < 300; iteration++)
        {
            int count = rng.Next(0, 7);
            var lines = new List<string>();
            var parsed = new List<KeyRemap>();
            for (int j = 0; j < count; j++)
            {
                string line = pool[rng.Next(pool.Length)];
                lines.Add(line);
                LayoutChecks.Require(KeyRemapTable.TryParse(line, out KeyRemap remap, out string error), error);
                parsed.Add(remap);
            }

            string text = string.Join("\n", lines);
            for (int mod = 0; mod < 4; mod++)
            {
                for (int right = 0; right < 2; right++)
                {
                    int? native = GuiCorePure.KeyRemapMatch(text, mod, right != 0);
                    KeyModifier managed = KeyRemapTable.Match(parsed, (KeyModifier)mod, right != 0);
                    int effective = native ?? mod;
                    LayoutChecks.Require(effective == (int)managed,
                        $"KeyRemap mismatch for rules:\n{text}\nmod={mod} right={right}: native={effective} managed={(int)managed}");
                }
            }
        }
    }

    private static void ClipboardChecks()
    {
        string[] htmlSamples =
        {
            string.Empty,
            "plain text",
            "<script>alert('x')</script> & \"quotes\"",
            "日本語 🦀\n第二行 <tag>",
        };
        foreach (string sample in htmlSamples)
        {
            string native = GuiCorePure.HtmlFromPlain(sample);
            string managed = ClipboardText.HtmlFromPlain(sample);
            LayoutChecks.Require(string.Equals(native, managed, StringComparison.Ordinal),
                $"HtmlFromPlain mismatch for {sample}: native length {native.Length}, managed length {managed.Length}.");
        }

        string[] trimSamples =
        {
            "no trailing",
            "  keep indent   \n\tlead\t \r\nlast\t\t",
            "a   ",
            "\n\n",
        };
        foreach (string sample in trimSamples)
        {
            LayoutChecks.Require(string.Equals(GuiCorePure.TrimTrailingSpaces(sample), ClipboardText.TrimTrailingSpaces(sample), StringComparison.Ordinal),
                "TrimTrailingSpaces mismatch.");
        }

        string[] unsafeSamples =
        {
            "echo hello", "echo hello\n", "echo hello\r", "a\tb", "a\x01b", "a\x7Fb", "日本語 🦀",
        };
        foreach (string sample in unsafeSamples)
        {
            LayoutChecks.Require(GuiCorePure.IsUnsafePaste(sample) == ClipboardText.IsUnsafePaste(sample),
                $"IsUnsafePaste mismatch for {EscapeForLog(sample)}.");
        }

        string[] paths =
        {
            @"C:\Users\me\file.txt", @"C:\path with spaces\file name.txt", "/tmp/plain.txt",
        };
        foreach (string path in paths)
        {
            LayoutChecks.Require(string.Equals(GuiCorePure.QuoteWindowsPath(path), ClipboardPaths.Quote(path), StringComparison.Ordinal),
                "Windows double-quote path quoting mismatch.");
        }

        string posixSimple = GuiCorePure.QuotePosixPath("/usr/bin/env");
        LayoutChecks.Require(!string.IsNullOrWhiteSpace(posixSimple) && !posixSimple.Contains(' '),
            $"POSIX simple path quote unexpected: {posixSimple}");
        string posixSpaced = GuiCorePure.QuotePosixPath("/tmp/a b");
        LayoutChecks.Require(posixSpaced.Contains("a b"), $"POSIX spaced quote lost content: {posixSpaced}");
        string posixQuote = GuiCorePure.QuotePosixPath("/tmp/it's ok");
        LayoutChecks.Require(posixQuote.Length > 0, "POSIX single-quote path quoting returned empty.");

        // ABI version sanity from the exported C function.
        LayoutChecks.Require(GuiCorePure.AbiVersion() == GuiCoreConstants.AbiVersion,
            $"Expected guicore ABI version {GuiCoreConstants.AbiVersion}, got {GuiCorePure.AbiVersion()}.");
        LayoutChecks.Require(!string.IsNullOrWhiteSpace(GuiCorePure.GhosttyVersion()),
            "Ghostty version string should not be empty.");
    }

    private static string EscapeForLog(string value) => value.Replace("\n", "\\n").Replace("\r", "\\r");
}
