using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text.Json.Serialization;
using Gui.Term;

namespace Gui.Core.Native;

internal sealed class ProgramStatusDto
{
    public int State { get; set; }
    public int Kind { get; set; }
    public int Progress { get; set; }
    public string Id { get; set; } = string.Empty;
    public string App { get; set; } = string.Empty;
    public string Title { get; set; } = string.Empty;
    public string Message { get; set; } = string.Empty;
}

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase)]
[JsonSerializable(typeof(ProgramStatusDto))]
internal sealed partial class ProgramStatusJsonContext : JsonSerializerContext;

internal static unsafe class ProgramStatusExports
{
    private static readonly object Gate = new();
    private static readonly Dictionary<ulong, ProgramStatusTracker> Trackers = new();
    private static ulong _nextHandle = 1;

    private static ProgramStatusTracker? Find(ulong handle)
    {
        lock (Gate)
        {
            return Trackers.TryGetValue(handle, out ProgramStatusTracker? tracker) ? tracker : null;
        }
    }

    private static ProgramStatusDto ToDto(ProgramStatusInfo info) => new()
    {
        State = (int)info.State,
        Kind = (int)info.Kind,
        Progress = info.Progress,
        Id = info.Id,
        App = info.App,
        Title = info.Title,
        Message = info.Message,
    };

    [UnmanagedCallersOnly(EntryPoint = "gui_program_status_create")]
    public static ulong Create()
    {
        lock (Gate)
        {
            ulong handle = _nextHandle++;
            Trackers[handle] = new ProgramStatusTracker();
            return handle;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_program_status_destroy")]
    public static void Destroy(ulong handle)
    {
        lock (Gate)
        {
            Trackers.Remove(handle);
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_program_status_count")]
    public static int Count(ulong handle) => Find(handle)?.Count ?? 0;

    [UnmanagedCallersOnly(EntryPoint = "gui_program_status_apply")]
    public static int Apply(ulong handle, int state, int kind, int progress,
                            byte* id, nuint idLen, byte* app, nuint appLen,
                            byte* title, nuint titleLen, byte* message, nuint messageLen,
                            int* outChanged)
    {
        ProgramStatusTracker? tracker = Find(handle);
        if (tracker == null) return CoreBuffer.StatusInvalidHandle;
        var info = new ProgramStatusInfo(
            (ProgramState)state,
            (ProgramKind)kind,
            progress,
            CoreBuffer.ReadUtf8(id, idLen),
            CoreBuffer.ReadUtf8(app, appLen),
            CoreBuffer.ReadUtf8(title, titleLen),
            CoreBuffer.ReadUtf8(message, messageLen));
        bool changed;
        lock (tracker)
        {
            changed = tracker.Apply(info);
        }
        if (outChanged != null) *outChanged = changed ? 1 : 0;
        return CoreBuffer.StatusOk;
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_program_status_clear")]
    public static int Clear(ulong handle, byte* id, nuint idLen, int* outChanged)
    {
        ProgramStatusTracker? tracker = Find(handle);
        if (tracker == null) return CoreBuffer.StatusInvalidHandle;
        bool changed;
        lock (tracker)
        {
            changed = tracker.Clear(CoreBuffer.ReadUtf8(id, idLen));
        }
        if (outChanged != null) *outChanged = changed ? 1 : 0;
        return CoreBuffer.StatusOk;
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_program_status_current_json")]
    public static int CurrentJson(ulong handle, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        ProgramStatusTracker? tracker = Find(handle);
        if (tracker == null) return CoreBuffer.StatusInvalidHandle;
        ProgramStatusInfo? current;
        lock (tracker)
        {
            current = tracker.VisibleCurrent;
        }
        if (current == null) return CoreBuffer.StatusEmpty;
        string json = System.Text.Json.JsonSerializer.Serialize(ToDto(current.Value), ProgramStatusJsonContext.Default.ProgramStatusDto);
        return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
    }
}
