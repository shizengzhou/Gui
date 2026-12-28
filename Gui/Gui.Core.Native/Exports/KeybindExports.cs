using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Serialization;
using Gui.Term;

namespace Gui.Core.Native;

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase, IncludeFields = true)]
[JsonSerializable(typeof(MacKeybindResult))]
[JsonSerializable(typeof(MacKeybindTriggersResult))]
[JsonSerializable(typeof(MacKeybindKeyResult))]
[JsonSerializable(typeof(MacKeybindTriggerResult))]
[JsonSerializable(typeof(MacKeyRemapParseResult))]
[JsonSerializable(typeof(List<MacKeyRemapEntry>))]
internal sealed partial class KeybindJsonContext : JsonSerializerContext;

[StructLayout(LayoutKind.Sequential)]
public struct GuiKeyRemapEntry
{
    public int From;
    public int To;
    public byte FromRight;
    public byte ToRight;
}

[StructLayout(LayoutKind.Sequential)]
public struct GuiKeyModState
{
    public byte Shift;
    public byte Ctrl;
    public byte Alt;
    public byte SuperKey;
    public byte CapsLock;
    public byte NumLock;
    public byte ShiftRight;
    public byte CtrlRight;
    public byte AltRight;
    public byte SuperRight;
}

internal static unsafe class KeybindExports
{
    private static string? ReadOptional(byte* data, nuint length)
    {
        if (data == null) return null;
        return CoreBuffer.ReadUtf8(data, length);
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_apply_config")]
    public static int KeybindApplyConfig(byte* stateJson, nuint stateLen,
        byte* raw, nuint rawLen,
        byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        try
        {
            MacKeybindState? baseState = null;
            string? stateText = ReadOptional(stateJson, stateLen);
            if (!string.IsNullOrEmpty(stateText))
            {
                baseState = JsonSerializer.Deserialize(stateText, KeybindJsonContext.Default.MacKeybindState);
            }
            string rawValue = CoreBuffer.ReadUtf8(raw, rawLen);
            MacKeybindResult result = MacKeybinds.Apply(baseState, rawValue);
            string json = JsonSerializer.Serialize(result, KeybindJsonContext.Default.MacKeybindResult);
            return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
        }
        catch
        {
            return CoreBuffer.StatusInternal;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_parse_triggers_json")]
    public static int KeybindParseTriggers(byte* input, nuint inputLen,
        byte* separator, nuint separatorLen,
        byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        try
        {
            string text = CoreBuffer.ReadUtf8(input, inputLen);
            string? separatorText = ReadOptional(separator, separatorLen);
            string sep = string.IsNullOrEmpty(separatorText) ? ">" : separatorText;
            var result = new MacKeybindTriggersResult { Triggers = MacKeybinds.ParseTriggers(text, sep) };
            string json = JsonSerializer.Serialize(result, KeybindJsonContext.Default.MacKeybindTriggersResult);
            return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
        }
        catch
        {
            return CoreBuffer.StatusInternal;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_parse_trigger_json")]
    public static int KeybindParseTrigger(byte* input, nuint inputLen,
        byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        try
        {
            string text = CoreBuffer.ReadUtf8(input, inputLen);
            var result = new MacKeybindTriggerResult { Trigger = MacKeybinds.ParseTrigger(text) };
            string json = JsonSerializer.Serialize(result, KeybindJsonContext.Default.MacKeybindTriggerResult);
            return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
        }
        catch
        {
            return CoreBuffer.StatusInternal;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_parse_key_json")]
    public static int KeybindParseKey(byte* part, nuint partLen,
        byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        try
        {
            string text = CoreBuffer.ReadUtf8(part, partLen);
            var result = new MacKeybindKeyResult { Key = MacKeybindKeyNames.ParseKey(text) };
            string json = JsonSerializer.Serialize(result, KeybindJsonContext.Default.MacKeybindKeyResult);
            return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
        }
        catch
        {
            return CoreBuffer.StatusInternal;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_fold")]
    public static uint KeybindFold(uint codepoint) => MacKeybindKeyNames.Fold(codepoint);

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_key_name")]
    public static int KeybindKeyName(int key, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string? name = MacKeybindKeyNames.GhosttyName(key);
        if (name == null)
        {
            *outLen = 0;
            return CoreBuffer.StatusEmpty;
        }
        return CoreBuffer.WriteUtf8(name, dst, cap, outLen);
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_w3c_name")]
    public static int KeybindW3cName(int key, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string? name = MacKeybindKeyNames.W3cName(key);
        if (name == null)
        {
            *outLen = 0;
            return CoreBuffer.StatusEmpty;
        }
        return CoreBuffer.WriteUtf8(name, dst, cap, outLen);
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keybind_us_layout_codepoint")]
    public static uint KeybindUsLayoutCodepoint(int key) => MacKeybindKeyNames.UsLayoutCodepoint(key);

    [UnmanagedCallersOnly(EntryPoint = "gui_keyremap_apply_config")]
    public static int KeyRemapApplyConfig(byte* entriesJson, nuint entriesLen,
        byte* raw, nuint rawLen,
        byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        try
        {
            List<MacKeyRemapEntry>? existing = null;
            string? entriesText = ReadOptional(entriesJson, entriesLen);
            if (!string.IsNullOrEmpty(entriesText))
            {
                using JsonDocument document = JsonDocument.Parse(entriesText);
                if (document.RootElement.ValueKind == JsonValueKind.Array)
                {
                    existing = JsonSerializer.Deserialize(entriesText,
                        KeybindJsonContext.Default.ListMacKeyRemapEntry);
                }
            }
            string rawValue = CoreBuffer.ReadUtf8(raw, rawLen);
            MacKeyRemapParseResult result = MacKeyRemaps.ApplyConfig(existing, rawValue);
            string json = JsonSerializer.Serialize(result, KeybindJsonContext.Default.MacKeyRemapParseResult);
            return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
        }
        catch
        {
            return CoreBuffer.StatusInternal;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_keyremap_apply_state")]
    public static void KeyRemapApplyState(GuiKeyRemapEntry* entries, nuint count,
        GuiKeyModState* state, GuiKeyModState* outState)
    {
        if (state == null || outState == null)
        {
            if (outState != null && state != null) *outState = *state;
            return;
        }

        MacKeyModState input = new()
        {
            Shift = state->Shift != 0,
            Ctrl = state->Ctrl != 0,
            Alt = state->Alt != 0,
            Super = state->SuperKey != 0,
            CapsLock = state->CapsLock != 0,
            NumLock = state->NumLock != 0,
            ShiftRight = state->ShiftRight != 0,
            CtrlRight = state->CtrlRight != 0,
            AltRight = state->AltRight != 0,
            SuperRight = state->SuperRight != 0,
        };

        var list = new List<MacKeyRemapEntry>();
        if (entries != null)
        {
            for (nuint i = 0; i < count; i++)
            {
                list.Add(new MacKeyRemapEntry
                {
                    From = entries[i].From,
                    To = entries[i].To,
                    FromRight = entries[i].FromRight != 0,
                    ToRight = entries[i].ToRight != 0,
                });
            }
        }

        MacKeyModState output = MacKeyRemaps.Apply(list, input);
        *outState = new GuiKeyModState
        {
            Shift = (byte)(output.Shift ? 1 : 0),
            Ctrl = (byte)(output.Ctrl ? 1 : 0),
            Alt = (byte)(output.Alt ? 1 : 0),
            SuperKey = (byte)(output.Super ? 1 : 0),
            CapsLock = (byte)(output.CapsLock ? 1 : 0),
            NumLock = (byte)(output.NumLock ? 1 : 0),
            ShiftRight = (byte)(output.ShiftRight ? 1 : 0),
            CtrlRight = (byte)(output.CtrlRight ? 1 : 0),
            AltRight = (byte)(output.AltRight ? 1 : 0),
            SuperRight = (byte)(output.SuperRight ? 1 : 0),
        };
    }
}
