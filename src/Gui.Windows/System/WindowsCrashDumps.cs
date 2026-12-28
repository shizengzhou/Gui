namespace Gui.Term;

/// <summary>Windows CrashDump registry setup behind the platform interface.</summary>
internal sealed class WindowsCrashDumps : ICrashDumpService
{
    public bool Enable() => CrashDump.Enable();
    public string DumpFolder => CrashDump.DumpFolder;
}
