using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Gui.Term;
using Gui.Term.Native;

namespace Gui.CoreBench;

internal static unsafe class Program
{
    private const int ChunkBytes = 64 * 1024;

    private static int Main(string[] args)
    {
        GuiCoreNative.EnsureInitialized();
        Console.WriteLine($"ENV|arch={RuntimeInformation.ProcessArchitecture}|runtime={RuntimeInformation.FrameworkDescription}|cpus={Environment.ProcessorCount}");

        if (args.Length >= 2 && args[0] == "--memory-child")
        {
            RunMemoryChild(args[1]);
            return 0;
        }

        try
        {
            RunParseInterleaved("ascii", BuildPlain(8 * 1024 * 1024));
            RunParseInterleaved("sgr", BuildSgr(8 * 1024 * 1024));
            RunParseInterleaved("unicode", BuildUnicode(4 * 1024 * 1024));
            RunFrameInterleaved();
            RunKeysInterleaved();
            RunSearchBenchmark();
            RunSnapshotBenchmark();
            RunMemoryChildren();

            Console.WriteLine("BENCH_ALL_OK");
            return 0;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("BENCH FAILED: " + ex);
            return 1;
        }
    }

    private static void Emit(string name, string unit, double value, string direction, double spreadPct)
    {
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT|{name}|{unit}|{value:F4}|{direction}|{spreadPct:F2}"));
    }

    // ---------------- parse ----------------

    private static void RunParseInterleaved(string corpusName, byte[] corpus)
    {
        byte[][] chunks = ChunkCorpus(corpus);
        var raw = new List<double>();
        var wrapper = new List<double>();
        var rustWrapper = new List<double>();

        RunRawVt(chunks, out _);
        RunWrapperSession(chunks, out _);
        RunRustSession(chunks, out _);

        for (int round = 0; round < 8; round++)
        {
            if (round % 3 == 0)
            {
                raw.Add(RunRawVt(chunks, out _));
                wrapper.Add(RunWrapperSession(chunks, out _));
                rustWrapper.Add(RunRustSession(chunks, out _));
            }
            else if (round % 3 == 1)
            {
                wrapper.Add(RunWrapperSession(chunks, out _));
                rustWrapper.Add(RunRustSession(chunks, out _));
                raw.Add(RunRawVt(chunks, out _));
            }
            else
            {
                rustWrapper.Add(RunRustSession(chunks, out _));
                raw.Add(RunRawVt(chunks, out _));
                wrapper.Add(RunWrapperSession(chunks, out _));
            }
        }

        Emit($"parse/{corpusName}/csharp-raw-vt", "MB/s", Median(raw), "higher", Spread(raw));
        Emit($"parse/{corpusName}/csharp-wrapper-session", "MB/s", Median(wrapper), "higher", Spread(wrapper));
        Emit($"parse/{corpusName}/csharp-to-rust-session", "MB/s", Median(rustWrapper), "higher", Spread(rustWrapper));
        VerifyScrollbackParity(corpusName, chunks);
    }

    private static void VerifyScrollbackParity(string name, byte[][] chunks)
    {
        var platform = new BenchPlatform();
        using var wrapper = new GuiCoreTerminalSession(platform) { Post = a => a() };
        wrapper.Start(string.Empty, "/tmp", 200, 50, new CellMetrics(8, 16), null, "xterm-256color", "", "none", ShellIntegrationFeatures.Default);
        wrapper.SetScrollbackLimit(256UL * 1024 * 1024);
        foreach (byte[] c in chunks) platform.Pty.Last!.Emit(c);
        wrapper.Scrollbar(out ulong lTotal, out ulong lOffset, out ulong lLen);

        using var rust = new GuiCoreSession(cols: 200, rows: 50);
        rust.Resize(200, 50, 8, 16);
        rust.SetScrollbackLimits((nuint)(256UL * 1024 * 1024), 0);
        foreach (byte[] c in chunks) rust.FeedPtyOutput(c);
        GuiScrollbar rBar = rust.Scrollbar();

        Console.WriteLine($"PARITY|{name}|wrapper-scrollbar={lTotal}/{lOffset}/{lLen}|rust-scrollbar={rBar.Total}/{rBar.Offset}/{rBar.Len}");
        if (lTotal != rBar.Total || lOffset != rBar.Offset)
            throw new InvalidOperationException($"Scrollbar parity failed for {name}: {lTotal}/{lOffset} vs {rBar.Total}/{rBar.Offset}");
    }

    private static double RunRawVt(byte[][] chunks, out long dummyOut)
    {
        IntPtr term = IntPtr.Zero;
        GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out term, 200, 50);
        nuint limit = (nuint)(256UL * 1024 * 1024);
        GhosttyNative.ghostty_terminal_set(term, GhosttyNative.OPT_SCROLLBACK_MAX_BYTES, &limit);
        try
        {
            long start = Stopwatch.GetTimestamp();
            long bytes = 0;
            for (int i = 0; i < chunks.Length; i++)
            {
                byte[] chunk = chunks[i];
                fixed (byte* p = chunk)
                    GhosttyNative.ghostty_terminal_vt_write(term, p, (nuint)chunk.Length);
                bytes += chunk.Length;
            }
            double seconds = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency;
            dummyOut = bytes;
            return bytes / (1024.0 * 1024.0) / seconds;
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(term);
        }
    }

    private static double RunWrapperSession(byte[][] chunks, out long callbackCount)
    {
        var platform = new BenchPlatform();
        using var session = new GuiCoreTerminalSession(platform) { Post = action => action() };
        int updates = 0;
        session.OnUpdate += () => updates++;
        session.Start(string.Empty, "/tmp", 200, 50, new CellMetrics(8, 16), null, "xterm-256color", "", "none", ShellIntegrationFeatures.Default);
        session.SetScrollbackLimit(256UL * 1024 * 1024);
        BenchPty pty = platform.Pty.Last!;

        long start = Stopwatch.GetTimestamp();
        long bytes = 0;
        for (int i = 0; i < chunks.Length; i++)
        {
            pty.Emit(chunks[i]);
            bytes += chunks[i].Length;
        }
        double seconds = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency;
        callbackCount = updates;
        return bytes / (1024.0 * 1024.0) / seconds;
    }

    private static double RunRustSession(byte[][] chunks, out long callbackCount)
    {
        using var session = new GuiCoreSession(cols: 200, rows: 50);
        int wakes = 0;
        session.Wake += _ => wakes++;
        session.Resize(200, 50, 8, 16);
        session.SetScrollbackLimits((nuint)(256UL * 1024 * 1024), 0);

        long start = Stopwatch.GetTimestamp();
        long bytes = 0;
        for (int i = 0; i < chunks.Length; i++)
        {
            session.FeedPtyOutput(chunks[i]);
            bytes += chunks[i].Length;
        }
        double seconds = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency;
        callbackCount = wakes;
        return bytes / (1024.0 * 1024.0) / seconds;
    }

    // ---------------- frame ----------------

    private static void RunFrameInterleaved()
    {
        byte[] line = Encoding.ASCII.GetBytes(
            "\u001b[38;2;120;200;255m  build  \u001b[0m 12:00:00  INFO  worker[3]  " +
            "wrote 128 bytes to C:\\dev\\project\\out\\artifact.bin                 \r\n");
        const int frames = 3000;

        RawFrameRound(line, frames, out _);
        RustFrameRound(line, frames, false, out _);
        RustFrameRound(line, frames, true, out _);

        var raw = new List<double>();
        var producer = new List<double>();
        var consumer = new List<double>();
        var rawAlloc = new List<double>();
        var producerAlloc = new List<double>();
        var consumerAlloc = new List<double>();

        for (int round = 0; round < 9; round++)
        {
            raw.Add(RawFrameRound(line, frames, out double ra));
            rawAlloc.Add(ra);
            producer.Add(RustFrameRound(line, frames, false, out double pa));
            producerAlloc.Add(pa);
            consumer.Add(RustFrameRound(line, frames, true, out double ca));
            consumerAlloc.Add(ca);
        }

        Emit("frame/raw-vt+render-state-walk", "us/frame", Median(raw), "lower", Spread(raw));
        Emit("frame/rust-producer-only", "us/frame", Median(producer), "lower", Spread(producer));
        Emit("frame/rust-producer+csharp-read", "us/frame", Median(consumer), "lower", Spread(consumer));
        Emit("frame/raw-managed-alloc", "bytes/frame", Median(rawAlloc), "lower", 0);
        Emit("frame/rust-producer-managed-alloc", "bytes/frame", Median(producerAlloc), "lower", 0);
        Emit("frame/rust-consumer-managed-alloc", "bytes/frame", Median(consumerAlloc), "lower", 0);
    }

    private static double RawFrameRound(byte[] line, int frames, out double allocPerFrame)
    {
        IntPtr terminal = IntPtr.Zero;
        GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out terminal, 120, 40);
        nuint limit = (nuint)(64UL * 1024 * 1024);
        GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_SCROLLBACK_MAX_BYTES, &limit);
        IntPtr state = IntPtr.Zero;
        IntPtr rowIter = IntPtr.Zero;
        IntPtr cellIter = IntPtr.Zero;
        try
        {
            fixed (byte* linePtr = line)
            {
                for (int i = 0; i < 40; i++)
                    GhosttyNative.ghostty_terminal_vt_write(terminal, linePtr, (nuint)line.Length);
                GhosttyNative.ghostty_render_state_new(IntPtr.Zero, out state);
                GhosttyNative.ghostty_render_state_row_iterator_new(IntPtr.Zero, out rowIter);
                GhosttyNative.ghostty_render_state_row_cells_new(IntPtr.Zero, out cellIter);

                long sink = 0;
                long allocBefore = GC.GetAllocatedBytesForCurrentThread();
                long start = Stopwatch.GetTimestamp();
                for (int f = 0; f < frames; f++)
                {
                    GhosttyNative.ghostty_terminal_vt_write(terminal, linePtr, (nuint)line.Length);
                    GhosttyNative.ghostty_render_state_update(state, terminal);
                    IntPtr iterHandle = rowIter;
                    GhosttyNative.ghostty_render_state_get(state, GhosttyNative.RS_ROW_ITERATOR, &iterHandle);
                    while (GhosttyNative.ghostty_render_state_row_iterator_next(iterHandle))
                    {
                        if (GhosttyNative.ghostty_render_state_row_get(iterHandle, GhosttyNative.ROW_DATA_CELLS, &cellIter) != GhosttyNative.SUCCESS)
                            continue;
                        while (GhosttyNative.ghostty_render_state_row_cells_next(cellIter))
                        {
                            var style = new GhosttyNative.GhosttyStyle();
                            GhosttyNative.ghostty_render_state_row_cells_get(cellIter, GhosttyNative.CELL_STYLE, &style);
                            Rgb bg, fg;
                            GhosttyNative.ghostty_render_state_row_cells_get(cellIter, GhosttyNative.CELL_BG_COLOR, &bg);
                            GhosttyNative.ghostty_render_state_row_cells_get(cellIter, GhosttyNative.CELL_FG_COLOR, &fg);
                            sink += style.Flags + (uint)bg.R + (uint)fg.G + (uint)CellText.Read(cellIter).Length;
                        }
                    }
                }
                double us = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1_000_000.0 / frames;
                allocPerFrame = (GC.GetAllocatedBytesForCurrentThread() - allocBefore) / (double)frames;
                GC.KeepAlive(sink);
                return us;
            }
        }
        finally
        {
            if (cellIter != IntPtr.Zero) GhosttyNative.ghostty_render_state_row_cells_free(cellIter);
            if (rowIter != IntPtr.Zero) GhosttyNative.ghostty_render_state_row_iterator_free(rowIter);
            if (state != IntPtr.Zero) GhosttyNative.ghostty_render_state_free(state);
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    private static double RustFrameRound(byte[] line, int frames, bool readCells, out double allocPerFrame)
    {
        using var session = new GuiCoreSession(cols: 120, rows: 40);
        session.Resize(120, 40, 8, 16);
        for (int i = 0; i < 40; i++) session.FeedVt(line);

        long checksum = 0;
        long allocBefore = GC.GetAllocatedBytesForCurrentThread();
        long start = Stopwatch.GetTimestamp();
        if (readCells)
        {
            for (int f = 0; f < frames; f++)
            {
                session.FeedVt(line);
                using GuiCoreFrame frame = session.AcquireFrame();
                ReadOnlySpan<GuiFrameCell> span = frame.Cells;
                for (int i = 0; i < span.Length; i++)
                {
                    GuiFrameCell c = span[i];
                    checksum = checksum * 31 + c.FgRgb + c.BgRgb + c.StyleFlags + c.GraphemeLen;
                }
            }
        }
        else
        {
            for (int f = 0; f < frames; f++)
            {
                session.FeedVt(line);
                using GuiCoreFrame frame = session.AcquireFrame();
                checksum += frame.Cells.Length + frame.Rows.Length;
            }
        }
        double us = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1_000_000.0 / frames;
        allocPerFrame = (GC.GetAllocatedBytesForCurrentThread() - allocBefore) / (double)frames;
        GC.KeepAlive(checksum);
        return us;
    }

    // ---------------- keys ----------------

    private static void RunKeysInterleaved()
    {
        int keyA = KeyMap.FromTerminalKey(TerminalKey.A);
        byte[] aBytes = Encoding.ASCII.GetBytes("a");
        const int count = 200000;

        var legacy = new List<double>();
        var rustWrapper = new List<double>();

        for (int rep = 0; rep < 6; rep++)
        {
            double l = MeasureLegacyKeys(keyA, aBytes, count);
            double r = MeasureRustKeys(keyA, aBytes, count);
            if (rep > 0)
            {
                legacy.Add(l);
                rustWrapper.Add(r);
            }
        }

        Emit("keys/wrapper-SendKey", "ns/key", Median(legacy), "lower", Spread(legacy));
        Emit("keys/rust-session-SendKey", "ns/key", Median(rustWrapper), "lower", Spread(rustWrapper));
    }

    private static double MeasureLegacyKeys(int key, byte[] utf8, int count)
    {
        var platform = new BenchPlatform();
        using var session = new GuiCoreTerminalSession(platform) { Post = action => action() };
        session.Start(string.Empty, "/tmp", 80, 24, new CellMetrics(8, 16), null, "xterm-256color", "", "none", ShellIntegrationFeatures.Default);
        long start = Stopwatch.GetTimestamp();
        for (int i = 0; i < count; i++)
            session.SendKey(key, 0, utf8, (int)GuiCoreConstants.KeyActionPress, (uint)'a');
        double sec = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency;
        return sec * 1_000_000_000.0 / count;
    }

    private static double MeasureRustKeys(int key, byte[] utf8, int count)
    {
        using var session = new GuiCoreSession(cols: 80, rows: 24);
        long sink = 0;
        session.SpanWriter = span => sink += span.Length;
        long start = Stopwatch.GetTimestamp();
        for (int i = 0; i < count; i++)
            session.SendKey(key, 0, utf8, 1, (uint)'a');
        double sec = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency;
        GC.KeepAlive(sink);
        return sec * 1_000_000_000.0 / count;
    }

    // ---------------- search ----------------

    private static void RunSearchBenchmark()
    {
        var sb = new StringBuilder(4 * 1024 * 1024);
        for (int i = 0; i < 50000; i++)
        {
            if (i % 23 == 0) sb.Append(i.ToString(CultureInfo.InvariantCulture)).Append(" NEEDLE_XYZ result line padding text here\r\n");
            else sb.Append(i.ToString(CultureInfo.InvariantCulture)).Append(" normal log line payload without the token\r\n");
        }
        byte[] corpus = Encoding.UTF8.GetBytes(sb.ToString());
        byte[][] chunks = ChunkCorpus(corpus);

        var legacyTimes = new List<double>();
        var rustTimes = new List<double>();
        ulong expectedTotal = 0;

        // Pre-create 7 independent wrapper sessions so each timed run gets a fresh search cache.
        var wrapperSessions = new List<(GuiCoreTerminalSession S, BenchPlatform P)>();
        for (int i = 0; i < 8; i++)
        {
            var platform = new BenchPlatform();
            var session = new GuiCoreTerminalSession(platform) { Post = a => a() };
            session.Start(string.Empty, "/tmp", 200, 50, new CellMetrics(8, 16), null, "xterm-256color", "", "none", ShellIntegrationFeatures.Default);
            session.SetScrollbackLimit(128UL * 1024 * 1024);
            for (int j = 0; j < chunks.Length; j++) platform.Pty.Last!.Emit(chunks[j]);
            wrapperSessions.Add((session, platform));
        }
        for (int i = 0; i < wrapperSessions.Count; i++)
        {
            var s = wrapperSessions[i].S;
            long start = Stopwatch.GetTimestamp();
            s.SearchSetNeedle("NEEDLE_XYZ");
            int guard = 0;
            while (!s.SearchStep() && guard++ < 100000) { }
            s.SearchStats(out ulong total, out _);
            double ms = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1000.0;
            if (i == 0) expectedTotal = total;
            else legacyTimes.Add(ms);
            s.Dispose();
        }

        var rustSessions = new List<GuiCoreSession>();
        for (int i = 0; i < 8; i++)
        {
            var session = new GuiCoreSession(cols: 200, rows: 50);
            session.SetScrollbackLimits((nuint)(128UL * 1024 * 1024), 0);
            for (int j = 0; j < chunks.Length; j++) session.FeedPtyOutput(chunks[j]);
            rustSessions.Add(session);
        }
        ulong rustTotal = 0;
        for (int i = 0; i < rustSessions.Count; i++)
        {
            var s = rustSessions[i];
            long start = Stopwatch.GetTimestamp();
            s.SearchSetNeedle("NEEDLE_XYZ");
            ulong prev = 0;
            int stable = 0;
            for (int guard = 0; guard < 5000 && stable < 3; guard++)
            {
                s.SearchStep(true);
                s.SearchStats(out ulong total, out _);
                if (total == prev) stable++; else { stable = 0; prev = total; }
            }
            s.SearchStats(out ulong finalTotal, out _);
            double ms = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1000.0;
            if (i == 0) rustTotal = finalTotal;
            else rustTimes.Add(ms);
            s.Dispose();
        }

        Console.WriteLine($"PARITY|search-total|wrapper={expectedTotal}|rust={rustTotal}");
        if (expectedTotal != rustTotal)
            throw new InvalidOperationException($"Search match total mismatch: wrapper {expectedTotal}, rust {rustTotal}");
        Emit("search/wrapper-scan-to-complete", "ms", Median(legacyTimes), "lower", Spread(legacyTimes));
        Emit("search/rust-scan-to-complete", "ms", Median(rustTimes), "lower", Spread(rustTimes));
    }

    // ---------------- snapshot ----------------

    private static void RunSnapshotBenchmark()
    {
        var sb = new StringBuilder();
        for (int i = 0; i < 20000; i++)
            sb.Append("line ").Append(i).Append(" \u001b[32mstatus-ok\u001b[0m payload content for snapshot test\r\n");
        byte[] corpus = Encoding.UTF8.GetBytes(sb.ToString());

        var rawEnc = new List<double>();
        var rawFmt = new List<double>();
        var rustEnc = new List<double>();
        var rustFmt = new List<double>();
        int rawSnapLen = 0, rustSnapLen = 0;

        IntPtr terminal = IntPtr.Zero;
        GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out terminal, 120, 40);
        nuint limit = (nuint)(128UL * 1024 * 1024);
        GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_SCROLLBACK_MAX_BYTES, &limit);
        try
        {
            fixed (byte* corpusPtr = corpus)
                GhosttyNative.ghostty_terminal_vt_write(terminal, corpusPtr, (nuint)corpus.Length);
            byte[] sample = EncodeRawSnapshot(terminal);
            rawSnapLen = sample.Length;
            string rawVt = SnapshotVt.Format(sample) ?? "";

            for (int r = 0; r < 10; r++)
            {
                long start = Stopwatch.GetTimestamp();
                byte[] bytes = EncodeRawSnapshot(terminal);
                double encMs = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1000.0;
                GC.KeepAlive(bytes.Length);

                start = Stopwatch.GetTimestamp();
                string? text = SnapshotVt.Format(sample);
                double fmtMs = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1000.0;
                GC.KeepAlive(text != null ? text.Length : 0);

                if (r >= 2) { rawEnc.Add(encMs); rawFmt.Add(fmtMs); }
            }
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }

        using (var session = new GuiCoreSession(cols: 120, rows: 40))
        {
            session.SetScrollbackLimits((nuint)(128UL * 1024 * 1024), 0);
            session.FeedVt(corpus);
            byte[] sample = session.EncodeSnapshot();
            rustSnapLen = sample.Length;

            for (int r = 0; r < 10; r++)
            {
                long start = Stopwatch.GetTimestamp();
                byte[] bytes = session.EncodeSnapshot();
                double encMs = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1000.0;
                GC.KeepAlive(bytes.Length);

                start = Stopwatch.GetTimestamp();
                byte[] text = GuiCoreSession.SnapshotToVt(sample);
                double fmtMs = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency * 1000.0;
                GC.KeepAlive(text.Length);

                if (r >= 2) { rustEnc.Add(encMs); rustFmt.Add(fmtMs); }
            }
        }

        Console.WriteLine($"PARITY|snapshot-bytes|raw={rawSnapLen}|rust={rustSnapLen}");
        Emit("snapshot/raw-encode-mem", "ms", Median(rawEnc), "lower", Spread(rawEnc));
        Emit("snapshot/rust-encode-mem", "ms", Median(rustEnc), "lower", Spread(rustEnc));
        Emit("snapshot/raw-to-vt", "ms", Median(rawFmt), "lower", Spread(rawFmt));
        Emit("snapshot/rust-to-vt", "ms", Median(rustFmt), "lower", Spread(rustFmt));
    }

    private static byte[] EncodeRawSnapshot(IntPtr terminal)
    {
        IntPtr data = IntPtr.Zero;
        nuint len = 0;
        int result = GhosttyNative.ghostty_snapshot_encode_alloc(terminal, IntPtr.Zero, out data, out len);
        if (result != GhosttyNative.SUCCESS || data == IntPtr.Zero || len == 0)
            throw new InvalidOperationException("snapshot encode failed");
        try
        {
            byte[] copy = new byte[(int)len];
            Marshal.Copy(data, copy, 0, (int)len);
            return copy;
        }
        finally
        {
            GhosttyNative.ghostty_free(IntPtr.Zero, data, len);
        }
    }

    // ---------------- memory ----------------

    private static void RunMemoryChildren()
    {
        foreach (string mode in new[] { "wrapper", "rust" })
        {
            string proc = Environment.ProcessPath ?? string.Empty;
            ProcessStartInfo psi;
            if (!string.IsNullOrEmpty(proc) && !proc.EndsWith("dotnet", StringComparison.Ordinal))
                psi = new ProcessStartInfo(proc, $"--memory-child {mode}");
            else
                psi = new ProcessStartInfo("dotnet", $"\"{System.Reflection.Assembly.GetExecutingAssembly().Location}\" --memory-child {mode}");
            psi.RedirectStandardOutput = true;
            psi.UseShellExecute = false;
            psi.Environment["GUI_CORE_NATIVE"] = Environment.GetEnvironmentVariable("GUI_CORE_NATIVE") ?? "";
            psi.Environment["GUI_GHOSTTY_DLL"] = Environment.GetEnvironmentVariable("GUI_GHOSTTY_DLL") ?? "";

            using Process child = Process.Start(psi)!;
            string output = child.StandardOutput.ReadToEnd();
            child.WaitForExit();
            foreach (string line in output.Split('\n'))
            {
                if (line.TrimStart().StartsWith("MEM|", StringComparison.Ordinal)) Console.WriteLine(line.Trim());
            }
            if (child.ExitCode != 0) throw new InvalidOperationException($"memory child {mode} exited {child.ExitCode}\n{output}");
        }
    }

    private static void RunMemoryChild(string mode)
    {
        byte[][] chunks = new byte[2048][];
        var template = Encoding.ASCII.GetBytes("2026-12-25T12:00:00Z INFO worker job 1234 completed status=ok bytes=512 latency=3ms path=/api/v1/resource/42\r\n");
        byte[] one = new byte[ChunkBytes];
        for (int o = 0; o < one.Length; o += template.Length)
            Buffer.BlockCopy(template, 0, one, o, Math.Min(template.Length, one.Length - o));
        for (int i = 0; i < chunks.Length; i++) chunks[i] = (byte[])one.Clone();
        GC.KeepAlive(chunks);
        GC.Collect();
        GC.WaitForPendingFinalizers();
        GC.Collect();
        Thread.Sleep(150);

        double rssBefore = RssMb();
        double seconds;
        long managedAlloc;

        if (mode == "wrapper")
        {
            var platform = new BenchPlatform();
            var session = new GuiCoreTerminalSession(platform) { Post = a => a() };
            session.Start(string.Empty, "/tmp", 200, 50, new CellMetrics(8, 16), null, "xterm-256color", "", "none", ShellIntegrationFeatures.Default);
            session.SetScrollbackLimit(16UL * 1024 * 1024);
            BenchPty pty = platform.Pty.Last!;

            long a0 = GC.GetAllocatedBytesForCurrentThread();
            long start = Stopwatch.GetTimestamp();
            for (int i = 0; i < chunks.Length; i++) pty.Emit(chunks[i]);
            seconds = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency;
            managedAlloc = GC.GetAllocatedBytesForCurrentThread() - a0;

            double rssAfterFeed = RssMb();
            GC.Collect();
            GC.WaitForPendingFinalizers();
            GC.Collect();
            Thread.Sleep(100);
            double rssAfterGc = RssMb();

            session.Dispose();
            session = null;
            GC.Collect();
            GC.WaitForPendingFinalizers();
            GC.Collect();
            Thread.Sleep(100);
            double rssAfterDispose = RssMb();

            Console.WriteLine(string.Create(CultureInfo.InvariantCulture,
                $"MEM|wrapper|{rssBefore:F1}|{rssAfterFeed:F1}|{rssAfterGc:F1}|{rssAfterDispose:F1}|{managedAlloc / (1024.0 * 1024.0):F2}|{seconds * 1000:F1}"));
            GC.KeepAlive(chunks);
            return;
        }
        else
        {
            var session = new GuiCoreSession(cols: 200, rows: 50);
            session.Resize(200, 50, 8, 16);
            session.SetScrollbackLimits((nuint)(16UL * 1024 * 1024), 0);

            long a0 = GC.GetAllocatedBytesForCurrentThread();
            long start = Stopwatch.GetTimestamp();
            for (int i = 0; i < chunks.Length; i++) session.FeedPtyOutput(chunks[i]);
            seconds = (Stopwatch.GetTimestamp() - start) / (double)Stopwatch.Frequency;
            managedAlloc = GC.GetAllocatedBytesForCurrentThread() - a0;

            double rssAfterFeed = RssMb();
            GC.Collect();
            GC.WaitForPendingFinalizers();
            GC.Collect();
            Thread.Sleep(100);
            double rssAfterGc = RssMb();

            session.Dispose();
            session = null;
            GC.Collect();
            GC.WaitForPendingFinalizers();
            GC.Collect();
            Thread.Sleep(100);
            double rssAfterDispose = RssMb();

            Console.WriteLine(string.Create(CultureInfo.InvariantCulture,
                $"MEM|rust|{rssBefore:F1}|{rssAfterFeed:F1}|{rssAfterGc:F1}|{rssAfterDispose:F1}|{managedAlloc / (1024.0 * 1024.0):F2}|{seconds * 1000:F1}"));
            GC.KeepAlive(chunks);
        }
    }

    private static double RssMb()
    {
        var psi = new ProcessStartInfo("/bin/ps", $"-o rss= -p {Environment.ProcessId}") { RedirectStandardOutput = true, UseShellExecute = false };
        using Process p = Process.Start(psi)!;
        string text = p.StandardOutput.ReadToEnd();
        p.WaitForExit();
        return double.Parse(text.Trim(), CultureInfo.InvariantCulture) / 1024.0;
    }

    // ---------------- helpers & fakes ----------------

    private static byte[][] ChunkCorpus(byte[] corpus)
    {
        var list = new List<byte[]>();
        for (int offset = 0; offset < corpus.Length; offset += ChunkBytes)
        {
            int count = Math.Min(ChunkBytes, corpus.Length - offset);
            byte[] part = new byte[count];
            Buffer.BlockCopy(corpus, offset, part, 0, count);
            list.Add(part);
        }
        return list.ToArray();
    }

    private static double Median(List<double> values)
    {
        var sorted = values.OrderBy(v => v).ToList();
        int n = sorted.Count;
        return n % 2 == 1 ? sorted[n / 2] : (sorted[n / 2 - 1] + sorted[n / 2]) / 2.0;
    }

    private static double Spread(List<double> values)
    {
        double median = Median(values);
        if (median == 0) return 0;
        return (values.Max() - values.Min()) / median * 100.0;
    }

    private static byte[] BuildPlain(int targetBytes)
    {
        var lines = new byte[8][];
        for (int index = 0; index < lines.Length; index++)
        {
            string line = index.ToString(CultureInfo.InvariantCulture) +
                "  2026-11-13T12:00:00.000Z  INFO  worker[" + (index % 16) +
                "]  completed request in " + (index % 997) + " ms  path=/api/v1/items/" + index;
            if (line.Length > 118) line = line.Substring(0, 118);
            lines[index] = Encoding.UTF8.GetBytes(line + "\r\n");
        }
        return Repeat(lines, targetBytes);
    }

    private static byte[] BuildSgr(int targetBytes)
    {
        var lines = new byte[8][];
        for (int index = 0; index < lines.Length; index++)
        {
            string line = "\u001b[38;2;" + (index * 31 % 256) + ";" + (index * 53 % 256) + ";" +
                (index * 97 % 256) + "mcolored segment " + index +
                "\u001b[1m bold\u001b[0m plain tail text for the line";
            lines[index] = Encoding.UTF8.GetBytes(line + "\r\n");
        }
        return Repeat(lines, targetBytes);
    }

    private static byte[] BuildUnicode(int targetBytes)
    {
        string[] samples =
        {
            "\u65e5\u5fd7\u8f93\u51fa\uff1a\u4e2d\u6587\u6d4b\u8bd5 0123456789",
            "\u30c6\u30ad\u30b9\u30c8\u3092\u66f4\u65b0\u3057\u307e\u3057\u305f",
            "\ud55c\uad6d\uc5b4 \ud14c\uc2a4\ud2b8 \uc644\ub8cc",
            "\ud83d\ude80\ud83c\udf89 deployed \u2705 to production",
            "e\u0301 a\u0308 n\u0303 combining marks",
        };
        var lines = new byte[samples.Length][];
        for (int index = 0; index < samples.Length; index++)
            lines[index] = Encoding.UTF8.GetBytes(samples[index] + "\r\n");
        return Repeat(lines, targetBytes);
    }

    private static byte[] Repeat(byte[][] lines, int targetBytes)
    {
        int cycle = 0;
        foreach (byte[] line in lines) cycle += line.Length;
        var buffer = new byte[(targetBytes + cycle - 1) / cycle * cycle];
        int offset = 0;
        for (int index = 0; offset < buffer.Length; index++)
        {
            byte[] line = lines[index % lines.Length];
            Buffer.BlockCopy(line, 0, buffer, offset, line.Length);
            offset += line.Length;
        }
        return buffer;
    }
}

internal sealed class BenchPlatform : ITerminalPlatform
{
    public BenchPtyFactory Pty { get; } = new();
    IPtyFactory ITerminalPlatform.PtyFactory => Pty;
    public ITerminalClipboard Clipboard { get; } = new BenchClipboard();
    public IPngDecoder PngDecoder { get; } = new BenchPngDecoder();
    public IShellCatalog Shells { get; } = new BenchShellCatalog();
    public IFileLauncher Launcher { get; } = new BenchLauncher();
    public IShellIconProvider Icons { get; } = new BenchIcons();
    public IGlobalHotkeyRegistry GlobalHotkeys { get; } = new BenchHotkeys();
    public ICrashDumpService CrashDumps { get; } = new BenchCrashDumps();
    public ISystemAppearance SystemAppearance { get; } = new BenchAppearance();
}

internal sealed class BenchPtyFactory : IPtyFactory
{
    public BenchPty? Last { get; private set; }
    public IPtyProcess Start(string commandLine, short cols, short rows, string? workingDirectory,
        IReadOnlyList<(string Name, string Value)>? environment, string term, bool inheritCursor)
    {
        Last = new BenchPty();
        return Last;
    }
}

internal sealed class BenchPty : IPtyProcess
{
    public long WrittenBytes;
    public event Action<byte[], int>? OutputReceived;
#pragma warning disable CS0067
    public event Action? Exited;
    public event Action? ProcessExited;
#pragma warning restore CS0067
    public int ProcessId => 1;
    public int ExitCode => 0;
    public TimeSpan Runtime => TimeSpan.Zero;
    public bool HasChildProcesses => false;
    public void BeginRead() { }
    public void Emit(byte[] data) => OutputReceived?.Invoke(data, data.Length);
    public void Write(ReadOnlySpan<byte> data) => WrittenBytes += data.Length;
    public void Resize(short cols, short rows) { }
    public string ExecutablePath() => "/bin/sh";
    public bool TryGetCurrentDirectory(out string directory) { directory = "/tmp"; return true; }
    public void Dispose() { }
}

internal sealed class BenchClipboard : ITerminalClipboard
{
    public bool TryReadText(out string text) { text = string.Empty; return false; }
    public bool TryWriteText(string text) => true;
    public bool TryClear() => true;
}

internal sealed class BenchPngDecoder : IPngDecoder
{
    public bool TryDecode(byte[] png, out byte[] rgba, out int width, out int height)
    { rgba = Array.Empty<byte>(); width = height = 0; return false; }
}

internal sealed class BenchShellCatalog : IShellCatalog
{
    public string DefaultShellPath() => "/bin/fake-shell";
    public string PreferredShellPath(string command) => command;
    public string PreferGitBash(string command) => command;
}

internal sealed class BenchLauncher : IFileLauncher
{
    public void Open(string target, string scope, Action? onError = null) { }
    public void Start(ProcessStartInfo info, string scope, Action? onError = null) { }
    public void Start(string fileName, string arguments, string scope, Action? onError = null) { }
}

internal sealed class BenchIcons : IShellIconProvider
{
    public Task<IconPixels?> GetAsync(string executable) => Task.FromResult<IconPixels?>(null);
}

internal sealed class BenchHotkeys : IGlobalHotkeyRegistry
{
    public IDisposable? Register(string chord, Action callback, out string failure) { failure = string.Empty; return null; }
}

internal sealed class BenchCrashDumps : ICrashDumpService
{
    public bool Enable() => false;
    public string DumpFolder => Path.GetTempPath();
}

internal sealed class BenchAppearance : ISystemAppearance
{
    public bool UsesLightTheme => false;
#pragma warning disable CS0067
    public event Action? Changed;
#pragma warning restore CS0067
    public void StartListening() { }
}
