using System;
using System.Collections.Generic;
using System.Security.Cryptography;
using System.Text;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// OSC 7577 (Program Resume Protocol) coverage: the wire format verified against the
/// specification's own example, the strict parser, the streaming scanner and the admission
/// rules of the record tracker (through a fake process tree).
/// </summary>
public class ProgramResumeTests
{
    private const string Token = "dummy-token-replace-me";

    // The specification's Neovim example and its published MAC:
    // https://www.superlogical.com/rex/docs/build/program-resume
    private const string SpecArgvBody =
        "pid=74877:time=1795543200:argv=bnZpbQ==,LVM=,L2hvbWUvdXNlci8ubG9jYWwvc3RhdGUvbnZpbS9zZXNzaW9ucy84ZjJjMWQudmlt";
    private const string SpecMac =
        "9dbb99bfb856749a87563839d7ce9062818d78cf25909db93f309e0cd3b1909b";

    // SHA-256("pid=74877:time=1795543200:clear=1:dummy-token-replace-me"), computed
    // independently with SHA256 (the spec defines the MAC and does not print this one).
    private const string ClearMac =
        "c30603369f98fef581a4098be889175b0c74f0641e49f8b25f4326cb38f97c93";

    private const long SpecTime = 1795543200;

    // ---------------- wire format ----------------

    [Fact]
    public void SpecExampleMacVerifies()
    {
        byte[] payload = Encoding.ASCII.GetBytes(SpecArgvBody + ":mac=" + SpecMac);

        Assert.True(Osc7577.TryParse(payload, Token, SpecTime, out ProgramResumeReport report));
        Assert.Equal(74877, report.Pid);
        Assert.Equal(SpecTime, report.Time);
        Assert.False(report.Clear);
        Assert.Null(report.Cwd);
        Assert.Equal(new[] { "nvim", "-S", "/home/user/.local/state/nvim/sessions/8f2c1d.vim" },
            report.Argv);
    }

    [Fact]
    public void ClearReportVerifies()
    {
        const string body = "pid=74877:time=1795543200:clear=1";
        byte[] payload = Encoding.ASCII.GetBytes(body + ":mac=" + ClearMac);

        Assert.True(Osc7577.TryParse(payload, Token, SpecTime, out ProgramResumeReport report));
        Assert.True(report.Clear);
        Assert.Empty(report.Argv);
        Assert.Null(report.Cwd);
    }

    [Fact]
    public void WrongTokenIsIgnored()
    {
        byte[] payload = Encoding.ASCII.GetBytes(SpecArgvBody + ":mac=" + SpecMac);

        Assert.False(Osc7577.TryParse(payload, "another-token-replace-me", SpecTime, out _));
    }

    [Fact]
    public void TamperedBodyIsIgnored()
    {
        string tampered = SpecArgvBody.Replace("pid=74877", "pid=74878", StringComparison.Ordinal);
        byte[] payload = Encoding.ASCII.GetBytes(tampered + ":mac=" + SpecMac);

        Assert.False(Osc7577.TryParse(payload, Token, SpecTime, out _));
    }

    [Fact]
    public void MacMustBeTheLastKey()
    {
        string body = "pid=74877:time=1795543200:argv=bnZpbQ==:mac=" + SpecMac;
        byte[] payload = Encoding.ASCII.GetBytes(body + ":pid=1");

        Assert.False(Osc7577.TryParse(payload, Token, SpecTime, out _));
    }

    [Fact]
    public void TimestampOutsideTheWindowIsIgnored()
    {
        const string body = "pid=74877:time=1795543200:clear=1";
        byte[] payload = Encoding.ASCII.GetBytes(body + ":mac=" + ClearMac);

        // The MAC verifies, but the report is more than the allowed 60 seconds away.
        Assert.False(Osc7577.TryParse(payload, Token, SpecTime + 61, out _));
        Assert.False(Osc7577.TryParse(payload, Token, SpecTime - 61, out _));
    }

    [Fact]
    public void QueryIsIgnored()
    {
        Assert.False(Osc7577.TryParse("?"u8, Token, SpecTime, out _));
    }

    // ---------------- strict parsing ----------------

    [Theory]
    [InlineData("pid=74877:time=1795543200:argv=:cwd=")]
    [InlineData("pid=0:time=1795543200:clear=1")]
    [InlineData("pid=74877:time=01795543200:clear=1")]
    [InlineData("pid=74877:time=1795543200:clear=0")]
    [InlineData("pid=74877:time=1795543200:clear=2")]
    [InlineData("pid=74877:time=1795543200:clear=1:argv=bnZpbQ==")]
    [InlineData("pid=74877:pid=74877:time=1795543200:clear=1")]
    [InlineData("pid=74877:time=1795543200")]
    [InlineData("pid=74877:time=1795543200:argv=,YQ==")]
    [InlineData("pid=74877:time=1795543200:argv=LQ==")]                 // "-"
    [InlineData("pid=74877:time=1795543200:argv=Li9udmlt")]             // "./nvim"
    [InlineData("pid=74877:time=1795543200:argv=bnZpbQ==:cwd=bG9jYWw=")] // "local"
    [InlineData("pid=74877:time=1795543200:argv=YQpi")]                 // "a\nb"
    [InlineData("pid=74877:time=1795543200:argv=*")]                    // not base64
    [InlineData("pid=74877:time=1795543200:argv=/w==")]                 // invalid UTF-8
    [InlineData("pid=74877:time=1795543200:clear=1:need=foo")]
    [InlineData("pid=74877:time=1795543200:clear=1:need=")]
    [InlineData("pid=74877:time=1795543200:clear=1:")]                  // empty pair
    [InlineData("=1:pid=74877:time=1795543200:clear=1")]
    [InlineData("pid=74877:time=1795543200:clear=1:UPPER=x")]
    public void MalformedReportsAreRejected(string body)
    {
        Assert.False(Osc7577.TryParse(Signed(body), Token, SpecTime, out _));
    }

    [Fact]
    public void UnknownKeysAreIgnoredUnlessNeeded()
    {
        string withUnknown = "pid=74877:time=1795543200:clear=1:future=abc";
        Assert.True(Osc7577.TryParse(Signed(withUnknown), Token, SpecTime, out _));

        string needed = "pid=74877:time=1795543200:clear=1:need=future:future=abc";
        Assert.False(Osc7577.TryParse(Signed(needed), Token, SpecTime, out _));

        string known = "pid=74877:time=1795543200:clear=1:need=pid,time";
        Assert.True(Osc7577.TryParse(Signed(known), Token, SpecTime, out _));
    }

    [Fact]
    public void UnpaddedBase64IsAccepted()
    {
        // "nvim" with its padding removed, and an empty second argument after it.
        string body = "pid=74877:time=1795543200:argv=bnZpbQ";
        Assert.True(Osc7577.TryParse(Signed(body), Token, SpecTime, out ProgramResumeReport report));
        Assert.Equal(new[] { "nvim" }, report.Argv);
    }

    [Fact]
    public void AbsoluteCwdIsKept()
    {
        string cwd = Convert.ToBase64String(Encoding.UTF8.GetBytes("/home/user"));
        string body = "pid=74877:time=1795543200:argv=bnZpbQ==:cwd=" + cwd;
        Assert.True(Osc7577.TryParse(Signed(body), Token, SpecTime, out ProgramResumeReport report));
        Assert.Equal("/home/user", report.Cwd);
    }

    [Fact]
    public void OversizedReportIsIgnored()
    {
        string body = "pid=74877:time=1795543200:argv=" + new string('A', Osc7577.MaxPayloadBytes);
        Assert.False(Osc7577.TryParse(Signed(body), Token, SpecTime, out _));
    }

    [Fact]
    public void CommandLineQuotesArguments()
    {
        string line = Osc7577.FormatCommandLine(new[] { "nvim", "-S", @"C:\a b\session.vim" });
        Assert.Equal("nvim -S \"C:\\a b\\session.vim\"", line);

        string display = Osc7577.DisplayCommand(new[] { "nvim", "x\u202Egnp.exe" });
        Assert.DoesNotContain('\u202E', display);

        // A shell metacharacter in an argument must not reach the shell as syntax.
        Assert.Equal("\"a&b\"", Osc7577.FormatCommandLine(new[] { "a&b" }));
    }

    // ---------------- scanner ----------------

    [Fact]
    public void ScannerSurvivesSplitReads()
    {
        string body = "pid=74877:time=1795543200:clear=1";
        byte[] sequence = Encoding.ASCII.GetBytes("\u001b]7577;" + body + "\u001b\\");

        var scanner = new Osc7577Scanner();
        string? seen = null;
        scanner.Report = payload => seen = Encoding.ASCII.GetString(payload);

        scanner.Feed(sequence.AsSpan(0, 7));
        Assert.Null(seen);
        scanner.Feed(sequence.AsSpan(7));
        Assert.Equal(body, seen);
    }

    [Fact]
    public void ScannerAcceptsBelAndIgnoresOtherOsc()
    {
        var scanner = new Osc7577Scanner();
        var seen = new List<string>();
        scanner.Report = payload => seen.Add(Encoding.ASCII.GetString(payload));

        scanner.Feed(Encoding.ASCII.GetBytes("\u001b]0;window title\u0007"));
        scanner.Feed(Encoding.ASCII.GetBytes("\u001b]7577;abc\u0007"));
        scanner.Feed(Encoding.ASCII.GetBytes("\u001b]7577;def\u001b\\"));

        Assert.Equal(new[] { "abc", "def" }, seen);
    }

    [Fact]
    public void ScannerDropsOversizedPayload()
    {
        var scanner = new Osc7577Scanner();
        bool seen = false;
        scanner.Report = _ => seen = true;

        string huge = new string('a', Osc7577.MaxPayloadBytes + 1);
        scanner.Feed(Encoding.ASCII.GetBytes("\u001b]7577;" + huge + "\u0007"));
        scanner.Feed(Encoding.ASCII.GetBytes("\u001b]7577;ok\u0007"));

        Assert.True(seen); // only the well-sized second report arrived
        bool first = false;
        scanner.Report = _ => first = true;
        scanner.Feed(Encoding.ASCII.GetBytes("\u001b]7577;" + huge + "\u0007"));
        Assert.False(first);
    }

    // ---------------- tracker ----------------

    [Fact]
    public void TrackerAdmitsAChildProcess()
    {
        var processes = new FakeProcesses(shellPid: 100);
        processes.Add(200, parent: 100);
        var tracker = new ProgramResumeTracker(Token, 100, processes);

        Assert.True(tracker.Apply(Signed(ResumeBody(200, SpecTime, "nvim")), SpecTime, 0));

        ProgramResumeRecord? record = tracker.Preferred();
        Assert.NotNull(record);
        Assert.Equal(200, record!.Value.Pid);
        Assert.Equal(new[] { "nvim" }, record.Value.Argv);
    }

    [Theory]
    [InlineData(100, true, false)]  // the shell itself cannot resume itself
    [InlineData(300, true, false)]  // not a descendant of this pane's shell
    [InlineData(200, false, false)] // another user
    public void TrackerRejectsUnrelatedOwners(int pid, bool sameUser, bool expected)
    {
        var processes = new FakeProcesses(shellPid: 100);
        processes.Add(200, parent: 100);
        if (!sameUser) processes.SetSameUser(200, false);
        var tracker = new ProgramResumeTracker(Token, 100, processes);

        Assert.Equal(expected, tracker.Apply(Signed(ResumeBody(pid, SpecTime, "nvim")), SpecTime, 0));
    }

    [Fact]
    public void TrackerHonoursClear()
    {
        var processes = new FakeProcesses(shellPid: 100);
        processes.Add(200, parent: 100);
        var tracker = new ProgramResumeTracker(Token, 100, processes);

        tracker.Apply(Signed(ResumeBody(200, SpecTime, "nvim")), SpecTime, 0);
        Assert.NotNull(tracker.Preferred());

        Assert.True(tracker.Apply(Signed(ClearBody(200, SpecTime)), SpecTime, 0));
        Assert.Null(tracker.Preferred());
        Assert.Equal(0, tracker.Count);
    }

    [Fact]
    public void TrackerIgnoresAnEarlierReportForTheSamePid()
    {
        var processes = new FakeProcesses(shellPid: 100);
        processes.Add(200, parent: 100);
        var tracker = new ProgramResumeTracker(Token, 100, processes);

        tracker.Apply(Signed(ResumeBody(200, SpecTime, "nvim")), SpecTime, 0);
        Assert.False(tracker.Apply(Signed(ResumeBody(200, SpecTime - 1, "vi")), SpecTime, 0));
        Assert.Equal(new[] { "nvim" }, tracker.Preferred()!.Value.Argv);
    }

    [Fact]
    public void TrackerPrefersAnAncestorRecord()
    {
        var processes = new FakeProcesses(shellPid: 100);
        processes.Add(200, parent: 100);
        processes.Add(300, parent: 200);
        var tracker = new ProgramResumeTracker(Token, 100, processes);

        tracker.Apply(Signed(ResumeBody(200, SpecTime, "nvim")), SpecTime, 0);
        tracker.Apply(Signed(ResumeBody(300, SpecTime, "helper")), SpecTime, 0);

        // The descendant reported last, but the ancestor is the program the user started.
        Assert.Equal(new[] { "nvim" }, tracker.Preferred()!.Value.Argv);
    }

    [Fact]
    public void TrackerCapsItsRecords()
    {
        var processes = new FakeProcesses(shellPid: 100);
        var tracker = new ProgramResumeTracker(Token, 100, processes);
        for (int i = 0; i < ProgramResumeTracker.MaxRecords + 4; i++)
        {
            int pid = 200 + i;
            processes.Add(pid, parent: 100);
            tracker.Apply(Signed(ResumeBody(pid, SpecTime, "p" + i)), SpecTime, 0);
        }
        Assert.Equal(ProgramResumeTracker.MaxRecords, tracker.Count);
    }

    [Fact]
    public void TrackerKeepsARecordBrieflyAfterItsOwnerExits()
    {
        var processes = new FakeProcesses(shellPid: 100);
        processes.Add(200, parent: 100);
        var tracker = new ProgramResumeTracker(Token, 100, processes);
        tracker.Apply(Signed(ResumeBody(200, SpecTime, "nvim")), SpecTime, 0);

        processes.Kill(200);
        tracker.Reap(10_000);
        Assert.NotNull(tracker.Preferred()); // still inside the grace period

        tracker.Reap(10_000 + ProgramResumeTracker.ExitGraceMs);
        Assert.Null(tracker.Preferred());
        Assert.Equal(0, tracker.Count);
    }

    [Fact]
    public void TrackerReplacesAReusedPid()
    {
        var processes = new FakeProcesses(shellPid: 100);
        processes.Add(200, parent: 100, start: 1);
        var tracker = new ProgramResumeTracker(Token, 100, processes);
        tracker.Apply(Signed(ResumeBody(200, SpecTime, "nvim")), SpecTime, 0);

        // The pid now belongs to a different process; the old record's start time is stale.
        processes.Add(200, parent: 100, start: 2);
        tracker.Reap(10_000);
        tracker.Reap(10_000 + ProgramResumeTracker.ExitGraceMs);
        Assert.Null(tracker.Preferred());
    }

    [Fact]
    public void RestoreRequiresTheReportedDirectoryToExist()
    {
        string missing = System.IO.Path.Combine(System.IO.Path.GetTempPath(),
            "gui-missing-" + Guid.NewGuid().ToString("N"));

        Assert.False(Osc7577.TryRestore(1, new[] { "nvim" }, missing, string.Empty, out _));
        Assert.True(Osc7577.TryRestore(1, new[] { "nvim" }, null, string.Empty, out _));
        Assert.False(Osc7577.TryRestore(1, new[] { "" }, null, string.Empty, out _));
    }

    // ---------------- command whitelist ----------------

    [Fact]
    public void WhitelistMatchesWhitespaceDelimitedPrefixes()
    {
        var entries = new[] { "npm run dev", "python -m http.server" };

        Assert.True(ProgramResumeCommands.Matches(entries,
            new[] { "npm", "run", "dev", "--port", "3000" }));
        Assert.True(ProgramResumeCommands.Matches(entries, new[] { "npm", "run", "dev" }));
        Assert.False(ProgramResumeCommands.Matches(entries, new[] { "npm", "runner" }));
        Assert.False(ProgramResumeCommands.Matches(entries, new[] { "npm", "run" }));
        Assert.True(ProgramResumeCommands.Matches(entries,
            new[] { "PYTHON", "-m", "http.server", "8080" }));
    }

    [Fact]
    public void EmptyWhitelistEligibilityIsExplicit()
    {
        Assert.False(ProgramResumeCommands.Matches(Array.Empty<string>(), new[] { "nvim" }));
        Assert.False(ProgramResumeCommands.Matches(new[] { "  " }, new[] { "nvim" }));
    }

    // ---------------- helpers ----------------

    private static string ResumeBody(int pid, long time, params string[] argv)
    {
        var encoded = new List<string>(argv.Length);
        foreach (string argument in argv)
            encoded.Add(Convert.ToBase64String(Encoding.UTF8.GetBytes(argument)));
        return "pid=" + pid + ":time=" + time + ":argv=" + string.Join(',', encoded);
    }

    private static string ClearBody(int pid, long time) =>
        "pid=" + pid + ":time=" + time + ":clear=1";

    /// <summary>
    /// Signs a body exactly as the protocol defines it (SHA-256 of the body, a colon, the
    /// token), independently of <see cref="Osc7577.TryVerifyMac"/>.
    /// </summary>
    private static byte[] Signed(string body)
    {
        byte[] hash = SHA256.HashData(Encoding.UTF8.GetBytes(body + ":" + Token));
        return Encoding.ASCII.GetBytes(body + ":mac=" + Convert.ToHexStringLower(hash));
    }

    private sealed class FakeProcesses : IProgramProcesses
    {
        private readonly Dictionary<int, (int Parent, long Start)> _processes = new();
        private readonly HashSet<int> _sameUser = new();
        private readonly HashSet<int> _alive = new();

        public FakeProcesses(int shellPid)
        {
            _processes[shellPid] = (0, 0);
            _sameUser.Add(shellPid);
            _alive.Add(shellPid);
        }

        public void Add(int pid, int parent, long start = 0)
        {
            _processes[pid] = (parent, start);
            _sameUser.Add(pid);
            _alive.Add(pid);
        }

        public void SetSameUser(int pid, bool same) =>
            _ = same ? _sameUser.Add(pid) : _sameUser.Remove(pid);

        public void Kill(int pid) => _alive.Remove(pid);

        public bool IsAlive(int pid) => _alive.Contains(pid);

        public bool SameUser(int pid) => _sameUser.Contains(pid);

        public long? StartTime(int pid) =>
            _processes.TryGetValue(pid, out (int Parent, long Start) entry) ? entry.Start : null;

        public int[] AncestorsOf(int pid, int ancestor)
        {
            var chain = new List<int>();
            int current = pid;
            for (int depth = 0; depth < 1024; depth++)
            {
                if (!_processes.TryGetValue(current, out (int Parent, long Start) entry)) break;
                if (entry.Parent == ancestor)
                {
                    chain.Add(ancestor);
                    return chain.ToArray();
                }
                if (entry.Parent <= 0) break;
                chain.Add(entry.Parent);
                current = entry.Parent;
            }
            return Array.Empty<int>();
        }
    }
}
