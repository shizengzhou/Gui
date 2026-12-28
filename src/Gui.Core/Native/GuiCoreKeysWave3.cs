using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Gui.Term.Native;

[StructLayout(LayoutKind.Sequential)]
public struct GuiActionRowMeta
{
    public int Group;
    public int Scope;
    public int Precondition;
    public int InPalette;
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiKeybindOutcome
{
    public int Kind;
    public int Performable;
    public int All;
    public int Unconsumed;
    public int HasTable;
    public int HasAction;
    public int Reserved;
    public int Reserved2;
}

public readonly record struct GuiCoreKeybindMatch(
    int Match, string? Action, string? Table, bool Performable, bool All, bool Unconsumed);

public readonly record struct GuiCoreKeybindStep(
    int Step, string? Action, string Next, string? Table, bool Performable, bool All, bool Unconsumed);

internal static unsafe partial class GuiCoreNative
{
    [LibraryImport(LibName, EntryPoint = "gui_key_to_ghostty")]
    public static partial int gui_key_to_ghostty(int terminal_key, int* out_ghostty_key);

    [LibraryImport(LibName, EntryPoint = "gui_terminal_key_from_ghostty")]
    public static partial int gui_terminal_key_from_ghostty(int ghostty_key, int* out_terminal_key);

    [LibraryImport(LibName, EntryPoint = "gui_key_is_text_key")]
    public static partial int gui_key_is_text_key(int key, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_key_is_modifier_key")]
    public static partial int gui_key_is_modifier_key(int key, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_action_catalog_count")]
    public static partial nuint gui_action_catalog_count();

    [LibraryImport(LibName, EntryPoint = "gui_action_catalog_meta")]
    public static partial int gui_action_catalog_meta(nuint index, GuiActionRowMeta* out_meta);

    [LibraryImport(LibName, EntryPoint = "gui_action_catalog_field")]
    public static partial int gui_action_catalog_field(nuint index, int field_id, int vertical_tabs, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_action_catalog_group_count")]
    public static partial nuint gui_action_catalog_group_count();

    [LibraryImport(LibName, EntryPoint = "gui_action_catalog_group")]
    public static partial int gui_action_catalog_group(nuint index, int* out_group, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_action_find")]
    public static partial int gui_action_find(byte* id, nuint id_len, nuint* out_index);

    [LibraryImport(LibName, EntryPoint = "gui_action_is_surface")]
    public static partial int gui_action_is_surface(byte* action, nuint len, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_format")]
    public static partial int gui_keybinds_format(int mods, int terminal_key, uint codepoint, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_display")]
    public static partial int gui_keybinds_display(byte* chord, nuint chord_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_is_default_chord")]
    public static partial int gui_keybinds_is_default_chord(byte* chord, nuint chord_len, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_default_action_ids")]
    public static partial int gui_keybinds_default_action_ids(byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_create_from_lines")]
    public static partial int gui_keybinds_create_from_lines(byte* lines_blob, nuint lines_len, ulong* out_handle);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_retain")]
    public static partial int gui_keybinds_retain(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_release")]
    public static partial int gui_keybinds_release(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_has_codepoints")]
    public static partial int gui_keybinds_has_codepoints(ulong handle, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_cleared")]
    public static partial int gui_keybinds_cleared(ulong handle, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_has_all")]
    public static partial int gui_keybinds_has_all(ulong handle, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_has_performable")]
    public static partial int gui_keybinds_has_performable(ulong handle, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_has_table")]
    public static partial int gui_keybinds_has_table(ulong handle, byte* name, nuint name_len, int* out_bool);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_label")]
    public static partial int gui_keybinds_label(ulong handle, byte* action_id, nuint action_id_len, byte* fallback, nuint fallback_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_canonical_chords")]
    public static partial int gui_keybinds_canonical_chords(ulong handle, byte* action_id, nuint action_id_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_chords")]
    public static partial int gui_keybinds_chords(ulong handle, byte* action_id, nuint action_id_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_action_for_chord")]
    public static partial int gui_keybinds_action_for_chord(ulong handle, byte* chord, nuint chord_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_effective")]
    public static partial int gui_keybinds_effective(ulong handle, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_global")]
    public static partial int gui_keybinds_global(ulong handle, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_resolve")]
    public static partial int gui_keybinds_resolve(ulong handle, int mods, int terminal_key, uint codepoint, byte* tables, nuint tables_len, int has_tables, int can_mode, byte* can_list, nuint can_list_len, GuiKeybindOutcome* outcome, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybinds_step")]
    public static partial int gui_keybinds_step(ulong handle, int has_pending, byte* pending, nuint pending_len, int mods, int terminal_key, uint codepoint, byte* tables, nuint tables_len, int has_tables, int can_mode, byte* can_list, nuint can_list_len, GuiKeybindOutcome* outcome, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybind_edit_set_binding")]
    public static partial int gui_keybind_edit_set_binding(byte* lines, nuint lines_len, byte* action, nuint action_len, int has_old, byte* old_chord, nuint old_chord_len, int has_chord, byte* chord, nuint chord_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_keybind_edit_steal_binding")]
    public static partial int gui_keybind_edit_steal_binding(byte* lines, nuint lines_len, byte* owner, nuint owner_len, byte* action, nuint action_len, int has_old, byte* old_chord, nuint old_chord_len, byte* chord, nuint chord_len, byte* dst, nuint cap, nuint* out_len);
}

/// <summary>
/// Public C# wrapper over the wave-3 Keys C ABI (KeyMap, ActionCatalog, Keybinds, KeybindEdit).
/// Keybind query results are strings/tuples read from native byte buffers on every call.
/// </summary>
public static unsafe class GuiCoreKeys
{
    public static int KeyToGhostty(int terminalKey)
    {
        GuiCoreNative.EnsureInitialized();
        int value;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_key_to_ghostty(terminalKey, &value));
        return value;
    }

    public static int TerminalKeyFromGhostty(int ghosttyKey)
    {
        GuiCoreNative.EnsureInitialized();
        int value;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_terminal_key_from_ghostty(ghosttyKey, &value));
        return value;
    }

    public static bool IsTextKey(int key)
    {
        int v = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_key_is_text_key(key, &v));
        return v != 0;
    }

    public static bool IsModifierKey(int key)
    {
        int v = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_key_is_modifier_key(key, &v));
        return v != 0;
    }

    public static int ActionCatalogCount => (int)GuiCoreNative.gui_action_catalog_count();

    public static GuiActionRowMeta ActionMeta(int index)
    {
        GuiActionRowMeta meta;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_action_catalog_meta((nuint)index, &meta));
        return meta;
    }

    public static string ActionId(int index) => ActionField(index, 0, false);

    public static string ActionLabel(int index, bool verticalTabs) => ActionField(index, 1, verticalTabs);

    public static string ActionHint(int index) => ActionField(index, 2, false);

    public static string ActionField(int index, int fieldId, bool verticalTabs)
    {
        return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_action_catalog_field((nuint)index, fieldId, verticalTabs ? 1 : 0, dst, cap, outLen));
    }

    public static (int Group, string Title)[] ActionGroups()
    {
        int count = (int)GuiCoreNative.gui_action_catalog_group_count();
        var result = new (int, string)[count];
        for (int i = 0; i < count; i++)
        {
            int group = -1;
            nint groupAddr = (nint)(&group);
            string title = GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_action_catalog_group((nuint)i, (int*)groupAddr, dst, cap, outLen));
            result[i] = (group, title);
        }
        return result;
    }

    public static bool TryFindAction(string id, out int index)
    {
        ArgumentNullException.ThrowIfNull(id);
        byte[] idBytes = GuiCoreNative.Utf8Bytes(id);
        fixed (byte* p = idBytes)
        {
            byte* idPtr = p;
            nuint idLen = (nuint)idBytes.Length;
            nuint found = 0;
            int status = GuiCoreNative.gui_action_find(idPtr, idLen, &found);
            if (status == GuiCoreStatus.Empty)
            {
                index = -1;
                return false;
            }
            GuiCoreNative.ThrowIfError(status);
            index = (int)found;
            return true;
        }
    }

    public static bool IsSurface(string action)
    {
        ArgumentNullException.ThrowIfNull(action);
        byte[] bytes = GuiCoreNative.Utf8Bytes(action);
        fixed (byte* p = bytes)
        {
            int flag = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_action_is_surface(p, (nuint)bytes.Length, &flag));
            return flag != 0;
        }
    }

    public static string? Format(int mods, int terminalKey, uint codepoint = 0)
    {
        byte[] raw = ReadExact((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_keybinds_format(mods, terminalKey, codepoint, dst, cap, outLen), out bool empty);
        return empty ? null : Encoding.UTF8.GetString(raw);
    }

    public static string Display(string chord)
    {
        ArgumentNullException.ThrowIfNull(chord);
        byte[] bytes = GuiCoreNative.Utf8Bytes(chord);
        fixed (byte* p = bytes)
        {
            byte* cp = p;
            nuint len = (nuint)bytes.Length;
            return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybinds_display(cp, len, dst, cap, outLen));
        }
    }

    public static bool IsDefaultChord(string chord)
    {
        ArgumentNullException.ThrowIfNull(chord);
        byte[] bytes = GuiCoreNative.Utf8Bytes(chord);
        fixed (byte* p = bytes)
        {
            int flag = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_is_default_chord(p, (nuint)bytes.Length, &flag));
            return flag != 0;
        }
    }

    public static string[] DefaultActionIds() =>
        DecodeStringList(ReadExact((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_keybinds_default_action_ids(dst, cap, outLen), out _));

    public static GuiCoreKeybinds CreateKeybinds(IEnumerable<string> keybindLines)
    {
        ArgumentNullException.ThrowIfNull(keybindLines);
        string joined = string.Join("\n", keybindLines);
        byte[] bytes = GuiCoreNative.Utf8Bytes(joined);
        fixed (byte* p = bytes)
        {
            ulong handle = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_create_from_lines(p, (nuint)bytes.Length, &handle));
            return new GuiCoreKeybinds(handle);
        }
    }

    public static string[] KeybindEditSetBinding(IEnumerable<string> lines, string action,
        string? oldChord, string? chord)
    {
        ArgumentNullException.ThrowIfNull(lines);
        ArgumentNullException.ThrowIfNull(action);
        byte[] lineBlob = EncodeStringList(lines);
        byte[] actionBytes = GuiCoreNative.Utf8Bytes(action);
        byte[] oldBytes = GuiCoreNative.Utf8Bytes(oldChord);
        byte[] newBytes = GuiCoreNative.Utf8Bytes(chord);
        fixed (byte* lp = lineBlob)
        fixed (byte* ap = actionBytes)
        fixed (byte* op = oldBytes)
        fixed (byte* np = newBytes)
        {
            byte* lPtr = lp; nuint lLen = (nuint)lineBlob.Length;
            byte* aPtr = ap; nuint aLen = (nuint)actionBytes.Length;
            byte* oPtr = op; nuint oLen = (nuint)oldBytes.Length;
            byte* nPtr = np; nuint nLen = (nuint)newBytes.Length;
            byte[] raw = ReadExact((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybind_edit_set_binding(lPtr, lLen, aPtr, aLen,
                    oldChord != null ? 1 : 0, oPtr, oLen, chord != null ? 1 : 0, nPtr, nLen,
                    dst, cap, outLen), out _);
            return DecodeStringList(raw);
        }
    }

    public static string[] KeybindEditStealBinding(IEnumerable<string> lines, string owner,
        string action, string? oldChord, string chord)
    {
        ArgumentNullException.ThrowIfNull(lines);
        ArgumentNullException.ThrowIfNull(owner);
        ArgumentNullException.ThrowIfNull(action);
        ArgumentNullException.ThrowIfNull(chord);
        byte[] lineBlob = EncodeStringList(lines);
        byte[] ownerBytes = GuiCoreNative.Utf8Bytes(owner);
        byte[] actionBytes = GuiCoreNative.Utf8Bytes(action);
        byte[] oldBytes = GuiCoreNative.Utf8Bytes(oldChord);
        byte[] chordBytes = GuiCoreNative.Utf8Bytes(chord);
        fixed (byte* lp = lineBlob)
        fixed (byte* wp = ownerBytes)
        fixed (byte* ap = actionBytes)
        fixed (byte* op = oldBytes)
        fixed (byte* cp = chordBytes)
        {
            byte* lPtr = lp; nuint lLen = (nuint)lineBlob.Length;
            byte* wPtr = wp; nuint wLen = (nuint)ownerBytes.Length;
            byte* aPtr = ap; nuint aLen = (nuint)actionBytes.Length;
            byte* oPtr = op; nuint oLen = (nuint)oldBytes.Length;
            byte* cPtr = cp; nuint cLen = (nuint)chordBytes.Length;
            byte[] raw = ReadExact((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybind_edit_steal_binding(lPtr, lLen, wPtr, wLen, aPtr, aLen,
                    oldChord != null ? 1 : 0, oPtr, oLen, cPtr, cLen, dst, cap, outLen), out _);
            return DecodeStringList(raw);
        }
    }

    internal static byte[] ReadExact(NativeBufferWriter writer, out bool isEmpty)
    {
        GuiCoreNative.EnsureInitialized();
        nuint needed = 0;
        int status = writer(null, (nuint)0, &needed);
        if (status == GuiCoreStatus.Empty)
        {
            isEmpty = true;
            return Array.Empty<byte>();
        }
        if (status != GuiCoreStatus.Ok && status != GuiCoreStatus.BufferTooSmall)
            GuiCoreNative.ThrowIfError(status);

        for (int attempt = 0; attempt < 4; attempt++)
        {
            isEmpty = false;
            if (needed == 0) return Array.Empty<byte>();
            byte[] buffer = new byte[(int)needed];
            nuint written = 0;
            fixed (byte* p = buffer)
            {
                status = writer(p, (nuint)buffer.Length, &written);
            }
            if (status == GuiCoreStatus.BufferTooSmall)
            {
                needed = written > needed ? written : (nuint)(buffer.Length * 2);
                continue;
            }
            if (status == GuiCoreStatus.Empty)
            {
                isEmpty = true;
                return Array.Empty<byte>();
            }
            GuiCoreNative.ThrowIfError(status);
            int count = written <= (nuint)buffer.Length ? (int)written : buffer.Length;
            if (count != buffer.Length) Array.Resize(ref buffer, count);
            return buffer;
        }
        throw new GuiCoreNativeException(GuiCoreStatus.BufferTooSmall, "guicore buffer did not fit after four retries.");
    }

    internal static byte[] EncodeStringList(IEnumerable<string> items)
    {
        var ms = new List<byte>();
        foreach (string item in items)
        {
            ms.AddRange(Encoding.UTF8.GetBytes(item));
            ms.Add(0);
        }
        return ms.ToArray();
    }

    internal static string[] DecodeStringList(byte[] raw)
    {
        if (raw.Length == 0) return Array.Empty<string>();
        var list = new List<string>();
        int start = 0;
        for (int i = 0; i < raw.Length; i++)
        {
            if (raw[i] != 0) continue;
            list.Add(Encoding.UTF8.GetString(raw, start, i - start));
            start = i + 1;
        }
        return list.ToArray();
    }

}

/// <summary>A retained native Keybinds instance.</summary>
public sealed unsafe class GuiCoreKeybinds : IDisposable
{
    private ulong _handle;

    internal GuiCoreKeybinds(ulong handle) => _handle = handle;

    public ulong Handle
    {
        get { ThrowIfDisposed(); return _handle; }
    }

    public void Retain()
    {
        ThrowIfDisposed();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_retain(_handle));
    }

    public void Release()
    {
        ThrowIfDisposed();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_release(_handle));
    }

    public void Dispose()
    {
        if (_handle != 0)
        {
            GuiCoreNative.gui_keybinds_release(_handle);
            _handle = 0;
        }
    }

    private void ThrowIfDisposed()
    {
        ObjectDisposedException.ThrowIf(_handle == 0, this);
    }

    public bool HasCodepoints
    {
        get { int v = 0; GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_has_codepoints(Handle, &v)); return v != 0; }
    }

    public bool Cleared
    {
        get { int v = 0; GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_cleared(Handle, &v)); return v != 0; }
    }

    public bool HasAll
    {
        get { int v = 0; GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_has_all(Handle, &v)); return v != 0; }
    }

    public bool HasPerformable
    {
        get { int v = 0; GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_has_performable(Handle, &v)); return v != 0; }
    }

    public bool HasTable(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        byte[] bytes = GuiCoreNative.Utf8Bytes(name);
        fixed (byte* p = bytes)
        {
            int flag = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_keybinds_has_table(Handle, p, (nuint)bytes.Length, &flag));
            return flag != 0;
        }
    }

    public string Label(string actionId, string fallback)
    {
        ArgumentNullException.ThrowIfNull(actionId);
        ArgumentNullException.ThrowIfNull(fallback);
        byte[] idBytes = GuiCoreNative.Utf8Bytes(actionId);
        byte[] fbBytes = GuiCoreNative.Utf8Bytes(fallback);
        fixed (byte* ip = idBytes)
        fixed (byte* fp = fbBytes)
        {
            byte* iPtr = ip; nuint iLen = (nuint)idBytes.Length;
            byte* fPtr = fp; nuint fLen = (nuint)fbBytes.Length;
            ulong h = Handle;
            return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybinds_label(h, iPtr, iLen, fPtr, fLen, dst, cap, outLen));
        }
    }

    public string[] CanonicalChords(string actionId)
    {
        byte[] idBytes = GuiCoreNative.Utf8Bytes(actionId);
        fixed (byte* ip = idBytes)
        {
            byte* ptr = ip; nuint len = (nuint)idBytes.Length;
            ulong h = Handle;
            byte[] raw = GuiCoreKeys.ReadExact((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybinds_canonical_chords(h, ptr, len, dst, cap, outLen), out _);
            return GuiCoreKeys.DecodeStringList(raw);
        }
    }

    public string[] Chords(string actionId)
    {
        byte[] idBytes = GuiCoreNative.Utf8Bytes(actionId);
        fixed (byte* ip = idBytes)
        {
            byte* ptr = ip; nuint len = (nuint)idBytes.Length;
            ulong h = Handle;
            byte[] raw = GuiCoreKeys.ReadExact((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybinds_chords(h, ptr, len, dst, cap, outLen), out _);
            return GuiCoreKeys.DecodeStringList(raw);
        }
    }

    public string? ActionForChord(string chord)
    {
        ArgumentNullException.ThrowIfNull(chord);
        byte[] bytes = GuiCoreNative.Utf8Bytes(chord);
        fixed (byte* cp = bytes)
        {
            byte* ptr = cp; nuint len = (nuint)bytes.Length;
            ulong h = Handle;
            byte[] raw = GuiCoreKeys.ReadExact((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybinds_action_for_chord(h, ptr, len, dst, cap, outLen), out bool empty);
            return empty ? null : Encoding.UTF8.GetString(raw);
        }
    }

    private (string Chord, string Action)[] ReadPairs(bool global)
    {
        ulong h = Handle;
        byte[] raw = GuiCoreKeys.ReadExact((byte* dst, nuint cap, nuint* outLen) =>
            global ? GuiCoreNative.gui_keybinds_global(h, dst, cap, outLen)
                   : GuiCoreNative.gui_keybinds_effective(h, dst, cap, outLen), out _);
        string[] items = GuiCoreKeys.DecodeStringList(raw);
        var result = new (string, string)[items.Length / 2];
        for (int i = 0; i < result.Length; i++)
            result[i] = (items[2 * i], items[2 * i + 1]);
        return result;
    }

    public (string Chord, string Action)[] Effective() => ReadPairs(false);

    public (string Chord, string Action)[] Global() => ReadPairs(true);

    public GuiCoreKeybindMatch Resolve(int mods, int terminalKey, uint codepoint = 0,
        IReadOnlyList<string>? tables = null, int canMode = 0, IReadOnlyList<string>? canList = null)
    {
        byte[] tablesBytes = tables != null ? GuiCoreKeys.EncodeStringList(tables) : Array.Empty<byte>();
        byte[] canBytes = canList != null ? GuiCoreKeys.EncodeStringList(canList) : Array.Empty<byte>();
        fixed (byte* tp = tablesBytes)
        fixed (byte* cp = canBytes)
        {
            ulong h = Handle;
            byte* tPtr = tp; nuint tLen = (nuint)tablesBytes.Length; int hasTables = tables != null ? 1 : 0;
            byte* cPtr = cp; nuint cLen = (nuint)canBytes.Length;
            GuiKeybindOutcome outcome = default;
            nint outAddr = (nint)(&outcome);
            byte[] packed = GuiCoreKeys.ReadExact((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybinds_resolve(h, mods, terminalKey, codepoint, tPtr, tLen, hasTables,
                    canMode, cPtr, cLen, (GuiKeybindOutcome*)outAddr, dst, cap, outLen), out _);
            int firstNul = Array.IndexOf(packed, (byte)0);
            string? action = outcome.HasAction != 0 && firstNul >= 0
                ? Encoding.UTF8.GetString(packed, 0, firstNul) : null;
            string? table = outcome.HasTable != 0 && firstNul >= 0
                ? Encoding.UTF8.GetString(packed, firstNul + 1, packed.Length - firstNul - 1) : null;
            return new GuiCoreKeybindMatch(outcome.Kind, action, table,
                outcome.Performable != 0, outcome.All != 0, outcome.Unconsumed != 0);
        }
    }

    public GuiCoreKeybindStep Step(string? pending, int mods, int terminalKey, uint codepoint = 0,
        IReadOnlyList<string>? tables = null, int canMode = 0, IReadOnlyList<string>? canList = null)
    {
        byte[] pendingBytes = GuiCoreNative.Utf8Bytes(pending);
        byte[] tablesBytes = tables != null ? GuiCoreKeys.EncodeStringList(tables) : Array.Empty<byte>();
        byte[] canBytes = canList != null ? GuiCoreKeys.EncodeStringList(canList) : Array.Empty<byte>();
        fixed (byte* pp = pendingBytes)
        fixed (byte* tp = tablesBytes)
        fixed (byte* cp = canBytes)
        {
            ulong h = Handle;
            byte* pPtr = pp; nuint pLen = (nuint)pendingBytes.Length;
            byte* tPtr = tp; nuint tLen = (nuint)tablesBytes.Length; int hasTables = tables != null ? 1 : 0;
            byte* cPtr = cp; nuint cLen = (nuint)canBytes.Length;
            GuiKeybindOutcome outcome = default;
            nint outAddr = (nint)(&outcome);
            byte[] packed = GuiCoreKeys.ReadExact((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_keybinds_step(h, pending != null ? 1 : 0, pPtr, pLen, mods, terminalKey, codepoint,
                    tPtr, tLen, hasTables, canMode, cPtr, cLen, (GuiKeybindOutcome*)outAddr, dst, cap, outLen), out _);
            int nul1 = Array.IndexOf(packed, (byte)0);
            int nul2 = nul1 >= 0 ? Array.IndexOf(packed, (byte)0, nul1 + 1) : -1;
            string? action = outcome.HasAction != 0 && nul1 >= 0
                ? Encoding.UTF8.GetString(packed, 0, nul1) : null;
            string next = nul1 >= 0 && nul2 >= nul1
                ? Encoding.UTF8.GetString(packed, nul1 + 1, nul2 - nul1 - 1) : string.Empty;
            string? table = outcome.HasTable != 0 && nul2 >= 0
                ? Encoding.UTF8.GetString(packed, nul2 + 1, packed.Length - nul2 - 1) : null;
            return new GuiCoreKeybindStep(outcome.Kind, action, next, table,
                outcome.Performable != 0, outcome.All != 0, outcome.Unconsumed != 0);
        }
    }
}
