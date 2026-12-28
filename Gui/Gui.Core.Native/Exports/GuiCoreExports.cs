using System;
using Gui;
using Gui.Term;
using System.Runtime.InteropServices;
using System.Text;

namespace Gui.Core.Native;

/// <summary>Shared buffer-writing helpers for the C ABI exports.</summary>
internal static unsafe class CoreBuffer
{
    public const int StatusOk = 0;
    public const int StatusEmpty = 1;
    public const int StatusBufferTooSmall = 2;
    public const int StatusInvalidArg = 3;
    public const int StatusInvalidHandle = 4;
    public const int StatusUnsupported = 5;
    public const int StatusInternal = 6;

    public static int WriteUtf8(string value, byte* dst, nuint cap, nuint* outLen)
    {
        byte[] bytes = Encoding.UTF8.GetBytes(value);
        if (outLen != null) *outLen = (nuint)bytes.Length;
        if (dst == null) return StatusOk;
        if (cap < (nuint)bytes.Length) return StatusBufferTooSmall;
        if (bytes.Length > 0)
        {
            fixed (byte* source = bytes)
            {
                Buffer.MemoryCopy(source, dst, (long)cap, bytes.Length);
            }
        }
        return StatusOk;
    }

    public static string ReadUtf8(byte* data, nuint length)
    {
        if (data == null || length == 0) return string.Empty;
        return Encoding.UTF8.GetString(new ReadOnlySpan<byte>(data, checked((int)length)));
    }
}

internal static unsafe class GuiCoreExports
{
    [UnmanagedCallersOnly(EntryPoint = "gui_core_abi_version")]
    public static uint AbiVersion() => 1u;

    [UnmanagedCallersOnly(EntryPoint = "gui_strings_get")]
    public static int StringsGet(int language, byte* key, nuint keyLen, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string name = CoreBuffer.ReadUtf8(key, keyLen);
        string? value = StringsTable.Get((Language)language, name);
        if (value == null) return CoreBuffer.StatusInvalidArg;
        return CoreBuffer.WriteUtf8(value, dst, cap, outLen);
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_strings_go_to_tab")]
    public static int StringsGoToTab(int language, int slot, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string? value = StringsTable.GoToTab((Language)language, slot);
        if (value == null) return CoreBuffer.StatusInvalidArg;
        return CoreBuffer.WriteUtf8(value, dst, cap, outLen);
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_action_catalog_json")]
    public static int ActionCatalogJson(int language, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string json = ActionCatalogJsonWriter.Write((Language)language);
        return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
    }
}
