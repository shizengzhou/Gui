using System.Runtime.InteropServices;
using Gui.Term;

namespace Gui.Core.Native;

internal static unsafe class ConfigStringExports
{
    private static int MapError(ConfigStringError error) => error switch
    {
        ConfigStringError.InvalidEscape => 10,
        ConfigStringError.InvalidUnicode => 11,
        ConfigStringError.InvalidUTF8 => 12,
        _ => CoreBuffer.StatusInvalidArg,
    };

    [UnmanagedCallersOnly(EntryPoint = "gui_config_string_parse_bytes")]
    public static int ParseBytes(byte* text, nuint len, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string raw = CoreBuffer.ReadUtf8(text, len);
        if (!ConfigString.TryParseBytes(raw, out byte[] bytes, out ConfigStringError error))
            return MapError(error);
        *outLen = (nuint)bytes.Length;
        if (dst == null) return CoreBuffer.StatusOk;
        if (cap < (nuint)bytes.Length) return CoreBuffer.StatusBufferTooSmall;
        for (int i = 0; i < bytes.Length; i++) dst[i] = bytes[i];
        return CoreBuffer.StatusOk;
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_config_string_parse_string")]
    public static int ParseString(byte* text, nuint len, byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string raw = CoreBuffer.ReadUtf8(text, len);
        if (!ConfigString.TryParseString(raw, out string value, out ConfigStringError error))
            return MapError(error);
        return CoreBuffer.WriteUtf8(value, dst, cap, outLen);
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_config_string_parse_codepoints")]
    public static int ParseCodepoints(byte* text, nuint len, uint* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        string raw = CoreBuffer.ReadUtf8(text, len);
        if (!ConfigString.TryParseCodepoints(raw, out uint[] codepoints, out ConfigStringError error))
            return MapError(error);
        *outLen = (nuint)codepoints.Length;
        if (dst == null) return CoreBuffer.StatusOk;
        if (cap < (nuint)codepoints.Length) return CoreBuffer.StatusBufferTooSmall;
        for (int i = 0; i < codepoints.Length; i++) dst[i] = codepoints[i];
        return CoreBuffer.StatusOk;
    }
}
