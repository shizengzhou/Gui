using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Threading.Tasks;
using Gui.Term;
using Gui.Term.Native;

namespace Gui.AbiTests;

/// <summary>
/// ABI contract test for windows/Gui/Term/GhosttyNative.cs.
///
/// libghostty-vt exports ghostty_type_json(): a machine-readable manifest of every C type's
/// size, alignment and field offsets for the exact DLL that was built. This program compiles
/// the real P/Invoke declarations and verifies them against that manifest, so a struct that
/// drifts from the native ABI (for example GhosttyPoint.Y declared as ushort at offset 10
/// instead of u32 at offset 12) fails instead of silently corrupting terminal selection.
///
/// Run:     dotnet run --project tests/Gui.AbiTests -c Release
/// DLL:     GUI_GHOSTTY_DLL=&lt;path&gt; (defaults to vendor/ghostty-vt/x64/ghostty-vt.dll)
/// Exit:    0 = all checks passed, 1 = ABI mismatch, 2 = could not run the test.
/// </summary>
internal static class Program
{
    private const string DllName = "ghostty-vt.dll";

    private static int _checks;
    private static int _failures;
    private static JsonElement _types;
    private static string _dllPath = string.Empty;

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    private delegate IntPtr TypeJsonFn();

    private sealed record FieldMap(string Clr, string AbiPath);
    private sealed record StructMap(Type Clr, string Abi, FieldMap[] Fields, string[] Ignored)
    {
        public StructMap(Type clr, string abi, params FieldMap[] fields)
            : this(clr, abi, fields, Array.Empty<string>())
        {
        }
    }

    private sealed record ConstMap(string Clr, string AbiEnum, string Value);

    private static int Main()
    {
        try
        {
            _dllPath = FindDll();
            // GhosttyNative and GuiCoreNative both live in Gui.Core, which allows only one
            // assembly-level resolver: install one shared resolver before the first P/Invoke
            // that handles both libraries.
            NativeLibrary.SetDllImportResolver(typeof(GhosttyNative).Assembly, ImportResolver);

            using JsonDocument manifest = LoadManifest();
            JsonElement root = manifest.RootElement;
            _types = root.GetProperty("types");

            CheckAbi(root.GetProperty("abi"));
            CheckStructs();
            CheckConstants();
            CheckCoverage();
            CheckScrollbackSmoke();
            CheckMouseSmoke();
            CheckKittyKeyboardSmoke();
            CheckBellSmoke();
            CheckTitleReportSmoke();
            CheckEnquirySmoke();
            CheckResizeWindowSmoke();
            CheckXtChecksumSmoke();
            CheckDesktopNotificationSmoke();
            CheckSearchSmoke();
            CheckKittyGraphicsSmoke();
            CheckSnapshotSmoke();
            CheckRestoreTextSmoke();
            CheckRestoreWrapSmoke();
            CheckPlatformInjectionSmoke();
        }
        catch (Exception error)
        {
            Console.Error.WriteLine("[fatal] " + error);
            return 2;
        }

        Console.WriteLine();
        Console.WriteLine(_failures == 0
            ? $"ABI contract: {_checks} checks passed."
            : $"ABI contract: {_failures} of {_checks} checks FAILED.");
        return _failures == 0 ? 0 : 1;
    }

    // ---------------- loading ----------------

    private static JsonDocument LoadManifest()
    {
        Console.WriteLine($"DLL: {_dllPath}");

        IntPtr handle = NativeLibrary.Load(_dllPath);
        IntPtr export = NativeLibrary.GetExport(handle, "ghostty_type_json");
        TypeJsonFn fn = Marshal.GetDelegateForFunctionPointer<TypeJsonFn>(export);
        IntPtr json = fn();
        if (json == IntPtr.Zero) throw new InvalidOperationException("ghostty_type_json returned NULL");

        // The pointer is owned by the DLL and valid for the process lifetime; do not free it.
        string text = Marshal.PtrToStringUTF8(json)
            ?? throw new InvalidOperationException("ghostty_type_json returned invalid UTF-8");
        return JsonDocument.Parse(text);
    }

    /// <summary>
    /// Binds the P/Invoke declarations to the same DLL the manifest came from, so the smoke
    /// checks exercise that binary even when nothing named ghostty-vt.dll sits next to the
    /// test executable.
    /// </summary>
    private static IntPtr ImportResolver(string name, Assembly assembly, DllImportSearchPath? searchPath) =>
        name == DllName
            ? NativeLibrary.Load(_dllPath)
            : GuiCoreNative.ResolveLibrary(name, assembly, searchPath);

    private static string FindDll()
    {
        string? fromEnv = Environment.GetEnvironmentVariable("GUI_GHOSTTY_DLL");
        if (!string.IsNullOrEmpty(fromEnv))
        {
            if (!File.Exists(fromEnv)) throw new FileNotFoundException("GUI_GHOSTTY_DLL does not exist", fromEnv);
            return fromEnv;
        }

        for (DirectoryInfo? dir = new(AppContext.BaseDirectory); dir is not null; dir = dir.Parent)
        {
            string sourceTree = Path.Combine(dir.FullName, "vendor", "ghostty-vt", "x64", DllName);
            if (File.Exists(sourceTree)) return sourceTree;

            string besideExe = Path.Combine(dir.FullName, DllName);
            if (File.Exists(besideExe)) return besideExe;
        }

        throw new FileNotFoundException(
            $"Could not locate {DllName}. Set GUI_GHOSTTY_DLL to the full path.");
    }

    // ---------------- checks ----------------

    private static void CheckAbi(JsonElement abi)
    {
        Section("ABI header");
        Equal("pointer_size", IntPtr.Size, abi.GetProperty("pointer_size").GetInt32());
        Equal("usize_size", Marshal.SizeOf<nuint>(), abi.GetProperty("usize_size").GetInt32());
        // The DLL under test is the one for this process's architecture; the manifest names
        // targets in Rust spelling (x86_64/aarch64), which differs from .NET's (X64/ARM64).
        string expectedTarget = RuntimeInformation.ProcessArchitecture switch
        {
            Architecture.X64 => "x86_64",
            Architecture.Arm64 => "aarch64",
            Architecture.Arm => "arm",
            Architecture.X86 => "x86",
            var other => other.ToString().ToLowerInvariant(),
        };
        Check($"target is {expectedTarget}", abi.GetProperty("target").GetString() == expectedTarget);
        Check("os is windows", abi.GetProperty("os").GetString() == "windows");
        Check("test process is 64-bit", IntPtr.Size == 8);
    }

    /// <summary>
    /// Each entry maps a C# struct to its manifest type and each C# field to a manifest
    /// field path. Paths descend through nested structs/unions ("value.coordinate.y"), and
    /// "bits[2]" addresses an array element. Offsets and widths are resolved from the DLL,
    /// so updating the DLL makes this test detect drift rather than hiding it.
    /// </summary>
    private static readonly StructMap[] Structs =
    {
        new(typeof(GhosttyNative.GhosttyString), "GhosttyString",
            new FieldMap("Ptr", "ptr"), new FieldMap("Len", "len")),
        new(typeof(GhosttyNative.GhosttyBuffer), "GhosttyBuffer",
            new FieldMap("Ptr", "ptr"), new FieldMap("Cap", "cap"), new FieldMap("Len", "len")),
        new(typeof(GhosttyNative.GhosttySysImage), "GhosttySysImage",
            new FieldMap("Width", "width"), new FieldMap("Height", "height"),
            new FieldMap("Data", "data"), new FieldMap("DataLen", "data_len")),
        new(typeof(GhosttyNative.GhosttyClipboardContent), "GhosttyClipboardContent",
            new FieldMap("Mime", "mime"), new FieldMap("Data", "data")),
        new(typeof(GhosttyNative.GhosttyClipboardWrite), "GhosttyClipboardWrite",
            new FieldMap("Location", "location"),
            new FieldMap("Contents", "contents"), new FieldMap("ContentsLen", "contents_len"),
            new FieldMap("Name", "name"), new FieldMap("Granted", "granted"),
            new FieldMap("CanRemember", "can_remember"), new FieldMap("Ctx", "ctx"),
            new FieldMap("Reply", "reply")),
        new(typeof(GhosttyNative.GhosttyClipboardRead), "GhosttyClipboardRead",
            new FieldMap("Location", "location"),
            new FieldMap("Mimes", "mimes"), new FieldMap("MimesLen", "mimes_len"),
            new FieldMap("List", "list"), new FieldMap("Name", "name"),
            new FieldMap("Granted", "granted"), new FieldMap("CanRemember", "can_remember"),
            new FieldMap("Ctx", "ctx"), new FieldMap("Reply", "reply")),
        new(typeof(GhosttyNative.GhosttyClipboardWriteReply), "GhosttyClipboardWriteReply",
            new FieldMap("Size", "size"), new FieldMap("Result", "result"),
            new FieldMap("Remember", "remember")),
        new(typeof(GhosttyNative.GhosttyClipboardReadReply), "GhosttyClipboardReadReply",
            new FieldMap("Size", "size"), new FieldMap("Result", "result"),
            new FieldMap("Contents", "contents"), new FieldMap("ContentsLen", "contents_len"),
            new FieldMap("Available", "available"), new FieldMap("AvailableLen", "available_len"),
            new FieldMap("Remember", "remember")),
        new(typeof(GhosttyNative.GhosttyStyle), "GhosttyStyle",
            new FieldMap("FgColor", "fg_color"), new FieldMap("BgColor", "bg_color"),
            new FieldMap("UnderlineColor", "underline_color"), new FieldMap("Flags", "flags"),
            new FieldMap("Reserved", "reserved")),
        new(typeof(GhosttyNative.GhosttyStyleColor), "GhosttyStyleColor",
            new FieldMap("Tag", "tag"), new FieldMap("V0", "value.rgb.r"),
            new FieldMap("V1", "value.rgb.g"), new FieldMap("V2", "value.rgb.b")),
        new(typeof(GhosttyNative.GhosttyTerminalScrollViewport), "GhosttyTerminalScrollViewport",
            new FieldMap("Tag", "tag"), new FieldMap("Delta", "value.delta")),
        new(typeof(GhosttyNative.GhosttyTerminalScrollbar), "GhosttyTerminalScrollbar",
            new FieldMap("Total", "total"), new FieldMap("Offset", "offset"),
            new FieldMap("Len", "len")),
        new(typeof(GhosttyNative.GhosttyGridRef), "GhosttyGridRef",
            new FieldMap("Node", "node"),
            new FieldMap("X", "x"), new FieldMap("Y", "y")),
        new(typeof(GhosttyNative.GhosttyMousePosition), "GhosttyMousePosition",
            new FieldMap("X", "x"), new FieldMap("Y", "y")),
        new(typeof(GhosttyNative.GhosttyMouseEncoderSize), "GhosttyMouseEncoderSize",
            new FieldMap("Size", "size"),
            new FieldMap("ScreenWidth", "screen_width"),
            new FieldMap("ScreenHeight", "screen_height"),
            new FieldMap("CellWidth", "cell_width"),
            new FieldMap("CellHeight", "cell_height"),
            new FieldMap("PaddingTop", "padding_top"),
            new FieldMap("PaddingBottom", "padding_bottom"),
            new FieldMap("PaddingRight", "padding_right"),
            new FieldMap("PaddingLeft", "padding_left")),
        new(typeof(GhosttyNative.GhosttySelectionBuffer), "GhosttySelectionBuffer",
            new FieldMap("Ptr", "ptr"), new FieldMap("Cap", "cap"), new FieldMap("Len", "len")),
        new(typeof(GhosttyNative.GhosttyPointCoordinate), "GhosttyPointCoordinate",
            new FieldMap("X", "x"), new FieldMap("Y", "y")),
        new(typeof(GhosttyNative.GhosttyPoint), "GhosttyPoint",
            new FieldMap("Tag", "tag"),
            new FieldMap("X", "value.coordinate.x"), new FieldMap("Y", "value.coordinate.y")),
        new(typeof(GhosttyNative.GhosttySelection), "GhosttySelection",
            new FieldMap("Start", "start"),
            new FieldMap("End", "end"), new FieldMap("Rectangle", "rectangle")),
        new(typeof(GhosttyNative.GhosttyTerminalModeConfig), "GhosttyTerminalModeConfig",
            new FieldMap("Mode", "mode"), new FieldMap("Value", "value")),
        new(typeof(GhosttyNative.GhosttyTerminalProgramStatus), "GhosttyTerminalProgramStatus",
            new FieldMap("State", "state"),
            new FieldMap("Kind", "kind"), new FieldMap("Progress", "progress"),
            new FieldMap("Id", "id"), new FieldMap("App", "app"),
            new FieldMap("Title", "title"), new FieldMap("Message", "message")),
        new(typeof(GhosttyNative.GhosttyTerminalResizeWindow), "GhosttyTerminalResizeWindow",
            new FieldMap("Tag", "tag"), new FieldMap("Rows", "value.grid.rows"),
            new FieldMap("Columns", "value.grid.columns")),
        new(typeof(GhosttyNative.GhosttyTerminalDesktopNotification), "GhosttyTerminalDesktopNotification",
            new FieldMap("Title", "title"),
            new FieldMap("Body", "body")),
        new(typeof(GhosttyNative.GhosttyRenderStateRowSelection), "GhosttyRenderStateRowSelection",
            new FieldMap("Size", "size"), new FieldMap("StartX", "start_x"),
            new FieldMap("EndX", "end_x")),
        new(typeof(GhosttyNative.GhosttyRenderStateCursor), "GhosttyRenderStateCursor",
            new FieldMap("Size", "size"),
            new FieldMap("ViewportHasValue", "viewport_has_value"),
            new FieldMap("ViewportX", "viewport_x"), new FieldMap("ViewportY", "viewport_y"),
            new FieldMap("WideTail", "wide_tail"), new FieldMap("Visible", "visible"),
            new FieldMap("Blinking", "blinking"), new FieldMap("PasswordInput", "password_input"),
            new FieldMap("VisualStyle", "visual_style")),
        // The formatter no longer takes an options struct: options are set through
        // ghostty_formatter_set(), and GhosttyFormatterExtras is a plain uint32 bitmask.
        // The C ABI declares bits[4]; the C# side spells the four words out.
        new(typeof(GhosttyNative.ColorPaletteMask), "GhosttyColorPaletteMask",
            new FieldMap("Bits0", "bits[0]"), new FieldMap("Bits1", "bits[1]"),
            new FieldMap("Bits2", "bits[2]"), new FieldMap("Bits3", "bits[3]")),
        new(typeof(Rgb), "GhosttyColorRgb",
            new FieldMap("R", "r"), new FieldMap("G", "g"), new FieldMap("B", "b")),
    };

    private static void CheckStructs()
    {
        Section("struct layouts");

        foreach (StructMap map in Structs)
        {
            JsonElement type = _types.GetProperty(map.Abi);
            string label = $"{map.Clr.Name} -> {map.Abi}";

            Equal($"{label} size", type.GetProperty("size").GetInt32(), Marshal.SizeOf(map.Clr));

            foreach (FieldMap field in map.Fields)
            {
                (int abiOffset, int abiSize) = Resolve(map.Abi, field.AbiPath);
                FieldInfo? info = map.Clr.GetField(field.Clr,
                    BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
                if (info is null)
                {
                    Check($"{label}.{field.Clr} exists", false);
                    continue;
                }

                Equal($"{label}.{field.Clr} offset", abiOffset,
                    Marshal.OffsetOf(map.Clr, field.Clr).ToInt32());
                Equal($"{label}.{field.Clr} width", abiSize, Marshal.SizeOf(info.FieldType));
            }

            // Every C# field must be covered, and every top-level ABI field must either be
            // covered by a path or explicitly declared as intentionally omitted.
            FieldInfo[] clrFields = map.Clr.GetFields(
                BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
            HashSet<string> mapped = map.Fields.Select(f => f.Clr).ToHashSet(StringComparer.Ordinal);
            foreach (FieldInfo field in clrFields)
                Check($"{label} covers {field.Name}", mapped.Contains(field.Name));

            HashSet<string> roots = map.Fields
                .Select(f => f.AbiPath.Split('.')[0].Split('[')[0])
                .Concat(map.Ignored)
                .ToHashSet(StringComparer.Ordinal);
            foreach (JsonProperty abiField in type.GetProperty("fields").EnumerateObject())
                Check($"{label} accounts for {abiField.Name}", roots.Contains(abiField.Name));
        }
    }

    /// <summary>
    /// Resolves a dotted / indexed path into (absolute byte offset, byte width) using only
    /// the DLL manifest. The manifest is the authority; nothing here hardcodes an offset.
    /// </summary>
    private static (int Offset, int Size) Resolve(string abiType, string path)
    {
        int offset = 0;
        JsonElement current = _types.GetProperty(abiType);
        string[] parts = path.Split('.');

        for (int i = 0; i < parts.Length; i++)
        {
            string part = parts[i];
            int index = -1;
            int bracket = part.IndexOf('[');
            if (bracket >= 0)
            {
                index = int.Parse(part.AsSpan(bracket + 1, part.Length - bracket - 2),
                    CultureInfo.InvariantCulture);
                part = part[..bracket];
            }

            if (!current.TryGetProperty("fields", out JsonElement fields) ||
                !fields.TryGetProperty(part, out JsonElement field))
                throw new InvalidOperationException($"ABI field '{part}' missing while resolving '{abiType}:{path}'");

            offset += field.GetProperty("offset").GetInt32();
            int size = field.GetProperty("size").GetInt32();
            string type = field.GetProperty("type").GetString()!;

            if (bracket >= 0)
            {
                if (type != "array")
                    throw new InvalidOperationException($"ABI field '{part}' is not an array in '{path}'");
                int elemSize = PrimitiveSize(field.GetProperty("elem").GetString()!);
                return (offset + index * elemSize, elemSize);
            }

            if (i == parts.Length - 1) return (offset, size);

            if (!_types.TryGetProperty(type, out JsonElement next))
                throw new InvalidOperationException($"ABI type '{type}' missing while resolving '{path}'");
            current = next;
        }

        throw new InvalidOperationException($"Empty ABI path for '{abiType}'");
    }

    private static int PrimitiveSize(string name) => name switch
    {
        "u8" or "i8" or "bool" => 1,
        "u16" or "i16" => 2,
        "u32" or "i32" or "f32" => 4,
        "u64" or "i64" or "f64" => 8,
        "pointer" => IntPtr.Size,
        _ => throw new InvalidOperationException($"Unknown ABI primitive '{name}'"),
    };

    /// <summary>Constants are checked against the manifest enums, not against literals.</summary>
    private static readonly ConstMap[] Constants =
    {
        new("SUCCESS", "GhosttyResult", "SUCCESS"),
        new("OUT_OF_SPACE", "GhosttyResult", "OUT_OF_SPACE"),
        new("NO_VALUE", "GhosttyResult", "NO_VALUE"),

        new("OPT_USERDATA", "GhosttyTerminalOption", "USERDATA"),
        new("OPT_WRITE_PTY", "GhosttyTerminalOption", "WRITE_PTY"),
        new("OPT_BELL", "GhosttyTerminalOption", "BELL"),
        new("OPT_ENQUIRY", "GhosttyTerminalOption", "ENQUIRY"),
        new("OPT_TITLE_CHANGED", "GhosttyTerminalOption", "TITLE_CHANGED"),
        new("OPT_COLOR_FOREGROUND", "GhosttyTerminalOption", "COLOR_FOREGROUND"),
        new("OPT_COLOR_BACKGROUND", "GhosttyTerminalOption", "COLOR_BACKGROUND"),
        new("OPT_COLOR_CURSOR", "GhosttyTerminalOption", "COLOR_CURSOR"),
        new("OPT_COLOR_PALETTE", "GhosttyTerminalOption", "COLOR_PALETTE"),
        new("OPT_KITTY_IMAGE_STORAGE_LIMIT", "GhosttyTerminalOption", "KITTY_IMAGE_STORAGE_LIMIT"),
        new("OPT_KITTY_IMAGE_MEDIUM_FILE", "GhosttyTerminalOption", "KITTY_IMAGE_MEDIUM_FILE"),
        new("OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE", "GhosttyTerminalOption", "KITTY_IMAGE_MEDIUM_TEMP_FILE"),
        new("OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM", "GhosttyTerminalOption", "KITTY_IMAGE_MEDIUM_SHARED_MEM"),
        new("OPT_APC_MAX_BYTES", "GhosttyTerminalOption", "APC_MAX_BYTES"),
        new("OPT_APC_MAX_BYTES_KITTY", "GhosttyTerminalOption", "APC_MAX_BYTES_KITTY"),
        new("OPT_SELECTION", "GhosttyTerminalOption", "SELECTION"),
        new("OPT_PWD_CHANGED", "GhosttyTerminalOption", "PWD_CHANGED"),
        new("OPT_CLIPBOARD_WRITE", "GhosttyTerminalOption", "CLIPBOARD_WRITE"),
        new("OPT_CLIPBOARD_READ", "GhosttyTerminalOption", "CLIPBOARD_READ"),
        new("OPT_CLIPBOARD_WRITE_MAX_BYTES", "GhosttyTerminalOption", "CLIPBOARD_WRITE_MAX_BYTES"),
        new("OPT_SCROLLBACK_MAX_BYTES", "GhosttyTerminalOption", "SCROLLBACK_MAX_BYTES"),
        new("OPT_SCROLLBACK_MAX_LINES", "GhosttyTerminalOption", "SCROLLBACK_MAX_LINES"),
        new("OPT_DESKTOP_NOTIFICATION", "GhosttyTerminalOption", "DESKTOP_NOTIFICATION"),
        new("OPT_TITLE_REPORT", "GhosttyTerminalOption", "TITLE_REPORT"),
        new("OPT_XT_CHECKSUM_REPORT", "GhosttyTerminalOption", "XT_CHECKSUM_REPORT"),
        new("OPT_XT_CHECKSUM_EXTENSION", "GhosttyTerminalOption", "XT_CHECKSUM_EXTENSION"),
        new("OPT_PROGRAM_STATUS", "GhosttyTerminalOption", "PROGRAM_STATUS"),
        new("OPT_RESIZE_WINDOW", "GhosttyTerminalOption", "RESIZE_WINDOW"),
        new("RESIZE_WINDOW_GRID", "GhosttyTerminalResizeWindowTag", "GRID"),

        new("PROGRAM_STATUS_IDLE", "GhosttyProgramStatusState", "IDLE"),
        new("PROGRAM_STATUS_WORKING", "GhosttyProgramStatusState", "WORKING"),
        new("PROGRAM_STATUS_DONE", "GhosttyProgramStatusState", "DONE"),
        new("PROGRAM_STATUS_BLOCKED", "GhosttyProgramStatusState", "BLOCKED"),
        new("PROGRAM_STATUS_ERROR", "GhosttyProgramStatusState", "ERROR"),
        new("PROGRAM_STATUS_CLEAR", "GhosttyProgramStatusState", "CLEAR"),
        new("PROGRAM_STATUS_KIND_NONE", "GhosttyProgramStatusKind", "NONE"),
        new("PROGRAM_STATUS_KIND_PERMISSION", "GhosttyProgramStatusKind", "PERMISSION"),
        new("PROGRAM_STATUS_KIND_QUESTION", "GhosttyProgramStatusKind", "QUESTION"),
        new("PROGRAM_STATUS_KIND_AUTH", "GhosttyProgramStatusKind", "AUTH"),

        new("CLIPBOARD_LOCATION_STANDARD", "GhosttyClipboardLocation", "STANDARD"),
        new("CLIPBOARD_WRITE_SUCCESS", "GhosttyClipboardWriteResult", "SUCCESS"),
        new("CLIPBOARD_WRITE_DENIED", "GhosttyClipboardWriteResult", "DENIED"),
        new("CLIPBOARD_WRITE_UNSUPPORTED", "GhosttyClipboardWriteResult", "UNSUPPORTED"),
        new("CLIPBOARD_WRITE_INVALID_DATA", "GhosttyClipboardWriteResult", "INVALID_DATA"),
        new("CLIPBOARD_WRITE_IO_ERROR", "GhosttyClipboardWriteResult", "IO_ERROR"),
        new("CLIPBOARD_READ_SUCCESS", "GhosttyClipboardReadResult", "SUCCESS"),
        new("CLIPBOARD_READ_DENIED", "GhosttyClipboardReadResult", "DENIED"),
        new("CLIPBOARD_READ_UNSUPPORTED", "GhosttyClipboardReadResult", "UNSUPPORTED"),
        new("CLIPBOARD_READ_IO_ERROR", "GhosttyClipboardReadResult", "IO_ERROR"),

        new("TDATA_COLS", "GhosttyTerminalData", "COLS"),
        new("TDATA_ROWS", "GhosttyTerminalData", "ROWS"),
        new("TDATA_KITTY_KEYBOARD_FLAGS", "GhosttyTerminalData", "KITTY_KEYBOARD_FLAGS"),
        new("TDATA_SCROLLBAR", "GhosttyTerminalData", "SCROLLBAR"),
        new("TDATA_MOUSE_TRACKING", "GhosttyTerminalData", "MOUSE_TRACKING"),
        new("TDATA_TITLE", "GhosttyTerminalData", "TITLE"),
        new("TDATA_PWD", "GhosttyTerminalData", "PWD"),
        new("TDATA_KITTY_GRAPHICS", "GhosttyTerminalData", "KITTY_GRAPHICS"),
        new("TDATA_SELECTION", "GhosttyTerminalData", "SELECTION"),
        new("TDATA_MODE", "GhosttyTerminalData", "MODE"),

        new("RS_COLS", "GhosttyRenderStateData", "COLS"),
        new("RS_ROWS", "GhosttyRenderStateData", "ROWS"),
        new("RS_DIRTY", "GhosttyRenderStateData", "DIRTY"),
        new("RS_ROW_ITERATOR", "GhosttyRenderStateData", "ROW_ITERATOR"),
        new("RS_COLOR_BACKGROUND", "GhosttyRenderStateData", "COLOR_BACKGROUND"),
        new("RS_COLOR_FOREGROUND", "GhosttyRenderStateData", "COLOR_FOREGROUND"),
        new("RS_COLOR_CURSOR", "GhosttyRenderStateData", "COLOR_CURSOR"),
        new("RS_COLOR_CURSOR_HAS_VALUE", "GhosttyRenderStateData", "COLOR_CURSOR_HAS_VALUE"),
        new("RS_CURSOR_VISUAL_STYLE", "GhosttyRenderStateData", "CURSOR_VISUAL_STYLE"),
        new("RS_CURSOR_VISIBLE", "GhosttyRenderStateData", "CURSOR_VISIBLE"),
        new("RS_CURSOR_BLINKING", "GhosttyRenderStateData", "CURSOR_BLINKING"),
        new("RS_CURSOR_VIEWPORT_HAS_VALUE", "GhosttyRenderStateData", "CURSOR_VIEWPORT_HAS_VALUE"),
        new("RS_CURSOR_VIEWPORT_X", "GhosttyRenderStateData", "CURSOR_VIEWPORT_X"),
        new("RS_CURSOR_VIEWPORT_Y", "GhosttyRenderStateData", "CURSOR_VIEWPORT_Y"),
        new("RS_CURSOR_VIEWPORT_WIDE_TAIL", "GhosttyRenderStateData", "CURSOR_VIEWPORT_WIDE_TAIL"),
        new("RS_CURSOR", "GhosttyRenderStateData", "CURSOR"),
        new("RS_COLORS", "GhosttyRenderStateData", "COLORS"),
        new("RS_IMAGE_ITERATOR", "GhosttyRenderStateData", "IMAGE_ITERATOR"),
        new("RS_IMAGE_PLACEMENTS_GENERATION", "GhosttyRenderStateData", "IMAGE_PLACEMENTS_GENERATION"),

        new("RENDER_IMAGE_PROTOCOL", "GhosttyRenderStateImageData", "PROTOCOL"),
        new("RENDER_IMAGE_ID", "GhosttyRenderStateImageData", "IMAGE_ID"),
        new("RENDER_IMAGE_GENERATION", "GhosttyRenderStateImageData", "IMAGE_GENERATION"),
        new("RENDER_IMAGE_LAYER", "GhosttyRenderStateImageData", "LAYER"),
        new("RENDER_IMAGE_Z", "GhosttyRenderStateImageData", "Z"),
        new("RENDER_IMAGE_VIEWPORT_COL", "GhosttyRenderStateImageData", "VIEWPORT_COL"),
        new("RENDER_IMAGE_VIEWPORT_ROW", "GhosttyRenderStateImageData", "VIEWPORT_ROW"),
        new("RENDER_IMAGE_GRID_COLS", "GhosttyRenderStateImageData", "GRID_COLS"),
        new("RENDER_IMAGE_GRID_ROWS", "GhosttyRenderStateImageData", "GRID_ROWS"),
        new("RENDER_IMAGE_CELL_OFFSET_X", "GhosttyRenderStateImageData", "CELL_OFFSET_X"),
        new("RENDER_IMAGE_CELL_OFFSET_Y", "GhosttyRenderStateImageData", "CELL_OFFSET_Y"),
        new("RENDER_IMAGE_PIXEL_WIDTH", "GhosttyRenderStateImageData", "PIXEL_WIDTH"),
        new("RENDER_IMAGE_PIXEL_HEIGHT", "GhosttyRenderStateImageData", "PIXEL_HEIGHT"),
        new("RENDER_IMAGE_SOURCE_X", "GhosttyRenderStateImageData", "SOURCE_X"),
        new("RENDER_IMAGE_SOURCE_Y", "GhosttyRenderStateImageData", "SOURCE_Y"),
        new("RENDER_IMAGE_SOURCE_WIDTH", "GhosttyRenderStateImageData", "SOURCE_WIDTH"),
        new("RENDER_IMAGE_SOURCE_HEIGHT", "GhosttyRenderStateImageData", "SOURCE_HEIGHT"),

        new("IMAGE_PROTOCOL_KITTY", "GhosttyImageProtocol", "KITTY"),
        new("IMAGE_LAYER_BELOW_BACKGROUND", "GhosttyImageLayer", "BELOW_BACKGROUND"),
        new("IMAGE_LAYER_BELOW_TEXT", "GhosttyImageLayer", "BELOW_TEXT"),
        new("IMAGE_LAYER_ABOVE_TEXT", "GhosttyImageLayer", "ABOVE_TEXT"),

        new("KITTY_IMAGE_DATA_ID", "GhosttyKittyGraphicsImageData", "ID"),
        new("KITTY_IMAGE_DATA_NUMBER", "GhosttyKittyGraphicsImageData", "NUMBER"),
        new("KITTY_IMAGE_DATA_WIDTH", "GhosttyKittyGraphicsImageData", "WIDTH"),
        new("KITTY_IMAGE_DATA_HEIGHT", "GhosttyKittyGraphicsImageData", "HEIGHT"),
        new("KITTY_IMAGE_DATA_FORMAT", "GhosttyKittyGraphicsImageData", "FORMAT"),
        new("KITTY_IMAGE_DATA_COMPRESSION", "GhosttyKittyGraphicsImageData", "COMPRESSION"),
        new("KITTY_IMAGE_DATA_PIXELS", "GhosttyKittyGraphicsImageData", "PIXELS"),
        new("KITTY_IMAGE_DATA_EXPECTED_LEN", "GhosttyKittyGraphicsImageData", "EXPECTED_LEN"),
        new("KITTY_IMAGE_DATA_GENERATION", "GhosttyKittyGraphicsImageData", "GENERATION"),

        new("KITTY_IMAGE_FORMAT_RGB", "GhosttyKittyImageFormat", "RGB"),
        new("KITTY_IMAGE_FORMAT_RGBA", "GhosttyKittyImageFormat", "RGBA"),
        new("KITTY_IMAGE_FORMAT_PNG", "GhosttyKittyImageFormat", "PNG"),
        new("KITTY_IMAGE_FORMAT_GRAY_ALPHA", "GhosttyKittyImageFormat", "GRAY_ALPHA"),
        new("KITTY_IMAGE_FORMAT_GRAY", "GhosttyKittyImageFormat", "GRAY"),
        new("KITTY_IMAGE_COMPRESSION_NONE", "GhosttyKittyImageCompression", "NONE"),

        new("SYS_OPT_DECODE_PNG", "GhosttySysOption", "DECODE_PNG"),
        new("BUILD_INFO_KITTY_GRAPHICS", "GhosttyBuildInfo", "KITTY_GRAPHICS"),

        new("ROW_DATA_CELLS", "GhosttyRenderStateRowData", "CELLS"),
        new("ROW_DATA_SELECTION", "GhosttyRenderStateRowData", "SELECTION"),
        new("ROW_DATA_RAW", "GhosttyRenderStateRowData", "RAW"),
        new("ROW_VIEWPORT_Y", "GhosttyRenderStateRowData", "VIEWPORT_Y"),
        // ghostty_row_get takes the raw row enum, a different type from the render state's.
        new("ROW_DATA_WRAP", "GhosttyRowData", "WRAP"),
        new("ROW_DATA_WRAP_CONTINUATION", "GhosttyRowData", "WRAP_CONTINUATION"),

        new("CELL_RAW", "GhosttyRenderStateRowCellsData", "RAW"),
        new("CELL_STYLE", "GhosttyRenderStateRowCellsData", "STYLE"),
        new("CELL_GRAPHEMES_LEN", "GhosttyRenderStateRowCellsData", "GRAPHEMES_LEN"),
        new("CELL_BG_COLOR", "GhosttyRenderStateRowCellsData", "BG_COLOR"),
        new("CELL_FG_COLOR", "GhosttyRenderStateRowCellsData", "FG_COLOR"),
        new("CELL_SELECTED", "GhosttyRenderStateRowCellsData", "SELECTED"),
        new("CELL_HAS_STYLING", "GhosttyRenderStateRowCellsData", "HAS_STYLING"),
        new("CELL_GRAPHEMES_UTF8", "GhosttyRenderStateRowCellsData", "GRAPHEMES_UTF8"),

        new("CD_WIDE", "GhosttyCellData", "WIDE"),

        new("WIDE_NARROW", "GhosttyCellWide", "NARROW"),
        new("WIDE_WIDE", "GhosttyCellWide", "WIDE"),
        new("WIDE_SPACER_TAIL", "GhosttyCellWide", "SPACER_TAIL"),
        new("WIDE_SPACER_HEAD", "GhosttyCellWide", "SPACER_HEAD"),

        new("SCROLL_TOP", "GhosttyTerminalScrollViewportTag", "TOP"),
        new("SCROLL_BOTTOM", "GhosttyTerminalScrollViewportTag", "BOTTOM"),
        new("SCROLL_DELTA", "GhosttyTerminalScrollViewportTag", "DELTA"),
        new("SCROLL_ROW", "GhosttyTerminalScrollViewportTag", "ROW"),
        new("SCROLL_DELTA_PROMPT", "GhosttyTerminalScrollViewportTag", "DELTA_PROMPT"),

        new("POINT_VIEWPORT", "GhosttyPointTag", "VIEWPORT"),
        new("POINT_SCREEN", "GhosttyPointTag", "SCREEN"),

        new("SEARCH_STATUS_RUNNING", "GhosttySearchStatus", "RUNNING"),
        new("SEARCH_STATUS_FEED_REQUIRED", "GhosttySearchStatus", "FEED_REQUIRED"),
        new("SEARCH_STATUS_COMPLETE", "GhosttySearchStatus", "COMPLETE"),

        new("SEARCH_DATA_STATUS", "GhosttySearchData", "STATUS"),
        new("SEARCH_DATA_NEEDLE", "GhosttySearchData", "NEEDLE"),
        new("SEARCH_DATA_TOTAL_MATCHES", "GhosttySearchData", "TOTAL_MATCHES"),
        new("SEARCH_DATA_SELECTED_INDEX", "GhosttySearchData", "SELECTED_INDEX"),
        new("SEARCH_DATA_SELECTED_MATCH", "GhosttySearchData", "SELECTED_MATCH"),
        new("SEARCH_DATA_MATCHES", "GhosttySearchData", "MATCHES"),
        new("SEARCH_DATA_VIEWPORT_MATCHES", "GhosttySearchData", "VIEWPORT_MATCHES"),
        new("SEARCH_DATA_SELECT_SCROLL", "GhosttySearchData", "SELECT_SCROLL"),

        new("SEARCH_OPT_NEEDLE", "GhosttySearchOption", "NEEDLE"),
        new("SEARCH_OPT_SELECT_SCROLL", "GhosttySearchOption", "SELECT_SCROLL"),

        new("SEARCH_SCROLL_IF_NEEDED", "GhosttySearchScroll", "IF_NEEDED"),
        new("SEARCH_SCROLL_NONE", "GhosttySearchScroll", "NONE"),


        new("MOUSE_ACTION_PRESS", "GhosttyMouseAction", "PRESS"),
        new("MOUSE_ACTION_RELEASE", "GhosttyMouseAction", "RELEASE"),
        new("MOUSE_ACTION_MOTION", "GhosttyMouseAction", "MOTION"),
        new("MOUSE_BUTTON_LEFT", "GhosttyMouseButton", "LEFT"),
        new("MOUSE_BUTTON_RIGHT", "GhosttyMouseButton", "RIGHT"),
        new("MOUSE_BUTTON_MIDDLE", "GhosttyMouseButton", "MIDDLE"),
        new("MOUSE_BUTTON_FOUR", "GhosttyMouseButton", "FOUR"),
        new("MOUSE_BUTTON_FIVE", "GhosttyMouseButton", "FIVE"),
        new("MOUSE_ENCODER_OPT_INVALID", "GhosttyMouseEncoderOption", "INVALID"),
        new("MOUSE_ENCODER_OPT_EVENT", "GhosttyMouseEncoderOption", "EVENT"),
        new("MOUSE_ENCODER_OPT_FORMAT", "GhosttyMouseEncoderOption", "FORMAT"),
        new("MOUSE_ENCODER_OPT_SIZE", "GhosttyMouseEncoderOption", "SIZE"),
        new("MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED", "GhosttyMouseEncoderOption", "ANY_BUTTON_PRESSED"),
        new("MOUSE_ENCODER_OPT_TRACK_LAST_CELL", "GhosttyMouseEncoderOption", "TRACK_LAST_CELL"),

        new("KEY_ACTION_RELEASE", "GhosttyKeyAction", "RELEASE"),
        new("KEY_ACTION_PRESS", "GhosttyKeyAction", "PRESS"),
        new("KEY_ACTION_REPEAT", "GhosttyKeyAction", "REPEAT"),
        new("FORMAT_PLAIN", "GhosttyFormatterFormat", "PLAIN"),
        new("FORMAT_VT", "GhosttyFormatterFormat", "VT"),
        new("FMT_OPT_EMIT", "GhosttyFormatterOption", "EMIT"),
        new("FMT_OPT_UNWRAP", "GhosttyFormatterOption", "UNWRAP"),
        new("FMT_OPT_TRIM", "GhosttyFormatterOption", "TRIM"),
        new("FMT_OPT_SELECTION", "GhosttyFormatterOption", "SELECTION"),
        new("FMT_OPT_EXTRAS", "GhosttyFormatterOption", "EXTRAS"),

        new("CURSOR_BAR", "GhosttyCursorStyle", "BAR"),
        new("CURSOR_BLOCK", "GhosttyCursorStyle", "BLOCK"),
        new("CURSOR_UNDERLINE", "GhosttyCursorStyle", "UNDERLINE"),
        new("CURSOR_BLOCK_HOLLOW", "GhosttyCursorStyle", "BLOCK_HOLLOW"),

        new("SNAPSHOT_DECODER_OPT_MAX_CONTINUATION_BYTES", "GhosttySnapshotDecoderOption", "MAX_CONTINUATION_BYTES"),
        new("SNAPSHOT_DECODER_OPT_KITTY_IMAGE_STORAGE_LIMIT", "GhosttySnapshotDecoderOption", "KITTY_IMAGE_STORAGE_LIMIT"),
        new("SNAPSHOT_DECODER_OPT_RETAIN_CONTINUATION", "GhosttySnapshotDecoderOption", "RETAIN_CONTINUATION"),
        new("SNAPSHOT_DECODER_OPT_COMPRESS_HISTORY", "GhosttySnapshotDecoderOption", "COMPRESS_HISTORY"),
    };

    /// <summary>GhosttyMods is a u16 bitmask alias, not an enum, so it has no manifest values.</summary>
    private static readonly string[] UnmappedConstants =
    {
        "MODS_SHIFT", "MODS_CTRL", "MODS_ALT", "MODS_SUPER", "MODS_CAPS_LOCK", "MODS_NUM_LOCK",
        // GhosttyStyleFlags is a bitmask alias like GhosttyMods: no manifest values.
        "STYLE_FLAG_BOLD", "STYLE_FLAG_ITALIC", "STYLE_FLAG_FAINT", "STYLE_FLAG_BLINK",
        "STYLE_FLAG_INVERSE", "STYLE_FLAG_INVISIBLE", "STYLE_FLAG_STRIKETHROUGH",
        "STYLE_FLAG_OVERLINE", "STYLE_UNDERLINE_SHIFT",
        // GhosttyKittyKeyFlags is a u8 bitmask alias; the kitty keyboard smoke pins the bits.
        "KITTY_KEY_DISAMBIGUATE", "KITTY_KEY_REPORT_EVENTS", "KITTY_KEY_REPORT_ALTERNATES",
        "KITTY_KEY_REPORT_ALL", "KITTY_KEY_REPORT_ASSOCIATED",
        // Formatter extra bits are a plain uint32 bitmask.
        "FMT_EXTRA_PALETTE", "FMT_EXTRA_MODES", "FMT_EXTRA_SCROLLING_REGION",
        "FMT_EXTRA_TABSTOPS", "FMT_EXTRA_PWD", "FMT_EXTRA_KEYBOARD", "FMT_EXTRA_CURSOR",
        "FMT_EXTRA_STYLE", "FMT_EXTRA_HYPERLINK", "FMT_EXTRA_PROTECTION",
        "FMT_EXTRA_KITTY_KEYBOARD", "FMT_EXTRA_CHARSETS",
    };

    private static void CheckConstants()
    {
        Section("option / enum constants");

        const BindingFlags flags = BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic;
        foreach (ConstMap map in Constants)
        {
            object? value = typeof(GhosttyNative).GetField(map.Clr, flags)?.GetRawConstantValue();
            int expected = _types.GetProperty(map.AbiEnum)
                .GetProperty("values").GetProperty(map.Value).GetInt32();
            Equal($"{map.Clr} == {map.AbiEnum}.{map.Value}", expected,
                value is null ? int.MinValue : Convert.ToInt32(value, CultureInfo.InvariantCulture));
        }
    }

    /// <summary>
    /// New structs or constants added to GhosttyNative.cs must come with a contract, otherwise
    /// they would silently escape the checks above.
    /// </summary>
    private static void CheckCoverage()
    {
        Section("declaration coverage");

        HashSet<Type> coveredStructs = Structs.Select(s => s.Clr).ToHashSet();
        foreach (Type nested in typeof(GhosttyNative)
            .GetNestedTypes(BindingFlags.Public | BindingFlags.NonPublic)
            .Where(t => t.IsValueType && !t.IsEnum))
            Check($"struct {nested.Name} has a contract", coveredStructs.Contains(nested));

        HashSet<string> coveredConstants = Constants.Select(c => c.Clr)
            .Concat(UnmappedConstants).ToHashSet(StringComparer.Ordinal);
        const BindingFlags flags = BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic;
        foreach (FieldInfo field in typeof(GhosttyNative).GetFields(flags)
            .Where(f => f.IsLiteral && f.FieldType == typeof(int)))
            Check($"const {field.Name} has a contract", coveredConstants.Contains(field.Name));
    }

    // ---------------- scrollback smoke ----------------

    /// <summary>Lines of output the smoke checks push through a terminal.</summary>
    private const int LineCount = 5_000;

    /// <summary>
    /// Rows the LF-only run occupies, recorded from the bundled DLL. A bare LF moves the
    /// cursor down without resetting the column, so those lines wrap and take more rows than
    /// there are lines; the number catches a fixture that quietly turns into a CRLF run.
    /// </summary>
    private const ulong LfOnlyRows = 5_486;

    /// <summary>
    /// Behavioural check for the two scrollback caps. The sections above only prove that the
    /// declarations match the manifest; this one drives a real terminal through the same
    /// P/Invoke surface the app uses, so a wrong option tag or a mis-shaped call fails here
    /// instead of quietly leaving the app's scrollback uncapped.
    /// </summary>
    private static void CheckScrollbackSmoke()
    {
        Section("scrollback smoke");

        ulong capped = ScrollbackRows(1_000, "\r\n");
        Check("row cap trims the history", capped < LineCount, $"kept {capped} of {LineCount}");
        Check("row cap keeps what it allows", capped > 100 && capped <= 1_000, $"kept {capped}");

        ulong unlimited = ScrollbackRows(ulong.MaxValue, "\r\n");
        Check("unlimited keeps every row", unlimited == LineCount + 1, $"kept {unlimited}");

        // Regression for line-ending handling: a bare LF moves the cursor down but leaves the
        // column where it was, so the same lines wrap and occupy more rows. A helper that
        // splits the stream on '\n' and counts entries as rows would miss all of these.
        ulong lfOnly = ScrollbackRows(ulong.MaxValue, "\n");
        Check("lf-only output wraps into more rows", lfOnly > LineCount + 1, $"kept {lfOnly}");
        Check("lf-only keeps its recorded row count", lfOnly == LfOnlyRows,
            $"kept {lfOnly}, expected {LfOnlyRows}");
    }

    // ---------------- mouse smoke ----------------

    /// <summary>
    /// Drives the mouse encoder through the same P/Invoke surface the app uses. The terminal
    /// is put into SGR mouse tracking mode and the encoder is told the grid, exactly as
    /// GuiCoreTerminalSession does before every event: without that size the encoder's screen is a
    /// single cell, every real position falls outside it, and it silently writes nothing -
    /// which is how mouse support could be dead while this smoke check still passed.
    /// </summary>
    private static unsafe void CheckMouseSmoke()
    {
        Section("mouse encoder smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        IntPtr encoder = IntPtr.Zero;
        IntPtr mouseEvent = IntPtr.Zero;
        try
        {
            byte[] modes = Encoding.ASCII.GetBytes("\u001b[?1000h\u001b[?1006h");
            fixed (byte* modePointer = modes)
                GhosttyNative.ghostty_terminal_vt_write(terminal, modePointer, (nuint)modes.Length);

            if (GhosttyNative.ghostty_mouse_encoder_new(IntPtr.Zero, out encoder) != GhosttyNative.SUCCESS ||
                GhosttyNative.ghostty_mouse_event_new(IntPtr.Zero, out mouseEvent) != GhosttyNative.SUCCESS)
            {
                Check("mouse encoder/event created", false);
                return;
            }

            Check("encoder follows terminal modes",
                GhosttyNative.ghostty_mouse_encoder_set_from_terminal(encoder, terminal)
                == GhosttyNative.SUCCESS);

            var size = new GhosttyNative.GhosttyMouseEncoderSize
            {
                Size = (ulong)sizeof(GhosttyNative.GhosttyMouseEncoderSize),
                ScreenWidth = 80,
                ScreenHeight = 24,
                CellWidth = 1,
                CellHeight = 1,
            };
            Check("encoder takes the grid size",
                GhosttyNative.ghostty_mouse_encoder_set(
                    encoder, GhosttyNative.MOUSE_ENCODER_OPT_SIZE, &size) == GhosttyNative.SUCCESS);

            Check("left press encodes SGR",
                EncodeMouse(encoder, mouseEvent, GhosttyNative.MOUSE_BUTTON_LEFT, 5, 5) == "\u001b[<0;6;6M");
            Check("wheel up encodes as button 4",
                EncodeMouse(encoder, mouseEvent, GhosttyNative.MOUSE_BUTTON_FOUR, 5, 5) == "\u001b[<64;6;6M");
        }
        finally
        {
            if (mouseEvent != IntPtr.Zero) GhosttyNative.ghostty_mouse_event_free(mouseEvent);
            if (encoder != IntPtr.Zero) GhosttyNative.ghostty_mouse_encoder_free(encoder);
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>Encodes one press and returns the bytes as text, or "" when nothing came out.</summary>
    private static unsafe string EncodeMouse(IntPtr encoder, IntPtr mouseEvent, int button, float x, float y)
    {
        GhosttyNative.ghostty_mouse_event_set_action(mouseEvent, GhosttyNative.MOUSE_ACTION_PRESS);
        GhosttyNative.ghostty_mouse_event_set_button(mouseEvent, button);
        GhosttyNative.ghostty_mouse_event_set_mods(mouseEvent, 0);
        GhosttyNative.ghostty_mouse_event_set_position(mouseEvent,
            new GhosttyNative.GhosttyMousePosition { X = x, Y = y });

        var buffer = new byte[128];
        fixed (byte* output = buffer)
        {
            int result = GhosttyNative.ghostty_mouse_encoder_encode(
                encoder, mouseEvent, output, (nuint)buffer.Length, out nuint written);
            return result == GhosttyNative.SUCCESS && written > 0
                ? Encoding.ASCII.GetString(buffer, 0, (int)written)
                : string.Empty;
        }
    }

    /// <summary>
    /// Exercises the search API end to end: needle, scan, match count, selection, viewport
    /// matches and grid-ref to viewport conversion (the find-bar highlight path).
    /// </summary>
    private static unsafe void CheckSearchSmoke()
    {
        Section("search smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        IntPtr search = IntPtr.Zero;
        try
        {
            Check("search created",
                GhosttyNative.ghostty_search_new(IntPtr.Zero, out search, terminal) == GhosttyNative.SUCCESS);

            byte[] payload = Encoding.ASCII.GetBytes("hello world\r\nhello again\r\n");
            fixed (byte* pointer = payload)
                GhosttyNative.ghostty_terminal_vt_write(terminal, pointer, (nuint)payload.Length);

            byte[] needle = Encoding.ASCII.GetBytes("hello");
            fixed (byte* pointer = needle)
            {
                var value = new GhosttyNative.GhosttyString
                {
                    Ptr = (IntPtr)pointer,
                    Len = (nuint)needle.Length,
                };
                Check("needle set",
                    GhosttyNative.ghostty_search_set(search, GhosttyNative.SEARCH_OPT_NEEDLE, &value)
                    == GhosttyNative.SUCCESS);
            }

            Check("search runs", GhosttyNative.ghostty_search_run(search) == GhosttyNative.SUCCESS);

            ulong total = 0;
            Check("two matches",
                GhosttyNative.ghostty_search_get(search, GhosttyNative.SEARCH_DATA_TOTAL_MATCHES, &total)
                == GhosttyNative.SUCCESS && total == 2, $"total {total}");

            Check("select next",
                GhosttyNative.ghostty_search_select_next(search)
                == GhosttyNative.SUCCESS);

            ulong index = 0;
            Check("selected index",
                GhosttyNative.ghostty_search_get(search, GhosttyNative.SEARCH_DATA_SELECTED_INDEX, &index)
                == GhosttyNative.SUCCESS, $"index {index}");

            var selected = new GhosttyNative.GhosttySelection();
            Check("selected match",
                GhosttyNative.ghostty_search_get(search, GhosttyNative.SEARCH_DATA_SELECTED_MATCH, &selected)
                == GhosttyNative.SUCCESS);

            var query = new GhosttyNative.GhosttySelectionBuffer();
            int queryResult = GhosttyNative.ghostty_search_get(
                search, GhosttyNative.SEARCH_DATA_VIEWPORT_MATCHES, &query);
            Check("viewport capacity reported",
                queryResult == GhosttyNative.OUT_OF_SPACE && query.Len > 0,
                $"result {queryResult} len {query.Len}");

            if (query.Len > 0)
            {
                var items = new GhosttyNative.GhosttySelection[(int)query.Len];
                fixed (GhosttyNative.GhosttySelection* pointer = items)
                {
                    var buffer = new GhosttyNative.GhosttySelectionBuffer
                    {
                        Ptr = (IntPtr)pointer,
                        Cap = query.Len,
                        Len = 0,
                    };
                    Check("viewport matches read",
                        GhosttyNative.ghostty_search_get(
                            search, GhosttyNative.SEARCH_DATA_VIEWPORT_MATCHES, &buffer)
                        == GhosttyNative.SUCCESS && buffer.Len > 0,
                        $"len {buffer.Len}");

                    if (buffer.Len > 0)
                    {
                        var coordinate = new GhosttyNative.GhosttyPointCoordinate();
                        Check("match grid ref converts to viewport",
                            GhosttyNative.ghostty_terminal_point_from_grid_ref(
                                terminal, in items[0].Start, GhosttyNative.POINT_VIEWPORT, &coordinate)
                            == GhosttyNative.SUCCESS,
                            $"x {coordinate.X} y {coordinate.Y}");
                    }
                }
            }

            Check("needle cleared",
                GhosttyNative.ghostty_search_set(search, GhosttyNative.SEARCH_OPT_NEEDLE, null)
                == GhosttyNative.SUCCESS);
        }
        finally
        {
            if (search != IntPtr.Zero) GhosttyNative.ghostty_search_free(search);
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// Verifies the bell effect option: a BEL byte written into the terminal has to reach
    /// the registered callback, which is what "bell-features" hangs off.
    /// </summary>
    private static unsafe void CheckBellSmoke()
    {
        Section("bell smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        int fired = 0;
        GhosttyNative.NotifyFn callback = (_, _) => fired++;
        try
        {
            IntPtr functionPointer = Marshal.GetFunctionPointerForDelegate(callback);
            Check("bell callback registered",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_BELL, (void*)functionPointer)
                == GhosttyNative.SUCCESS);

            byte[] bell = { 0x07 };
            fixed (byte* pointer = bell)
                GhosttyNative.ghostty_terminal_vt_write(terminal, pointer, (nuint)bell.Length);

            Check("BEL reaches the callback", fired == 1, $"fired {fired} time(s)");
            GC.KeepAlive(callback);
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// Reads the terminal's kitty keyboard protocol flags, -1 when the option is rejected.
    /// </summary>
    private static unsafe int KittyFlags(IntPtr terminal)
    {
        byte flags = 0;
        return GhosttyNative.ghostty_terminal_get(
            terminal, GhosttyNative.TDATA_KITTY_KEYBOARD_FLAGS, &flags) == GhosttyNative.SUCCESS
            ? flags
            : -1;
    }

    /// <summary>
    /// The KITTY_KEY_* constants describe GhosttyKittyKeyFlags, which the manifest only
    /// publishes as a u8 alias, so their bit positions are pinned here instead: "CSI &gt; flags u"
    /// is what a program sends to push the flags, and the terminal reports back exactly the
    /// bits it accepted. A constant that drifts from the protocol fails this section.
    /// </summary>
    private static unsafe void CheckKittyKeyboardSmoke()
    {
        Section("kitty keyboard smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        try
        {
            Check("flags start clear", KittyFlags(terminal) == 0, $"{KittyFlags(terminal)}");

            VtWrite(terminal, "\u001b[>1u");
            Check("disambiguate is bit 0", KittyFlags(terminal) == GhosttyNative.KITTY_KEY_DISAMBIGUATE,
                $"{KittyFlags(terminal)}");

            VtWrite(terminal, "\u001b[>3u");
            Check("report event types is bit 1",
                KittyFlags(terminal) ==
                (GhosttyNative.KITTY_KEY_DISAMBIGUATE | GhosttyNative.KITTY_KEY_REPORT_EVENTS),
                $"{KittyFlags(terminal)}");

            int all = GhosttyNative.KITTY_KEY_DISAMBIGUATE | GhosttyNative.KITTY_KEY_REPORT_EVENTS |
                GhosttyNative.KITTY_KEY_REPORT_ALTERNATES | GhosttyNative.KITTY_KEY_REPORT_ALL |
                GhosttyNative.KITTY_KEY_REPORT_ASSOCIATED;
            VtWrite(terminal, "\u001b[>31u");
            Check("all five flags fill a byte", KittyFlags(terminal) == all && all == 31,
                $"{KittyFlags(terminal)} of {all}");
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// "title-report": CSI 21 t has to stay silent while the option is off, and once it is on
    /// the terminal answers with the title it holds, as OSC "l". The reply goes into the pty,
    /// so this also pins the exact bytes the shell receives.
    /// </summary>
    private static unsafe void CheckTitleReportSmoke()
    {
        Section("title-report smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        var reply = new StringBuilder();
        GhosttyNative.WritePtyFn capture = (_, _, data, len) =>
        {
            if (len == 0) return;
            var buffer = new byte[(int)len];
            Marshal.Copy(data, buffer, 0, buffer.Length);
            reply.Append(Encoding.UTF8.GetString(buffer));
        };

        try
        {
            IntPtr functionPointer = Marshal.GetFunctionPointerForDelegate(capture);
            Check("write callback registered",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_WRITE_PTY, (void*)functionPointer)
                == GhosttyNative.SUCCESS);

            Feed(terminal, "\u001b]2;Gui Title\u001b\\");
            Feed(terminal, "\u001b[21t");
            Check("disabled report stays silent", reply.Length == 0,
                reply.Length == 0 ? "no output" : reply.ToString().Replace("\u001b", "ESC"));

            byte enabled = 1;
            Check("report option accepted",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_TITLE_REPORT, &enabled)
                == GhosttyNative.SUCCESS);

            Feed(terminal, "\u001b[21t");
            const string expected = "\u001b]lGui Title\u001b\\";
            Check("enabled report answers with OSC l", reply.ToString() == expected,
                reply.Length == 0 ? "no output" : reply.ToString().Replace("\u001b", "ESC"));

            GC.KeepAlive(capture);
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }

        static void Feed(IntPtr terminal, string text) => VtWrite(terminal, text);
    }

    /// <summary>Writes plain text into a terminal through the same entry point the app uses.</summary>
    private static unsafe void VtWrite(IntPtr terminal, string text)
    {
        byte[] bytes = Encoding.UTF8.GetBytes(text);
        fixed (byte* pointer = bytes)
            GhosttyNative.ghostty_terminal_vt_write(terminal, pointer, (nuint)bytes.Length);
    }

    /// <summary>
    /// "vt-xt-checksum-report": DECRQCRA stays silent until the option is enabled, then
    /// answers with the DEC checksum. "vt-xt-checksum-extension" changes the calculation,
    /// here by turning off the final negation.
    /// </summary>
    private static unsafe void CheckXtChecksumSmoke()
    {
        Section("XT checksum smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        var reply = new StringBuilder();
        GhosttyNative.WritePtyFn capture = (_, _, data, len) =>
        {
            if (len == 0) return;
            var buffer = new byte[(int)len];
            Marshal.Copy(data, buffer, 0, buffer.Length);
            reply.Append(Encoding.UTF8.GetString(buffer));
        };

        try
        {
            IntPtr capturePointer = Marshal.GetFunctionPointerForDelegate(capture);
            Check("write callback registered",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_WRITE_PTY, (void*)capturePointer)
                == GhosttyNative.SUCCESS);

            VtWrite(terminal, "A");
            VtWrite(terminal, "\u001b[1;1;1;1;1;1*y");
            Check("disabled report stays silent", reply.Length == 0,
                reply.Length == 0 ? "no output" : reply.ToString().Replace("\u001b", "ESC"));

            byte enabled = 1;
            Check("report option accepted",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_XT_CHECKSUM_REPORT, &enabled)
                == GhosttyNative.SUCCESS);

            VtWrite(terminal, "\u001b[1;1;1;1;1;1*y");
            Check("enabled report answers with the DEC checksum", reply.ToString() == "\u001bP1!~FFBF\u001b\\",
                reply.Length == 0 ? "no output" : reply.ToString().Replace("\u001b", "ESC"));
            reply.Clear();

            byte extension = 1; // Bit 1: don't negate the sum.
            Check("extension option accepted",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_XT_CHECKSUM_EXTENSION, &extension)
                == GhosttyNative.SUCCESS);

            VtWrite(terminal, "\u001b[1;1;1;1;1;1*y");
            Check("extension changes the calculation", reply.ToString() == "\u001bP1!~0041\u001b\\",
                reply.Length == 0 ? "no output" : reply.ToString().Replace("\u001b", "ESC"));

            GC.KeepAlive(capture);
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// "desktop-notifications": OSC 9 and OSC 777 reach the notification callback. OSC 9
    /// carries only a body; OSC 777 carries a title and a body.
    /// </summary>
    private static unsafe void CheckDesktopNotificationSmoke()
    {
        Section("desktop notification smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        int calls = 0;
        string title = string.Empty;
        string body = string.Empty;
        GhosttyNative.DesktopNotificationFn notify = (_, _, request) =>
        {
            var value = *(GhosttyNative.GhosttyTerminalDesktopNotification*)request;
            calls++;
            title = Text(value.Title);
            body = Text(value.Body);
        };

        try
        {
            IntPtr pointer = Marshal.GetFunctionPointerForDelegate(notify);
            Check("notification callback registered",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_DESKTOP_NOTIFICATION, (void*)pointer)
                == GhosttyNative.SUCCESS);

            VtWrite(terminal, "\u001b]9;Hello world\u001b\\");
            Check("OSC 9 reaches the callback", calls == 1 && title.Length == 0 && body == "Hello world",
                $"calls={calls} title='{title}' body='{body}'");

            VtWrite(terminal, "\u001b]777;notify;Title;Body\u001b\\");
            Check("OSC 777 carries the title", calls == 2 && title == "Title" && body == "Body",
                $"calls={calls} title='{title}' body='{body}'");

            GC.KeepAlive(notify);
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }

        static string Text(GhosttyNative.GhosttyString value) =>
            value.Ptr == IntPtr.Zero || value.Len == 0
                ? string.Empty
                : Marshal.PtrToStringUTF8(value.Ptr, (int)value.Len) ?? string.Empty;
    }

    /// <summary>
    /// "vt-window-resize-allowed": CSI 8 ; rows ; columns t reaches the resize callback with
    /// the grid size packed in the union arm the app reads.
    /// </summary>
    private static unsafe void CheckResizeWindowSmoke()
    {
        Section("resize window smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        int rows = -1, columns = -1, calls = 0;
        GhosttyNative.ResizeWindowFn resize = (_, _, request) =>
        {
            var value = *(GhosttyNative.GhosttyTerminalResizeWindow*)request;
            calls++;
            rows = value.Rows;
            columns = value.Columns;
        };

        try
        {
            IntPtr pointer = Marshal.GetFunctionPointerForDelegate(resize);
            Check("resize callback registered",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_RESIZE_WINDOW, (void*)pointer)
                == GhosttyNative.SUCCESS);

            VtWrite(terminal, "\u001b[8;30;100t");
            Check("CSI 8 t reaches the callback", calls == 1 && rows == 30 && columns == 100,
                $"calls={calls} rows={rows} columns={columns}");

            GC.KeepAlive(resize);
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// "enquiry-response": ENQ (0x05) stays silent while the response is empty and writes the
    /// configured bytes back otherwise. The answer arrives through the write-PTY callback,
    /// which is where the app's terminals receive it.
    /// </summary>
    private static unsafe void CheckEnquirySmoke()
    {
        Section("enquiry smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        var reply = new StringBuilder();
        GhosttyNative.WritePtyFn capture = (_, _, data, len) =>
        {
            if (len == 0) return;
            var buffer = new byte[(int)len];
            Marshal.Copy(data, buffer, 0, buffer.Length);
            reply.Append(Encoding.UTF8.GetString(buffer));
        };

        byte[] response = Array.Empty<byte>();
        GCHandle pin = default;
        GhosttyNative.EnquiryFn enquiry = (_, _) => pin.IsAllocated
            ? new GhosttyNative.GhosttyString
            {
                Ptr = pin.AddrOfPinnedObject(),
                Len = (nuint)response.Length,
            }
            : default;

        try
        {
            IntPtr capturePointer = Marshal.GetFunctionPointerForDelegate(capture);
            IntPtr enquiryPointer = Marshal.GetFunctionPointerForDelegate(enquiry);
            Check("callbacks registered",
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_WRITE_PTY, (void*)capturePointer)
                == GhosttyNative.SUCCESS &&
                GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_ENQUIRY, (void*)enquiryPointer)
                == GhosttyNative.SUCCESS);

            VtWrite(terminal, "\u0005");
            Check("empty response stays silent", reply.Length == 0,
                reply.Length == 0 ? "no output" : reply.ToString());

            response = Encoding.UTF8.GetBytes("gui");
            pin = GCHandle.Alloc(response, GCHandleType.Pinned);
            VtWrite(terminal, "\u0005");
            Check("configured response reaches the pty", reply.ToString() == "gui",
                reply.Length == 0 ? "no output" : reply.ToString());

            GC.KeepAlive(capture);
            GC.KeepAlive(enquiry);
        }
        finally
        {
            if (pin.IsAllocated) pin.Free();
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// Feeds <see cref="LineCount"/> lines through a fresh terminal and reports how many rows
    /// it kept. The byte cap is lifted so only the row cap is measured.
    /// </summary>
    private static unsafe ulong ScrollbackRows(ulong lineCap, string lineEnding)
    {
        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
            throw new InvalidOperationException("ghostty_terminal_new failed");

        try
        {
            nuint bytes = 50_000_000;
            GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_SCROLLBACK_MAX_BYTES, &bytes);
            nuint lines = (nuint)lineCap;
            GhosttyNative.ghostty_terminal_set(terminal, GhosttyNative.OPT_SCROLLBACK_MAX_LINES, &lines);

            var text = new StringBuilder(64 * LineCount);
            for (int i = 0; i < LineCount; i++) text.Append("row ").Append(i).Append(lineEnding);
            byte[] payload = Encoding.ASCII.GetBytes(text.ToString());
            fixed (byte* pointer = payload)
                GhosttyNative.ghostty_terminal_vt_write(terminal, pointer, (nuint)payload.Length);

            GhosttyNative.GhosttyTerminalScrollbar state;
            if (GhosttyNative.ghostty_terminal_get(terminal, GhosttyNative.TDATA_SCROLLBAR, &state) != GhosttyNative.SUCCESS)
                throw new InvalidOperationException("ghostty_terminal_get(SCROLLBAR) failed");
            return state.Total;
        }
        finally
        {
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// End-to-end Kitty graphics check: a raw RGB image travels through the same APC stream
    /// the app feeds to libghostty-vt, then is read back through the render state's image
    /// iterator and from the image storage.
    /// </summary>
    private static unsafe void CheckKittyGraphicsSmoke()
    {
        Section("kitty graphics smoke");

        byte compiled = 0;
        Check("kitty graphics compiled in",
            GhosttyNative.ghostty_build_info(GhosttyNative.BUILD_INFO_KITTY_GRAPHICS, &compiled)
                == GhosttyNative.SUCCESS && compiled != 0);
        if (compiled == 0) return;

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 80, 24) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        IntPtr state = IntPtr.Zero;
        IntPtr iterator = IntPtr.Zero;
        try
        {
            ulong limit = 10_000_000;
            Check("storage limit accepted",
                GhosttyNative.ghostty_terminal_set(
                    terminal, GhosttyNative.OPT_KITTY_IMAGE_STORAGE_LIMIT, &limit) == GhosttyNative.SUCCESS);
            Check("cell metrics accepted",
                GhosttyNative.ghostty_terminal_resize(terminal, 80, 24, 8, 16) == GhosttyNative.SUCCESS);

            // 2x2 RGB displayed over two columns and rows; red, green, blue, white.
            VtWrite(terminal, "\u001b_Ga=T,f=24,s=2,v=2,i=1,c=2,r=2;/wAAAP8AAAD/////\u001b\\");

            Check("render state created",
                GhosttyNative.ghostty_render_state_new(IntPtr.Zero, out state) == GhosttyNative.SUCCESS);
            Check("render state updated",
                GhosttyNative.ghostty_render_state_update(state, terminal) == GhosttyNative.SUCCESS);

            ulong generation = 0;
            Check("placement generation readable",
                GhosttyNative.ghostty_render_state_get(
                    state, GhosttyNative.RS_IMAGE_PLACEMENTS_GENERATION, &generation)
                == GhosttyNative.SUCCESS && generation != 0, $"generation {generation}");

            Check("image iterator created",
                GhosttyNative.ghostty_render_state_image_iterator_new(IntPtr.Zero, out iterator)
                == GhosttyNative.SUCCESS);
            Check("image iterator bound",
                GhosttyNative.ghostty_render_state_get(
                    state, GhosttyNative.RS_IMAGE_ITERATOR, &iterator) == GhosttyNative.SUCCESS);

            if (Check("image placement exists",
                    GhosttyNative.ghostty_render_state_image_iterator_next(iterator)))
            {
                int protocol = -1, layer = -1, col = -1, row = -1;
                uint imageId = 0, pixelWidth = 0, pixelHeight = 0;
                uint sourceX = 0, sourceY = 0, sourceWidth = 0, sourceHeight = 0;

                Check("placement protocol is kitty",
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_PROTOCOL, &protocol) == GhosttyNative.SUCCESS &&
                    protocol == GhosttyNative.IMAGE_PROTOCOL_KITTY, $"protocol {protocol}");
                Check("placement image id",
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_ID, &imageId) == GhosttyNative.SUCCESS &&
                    imageId == 1, $"id {imageId}");
                Check("placement layer",
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_LAYER, &layer) == GhosttyNative.SUCCESS &&
                    layer >= GhosttyNative.IMAGE_LAYER_BELOW_BACKGROUND &&
                    layer <= GhosttyNative.IMAGE_LAYER_ABOVE_TEXT, $"layer {layer}");
                Check("placement cell",
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_VIEWPORT_COL, &col) == GhosttyNative.SUCCESS &&
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_VIEWPORT_ROW, &row) == GhosttyNative.SUCCESS &&
                    col == 0 && row == 0, $"col {col} row {row}");
                Check("placement pixel size",
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_PIXEL_WIDTH, &pixelWidth) == GhosttyNative.SUCCESS &&
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_PIXEL_HEIGHT, &pixelHeight) == GhosttyNative.SUCCESS &&
                    pixelWidth == 16 && pixelHeight == 32, $"{pixelWidth}x{pixelHeight}");
                Check("placement source rect",
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_SOURCE_X, &sourceX) == GhosttyNative.SUCCESS &&
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_SOURCE_Y, &sourceY) == GhosttyNative.SUCCESS &&
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_SOURCE_WIDTH, &sourceWidth) == GhosttyNative.SUCCESS &&
                    GhosttyNative.ghostty_render_state_image_get(
                        iterator, GhosttyNative.RENDER_IMAGE_SOURCE_HEIGHT, &sourceHeight) == GhosttyNative.SUCCESS &&
                    sourceX == 0 && sourceY == 0 && sourceWidth == 2 && sourceHeight == 2,
                    $"{sourceX},{sourceY} {sourceWidth}x{sourceHeight}");
            }
            Check("no second placement",
                !GhosttyNative.ghostty_render_state_image_iterator_next(iterator));

            IntPtr graphics = IntPtr.Zero;
            Check("graphics storage readable",
                GhosttyNative.ghostty_terminal_get(
                    terminal, GhosttyNative.TDATA_KITTY_GRAPHICS, &graphics) == GhosttyNative.SUCCESS &&
                graphics != IntPtr.Zero);
            if (graphics != IntPtr.Zero)
            {
                ulong nextFrame = 0;
                Check("animation tick reports no playback",
                    GhosttyNative.ghostty_kitty_graphics_animation_tick(graphics, 0, &nextFrame)
                    == GhosttyNative.NO_VALUE, $"next {nextFrame}");
            }

            IntPtr image = graphics == IntPtr.Zero
                ? IntPtr.Zero
                : GhosttyNative.ghostty_kitty_graphics_image(graphics, 1);
            Check("image lookup", image != IntPtr.Zero);

            if (image != IntPtr.Zero)
            {
                uint width = 0, height = 0;
                int format = -1;
                IntPtr pixels = IntPtr.Zero;
                nuint length = 0;

                Check("image width",
                    GhosttyNative.ghostty_kitty_graphics_image_get(
                        image, GhosttyNative.KITTY_IMAGE_DATA_WIDTH, &width) == GhosttyNative.SUCCESS &&
                    width == 2, $"{width}");
                Check("image height",
                    GhosttyNative.ghostty_kitty_graphics_image_get(
                        image, GhosttyNative.KITTY_IMAGE_DATA_HEIGHT, &height) == GhosttyNative.SUCCESS &&
                    height == 2, $"{height}");
                Check("image format is RGB",
                    GhosttyNative.ghostty_kitty_graphics_image_get(
                        image, GhosttyNative.KITTY_IMAGE_DATA_FORMAT, &format) == GhosttyNative.SUCCESS &&
                    format == GhosttyNative.KITTY_IMAGE_FORMAT_RGB, $"format {format}");
                Check("image pixels readable",
                    GhosttyNative.ghostty_kitty_graphics_image_get(
                        image, GhosttyNative.KITTY_IMAGE_DATA_PIXELS, &pixels) == GhosttyNative.SUCCESS &&
                    GhosttyNative.ghostty_kitty_graphics_image_get(
                        image, GhosttyNative.KITTY_IMAGE_DATA_EXPECTED_LEN, &length) == GhosttyNative.SUCCESS &&
                    pixels != IntPtr.Zero && length == 12, $"length {length}");

                if (pixels != IntPtr.Zero && length >= 12)
                {
                    var data = new byte[12];
                    Marshal.Copy(pixels, data, 0, data.Length);
                    Check("image pixels are red/green/blue/white",
                        data[0] == 255 && data[1] == 0 && data[2] == 0 &&
                        data[3] == 0 && data[4] == 255 && data[5] == 0 &&
                        data[6] == 0 && data[7] == 0 && data[8] == 255 &&
                        data[9] == 255 && data[10] == 255 && data[11] == 255);
                }
            }
        }
        finally
        {
            if (iterator != IntPtr.Zero)
                GhosttyNative.ghostty_render_state_image_iterator_free(iterator);
            if (state != IntPtr.Zero) GhosttyNative.ghostty_render_state_free(state);
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    /// <summary>
    /// Drives the snapshot encoder/decoder through the same P/Invoke surface the app uses for
    /// "window-save-state": history written before the encode must come back after the decode.
    /// </summary>
    private static unsafe void CheckSnapshotSmoke()
    {
        Section("snapshot smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr terminal, 40, 8) != GhosttyNative.SUCCESS)
        {
            Check("terminal created", false);
            return;
        }

        IntPtr buffer = IntPtr.Zero;
        IntPtr decoder = IntPtr.Zero;
        IntPtr restored = IntPtr.Zero;
        nuint length = 0;
        try
        {
            var text = new StringBuilder();
            for (int i = 0; i < 50; i++) text.Append("line ").Append(i).Append("\r\n");
            byte[] payload = Encoding.ASCII.GetBytes(text.ToString());
            fixed (byte* pointer = payload)
                GhosttyNative.ghostty_terminal_vt_write(terminal, pointer, (nuint)payload.Length);

            GhosttyNative.GhosttyTerminalScrollbar before;
            if (GhosttyNative.ghostty_terminal_get(terminal, GhosttyNative.TDATA_SCROLLBAR, &before) != GhosttyNative.SUCCESS)
                throw new InvalidOperationException("ghostty_terminal_get(SCROLLBAR) failed");

            int encode = GhosttyNative.ghostty_snapshot_encode_alloc(
                terminal, IntPtr.Zero, out buffer, out length);
            Check("encode succeeds", encode == GhosttyNative.SUCCESS && length > 0,
                $"result={encode} bytes={length}");

            if (encode == GhosttyNative.SUCCESS && buffer != IntPtr.Zero && length > 0)
            {
                if (GhosttyNative.ghostty_snapshot_decoder_new_buf(
                        IntPtr.Zero, out decoder, (byte*)buffer, length) != GhosttyNative.SUCCESS)
                    throw new InvalidOperationException("snapshot decoder could not be created");

                bool compress = true;
                Check("decoder accepts compress_history",
                    GhosttyNative.ghostty_snapshot_decoder_set(
                        decoder, GhosttyNative.SNAPSHOT_DECODER_OPT_COMPRESS_HISTORY, &compress) ==
                    GhosttyNative.SUCCESS);

                int decode = GhosttyNative.ghostty_snapshot_decoder_decode(decoder, out restored);
                Check("decode succeeds", decode == GhosttyNative.SUCCESS && restored != IntPtr.Zero,
                    $"result={decode}");

                if (restored != IntPtr.Zero)
                {
                    ushort cols = 0, rows = 0;
                    GhosttyNative.ghostty_terminal_get(restored, GhosttyNative.TDATA_COLS, &cols);
                    GhosttyNative.ghostty_terminal_get(restored, GhosttyNative.TDATA_ROWS, &rows);
                    Check("restored grid matches", cols == 40 && rows == 8, $"{cols}x{rows}");

                    GhosttyNative.GhosttyTerminalScrollbar after;
                    if (GhosttyNative.ghostty_terminal_get(restored, GhosttyNative.TDATA_SCROLLBAR, &after) == GhosttyNative.SUCCESS)
                        Check("scrollback comes back", after.Total == before.Total,
                            $"{after.Total} of {before.Total}");
                }
            }
        }
        finally
        {
            if (restored != IntPtr.Zero) GhosttyNative.ghostty_terminal_free(restored);
            if (decoder != IntPtr.Zero) GhosttyNative.ghostty_snapshot_decoder_free(decoder);
            if (buffer != IntPtr.Zero) GhosttyNative.ghostty_free(IntPtr.Zero, buffer, length);
            GhosttyNative.ghostty_terminal_free(terminal);
        }
    }

    // ---------------- restore text ----------------

    /// <summary>
    /// The VT text that recreates a saved snapshot must not carry the saved palette. The
    /// formatter's default extras write OSC 4 for all 256 entries, and a terminal keeps an
    /// OSC 4 palette as a program's own change that a later theme switch does not replace,
    /// so a restored pane kept the colors of the theme it was saved under: the history hint
    /// stayed default grey next to a new tab's themed hint after a dark-theme switch.
    /// </summary>
    private static unsafe void CheckRestoreTextSmoke()
    {
        Section("restore text smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr source, 40, 8) != GhosttyNative.SUCCESS ||
            GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr destination, 40, 8) != GhosttyNative.SUCCESS)
        {
            Check("terminals created", false);
            return;
        }

        IntPtr formatter = IntPtr.Zero;
        IntPtr state = IntPtr.Zero;
        IntPtr iterator = IntPtr.Zero;
        IntPtr cells = IntPtr.Zero;
        try
        {
            // The saved terminal ran under one palette; the terminal that receives the
            // restore text has another, which is what a theme switch produces.
            var savedPalette = new Rgb[256];
            GhosttyNative.PaletteDefault(savedPalette);
            savedPalette[238] = new Rgb(86, 92, 115);
            var livePalette = new Rgb[256];
            GhosttyNative.PaletteDefault(livePalette);
            livePalette[238] = new Rgb(200, 10, 10);
            fixed (Rgb* palette = savedPalette)
                GhosttyNative.ghostty_terminal_set(source, GhosttyNative.OPT_COLOR_PALETTE, palette);
            fixed (Rgb* palette = livePalette)
                GhosttyNative.ghostty_terminal_set(destination, GhosttyNative.OPT_COLOR_PALETTE, palette);

            byte[] hint = Encoding.ASCII.GetBytes("\x1b[38;5;238mgit");
            fixed (byte* pointer = hint)
                GhosttyNative.ghostty_terminal_vt_write(source, pointer, (nuint)hint.Length);

            if (GhosttyNative.ghostty_formatter_terminal_new(IntPtr.Zero, out formatter, source) != GhosttyNative.SUCCESS)
            {
                Check("formatter created", false);
                return;
            }
            int emit = GhosttyNative.FORMAT_VT;
            GhosttyNative.ghostty_formatter_set(formatter, GhosttyNative.FMT_OPT_EMIT, &emit);
            uint extras = GhosttyNative.FMT_EXTRAS_RESTORE;
            GhosttyNative.ghostty_formatter_set(formatter, GhosttyNative.FMT_OPT_EXTRAS, &extras);

            GhosttyNative.ghostty_formatter_format_buf(formatter, null, 0, out nuint needed);
            var buffer = new byte[(int)Math.Max(needed, 1u)];
            int format;
            fixed (byte* pointer = buffer)
                format = GhosttyNative.ghostty_formatter_format_buf(formatter, pointer, (nuint)buffer.Length, out needed);
            if (format != GhosttyNative.SUCCESS)
            {
                Check("format succeeds", false, $"result={format}");
                return;
            }

            string text = Encoding.UTF8.GetString(buffer, 0, (int)needed);
            Check("restore text keeps the cell's palette index", text.Contains("\x1b[38;5;238m", StringComparison.Ordinal));
            Check("restore text does not redefine the palette", !text.Contains("\x1b]4;", StringComparison.Ordinal));

            byte[] restore = Encoding.UTF8.GetBytes(text);
            fixed (byte* pointer = restore)
                GhosttyNative.ghostty_terminal_vt_write(destination, pointer, (nuint)restore.Length);

            Rgb fg = default;
            bool read = false;
            if (GhosttyNative.ghostty_render_state_new(IntPtr.Zero, out state) == GhosttyNative.SUCCESS)
            {
                GhosttyNative.ghostty_render_state_update(state, destination);
                GhosttyNative.ghostty_render_state_row_iterator_new(IntPtr.Zero, out iterator);
                GhosttyNative.ghostty_render_state_row_cells_new(IntPtr.Zero, out cells);
                GhosttyNative.ghostty_render_state_get(state, GhosttyNative.RS_ROW_ITERATOR, &iterator);
                while (GhosttyNative.ghostty_render_state_row_iterator_next(iterator))
                {
                    int viewportY = 0;
                    GhosttyNative.ghostty_render_state_row_get(iterator, GhosttyNative.ROW_VIEWPORT_Y, &viewportY);
                    if (viewportY != 0) continue;
                    GhosttyNative.ghostty_render_state_row_get(iterator, GhosttyNative.ROW_DATA_CELLS, &cells);
                    if (GhosttyNative.ghostty_render_state_row_cells_next(cells))
                    {
                        read = GhosttyNative.ghostty_render_state_row_cells_get(
                            cells, GhosttyNative.CELL_FG_COLOR, &fg) == GhosttyNative.SUCCESS;
                    }
                    break;
                }
            }

            Check("restored cell reads its foreground", read);
            Check("restored indexed color follows the live palette",
                read && fg == new Rgb(200, 10, 10),
                read ? $"got {fg.R},{fg.G},{fg.B}" : "no color");
        }
        finally
        {
            if (cells != IntPtr.Zero) GhosttyNative.ghostty_render_state_row_cells_free(cells);
            if (iterator != IntPtr.Zero) GhosttyNative.ghostty_render_state_row_iterator_free(iterator);
            if (state != IntPtr.Zero) GhosttyNative.ghostty_render_state_free(state);
            if (formatter != IntPtr.Zero) GhosttyNative.ghostty_formatter_free(formatter);
            GhosttyNative.ghostty_terminal_free(destination);
            GhosttyNative.ghostty_terminal_free(source);
        }
    }

    /// <summary>
    /// A soft-wrapped line saved in a snapshot must stay soft-wrapped after restore: the VT
    /// text has to keep both halves on one logical line so replaying it sets the WRAP flags
    /// again, otherwise links split by the wrap stop matching in a restored session.
    /// </summary>
    private static unsafe void CheckRestoreWrapSmoke()
    {
        Section("restore wrap smoke");

        if (GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr source, 40, 8) != GhosttyNative.SUCCESS ||
            GhosttyNative.ghostty_terminal_new(IntPtr.Zero, out IntPtr destination, 40, 8) != GhosttyNative.SUCCESS)
        {
            Check("terminals created", false);
            return;
        }

        IntPtr buffer = IntPtr.Zero;
        nuint length = 0;
        IntPtr state = IntPtr.Zero;
        IntPtr iterator = IntPtr.Zero;
        IntPtr cells = IntPtr.Zero;
        try
        {
            const string path = "C:/Users/shizeng/dev/image-v/windows/artifacts/copy-path-icon-compare.png";
            byte[] payload = Encoding.ASCII.GetBytes("PS X:> " + path);
            fixed (byte* pointer = payload)
                GhosttyNative.ghostty_terminal_vt_write(source, pointer, (nuint)payload.Length);

            if (GhosttyNative.ghostty_snapshot_encode_alloc(source, IntPtr.Zero, out buffer, out length) !=
                    GhosttyNative.SUCCESS ||
                buffer == IntPtr.Zero || length == 0)
            {
                Check("snapshot encoded", false);
                return;
            }

            var snapshot = new byte[(int)length];
            Marshal.Copy(buffer, snapshot, 0, snapshot.Length);
            string? restoreText = SnapshotVt.Format(snapshot);
            Check("restore text formatted", !string.IsNullOrEmpty(restoreText));
            if (string.IsNullOrEmpty(restoreText)) return;

            byte[] restore = Encoding.UTF8.GetBytes(restoreText);
            fixed (byte* pointer = restore)
                GhosttyNative.ghostty_terminal_vt_write(destination, pointer, (nuint)restore.Length);

            bool row0Wraps = false;
            bool row1Continues = false;
            var text = new StringBuilder();
            if (GhosttyNative.ghostty_render_state_new(IntPtr.Zero, out state) == GhosttyNative.SUCCESS)
            {
                GhosttyNative.ghostty_render_state_update(state, destination);
                GhosttyNative.ghostty_render_state_row_iterator_new(IntPtr.Zero, out iterator);
                GhosttyNative.ghostty_render_state_row_cells_new(IntPtr.Zero, out cells);
                GhosttyNative.ghostty_render_state_get(state, GhosttyNative.RS_ROW_ITERATOR, &iterator);
                while (GhosttyNative.ghostty_render_state_row_iterator_next(iterator))
                {
                    int y = 0;
                    GhosttyNative.ghostty_render_state_row_get(iterator, GhosttyNative.ROW_VIEWPORT_Y, &y);
                    if (y > 1) break;

                    ulong raw = 0;
                    if (GhosttyNative.ghostty_render_state_row_get(
                            iterator, GhosttyNative.ROW_DATA_RAW, &raw) == GhosttyNative.SUCCESS)
                    {
                        byte wrap = 0, continuation = 0;
                        GhosttyNative.ghostty_row_get(raw, GhosttyNative.ROW_DATA_WRAP, &wrap);
                        GhosttyNative.ghostty_row_get(raw, GhosttyNative.ROW_DATA_WRAP_CONTINUATION, &continuation);
                        if (y == 0) row0Wraps = wrap != 0;
                        else row1Continues = continuation != 0;
                    }

                    if (GhosttyNative.ghostty_render_state_row_get(
                            iterator, GhosttyNative.ROW_DATA_CELLS, &cells) == GhosttyNative.SUCCESS)
                    {
                        while (GhosttyNative.ghostty_render_state_row_cells_next(cells))
                            text.Append(CellText.Read(cells));
                    }
                }
            }

            Check("restored row keeps its wrap flag", row0Wraps);
            Check("restored continuation row stays a continuation", row1Continues);
            Check("restored text keeps the whole path", text.ToString().Contains(path, StringComparison.Ordinal));
        }
        finally
        {
            if (cells != IntPtr.Zero) GhosttyNative.ghostty_render_state_row_cells_free(cells);
            if (iterator != IntPtr.Zero) GhosttyNative.ghostty_render_state_row_iterator_free(iterator);
            if (state != IntPtr.Zero) GhosttyNative.ghostty_render_state_free(state);
            if (buffer != IntPtr.Zero) GhosttyNative.ghostty_free(IntPtr.Zero, buffer, length);
            GhosttyNative.ghostty_terminal_free(destination);
            GhosttyNative.ghostty_terminal_free(source);
        }
    }

    /// <summary>
    /// A session only touches the platform through its injected services: shell lookup, PTY
    /// start/resize/write/current-directory/executable, clipboard and disposal.
    /// </summary>
    private static void CheckPlatformInjectionSmoke()
    {
        Section("platform injection smoke");

        // Regression: GuiCoreNative must load guicore.dll and run sessions even though this
        // process already claimed Gui.Core's single DllImportResolver slot above.
        Check("guicore native library loads under the pre-registered host resolver",
            GuiCoreNative.gui_core_abi_version() == GuiCoreConstants.AbiVersion);

        var platform = new FakePlatform();
        using var session = new GuiCoreTerminalSession(platform);
        session.Post = action => action();

        bool started = session.Start(string.Empty, @"C:\work", 80, 24, new CellMetrics(8, 16), null,
            "xterm-256color", "hello", "none", ShellIntegrationFeatures.Default);
        FakePty? pty = platform.Pty.Last;
        Check("session starts through injected pty factory", started && pty is not null);
        Check("default shell comes from injected shell catalog", pty?.StartedCommand == "fake-shell",
            pty?.StartedCommand ?? "(none)");
        Check("pty is sized to the pane grid", pty is { ResizedCols: 80, ResizedRows: 24 });
        Check("initial input is written to the pty",
            pty is not null && Encoding.UTF8.GetString(pty.Written.ToArray()) == "hello");

        pty!.HasChildProcesses = true;
        Check("current directory reads through the injected pty",
            session.CurrentDirectory(out string directory) && directory == @"C:\fake\cwd", directory);
        Check("shell executable reads through the injected pty",
            session.ShellExecutable() == @"C:\fake\shell.exe");
        Check("command-running follows the injected pty", session.CommandRunning);

        pty.Emit(Encoding.ASCII.GetBytes("\x1b]52;c;SGVsbG8=\x07"));
        Check("OSC 52 write reaches the injected clipboard",
            platform.Clipboard.LastWrite == "Hello", platform.Clipboard.LastWrite ?? "(none)");

        session.Dispose();
        Check("disposing the session disposes the injected pty", pty.Disposed);
    }

    private sealed class FakePlatform : ITerminalPlatform
    {
        public FakePtyFactory Pty { get; } = new();
        public FakeClipboard Clipboard { get; } = new();
        public FakePngDecoder PngDecoder { get; } = new();
        public FakeShellCatalog Shells { get; } = new();
        public FakeLauncher Launcher { get; } = new();
        public FakeIcons Icons { get; } = new();
        public FakeGlobalHotkeys GlobalHotkeys { get; } = new();
        public FakeCrashDumps CrashDumps { get; } = new();
        public FakeSystemAppearance SystemAppearance { get; } = new();

        IPtyFactory ITerminalPlatform.PtyFactory => Pty;
        ITerminalClipboard ITerminalPlatform.Clipboard => Clipboard;
        IPngDecoder ITerminalPlatform.PngDecoder => PngDecoder;
        IShellCatalog ITerminalPlatform.Shells => Shells;
        IFileLauncher ITerminalPlatform.Launcher => Launcher;
        IShellIconProvider ITerminalPlatform.Icons => Icons;
        IGlobalHotkeyRegistry ITerminalPlatform.GlobalHotkeys => GlobalHotkeys;
        ICrashDumpService ITerminalPlatform.CrashDumps => CrashDumps;
        ISystemAppearance ITerminalPlatform.SystemAppearance => SystemAppearance;
    }

    private sealed class FakeShellCatalog : IShellCatalog
    {
        public string DefaultShellPath() => "fake-shell";
        public string PreferredShellPath(string command) => "fake-shell";
        public string PreferGitBash(string command) => command;
    }

    private sealed class FakePtyFactory : IPtyFactory
    {
        public FakePty? Last { get; private set; }

        public IPtyProcess Start(string commandLine, short cols, short rows, string? workingDirectory,
            IReadOnlyList<(string Name, string Value)>? environment, string term, bool inheritCursor)
        {
            Last = new FakePty(commandLine);
            return Last;
        }
    }

    private sealed class FakePty : IPtyProcess
    {
        public FakePty(string command) => StartedCommand = command;

        public string StartedCommand { get; }
        public List<byte> Written { get; } = new();
        public short ResizedCols { get; private set; }
        public short ResizedRows { get; private set; }
        public bool Disposed { get; private set; }
        public bool HasChildProcesses { get; set; }
        public int ProcessId => 4242;
        public int ExitCode => 0;
        public TimeSpan Runtime => TimeSpan.FromMilliseconds(10);

        public event Action<byte[], int>? OutputReceived;
        public event Action? Exited;
        public event Action? ProcessExited;

        public void BeginRead()
        {
        }

        public void Write(ReadOnlySpan<byte> data)
        {
            for (int i = 0; i < data.Length; i++) Written.Add(data[i]);
        }

        public void Resize(short cols, short rows)
        {
            ResizedCols = cols;
            ResizedRows = rows;
        }

        public string ExecutablePath() => @"C:\fake\shell.exe";

        public bool TryGetCurrentDirectory(out string directory)
        {
            directory = @"C:\fake\cwd";
            return true;
        }

        public void Emit(byte[] data) => OutputReceived?.Invoke(data, data.Length);

        public void Dispose()
        {
            Disposed = true;
            Exited?.Invoke();
            ProcessExited?.Invoke();
        }
    }

    private sealed class FakeClipboard : ITerminalClipboard
    {
        public string? LastWrite { get; private set; }

        public bool TryReadText(out string text)
        {
            text = string.Empty;
            return false;
        }

        public bool TryWriteText(string text)
        {
            LastWrite = text;
            return true;
        }

        public bool TryClear() => true;
    }

    private sealed class FakePngDecoder : IPngDecoder
    {
        public bool TryDecode(byte[] png, out byte[] rgba, out int width, out int height)
        {
            rgba = Array.Empty<byte>();
            width = 0;
            height = 0;
            return false;
        }
    }

    private sealed class FakeLauncher : IFileLauncher
    {
        public void Open(string target, string scope, Action? onError = null)
        {
        }

        public void Start(System.Diagnostics.ProcessStartInfo info, string scope, Action? onError = null)
        {
        }

        public void Start(string fileName, string arguments, string scope, Action? onError = null)
        {
        }
    }

    private sealed class FakeIcons : IShellIconProvider
    {
        public Task<IconPixels?> GetAsync(string executable) => Task.FromResult<IconPixels?>(null);
    }

    private sealed class FakeGlobalHotkeys : IGlobalHotkeyRegistry
    {
        public IDisposable? Register(string chord, Action callback, out string failure)
        {
            failure = string.Empty;
            return null;
        }
    }

    private sealed class FakeCrashDumps : ICrashDumpService
    {
        public bool Enable() => true;
        public string DumpFolder => string.Empty;
    }

    private sealed class FakeSystemAppearance : ISystemAppearance
    {
        public bool UsesLightTheme => true;
        public event Action? Changed;
        public void StartListening() => Changed?.Invoke();
    }

    // ---------------- reporting ----------------

    private static void Section(string name) => Console.WriteLine($"{name}:");

    private static void Equal(string what, int expected, int actual) =>
        Check(what, expected == actual, $"expected {expected}, got {actual}");

    private static bool Check(string what, bool ok, string detail = "")
    {
        _checks++;
        if (ok)
        {
            Console.WriteLine($"  ok   {what}");
        }
        else
        {
            _failures++;
            Console.WriteLine($"  FAIL {what} {detail}");
        }
        return ok;
    }
}
