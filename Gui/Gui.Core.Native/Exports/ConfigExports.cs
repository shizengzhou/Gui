using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Serialization;
using Gui.Term;

namespace Gui.Core.Native;

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase, IncludeFields = true)]
[JsonSerializable(typeof(MacParseResult))]
[JsonSerializable(typeof(MacConfig))]
[JsonSerializable(typeof(List<string>))]
internal sealed partial class MacConfigJsonContext : JsonSerializerContext;

internal static unsafe class ConfigExports
{
    private static string? ReadOptional(byte* data, nuint length)
    {
        if (data == null) return null;
        return CoreBuffer.ReadUtf8(data, length);
    }

    private static List<string>? ParseThemeDirectories(byte* data, nuint length)
    {
        if (data == null || length == 0) return null;
        string json = CoreBuffer.ReadUtf8(data, length);
        return JsonSerializer.Deserialize(json, MacConfigJsonContext.Default.ListString);
    }

    private static MacConfig? ParseBaseConfig(byte* data, nuint length)
    {
        if (data == null || length == 0) return null;
        string json = CoreBuffer.ReadUtf8(data, length);
        return JsonSerializer.Deserialize(json, MacConfigJsonContext.Default.MacConfig);
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_config_parse")]
    public static int ConfigParse(byte* text, nuint textLen,
        byte* baseDir, nuint baseDirLen,
        byte* file, nuint fileLen,
        byte* themeDirsJson, nuint themeDirsLen,
        byte* baseConfigJson, nuint baseConfigLen,
        byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        try
        {
            string source = CoreBuffer.ReadUtf8(text, textLen);
            string? baseDirectory = ReadOptional(baseDir, baseDirLen);
            string? filePath = ReadOptional(file, fileLen);
            List<string>? themeDirectories = ParseThemeDirectories(themeDirsJson, themeDirsLen);
            MacConfig? baseConfig = ParseBaseConfig(baseConfigJson, baseConfigLen);
            MacParseResult result = MacConfig.ParseText(source, baseDirectory, filePath,
                themeDirectories, baseConfig);
            string json = JsonSerializer.Serialize(result, MacConfigJsonContext.Default.MacParseResult);
            return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
        }
        catch
        {
            return CoreBuffer.StatusInternal;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_config_load")]
    public static int ConfigLoad(byte* path, nuint pathLen,
        byte* themeDirsJson, nuint themeDirsLen,
        byte* dst, nuint cap, nuint* outLen)
    {
        if (outLen == null) return CoreBuffer.StatusInvalidArg;
        try
        {
            string filePath = CoreBuffer.ReadUtf8(path, pathLen);
            List<string>? themeDirectories = ParseThemeDirectories(themeDirsJson, themeDirsLen);
            MacParseResult result = MacConfig.LoadFile(filePath, themeDirectories);
            string json = JsonSerializer.Serialize(result, MacConfigJsonContext.Default.MacParseResult);
            return CoreBuffer.WriteUtf8(json, dst, cap, outLen);
        }
        catch
        {
            return CoreBuffer.StatusInternal;
        }
    }
}
