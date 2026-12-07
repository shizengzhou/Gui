using System;
using System.Collections.Generic;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;

namespace Gui.Term;

/// <summary>
/// "program-resume-commands": the commands that "program-resume = whitelist" may bring back.
/// An entry is a whitespace-delimited prefix of the reported command line, so "npm run dev"
/// matches "npm run dev --port 3000" but not "npm runner".
/// </summary>
internal static class ProgramResumeCommands
{
    /// <summary>True when the command line starts with one of the entries.</summary>
    public static bool Matches(IReadOnlyList<string> entries, IReadOnlyList<string> argv)
    {
        if (entries.Count == 0 || argv.Count == 0) return false;

        string command = string.Join(' ', argv);
        foreach (string entry in entries)
        {
            string prefix = entry.Trim();
            if (prefix.Length == 0 || command.Length < prefix.Length) continue;
            if (!command.AsSpan(0, prefix.Length).Equals(prefix, StringComparison.OrdinalIgnoreCase))
                continue;
            if (command.Length == prefix.Length || char.IsWhiteSpace(command[prefix.Length]))
                return true;
        }
        return false;
    }
}

/// <summary>
/// One accepted OSC 7577 resume record: what the terminal would run after a restart.
/// <see cref="Cwd"/> is the directory the program itself reported, or null when it did not
/// and the restored pane's own directory applies.
/// </summary>
internal readonly record struct ProgramResumeRecord(int Pid, string[] Argv, string? Cwd);

/// <summary>A verified and strictly parsed OSC 7577 report.</summary>
internal readonly struct ProgramResumeReport
{
    public ProgramResumeReport(int pid, long time, string[] argv, string? cwd, bool clear)
    {
        Pid = pid;
        Time = time;
        Argv = argv;
        Cwd = cwd;
        Clear = clear;
    }

    public int Pid { get; }
    public long Time { get; }
    public string[] Argv { get; }
    public string? Cwd { get; }
    public bool Clear { get; }
}

/// <summary>
/// The Program Resume Protocol (OSC 7577, revision 0.5): the wire format, its token and the
/// strict parser a terminal has to apply before a record may be kept.
///
/// <para>A report is <c>ESC ] 7577 ; body ST</c>; the body is <c>key=value</c> pairs joined by
/// <c>:</c> and ends with <c>mac</c>, the SHA-256 of the body before it plus <c>:</c> plus the
/// token the terminal handed to the shell in <c>OSC7577_TOKEN</c>. The token keeps raw output
/// (<c>cat</c>, a log, an ssh session) from registering a resume command.</para>
/// </summary>
internal static class Osc7577
{
    /// <summary>Environment variable that advertises support and carries the token.</summary>
    public const string TokenVariable = "OSC7577_TOKEN";

    /// <summary>A report longer than this is ignored; the spec lets a terminal pick the limit.</summary>
    public const int MaxPayloadBytes = 4091;

    /// <summary>The spec requires at least 64 argument elements be accepted.</summary>
    public const int MaxArgvElements = 64;

    /// <summary>Allowed clock skew between the report's time and the terminal's clock.</summary>
    public const long ClockSkewSeconds = 60;

    private static readonly UTF8Encoding StrictUtf8 = new(false, true);

    private static readonly HashSet<string> KnownKeys = new(StringComparer.Ordinal)
    {
        "pid", "time", "argv", "cwd", "clear", "need", "mac",
    };

    private static readonly char[] ValueCharacters =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.,+/=-".ToCharArray();

    /// <summary>A fresh 32-character token from the OS random source ([A-Za-z0-9_-]).</summary>
    public static string NewToken()
    {
        Span<byte> bytes = stackalloc byte[24];
        RandomNumberGenerator.Fill(bytes);
        return Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    }

    /// <summary>
    /// Verifies the MAC and then parses and validates the report. False covers every way a
    /// report is ignored: a bad MAC, a body that does not end with <c>mac</c>, a malformed or
    /// duplicated pair, an unsupported <c>need</c>, a timestamp outside the window, or text
    /// that does not decode.
    /// </summary>
    public static bool TryParse(ReadOnlySpan<byte> payload, string token, long nowUnix,
        out ProgramResumeReport report)
    {
        report = default;
        if (token.Length == 0) return false;
        // A body of "?" is reserved for a future query and is ignored.
        if (payload.Length == 0 || payload.SequenceEqual("?"u8)) return false;
        if (payload.Length > MaxPayloadBytes) return false;
        if (!TryVerifyMac(payload, token)) return false;

        // The MAC is the last 64 hex characters after ":mac=".
        ReadOnlySpan<byte> unsigned = payload[..^(":mac=".Length + 64)];
        return TryParseBody(unsigned, out report) && TimeInWindow(report.Time, nowUnix);
    }

    /// <summary>
    /// Verifies <c>mac</c> without parsing anything else, the order the spec requires. The
    /// unsigned body is every byte before the final <c>:mac=</c>, exactly as received.
    /// </summary>
    public static bool TryVerifyMac(ReadOnlySpan<byte> payload, string token)
    {
        const int suffix = 5 + 64; // ":mac=" plus 64 hex characters
        if (payload.Length < suffix) return false;

        ReadOnlySpan<byte> marker = payload[^suffix..^64];
        if (!marker.SequenceEqual(":mac="u8)) return false;

        ReadOnlySpan<byte> mac = payload[^64..];
        byte[] tokenBytes = Encoding.UTF8.GetBytes(token);
        byte[] data = new byte[payload.Length - suffix + 1 + tokenBytes.Length];
        payload[..^suffix].CopyTo(data);
        data[payload.Length - suffix] = (byte)':';
        tokenBytes.CopyTo(data, payload.Length - suffix + 1);

        Span<byte> hash = stackalloc byte[32];
        SHA256.HashData(data, hash);

        // Lowercase hex only, as the grammar says.
        for (int i = 0; i < 32; i++)
        {
            int high = HexValue((char)mac[i * 2]);
            int low = HexValue((char)mac[i * 2 + 1]);
            if (high < 0 || low < 0) return false;
            if ((byte)((high << 4) | low) != hash[i]) return false;
        }
        return true;
    }

    /// <summary>
    /// Strictly parses the body before <c>:mac=</c>. Every pair must be well-formed, a key may
    /// appear once, unknown keys are ignored unless <c>need</c> names them, and exactly one of
    /// <c>argv</c> and <c>clear</c> must be present.
    /// </summary>
    public static bool TryParseBody(ReadOnlySpan<byte> unsigned, out ProgramResumeReport report)
    {
        report = default;

        int pid = 0;
        long time = 0;
        bool hasPid = false, hasTime = false, hasArgv = false, hasClear = false, hasNeed = false;
        string[] argv = Array.Empty<string>();
        string? cwd = null;
        string needValue = string.Empty;
        var seen = new HashSet<string>(StringComparer.Ordinal);
        seen.Add("mac"); // inside the unsigned body it would be a duplicate or misplaced

        int start = 0;
        while (start <= unsigned.Length)
        {
            int end = unsigned[start..].IndexOf((byte)':');
            ReadOnlySpan<byte> pair = end < 0 ? unsigned[start..] : unsigned.Slice(start, end);
            start = end < 0 ? unsigned.Length + 1 : start + end + 1;
            if (pair.Length == 0) return false;

            int equals = pair.IndexOf((byte)'=');
            if (equals <= 0) return false;

            string key = Encoding.ASCII.GetString(pair[..equals]);
            string value = Encoding.ASCII.GetString(pair[(equals + 1)..]);
            if (!IsKey(key) || !IsValue(value)) return false;
            if (!seen.Add(key)) return false;

            switch (key)
            {
                case "pid":
                    if (!TryPositiveInt(value, out pid)) return false;
                    hasPid = true;
                    break;
                case "time":
                    if (!TryPositiveLong(value, out time)) return false;
                    hasTime = true;
                    break;
                case "argv":
                    if (!TryDecodeArgv(value, out argv)) return false;
                    hasArgv = true;
                    break;
                case "cwd":
                    if (!TryDecodeText(value, out string directory) || !IsAbsolute(directory))
                        return false;
                    cwd = directory;
                    break;
                case "clear":
                    if (value != "1") return false;
                    hasClear = true;
                    break;
                case "need":
                    if (!IsNeedList(value)) return false;
                    needValue = value;
                    hasNeed = true;
                    break;
                default:
                    // Unknown keys are how the protocol is extended; they are ignored unless
                    // "need" names them, and an unknown key in "need" was rejected above.
                    break;
            }
        }

        if (!hasPid || !hasTime) return false;
        if (hasArgv == hasClear) return false;
        if (hasNeed && needValue.Length == 0) return false;
        report = new ProgramResumeReport(pid, time, argv, cwd, hasClear);
        return true;
    }

    /// <summary>Builds the command line typed into a shell for an accepted record.</summary>
    public static string FormatCommandLine(IReadOnlyList<string> argv)
    {
        var builder = new StringBuilder();
        for (int i = 0; i < argv.Count; i++)
        {
            if (i > 0) builder.Append(' ');
            AppendArgument(builder, argv[i]);
        }
        return builder.ToString();
    }

    /// <summary>
    /// The command as text a person may be shown. Direction overrides are legal in a report
    /// but would let one program present itself as another, so format characters are dropped.
    /// </summary>
    public static string DisplayCommand(IReadOnlyList<string> argv)
    {
        string text = FormatCommandLine(argv);
        var cleaned = new StringBuilder(text.Length);
        foreach (char value in text)
        {
            UnicodeCategory category = CharUnicodeInfo.GetUnicodeCategory(value);
            if (category is UnicodeCategory.Format or UnicodeCategory.Control) continue;
            cleaned.Append(value);
        }
        return cleaned.ToString();
    }

    /// <summary>
    /// Whether the record can be replayed from <paramref name="paneDirectory"/>: the reported
    /// directory must still exist, and the stored arguments must still pass the same rules
    /// (the session file is user-editable).
    /// </summary>
    public static bool TryRestore(int pid, IReadOnlyList<string> argv, string? cwd,
        string paneDirectory, out ProgramResumeRecord record)
    {
        record = default;
        if (argv.Count is 0 or > MaxArgvElements) return false;

        var elements = new string[argv.Count];
        for (int i = 0; i < argv.Count; i++)
        {
            string value = argv[i] ?? string.Empty;
            if (!IsReportableText(value)) return false;
            elements[i] = value;
        }
        if (!ValidFirstElement(elements[0])) return false;

        string? directory = null;
        if (!string.IsNullOrEmpty(cwd))
        {
            if (!IsAbsolute(cwd) || !System.IO.Directory.Exists(cwd)) return false;
            directory = cwd;
        }
        else if (paneDirectory.Length > 0 && !System.IO.Directory.Exists(paneDirectory))
        {
            // A directory that no longer exists cannot host the command; an empty one means
            // the pane will fall back to its own default directory, which always exists.
            return false;
        }

        record = new ProgramResumeRecord(pid, elements, directory);
        return true;
    }

    private static bool TimeInWindow(long time, long now) =>
        time >= now - ClockSkewSeconds && time <= now + ClockSkewSeconds;

    private static bool IsKey(string key)
    {
        if (key.Length == 0) return false;
        foreach (char value in key)
        {
            if (value < 'a' || value > 'z') return false;
        }
        return true;
    }

    private static bool IsValue(string value)
    {
        foreach (char ch in value)
        {
            if (Array.IndexOf(ValueCharacters, ch) < 0) return false;
        }
        return true;
    }

    /// <summary>Every name in <c>need</c> has to be one this build implements.</summary>
    private static bool IsNeedList(string value)
    {
        string[] names = value.Split(',');
        foreach (string name in names)
        {
            if (!KnownKeys.Contains(name)) return false;
        }
        return names.Length > 0;
    }

    private static bool TryPositiveInt(string value, out int result)
    {
        result = 0;
        return IsPositiveDigits(value) && int.TryParse(value, NumberStyles.None,
            CultureInfo.InvariantCulture, out result);
    }

    private static bool TryPositiveLong(string value, out long result)
    {
        result = 0;
        return IsPositiveDigits(value) && long.TryParse(value, NumberStyles.None,
            CultureInfo.InvariantCulture, out result);
    }

    /// <summary>[1-9][0-9]*: no sign, no zero, no leading zero.</summary>
    private static bool IsPositiveDigits(string value)
    {
        if (value.Length == 0 || value[0] < '1' || value[0] > '9') return false;
        foreach (char ch in value)
        {
            if (ch < '0' || ch > '9') return false;
        }
        return true;
    }

    private static bool TryDecodeArgv(string value, out string[] argv)
    {
        argv = Array.Empty<string>();
        string[] parts = value.Split(',');
        if (parts.Length is 0 or > MaxArgvElements) return false;

        var decoded = new string[parts.Length];
        for (int i = 0; i < parts.Length; i++)
        {
            // Padding is optional, but a value that carries some has to be exactly padded.
            if (!TryDecodeText(parts[i], out decoded[i])) return false;
        }
        if (!ValidFirstElement(decoded[0])) return false;

        argv = decoded;
        return true;
    }

    /// <summary>A bare command name or an absolute path, never empty and never relative.</summary>
    private static bool ValidFirstElement(string program)
    {
        if (program.Length == 0) return false;
        if (IsAbsolute(program)) return true;
        if (program[0] == '-') return false;
        return program.IndexOfAny(new[] { '/', '\\' }) < 0;
    }

    private static bool IsAbsolute(string path)
    {
        if (path.Length >= 3 && char.IsAsciiLetter(path[0]) && path[1] == ':' &&
            (path[2] == '\\' || path[2] == '/'))
            return true;
        if (path.StartsWith("\\\\", StringComparison.Ordinal)) return true;
        return path.Length >= 2 && path[0] == '/' && path[1] != '/';
    }

    private static bool TryDecodeText(string value, out string text)
    {
        text = string.Empty;
        if (!TryDecodeBase64(value, out byte[] bytes)) return false;
        try
        {
            text = StrictUtf8.GetString(bytes);
        }
        catch (DecoderFallbackException)
        {
            return false;
        }
        return IsReportableText(text);
    }

    /// <summary>Valid UTF-16 text without any control character the spec forbids.</summary>
    private static bool IsReportableText(string text)
    {
        foreach (char ch in text)
        {
            if (ch < 0x20 || ch == 0x7F) return false;
            if (ch >= 0x80 && ch <= 0x9F) return false;
        }
        return true;
    }

    /// <summary>Standard base64; padding is optional but must be correct when present.</summary>
    private static bool TryDecodeBase64(string value, out byte[] bytes)
    {
        bytes = Array.Empty<byte>();
        int padding = 0;
        for (int i = 0; i < value.Length; i++)
        {
            char ch = value[i];
            bool valid = ch is >= 'A' and <= 'Z' or >= 'a' and <= 'z' or >= '0' and <= '9'
                or '+' or '/';
            if (ch == '=')
            {
                padding++;
                // '=' only at the end, and never more than the two a group needs.
                if (padding > 2 || i < value.Length - 2) return false;
                continue;
            }
            if (!valid) return false;
            if (padding > 0) return false;
        }
        if (value.Length % 4 == 1) return false;

        int needed = value.Length % 4;
        string padded = needed == 0 ? value : value + new string('=', 4 - needed);
        try
        {
            bytes = Convert.FromBase64String(padded);
            return true;
        }
        catch (FormatException)
        {
            return false;
        }
    }

    private static int HexValue(char ch) =>
        ch >= '0' && ch <= '9' ? ch - '0' :
        ch >= 'a' && ch <= 'f' ? ch - 'a' + 10 : -1;

    /// <summary>
    /// Windows command-line quoting, the form a shell and the child's CRT both accept. An
    /// argument carrying a shell metacharacter (an ampersand in a path, say) is quoted too,
    /// so the shell that runs the line cannot read it as its own syntax.
    /// </summary>
    private static void AppendArgument(StringBuilder builder, string value)
    {
        if (!NeedsQuotes(value))
        {
            builder.Append(value);
            return;
        }

        builder.Append('"');
        int index = 0;
        while (index < value.Length)
        {
            int backslashes = 0;
            while (index < value.Length && value[index] == '\\')
            {
                backslashes++;
                index++;
            }
            if (index == value.Length)
            {
                // Backslashes before the closing quote are doubled.
                builder.Append('\\', backslashes * 2);
                break;
            }
            if (value[index] == '"')
            {
                builder.Append('\\', backslashes * 2 + 1);
                builder.Append('"');
            }
            else
            {
                builder.Append('\\', backslashes);
                builder.Append(value[index]);
            }
            index++;
        }
        builder.Append('"');
    }

    /// <summary>Plain path-and-word characters need no quotes; everything else does.</summary>
    private static bool NeedsQuotes(string value)
    {
        if (value.Length == 0) return true;
        foreach (char ch in value)
        {
            if (char.IsAsciiLetterOrDigit(ch)) continue;
            if (ch is '_' or '-' or '.' or '/' or '\\' or ':' or '+' or '=' or ',' or '@') continue;
            return true;
        }
        return false;
    }
}

/// <summary>
/// Incremental reader for <c>ESC ] 7577 ; body ST</c>. It survives a sequence split across
/// two PTY reads, ignores every other OSC payload, and drops a report longer than the
/// protocol limit. <see cref="Report"/> receives the body after <c>7577;</c>, valid only for
/// the duration of the call.
/// </summary>
internal sealed class Osc7577Scanner
{
    private enum State
    {
        Ground,
        Escape,
        Osc,
        OscEscape,
    }

    private static ReadOnlySpan<byte> Prefix => "7577;"u8;

    private State _state;
    private readonly byte[] _payload = new byte[Osc7577.MaxPayloadBytes];
    private int _length;
    private int _matched;
    private bool _overflow;

    public Action<ReadOnlySpan<byte>>? Report;

    public void Reset()
    {
        _state = State.Ground;
        _length = 0;
        _matched = 0;
        _overflow = false;
    }

    public void Feed(ReadOnlySpan<byte> data)
    {
        foreach (byte value in data)
        {
            switch (_state)
            {
                case State.Ground:
                    if (value == 0x1B) _state = State.Escape;
                    break;

                case State.Escape:
                    if (value == (byte)']')
                    {
                        _state = State.Osc;
                        _length = 0;
                        _matched = 0;
                        _overflow = false;
                    }
                    else
                    {
                        _state = State.Ground;
                    }
                    break;

                case State.Osc:
                    if (value == 0x07) Complete();
                    else if (value == 0x1B) _state = State.OscEscape;
                    else Collect(value);
                    break;

                case State.OscEscape:
                    if (value == (byte)'\\')
                    {
                        Complete();
                    }
                    else
                    {
                        // Not a string terminator; the payload resumes after the ESC.
                        _state = State.Osc;
                        Collect(value);
                    }
                    break;
            }
        }
    }

    private void Collect(byte value)
    {
        if (_matched >= 0 && _matched < Prefix.Length && value == Prefix[_matched]) _matched++;
        else if (_matched < Prefix.Length) _matched = -1;

        if (_length < _payload.Length) _payload[_length++] = value;
        else _overflow = true;
    }

    private void Complete()
    {
        if (_matched == Prefix.Length && !_overflow)
        {
            Report?.Invoke(new ReadOnlySpan<byte>(_payload, Prefix.Length, _length - Prefix.Length));
        }
        _state = State.Ground;
        _length = 0;
        _matched = 0;
        _overflow = false;
    }
}

/// <summary>
/// The OS lookups the tracker needs, abstracted so the admission rules are testable without a
/// real process tree.
/// </summary>
internal interface IProgramProcesses
{
    bool IsAlive(int pid);
    bool SameUser(int pid);
    long? StartTime(int pid);

    /// <summary>
    /// The parent chain of <paramref name="pid"/> up to and including
    /// <paramref name="ancestor"/>, or an empty array when the process does not descend from it.
    /// </summary>
    int[] AncestorsOf(int pid, int ancestor);
}

/// <summary>
/// The OSC 7577 records of one surface. A report is admitted only when its MAC verifies, its
/// time is in the window and not older than the last accepted report of the same pid, and the
/// owning process is a same-user descendant of the shell that started in this pane. A record
/// survives its owner's exit for a short grace period, so a program that quits just ahead of
/// the terminal is still saved.
/// </summary>
internal sealed class ProgramResumeTracker
{
    /// <summary>The spec lets a terminal cap its records; this build keeps the same cap as Paneflow.</summary>
    public const int MaxRecords = 16;

    /// <summary>A record lingers this long after its owner exits, so logout races survive.</summary>
    public const long ExitGraceMs = 2000;

    private sealed class Entry
    {
        public int Pid;
        public long StartTime;
        public int[] Ancestors = Array.Empty<int>();
        public string[] Argv = Array.Empty<string>();
        public string? Cwd;
        public long Sequence;
        public long ExitedAt;
    }

    private readonly Dictionary<int, Entry> _records = new();
    private readonly Dictionary<int, long> _lastAccepted = new();
    private readonly string _token;
    private readonly int _shellPid;
    private readonly IProgramProcesses _processes;
    private long _sequence;

    public ProgramResumeTracker(string token, int shellPid, IProgramProcesses processes)
    {
        _token = token;
        _shellPid = shellPid;
        _processes = processes;
    }

    public bool Enabled => _token.Length > 0;

    /// <summary>How many records are kept; the cap keeps a chatty program tree bounded.</summary>
    internal int Count => _records.Count;

    /// <summary>Verifies and admits one payload. True when the records changed.</summary>
    public bool Apply(ReadOnlySpan<byte> payload, long nowUnix, long nowMs)
    {
        if (!Enabled || _shellPid <= 0) return false;
        if (!Osc7577.TryParse(payload, _token, nowUnix, out ProgramResumeReport report)) return false;

        // A report older than the last accepted one for the same pid is ignored, so an earlier
        // capture cannot replace a later report inside the clock window.
        if (_lastAccepted.TryGetValue(report.Pid, out long last) && report.Time < last) return false;

        if (report.Clear)
        {
            bool changed = Clear(report.Pid);
            RememberAcceptedTime(report.Pid, report.Time);
            return changed;
        }

        bool admitted = Admit(report, nowMs);
        if (admitted) RememberAcceptedTime(report.Pid, report.Time);
        return admitted;
    }

    private bool Admit(ProgramResumeReport report, long nowMs)
    {
        int pid = report.Pid;
        if (pid == _shellPid) return false; // the first process cannot resume itself
        if (!_processes.IsAlive(pid)) return false;
        if (!_processes.SameUser(pid)) return false;
        if (_processes.StartTime(pid) is not long started) return false;
        int[] ancestors = _processes.AncestorsOf(pid, _shellPid);
        if (ancestors.Length == 0) return false;

        var entry = new Entry
        {
            Pid = pid,
            StartTime = started,
            Ancestors = ancestors,
            Argv = report.Argv,
            Cwd = report.Cwd,
            Sequence = ++_sequence,
            ExitedAt = 0,
        };
        _records[pid] = entry;
        Trim();
        return true;
    }

    private bool Clear(int pid)
    {
        // Even a clear for a process that already exited must remove the record it left; the
        // authenticated report names the owner, so the pid alone identifies the record.
        return _records.Remove(pid);
    }

    /// <summary>
    /// Drops records whose owner is gone for longer than the grace period. Called while the
    /// pane runs; a save taken just before the terminal exits still sees the record because
    /// its owner only dies together with the pseudoconsole.
    /// </summary>
    public void Reap(long nowMs)
    {
        if (_records.Count == 0) return;

        List<int>? doomed = null;
        foreach (Entry entry in _records.Values)
        {
            bool alive = _processes.IsAlive(entry.Pid);
            if (alive && _processes.StartTime(entry.Pid) is long started &&
                started == entry.StartTime)
            {
                entry.ExitedAt = 0;
                continue;
            }
            if (entry.ExitedAt == 0)
            {
                entry.ExitedAt = nowMs;
                continue;
            }
            if (nowMs - entry.ExitedAt < ExitGraceMs) continue;
            (doomed ??= new List<int>()).Add(entry.Pid);
        }
        if (doomed is null) return;
        foreach (int pid in doomed) _records.Remove(pid);
    }

    /// <summary>
    /// The record to save with the pane: an ancestor's record wins over a descendant's, and
    /// the most recently reported one wins among the rest.
    /// </summary>
    public ProgramResumeRecord? Preferred()
    {
        if (_records.Count == 0) return null;

        Entry? best = null;
        foreach (Entry entry in _records.Values)
        {
            bool shadowed = false;
            foreach (int ancestor in entry.Ancestors)
            {
                if (ancestor != entry.Pid && _records.ContainsKey(ancestor))
                {
                    shadowed = true;
                    break;
                }
            }
            if (shadowed) continue;
            if (best is null || entry.Sequence > best.Sequence) best = entry;
        }
        best ??= Newest();
        return best is null ? null : new ProgramResumeRecord(best.Pid, best.Argv, best.Cwd);
    }

    /// <summary>Drops every record (the pane is gone for good).</summary>
    public void Reset()
    {
        _records.Clear();
        _lastAccepted.Clear();
    }

    private Entry? Newest()
    {
        Entry? newest = null;
        foreach (Entry entry in _records.Values)
        {
            if (newest is null || entry.Sequence > newest.Sequence) newest = entry;
        }
        return newest;
    }

    private void Trim()
    {
        while (_records.Count > MaxRecords)
        {
            int? oldest = null;
            long oldestSequence = long.MaxValue;
            foreach (Entry entry in _records.Values)
            {
                if (entry.Sequence >= oldestSequence) continue;
                oldest = entry.Pid;
                oldestSequence = entry.Sequence;
            }
            if (oldest is null) return;
            _records.Remove(oldest.Value);
        }
    }

    private void RememberAcceptedTime(int pid, long time)
    {
        // Monotonic protection only covers the clock window, so this table stays small; a
        // runaway program cannot grow it without repeating the handshake for new pids.
        if (_lastAccepted.Count >= 256) _lastAccepted.Clear();
        _lastAccepted[pid] = time;
    }
}
