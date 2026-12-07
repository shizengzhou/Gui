using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace Gui.Term;

/// <summary>
/// The Windows side of the OSC 7577 admission checks: whether the reported owner is alive,
/// runs as the same user, and descends from the shell the pane started. It answers through
/// plain process handles and one Toolhelp snapshot per question, which is fine at the rate
/// programs report.
/// </summary>
internal sealed class WindowsProgramProcesses : IProgramProcesses
{
    public static WindowsProgramProcesses Instance { get; } = new();

    private const uint PROCESS_QUERY_LIMITED_INFORMATION = 0x1000;
    private const uint TOKEN_QUERY = 0x0008;
    private const uint STILL_ACTIVE = 259;
    private const uint TH32CS_SNAPPROCESS = 0x00000002;
    private const uint TOKEN_USER_INFORMATION = 1;

    private readonly byte[]? _selfSid;

    private WindowsProgramProcesses()
    {
        _selfSid = SidFromToken(GetCurrentProcess());
    }

    public bool IsAlive(int pid)
    {
        if (pid <= 0) return false;
        IntPtr process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
        if (process == IntPtr.Zero) return false;
        try
        {
            return GetExitCodeProcess(process, out uint code) && code == STILL_ACTIVE;
        }
        finally
        {
            CloseHandle(process);
        }
    }

    public bool SameUser(int pid)
    {
        if (_selfSid is null || _selfSid.Length == 0) return false;
        byte[]? other = SidForProcess(pid);
        return other is not null && other.AsSpan().SequenceEqual(_selfSid);
    }

    public long? StartTime(int pid)
    {
        if (pid <= 0) return null;
        IntPtr process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
        if (process == IntPtr.Zero) return null;
        try
        {
            if (!GetProcessTimes(process, out FILETIME creation, out _, out _, out _)) return null;
            return ((long)creation.High << 32) | creation.Low;
        }
        finally
        {
            CloseHandle(process);
        }
    }

    public int[] AncestorsOf(int pid, int ancestor)
    {
        if (pid <= 0 || ancestor <= 0 || pid == ancestor) return Array.Empty<int>();

        Dictionary<int, int>? parents = ParentMap();
        if (parents is null) return Array.Empty<int>();

        var chain = new List<int>();
        int current = pid;
        for (int depth = 0; depth < 1024; depth++)
        {
            if (!parents.TryGetValue(current, out int parent) || parent <= 0) break;
            if (parent == ancestor)
            {
                chain.Add(parent);
                return chain.ToArray();
            }
            chain.Add(parent);
            current = parent;
        }
        return Array.Empty<int>();
    }

    private static Dictionary<int, int>? ParentMap()
    {
        IntPtr snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
        if (snapshot == new IntPtr(-1)) return null;
        try
        {
            var entry = new PROCESSENTRY32
            {
                dwSize = (uint)Marshal.SizeOf<PROCESSENTRY32>(),
                szExeFile = string.Empty,
            };
            if (!Process32First(snapshot, ref entry)) return null;

            var parents = new Dictionary<int, int>();
            do
            {
                parents[(int)entry.th32ProcessID] = (int)entry.th32ParentProcessID;
            } while (Process32Next(snapshot, ref entry));
            return parents;
        }
        finally
        {
            CloseHandle(snapshot);
        }
    }

    private static byte[]? SidForProcess(int pid)
    {
        IntPtr process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
        if (process == IntPtr.Zero) return null;
        try
        {
            return SidFromToken(process);
        }
        finally
        {
            CloseHandle(process);
        }
    }

    /// <summary>The user SID of a process, read from its token as the raw SID bytes.</summary>
    private static byte[]? SidFromToken(IntPtr process)
    {
        if (!OpenProcessToken(process, TOKEN_QUERY, out IntPtr token)) return null;
        try
        {
            GetTokenInformation(token, TOKEN_USER_INFORMATION, IntPtr.Zero, 0, out uint needed);
            if (needed == 0) return null;

            IntPtr buffer = Marshal.AllocHGlobal((int)needed);
            try
            {
                if (!GetTokenInformation(token, TOKEN_USER_INFORMATION, buffer, needed, out _))
                    return null;

                // TOKEN_USER starts with a SID_AND_ATTRIBUTES whose first field is the SID.
                IntPtr sid = Marshal.ReadIntPtr(buffer);
                if (sid == IntPtr.Zero) return null;

                // SID: revision, sub-authority count, 6-byte identifier authority, then
                // 4-byte sub-authorities.
                int count = Marshal.ReadByte(sid, 1);
                int length = 8 + 4 * count;
                var bytes = new byte[length];
                Marshal.Copy(sid, bytes, 0, length);
                return bytes;
            }
            finally
            {
                Marshal.FreeHGlobal(buffer);
            }
        }
        finally
        {
            CloseHandle(token);
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct FILETIME
    {
        public uint Low;
        public uint High;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct PROCESSENTRY32
    {
        public uint dwSize;
        public uint cntUsage;
        public uint th32ProcessID;
        public IntPtr th32DefaultHeapID;
        public uint th32ModuleID;
        public uint cntThreads;
        public uint th32ParentProcessID;
        public int pcPriClassBase;
        public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
        public string szExeFile;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inherit, int pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetExitCodeProcess(IntPtr process, out uint exitCode);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetProcessTimes(IntPtr process, out FILETIME creation,
        out FILETIME exit, out FILETIME kernel, out FILETIME user);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr CreateToolhelp32Snapshot(uint flags, uint processId);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool Process32First(IntPtr snapshot, ref PROCESSENTRY32 entry);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool Process32Next(IntPtr snapshot, ref PROCESSENTRY32 entry);

    [DllImport("kernel32.dll")]
    private static extern IntPtr GetCurrentProcess();

    [DllImport("advapi32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);

    [DllImport("advapi32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetTokenInformation(IntPtr token, uint informationClass,
        IntPtr information, uint informationLength, out uint returned);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CloseHandle(IntPtr handle);
}
