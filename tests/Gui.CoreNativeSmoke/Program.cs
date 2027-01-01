using System;
using System.Diagnostics;
using System.Globalization;
using System.Text;
using System.Threading;
using Gui.Term.Native;

#if WINDOWS
using Gui.Term;
#endif

namespace Gui.CoreNativeSmoke;

internal static class Program
{
    public static int Main(string[] args)
    {
        bool pureOnly = false;
        foreach (string arg in args)
        {
            if (string.Equals(arg, "--pure-only", StringComparison.OrdinalIgnoreCase)) pureOnly = true;
        }

        var watch = Stopwatch.StartNew();
        try
        {
            RunStep("Struct ABI sizes and offsets", LayoutChecks.VerifyAll);
            RunStep("Pure helpers assertions and differential corpus", () =>
            {
                PureSmokeAssertions();
                PureDifferentialTests.RunAll();
                Wave2Tests.RunPure();
                TextThemeWave3Tests.Run();
                KeysWave3Tests.Run();
            });
            RunStep("Config parse/set/add/get/encode/overrides/retain/invalid-handle", ConfigChecks);
            RunStep("Extended selection adjust and scrollback history format", ExtendedActionSessionChecks.Run);

            if (!pureOnly)
            {
                RunStep("Headless session FeedVt/frame/selection/link/snapshot", HeadlessSessionChecks);
                RunStep("Callback clear and callback-internal dispose lifecycle", CallbackLifecycleChecks);
                RunStep("C# host session repeat dispose/frame lifetime/external PTY", HostSessionChecks.Run);
                RunStep("Wave-2 M1 session extensions (enquiry/color report/OSC52/7501/owner)", Wave2Tests.RunSessionExtensions);
#if WINDOWS
                RunStep("Windows ConPTY via AttachPtyProcess", WindowsPtyChecks);
#else
                RunStep("Non-Windows native PTY shell/resize/exit", NonWindowsPtyChecks);
#endif
            }

            Console.WriteLine($"ALL PASS in {watch.ElapsedMilliseconds} ms");
            return 0;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("SMOKE FAILED: " + ex);
            return 1;
        }
    }

    private static void RunStep(string name, Action step)
    {
        var sw = Stopwatch.StartNew();
        step();
        Console.WriteLine($"[PASS] {name} ({sw.ElapsedMilliseconds} ms)");
    }

    private static void PureSmokeAssertions()
    {
        LayoutChecks.Require(GuiCoreNative.gui_core_abi_version() == GuiCoreConstants.AbiVersion,
            "Native ABI version mismatch.");

        uint raised = GuiCorePure.RaiseContrast(0x777777, 0xFFFFFF, 4.5f);
        double ratio = GuiCorePure.ContrastRatio(raised, 0xFFFFFF);
        LayoutChecks.Require(ratio >= 4.45, $"Raised contrast should reach ~4.5, got {ratio}.");

        // Kitty fit never magnifies when the cell box is larger than the image.
        GuiFitRect fit = GuiCorePure.KittyImageFit(5, 6, 400, 400, 100, 50, 2f);
        LayoutChecks.Require(fit.X == 5 && fit.Y == 6 && fit.Width <= 50.01f && fit.Height <= 25.01f,
            $"Kitty fit magnified or moved unexpectedly: ({fit.X},{fit.Y},{fit.Width},{fit.Height})");

        // Unsafe paste, HTML escape, trailing space trim, POSIX quote.
        LayoutChecks.Require(GuiCorePure.IsUnsafePaste("ls\nrm -rf /"), "Newline paste must be flagged unsafe.");
        LayoutChecks.Require(!GuiCorePure.IsUnsafePaste("ls -la\t"), "Single-line paste with tab should be safe.");

        string html = GuiCorePure.HtmlFromPlain("<b>&</b>");
        LayoutChecks.Require(html.Contains("&lt;b&gt;&amp;&lt;/b&gt;"), $"HTML escape missing entities: {html}");

        string trimmed = GuiCorePure.TrimTrailingSpaces("  a  \n  b\t \n");
        LayoutChecks.Require(string.Equals(trimmed, "  a\n  b\n", StringComparison.Ordinal),
            $"TrimTrailingSpaces unexpected result: {trimmed}");

        string quoted = GuiCorePure.QuotePosixPath("/tmp/quote test");
        LayoutChecks.Require(quoted.Contains("/tmp/quote test") || quoted.Contains('\''),
            $"POSIX quote result looks wrong: {quoted}");

        // Design palettes come from the Rust core: the light base16 and the generated
        // index 16, and the dark Ghostty default palette.
        var darkPalette = new Gui.Term.Rgb[256];
        GuiCorePalette.DesignPalette(false, darkPalette);
        LayoutChecks.Require(darkPalette[0] == new Gui.Term.Rgb(29, 31, 33) &&
            darkPalette[1] == new Gui.Term.Rgb(204, 102, 102) &&
            darkPalette[15] == new Gui.Term.Rgb(234, 234, 234),
            $"Dark design palette unexpected: {darkPalette[0]} {darkPalette[1]} {darkPalette[15]}");
        var lightPalette = new Gui.Term.Rgb[256];
        GuiCorePalette.DesignPalette(true, lightPalette);
        LayoutChecks.Require(lightPalette[0] == new Gui.Term.Rgb(36, 41, 47) &&
            lightPalette[15] == new Gui.Term.Rgb(36, 41, 47) &&
            lightPalette[16] == new Gui.Term.Rgb(36, 41, 47),
            $"Light design palette unexpected: {lightPalette[0]} {lightPalette[15]} {lightPalette[16]}");

        var defaultPalette = new Gui.Term.Rgb[256];
        GuiCorePalette.DefaultPalette(defaultPalette);
        LayoutChecks.Require(defaultPalette[1] == new Gui.Term.Rgb(204, 102, 102) &&
            defaultPalette[196] == new Gui.Term.Rgb(255, 0, 0),
            $"Default palette unexpected: {defaultPalette[1]} {defaultPalette[196]}");

        var skip = new GuiCorePaletteMask();
        skip.Set(4);
        var generated = new Gui.Term.Rgb[256];
        GuiCorePalette.Generate(lightPalette, skip, new Gui.Term.Rgb(255, 255, 255),
            new Gui.Term.Rgb(36, 41, 47), false, generated);
        LayoutChecks.Require(generated[4] == lightPalette[4],
            $"Palette generate must keep the skipped entry: {generated[4]}");
        LayoutChecks.Require(Math.Abs(GuiCorePalette.PerceivedLuminance(new Gui.Term.Rgb(255, 255, 255)) - 1.0) < 1e-9,
            "Perceived luminance of white must be 1.0.");
    }

    private static void ConfigChecks()
    {
        using var cfg = GuiCoreConfig.Parse(
            "font-size = 13\n" +
            "background = 112233\n" +
            "font-family = Menlo\n" +
            "font-family = JetBrains Mono\n");

        LayoutChecks.Require(string.Equals(cfg.Get("font-size"), "13", StringComparison.Ordinal),
            $"Expected font-size 13, got {cfg.Get("font-size")}");
        LayoutChecks.Require(string.Equals(cfg.GetLast("font-family"), "JetBrains Mono", StringComparison.Ordinal),
            $"GetLast font-family expected JetBrains Mono, got {cfg.GetLast("font-family")}");
        LayoutChecks.Require(string.Equals(cfg.GetAt("font-family", 0), "Menlo", StringComparison.Ordinal),
            "GetAt font-family 0 expected Menlo.");
        LayoutChecks.Require(string.Equals(cfg.Get("font-family", 1), "JetBrains Mono", StringComparison.Ordinal),
            "Get font-family index 1 expected JetBrains Mono.");

        cfg.Set("font-size", "15");
        cfg.Add("font-family", "Fira Code");
        cfg.Remove("background");
        LayoutChecks.Require(Math.Abs(float.Parse(cfg.Get("font-size") ?? "0", CultureInfo.InvariantCulture) - 15f) < 0.001f,
            "font-size Set failed.");
        LayoutChecks.Require(string.Equals(cfg.GetLast("font-family"), "Fira Code", StringComparison.Ordinal),
            "font-family Add failed.");
        LayoutChecks.Require(cfg.Get("background") == null, "background Remove failed.");

        cfg.ApplyOverrides(new[] { "font-size=16", "theme=Builtin Dark" });
        LayoutChecks.Require(Math.Abs(float.Parse(cfg.Get("font-size") ?? "0", CultureInfo.InvariantCulture) - 16f) < 0.001f,
            "ApplyOverrides font-size failed.");
        LayoutChecks.Require(!string.IsNullOrEmpty(cfg.Get("theme")), "ApplyOverrides theme failed.");

        string encoded = cfg.Encode();
        LayoutChecks.Require(!string.IsNullOrWhiteSpace(encoded), "Config Encode returned empty.");
        using var roundTrip = GuiCoreConfig.Parse(encoded);
        LayoutChecks.Require(string.Equals(roundTrip.GetLast("font-family"), "Fira Code", StringComparison.Ordinal),
            "Round-trip lost last font-family.");
        LayoutChecks.Require(string.Equals(roundTrip.GetAt("font-family", 1), "JetBrains Mono", StringComparison.Ordinal),
            "Round-trip lost font-family order.");

        var retained = cfg.CloneReference();
        cfg.Dispose();
        cfg.Dispose(); // idempotent
        float retainedSize = float.Parse(retained.Get("font-size") ?? "0", CultureInfo.InvariantCulture);
        LayoutChecks.Require(Math.Abs(retainedSize - 16f) < 0.001f,
            "Retained config should outlive original wrapper.");
        retained.Dispose();
        retained.Dispose();

        int invalidRelease = GuiCoreNative.gui_config_release(999999);
        LayoutChecks.Require(invalidRelease == GuiCoreStatus.InvalidHandle,
            $"Expected INVALID_HANDLE ({GuiCoreStatus.InvalidHandle}) from releasing bogus handle, got {invalidRelease}.");
    }

    private static void CallbackLifecycleChecks()
    {
        using (var session = new GuiCoreSession(cols: 80, rows: 24))
        {
            int wakes = 0;
            session.Wake += _ => Interlocked.Increment(ref wakes);
            session.FeedVt("wake\r\n");
            LayoutChecks.Require(wakes > 0, "Wake callback did not fire.");
            session.ClearCallbacks();
            int afterClear = wakes;
            session.FeedVt("after-clear\r\n");
            LayoutChecks.Require(wakes == afterClear, "Wake callback fired after ClearCallbacks.");
        }

        var disposedInCallback = new ManualResetEventSlim(false);
        var session2 = new GuiCoreSession(cols: 80, rows: 24);
        session2.Wake += _ =>
        {
            session2.Dispose();
            disposedInCallback.Set();
        };
        session2.FeedVt("dispose-in-callback\r\n");
        LayoutChecks.Require(disposedInCallback.Wait(2000), "Dispose inside callback deadlocked.");
        bool threw = false;
        try
        {
            session2.FeedVt("after-dispose");
        }
        catch (ObjectDisposedException)
        {
            threw = true;
        }
        LayoutChecks.Require(threw, "FeedVt after callback-internal Dispose must reject new calls.");
        Thread.Sleep(100);

        var clearedInCallback = new ManualResetEventSlim(false);
        int callbackWakes = 0;
        var session3 = new GuiCoreSession(cols: 80, rows: 24);
        session3.Wake += _ =>
        {
            Interlocked.Increment(ref callbackWakes);
            session3.ClearCallbacks();
            clearedInCallback.Set();
        };
        session3.FeedVt("clear-in-callback\r\n");
        LayoutChecks.Require(clearedInCallback.Wait(2000), "ClearCallbacks inside callback deadlocked or threw.");
        int beforeClear = Volatile.Read(ref callbackWakes);
        session3.FeedVt("after-clear-in-callback\r\n");
        LayoutChecks.Require(Volatile.Read(ref callbackWakes) == beforeClear,
            "Wake callback fired after callback-internal ClearCallbacks.");
        session3.Dispose();
    }

    private static void HeadlessSessionChecks()
    {
        var theme = new GuiCoreTheme { Fg = 0xD8DEE9, Bg = 0x2E3440, Cursor = 0xD8DEE9 };
        theme.Palette[1] = 0xBF616A;

        using (var session = new GuiCoreSession(cols: 80, rows: 24))
        {
            session.ApplyTheme(theme);
            session.SetMinimumContrast(1.0f);
            session.SetScrollbackLimits(10 * 1024 * 1024, 10000);
            session.SetKittyImageLimit(64 * 1024 * 1024);
            session.SetTitleReport(true);

            session.FeedVt("hello 日本語🦀\r\n");
            session.FeedVt("\x1b[1;38;2;200;30;40mBOLDRED\x1b[0m\r\n");
            session.FeedVt("\x1b]8;;https://example.com/rust\x1b\\LINK\x1b]8;;\x1b\\\r\n");
            session.FeedVt("\x1b]0;Smoke Title\x07");

            LayoutChecks.Require(WaitUntil(TimeSpan.FromSeconds(8), () =>
                FrameTextSafe(session).Contains("LINK", StringComparison.Ordinal)), "Timed out waiting for headless VT text.");

            using (GuiCoreFrame frame = session.AcquireFrame())
            {
                string text = frame.GetText();
                LayoutChecks.Require(text.Contains("hello 日本語🦀", StringComparison.Ordinal),
                    $"Frame text missing UTF-8 marker. Frame:\n{text}");
                LayoutChecks.Require(frame.GetRowText(0).Contains("hello 日本語🦀", StringComparison.Ordinal),
                    "GetRowText(0) missing marker.");

                bool foundBoldRed = false;
                for (int y = 0; y < frame.RowCount; y++)
                {
                    string rowText = frame.GetRowText(y);
                    int col = rowText.IndexOf("BOLDRED", StringComparison.Ordinal);
                    if (col < 0) continue;

                    GuiFrameCell cell = frame.GetCell(col, y);
                    LayoutChecks.Require((cell.StyleFlags & GuiCoreConstants.CellBold) != 0,
                        $"BOLDRED cell missing bold flag: style_flags=0x{cell.StyleFlags:X}");
                    foundBoldRed = true;
                }

                LayoutChecks.Require(foundBoldRed, "Could not locate BOLDRED row.");

                for (int y = 0; y < frame.RowCount; y++)
                {
                    int linkCol = frame.GetRowText(y).IndexOf("LINK", StringComparison.Ordinal);
                    if (linkCol < 0) continue;
                    string? uri = session.HyperlinkAt((ushort)linkCol, (ushort)y);
                    LayoutChecks.Require(string.Equals(uri, "https://example.com/rust", StringComparison.Ordinal),
                        $"HyperlinkAt expected URL, got {uri}");
                }
            }

            // Events view + release path.
            GuiCoreEventRecord[] events = session.DrainEvents();
            foreach (GuiCoreEventRecord e in events)
            {
                if (e.Kind == 2)
                    LayoutChecks.Require(e.Title == "Smoke Title" || e.Body == "Smoke Title" || e.Title.Length == 0,
                        $"Unexpected title event text: {e.Title}");
            }

            // Selection lifecycle.
            session.SetSelection(0, 0, 4, 0);
            LayoutChecks.Require(session.HasSelection(), "HasSelection should be true after SetSelection.");
            string selected = session.CopySelectionText();
            LayoutChecks.Require(selected.Contains("hello", StringComparison.Ordinal),
                $"CopySelection expected 'hello', got '{selected}'.");
            session.ClearSelection();
            LayoutChecks.Require(!session.HasSelection(), "HasSelection should be false after ClearSelection.");

            byte[] formatted = session.Format(GuiCoreConstants.FormatPlain, selectionOnly: false);
            LayoutChecks.Require(Encoding.UTF8.GetString(formatted).Contains("hello", StringComparison.Ordinal),
                "Format plain missing 'hello'.");

            session.SearchSetNeedle("hello");
            session.SearchAdvance(true);
            session.SearchStats(out ulong total, out ulong? selectedIndex);
            LayoutChecks.Require(total >= 1, $"Expected at least one search match for 'hello', got {total}.");
            _ = selectedIndex;
            session.SearchSetNeedle(null);

            // Mode / scroll / cursor API smoke.
            _ = session.IsModeEnabled(7, ansi: true);
            _ = session.Scrollbar();
            session.Scroll(1);
            session.ScrollToBottom();

            byte[] snapshot = session.EncodeSnapshot();
            LayoutChecks.Require(snapshot.Length > 0, "Snapshot encode returned empty.");
            byte[] vt = GuiCoreSession.SnapshotToVt(snapshot);
            LayoutChecks.Require(vt.Length > 0 && Encoding.UTF8.GetString(vt).Contains("hello", StringComparison.Ordinal),
                "SnapshotToVt should produce VT text containing 'hello'.");

            using var restored = new GuiCoreSession(snapshot: snapshot);
            LayoutChecks.Require(WaitUntil(TimeSpan.FromSeconds(8), () =>
                FrameTextSafe(restored).Contains("hello", StringComparison.Ordinal)),
                "Restored snapshot session frame should contain 'hello'.");
        }

        // Frame outlives its session.
        var shortLived = new GuiCoreSession(cols: 80, rows: 24);
        shortLived.FeedVt("detached marker\r\n");
        GuiCoreFrame detached = shortLived.AcquireFrame();
        shortLived.Dispose();
        LayoutChecks.Require(detached.GetText().Contains("detached marker", StringComparison.Ordinal),
            "Acquired frame must remain readable after session release.");
        detached.Dispose();
    }

    private static string FrameTextSafe(GuiCoreSession session)
    {
        try
        {
            using GuiCoreFrame frame = session.AcquireFrame();
            return frame.GetText();
        }
        catch
        {
            return string.Empty;
        }
    }

    private static bool WaitUntil(TimeSpan timeout, Func<bool> predicate)
    {
        long deadline = Environment.TickCount64 + (long)timeout.TotalMilliseconds;
        while (true)
        {
            try
            {
                if (predicate()) return true;
            }
            catch
            {
                // Transient state while worker/parser catches up: keep polling until deadline.
            }

            if (Environment.TickCount64 >= deadline) return false;
            Thread.Sleep(20);
        }
    }

    private static void NonWindowsPtyChecks()
    {
        using var session = new GuiCoreSession(cols: 80, rows: 24);
        session.StartPty("/bin/zsh -f", term: "xterm-256color", cols: 80, rows: 24);

        Thread.Sleep(300);
        session.WriteInput(Encoding.UTF8.GetBytes("printf 'C_SHELL=%s\\n' \"$((12345+67890))\"\n"));
        bool sawShell = WaitUntil(TimeSpan.FromSeconds(10), () =>
            FrameTextSafe(session).Contains("C_SHELL=80235", StringComparison.Ordinal));
        LayoutChecks.Require(sawShell, "PTY did not echo C_SHELL=80235. Screen:\n" + FrameTextSafe(session));

        session.Resize(100, 30);
        Thread.Sleep(100);
        session.WriteInput(Encoding.UTF8.GetBytes("stty size\n"));
        bool sawSize = WaitUntil(TimeSpan.FromSeconds(10), () =>
            FrameTextSafe(session).Contains("30 100", StringComparison.Ordinal));
        LayoutChecks.Require(sawSize, "PTY stty size did not report 30 100. Screen:\n" + FrameTextSafe(session));

        session.WriteInput(Encoding.UTF8.GetBytes("exit 7\n"));
        bool exited = WaitUntil(TimeSpan.FromSeconds(10), () => session.ExitCode == 7 || !session.IsRunning);
        LayoutChecks.Require(exited, "Shell did not exit after 'exit 7'.");
        session.Stop();
    }

#if WINDOWS
    private static void WindowsPtyChecks()
    {
        var platform = new WindowsTerminalPlatform();
        string shell = platform.Shells.DefaultShellPath();
        using IPtyProcess pty = platform.PtyFactory.Start(shell, 80, 24, null, null, "xterm-256color", false);
        using var session = new GuiCoreSession(cols: 80, rows: 24);
        session.AttachPtyProcess(pty);

        Thread.Sleep(400);
        session.WriteInput(Encoding.UTF8.GetBytes("echo WIN_MARKER_4242\r\n"));
        bool sawMarker = WaitUntil(TimeSpan.FromSeconds(15), () =>
            CountOccurrences(FrameTextSafe(session), "WIN_MARKER_4242") >= 2 ||
            FrameTextSafe(session).Contains("\nWIN_MARKER_4242", StringComparison.Ordinal));
        LayoutChecks.Require(sawMarker, "Windows PTY did not produce WIN_MARKER_4242 output. Screen:\n" + FrameTextSafe(session));

        session.WriteInput(Encoding.UTF8.GetBytes("exit\r\n"));
        bool exited = WaitUntil(TimeSpan.FromSeconds(15), () => !session.IsRunning);
        LayoutChecks.Require(exited, "Windows PTY shell did not exit.");
        session.Stop();
    }

    private static int CountOccurrences(string haystack, string needle)
    {
        int count = 0;
        int index = 0;
        while ((index = haystack.IndexOf(needle, index, StringComparison.Ordinal)) >= 0)
        {
            count++;
            index += needle.Length;
        }

        return count;
    }
#endif
}
