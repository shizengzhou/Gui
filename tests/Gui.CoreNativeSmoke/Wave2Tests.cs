using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Threading;
using Gui.Term;
using Gui.Term.Native;

namespace Gui.CoreNativeSmoke;

internal static class Wave2Tests
{
    private const string Marker = "── restored · session ended";

    public static void RunPure()
    {
        LayoutChecks.Require(Marshal.SizeOf<GuiProgramStatus>() == 24, "GuiProgramStatus size must be 24");

        // External OpenType/DirectWrite oracle: DWRITE_MAKE_OPENTYPE_TAG('s','m','c','p') == 0x70636D73.
        LayoutChecks.Require(FontFeatureTag.OpenTypeTag("smcp") == 0x70636D73, "C# smcp tag packing sanity failed");
        LayoutChecks.Require(GuiCorePureWave2.FontFeatureParse("+smcp=4", out uint tag, out uint param)
            && tag == 0x70636D73 && param == 4, $"Rust smcp tag mismatch: {tag:X}, {param}");

        var rng = new Random(20261225);
        const string fontChars = "asmcpgfntl0129+-= :ABXYZ\t";
        for (int i = 0; i < 6000; i++)
        {
            int len = rng.Next(0, 12);
            var sb = new StringBuilder();
            for (int j = 0; j < len; j++) sb.Append(fontChars[rng.Next(fontChars.Length)]);
            string text = sb.ToString();

            string expectedName = FontFeatureTag.Name(text);
            string actualName = GuiCorePureWave2.FontFeatureName(text);
            LayoutChecks.Require(string.Equals(expectedName, actualName, StringComparison.Ordinal),
                $"FontFeatureTag.Name({text}) expected '{expectedName}', got '{actualName}'");

            bool expectedOk = FontFeatureTag.TryParse(text, out uint et, out uint ep);
            bool actualOk = GuiCorePureWave2.FontFeatureParse(text, out uint at, out uint ap);
            LayoutChecks.Require(expectedOk == actualOk, $"FontFeatureTag.TryParse({text}) ok mismatch");
            if (expectedOk)
                LayoutChecks.Require(et == at && ep == ap, $"FontFeatureTag.TryParse({text}) tag/param mismatch");
        }

        string[] rulePool =
        {
            "ctrl=super", "alt=ctrl", "left_ctrl=alt", "right_ctrl=super", "shift=ctrl",
            "left_shift=alt", "super=alt", "left_alt=shift", "right_super=ctrl", "ctrl=shift",
        };
        for (int i = 0; i < 4000; i++)
        {
            int ruleCount = rng.Next(0, 5);
            var ruleLines = new List<string>();
            var remaps = new List<KeyRemap>();
            for (int r = 0; r < ruleCount; r++)
            {
                string rule = rulePool[rng.Next(rulePool.Length)];
                ruleLines.Add(rule);
                if (KeyRemapTable.TryParse(rule, out KeyRemap parsed, out _))
                    remaps.Add(parsed);
            }

            var states = new ModifierKeyStates(
                rng.Next(2) == 1, rng.Next(2) == 1, rng.Next(2) == 1, rng.Next(2) == 1,
                rng.Next(2) == 1, rng.Next(2) == 1,
                rng.Next(2) == 1, rng.Next(2) == 1,
                rng.Next(2) == 1, rng.Next(2) == 1,
                rng.Next(2) == 1, rng.Next(2) == 1);

            int expected = ModifierKeys.Chord(remaps, in states);
            uint bits = PhysicalBits(states);
            uint actual = GuiCorePureWave2.ModifierChord(string.Join("\n", ruleLines), bits);
            LayoutChecks.Require(expected == actual, $"ModifierChord mismatch for rules '{string.Join(";", ruleLines)}': {expected} vs {actual}");
        }

        string tempRoot = Path.Combine(Path.GetTempPath(), "gui-wave2-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(Path.Combine(tempRoot, "sub"));
        string filePath = Path.Combine(tempRoot, "sub", "file.txt");
        File.WriteAllText(filePath, "x");
        string spacePath = Path.Combine(tempRoot, "a b.txt");
        File.WriteAllText(spacePath, "x");
        try
        {
            string[] linkTexts = { "sub/file.txt", "./sub/../sub/file.txt", "missing-file.txt", filePath, "a b.txt", "sub/nonexistent", "." };
            string[] cwds = { tempRoot, "", tempRoot + "/", Path.Combine(tempRoot, "sub") };
            foreach (string text in linkTexts)
            foreach (string cwd in cwds)
            {
                string expected = LinkPath.ResolveForOpening(text, cwd);
                string actual = GuiCorePureWave2.LinkPathResolve(text, cwd);
                LayoutChecks.Require(string.Equals(expected, actual, StringComparison.Ordinal),
                    $"LinkPath mismatch text='{text}' cwd='{cwd}': expected '{expected}', got '{actual}'");
            }
        }
        finally
        {
            try { Directory.Delete(tempRoot, true); } catch { }
        }

        string[] palettePool = { "New Tab", "new tab", ":Split Right", "split up", "Rename", "重命名", ":theme", "Theme", "A", "a", "Z", ":a", "🦀Tab", "" };
        for (int i = 0; i < 3000; i++)
        {
            string a = palettePool[rng.Next(palettePool.Length)] + palettePool[rng.Next(palettePool.Length)];
            string b = palettePool[rng.Next(palettePool.Length)] + palettePool[rng.Next(palettePool.Length)];
            string[] queryPool = { "", "重", "重命名", "🦀", "🦀T", "t", "A", ":", "s" };
            string q = queryPool[rng.Next(queryPool.Length)];
            bool expectedMatch = PaletteSearch.Matches(a, b, q);
            bool actualMatch = GuiCorePureWave2.PaletteMatches(a, b, q);
            LayoutChecks.Require(expectedMatch == actualMatch, $"PaletteSearch.Matches({a},{b},{q}) mismatch");

            int cmpExpected = Math.Sign(PaletteSearch.CompareLabels(a, b));
            int cmpActual = GuiCorePureWave2.PaletteCompareLabels(a, b);
            LayoutChecks.Require(cmpExpected == cmpActual, $"CompareLabels({a},{b}) expected {cmpExpected} got {cmpActual}");

            (int Start, int Length)[] expectedRanges = PaletteSearch.MatchRanges(a, q).Select(r => (r.Start, r.Length)).ToArray();
            (int Start, int Length)[] actualRanges = GuiCorePureWave2.PaletteMatchRanges(a, q);
            LayoutChecks.Require(expectedRanges.SequenceEqual(actualRanges),
                $"MatchRanges({a},{q}) expected [{string.Join(";", expectedRanges)}] got [{string.Join(";", actualRanges)}]");
        }

        string[] argPool =
        {
            "-e", "--command", "echo hi", "--command=ls -la", "--working-directory=/tmp",
            "--no-session-save", "--config-file=/tmp/a.conf", "--config-default-files=True",
            "--config-default-files=False", "--config-default-files= true ", "--config-default-files=1",
            "--font-size=14", "--font-family=Menlo", "--not-a-real-key=12", "--=oops", "font-size=16",
            "--unknown-flag", "stray",
        };
        for (int i = 0; i < 3000; i++)
        {
            int count = rng.Next(0, 10);
            var args = new string[count];
            for (int j = 0; j < count; j++) args[j] = argPool[rng.Next(argPool.Length)];

            LaunchArguments expected = LaunchArguments.Parse(args);
            string json = GuiCorePureWave2.LaunchArgumentsParseJson(args);
            using JsonDocument doc = JsonDocument.Parse(json);
            JsonElement root = doc.RootElement;

            LayoutChecks.Require(root.GetProperty("command").ValueKind == (expected.Command == null ? JsonValueKind.Null : JsonValueKind.String),
                "Launch command nullness mismatch");
            if (expected.Command != null)
                LayoutChecks.Require(root.GetProperty("command").GetString() == expected.Command, "Launch command mismatch");
            LayoutChecks.Require(root.GetProperty("directory").ValueKind == (expected.Directory == null ? JsonValueKind.Null : JsonValueKind.String),
                "Launch directory nullness mismatch");
            if (expected.Directory != null)
                LayoutChecks.Require(root.GetProperty("directory").GetString() == expected.Directory, "Launch directory mismatch");

            string[] overrides = root.GetProperty("overrides").EnumerateArray().Select(e => e.GetString() ?? "").ToArray();
            string[] configFiles = root.GetProperty("config_files").EnumerateArray().Select(e => e.GetString() ?? "").ToArray();
            LayoutChecks.Require(overrides.SequenceEqual(expected.Overrides), "Launch overrides sequence mismatch");
            LayoutChecks.Require(configFiles.SequenceEqual(expected.ConfigFiles), "Launch config_files sequence mismatch");
            LayoutChecks.Require(root.GetProperty("default_files").GetBoolean() == expected.DefaultFiles, "default_files mismatch");
            LayoutChecks.Require(root.GetProperty("no_session_save").GetBoolean() == expected.NoSessionSave, "no_session_save mismatch");
        }

        string[] formats = { "none", "8-bit", "16-bit", "unknown-format" };
        string[] oscSnippets =
        {
            "\x1b]10;rgb:abcd/1234/ffff\x07", "\x1b]11;rgb:0000/8080/ffff\x1b\\", "\x1b]4;1;rgb:1234/5678/9abc\x07",
            "\x1b]12;rgb:1122/3344/5566\x1b\\", "\x1b]10;#ff0000\x07", "plain text", "\x1b[31mred\x1b[0m", "\x1b]10;",
        };
        for (int i = 0; i < 5000; i++)
        {
            var sb = new StringBuilder();
            int parts = rng.Next(0, 6);
            for (int j = 0; j < parts; j++)
                sb.Append(oscSnippets[rng.Next(oscSnippets.Length)]).Append(rng.Next(2) == 1 ? " " : "");
            byte[] data = Encoding.UTF8.GetBytes(sb.ToString());

            foreach (string format in formats)
            {
                byte[]? expected = ColorReport.Apply(data, format);
                byte[]? actual = GuiCorePureWave2.ColorReportApply(data, format);
                bool equal = (expected == null && actual == null) ||
                             (expected != null && actual != null && expected.AsSpan().SequenceEqual(actual));
                LayoutChecks.Require(equal, $"ColorReport.Apply mismatch for format {format}, input len {data.Length}");
            }
        }

        LayoutChecks.Require(GuiCorePureWave2.RestoreWithoutDividers("a\n" + Marker + "\nb") == "a\nb\n", "RestoreWithoutDividers remove line failed");
        LayoutChecks.Require(GuiCorePureWave2.RestoreWithoutDividers("plain\n") == "plain\n", "RestoreWithoutDividers non-marker input must stay unchanged");
        LayoutChecks.Require(GuiCorePureWave2.RestoreWithoutDividers(Marker) == "", "RestoreWithoutDividers only-marker should become empty");
    }

    public static void RunSessionExtensions()
    {
        using (var session = new GuiCoreSession(cols: 80, rows: 24))
        {
            session.SetEnquiryResponse("ENQ_OK_9");
            session.FeedVt("\x05");
            byte[] enqReply = session.DrainCallbackOutput();
            LayoutChecks.Require(Encoding.UTF8.GetString(enqReply).Contains("ENQ_OK_9", StringComparison.Ordinal),
                "ENQ reply did not reach host write_output: " + Encoding.UTF8.GetString(enqReply));

            session.ApplyTheme(new GuiCoreTheme { Fg = 0xF5F5F7, Bg = 0x07090E });
            session.DrainCallbackOutput();
            session.SetOscColorReportFormat("none");
            session.FeedVt("\x1b]10;?\x1b\\");
            LayoutChecks.Require(session.DrainCallbackOutput().Length == 0, "OSC color report format none should suppress reply");

            session.SetOscColorReportFormat("8-bit");
            session.FeedVt("\x1b]10;?\x1b\\");
            byte[] eight = session.DrainCallbackOutput();
            LayoutChecks.Require(Encoding.UTF8.GetString(eight).Contains("rgb:", StringComparison.Ordinal), "8-bit OSC 10 reply expected");

            session.FeedVt("\x1b]52;c;aGVsbG8tY2xpcA==\x1b\\");
            GuiCoreEventRecord[] clipEvents = session.DrainEvents();
            LayoutChecks.Require(clipEvents.Any(e => e.Kind == 7 && e.Body == "hello-clip"), "OSC 52 write event missing hello-clip");

            session.FeedVt("\x1b]777;notify;T1;B2\x1b\\");
            GuiCoreEventRecord[] notifyEvents = session.DrainEvents();
            LayoutChecks.Require(notifyEvents.Any(e => e.Kind == 10 && e.Title == "T1" && e.Body == "B2"), "Desktop notification event missing");

            session.FeedVt("\x1b]7501;state=blocked:kind=question:app=demo:msg=TmVlZCBhdXRo\x1b\\");
            GuiProgramStatus status = session.GetProgramStatus();
            LayoutChecks.Require(status.State == 3 && status.Kind == 2 && status.Active != 0, $"OSC 7501 status mismatch: {status.State}/{status.Kind}");
            LayoutChecks.Require(session.GetProgramStatusField(1) == "Need auth", "OSC 7501 message decode mismatch");

            session.FeedVt("\x1b[8;33;111t");
            GuiCoreEventRecord[] resizeEvents = session.DrainEvents();
            LayoutChecks.Require(resizeEvents.Any(e => e.Kind == 12 && e.A == 111 && e.B == 33), "CSI 8t resize event missing");

            LayoutChecks.Require(session.TickKittyAnimation(1000) == null, "Static terminal without animation should return null tick");
        }

        // C ABI regression: two-phase drain_output_bytes must not consume bytes on the size query
        // when the session has no host write_output callback (uses internal local_output sink).
        unsafe
        {
            ulong raw = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_create(0, null, 0, 80, 24, null, &raw));
            try
            {
                byte[] enq = Encoding.UTF8.GetBytes("\x05");
                fixed (byte* ep = enq)
                    GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_enquiry_response(raw, null, 0));
                byte[] setReply = Encoding.UTF8.GetBytes("DRAIN_ME");
                fixed (byte* rp = setReply)
                    GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_enquiry_response(raw, rp, (nuint)setReply.Length));
                fixed (byte* ep2 = enq)
                    GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_feed_vt(raw, ep2, (nuint)enq.Length));
                nuint needed = 0;
                LayoutChecks.Require(GuiCoreNative.gui_session_drain_output_bytes(raw, null, 0, &needed) == GuiCoreStatus.Ok,
                    "size query on drain_output_bytes should succeed");
                LayoutChecks.Require(needed == (nuint)setReply.Length, $"Expected staged drain length {setReply.Length}, got {needed}");
                byte[] drained = new byte[(int)needed];
                nuint written = 0;
                fixed (byte* dp = drained)
                    GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_drain_output_bytes(raw, dp, (nuint)drained.Length, &written));
                LayoutChecks.Require(Encoding.UTF8.GetString(drained) == "DRAIN_ME", "Second drain_output_bytes call lost staged bytes");
            }
            finally
            {
                GuiCoreNative.gui_session_release(raw);
            }
        }

        if (!OperatingSystem.IsWindows())
        {
            using var session = new GuiCoreSession(cols: 80, rows: 24);
            session.StartPty("/bin/zsh -f", term: "xterm-256color", cols: 80, rows: 24);
            Thread.Sleep(150);
            session.SetOwnerAttached(false);
            Thread.Sleep(150);
            session.SetOwnerAttached(true);
            Thread.Sleep(250);
            LayoutChecks.Require(session.IsRunning, "Reattached PTY session should remain running during 10s ownerless grace");
            session.Stop();
        }
    }

    private static uint PhysicalBits(in ModifierKeyStates s)
    {
        uint bits = 0;
        if (s.Shift) bits |= 1u << 0;
        if (s.Control) bits |= 1u << 1;
        if (s.Alt) bits |= 1u << 2;
        if (s.Super) bits |= 1u << 3;
        if (s.LeftShift) bits |= 1u << 4;
        if (s.RightShift) bits |= 1u << 5;
        if (s.LeftControl) bits |= 1u << 6;
        if (s.RightControl) bits |= 1u << 7;
        if (s.LeftAlt) bits |= 1u << 8;
        if (s.RightAlt) bits |= 1u << 9;
        if (s.LeftSuper) bits |= 1u << 10;
        if (s.RightSuper) bits |= 1u << 11;
        return bits;
    }
}
