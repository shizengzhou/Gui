using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace Gui.Term;

public sealed class MacConfigDiagnostic
{
    public string Severity { get; set; } = "error";
    public string? File { get; set; }
    public int? Line { get; set; }
    public string? Key { get; set; }
    public string Message { get; set; } = string.Empty;
}

public sealed class MacRawEntry
{
    public string Value { get; set; } = string.Empty;
    public string? File { get; set; }
    public int Line { get; set; }
}

public sealed class MacMetricAdjust
{
    public bool IsPercent { get; set; }
    public double Amount { get; set; }
}

public sealed class MacColorChoice
{
    public string Kind { get; set; } = "color";
    public Rgb? Color { get; set; }
}

public sealed class MacFontVariation
{
    public string Id { get; set; } = string.Empty;
    public double Value { get; set; }
}

public sealed class MacFontSyntheticStyle
{
    public bool Bold { get; set; } = true;
    public bool Italic { get; set; } = true;
    public bool BoldItalic { get; set; } = true;
}

public sealed class MacBackgroundBlur
{
    public string Kind { get; set; } = "disabled";
    public int Radius { get; set; }
}

public sealed class MacFontCodepointEntry
{
    public uint Lower { get; set; }
    public uint Upper { get; set; }
    public string Family { get; set; } = string.Empty;
}

public sealed class MacClipboardMapEntry
{
    public uint Lower { get; set; }
    public uint Upper { get; set; }
    public string ReplacementKind { get; set; } = "string";
    public uint ReplacementCodepoint { get; set; }
    public string Replacement { get; set; } = string.Empty;
}

public sealed class MacInputSource
{
    public string Kind { get; set; } = "raw";
    public string Path { get; set; } = string.Empty;
    public string Base64 { get; set; } = string.Empty;
}

public sealed class MacCommandSpec
{
    public string Kind { get; set; } = "shell";
    public string Shell { get; set; } = string.Empty;
    public List<string>? Direct { get; set; }
}

public sealed class MacNotifyAction
{
    public bool Bell { get; set; } = true;
    public bool Notify { get; set; }
}

public sealed class MacScrollToBottom
{
    public bool Keystroke { get; set; } = true;
    public bool Output { get; set; }
}

public sealed class MacMouseScrollMultiplier
{
    public double Precision { get; set; } = 1.0;
    public double Discrete { get; set; } = 3.0;
}

public sealed class MacSplitPreserveZoom
{
    public bool Navigation { get; set; }
}

public sealed class MacPaletteOverride
{
    public int Index { get; set; }
    public Rgb Color { get; set; }
}

public sealed class MacParseResult
{
    public MacConfig Config { get; set; } = new();
    public List<MacConfigDiagnostic> Diagnostics { get; set; } = new();
    public List<MacRawEntry> KeybindEntries { get; set; } = new();
    public List<MacRawEntry> KeyRemapEntries { get; set; } = new();
    public List<MacRawEntry> LinkEntries { get; set; } = new();
}

/// <summary>
/// Value parsers shared by the macOS-flavoured config parser. Each mirrors the semantics of
/// the corresponding Swift value type so the bridge can serialize the final result.
/// </summary>
internal static class MacConfigValues
{
    public static bool? StrictBool(string raw)
    {
        string value = raw.Trim();
        return value switch
        {
            "1" or "t" or "T" or "true" or "yes" or "on" => true,
            "0" or "f" or "F" or "false" or "no" or "off" => false,
            _ => null,
        };
    }

    public static bool? NormalizedBool(string raw)
    {
        string value = raw.Trim().ToLowerInvariant();
        return value switch
        {
            "true" or "yes" or "1" or "on" or "t" => true,
            "false" or "no" or "0" or "off" or "f" => false,
            _ => null,
        };
    }

    public static bool ParseBool(string raw, bool fallback)
    {
        string value = raw.ToLowerInvariant();
        return value switch
        {
            "true" or "yes" or "1" or "on" => true,
            "false" or "no" or "0" or "off" => false,
            _ => fallback,
        };
    }

    public static bool TryDouble(string raw, out double value) =>
        double.TryParse(raw.Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out value);

    public static bool TryInt(string raw, out int value) =>
        int.TryParse(raw.Trim(), NumberStyles.Integer, CultureInfo.InvariantCulture, out value);

    public static MacMetricAdjust? ParseMetricAdjust(string raw)
    {
        string text = raw.Trim();
        if (text.Length == 0) return null;
        bool percent = text.EndsWith("%", StringComparison.Ordinal);
        string body = percent ? text[..^1].Trim() : text;
        if (!TryDouble(body, out double amount)) return null;
        return new MacMetricAdjust { IsPercent = percent, Amount = amount };
    }

    public static string ParseFontStyle(string raw)
    {
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) return "default";
        string lower = trimmed.ToLowerInvariant();
        if (lower == "default") return "default";
        if (lower == "false") return "false";
        return trimmed;
    }

    public static MacFontSyntheticStyle ParseFontSyntheticStyle(string raw)
    {
        var style = new MacFontSyntheticStyle();
        string lower = raw.Trim().ToLowerInvariant();
        if (lower == "true") return style;
        if (lower == "false") return new MacFontSyntheticStyle { Bold = false, Italic = false, BoldItalic = false };
        foreach (string part in lower.Split(','))
        {
            string token = part.Trim();
            bool enabled = true;
            if (token.StartsWith("no-", StringComparison.Ordinal))
            {
                enabled = false;
                token = token[3..];
            }
            switch (token)
            {
                case "bold": style.Bold = enabled; break;
                case "italic": style.Italic = enabled; break;
                case "bold-italic": style.BoldItalic = enabled; break;
            }
        }
        return style;
    }

    public static MacFontVariation? ParseFontVariation(string text)
    {
        int equals = text.IndexOf('=');
        if (equals < 0) return null;
        string key = text[..equals].Trim();
        string rawValue = text[(equals + 1)..].Trim();
        if (key.Length != 4) return null;
        foreach (char ch in key)
        {
            if (ch < 0x20 || ch > 0x7E) return null;
        }
        if (!TryDouble(rawValue, out double value) || double.IsNaN(value) || double.IsInfinity(value)) return null;
        return new MacFontVariation { Id = key, Value = value };
    }

    public static MacBackgroundBlur? ParseBackgroundBlur(string value)
    {
        string lower = value.Trim().ToLowerInvariant();
        switch (lower)
        {
            case "false" or "no" or "0" or "off":
                return new MacBackgroundBlur { Kind = "disabled", Radius = 0 };
            case "true" or "yes" or "on":
                return new MacBackgroundBlur { Kind = "enabled", Radius = 20 };
            case "macos-glass-regular":
                return new MacBackgroundBlur { Kind = "macosGlassRegular", Radius = 20 };
            case "macos-glass-clear":
                return new MacBackgroundBlur { Kind = "macosGlassClear", Radius = 20 };
            default:
                if (int.TryParse(lower, NumberStyles.Integer, CultureInfo.InvariantCulture, out int radius) &&
                    radius >= 0 && radius <= 255)
                {
                    return radius == 0
                        ? new MacBackgroundBlur { Kind = "disabled", Radius = 0 }
                        : new MacBackgroundBlur { Kind = "enabled", Radius = radius };
                }
                return null;
        }
    }

    public static MacColorChoice? ParseColorChoice(string text)
    {
        string trimmed = text.Trim();
        if (trimmed.Length == 0) return null;
        switch (trimmed.ToLowerInvariant())
        {
            case "cell-foreground":
                return new MacColorChoice { Kind = "cellForeground" };
            case "cell-background":
                return new MacColorChoice { Kind = "cellBackground" };
            default:
                if (!Config.TryParseColor(trimmed, out Rgb rgb)) return null;
                return new MacColorChoice { Kind = "color", Color = rgb };
        }
    }

    public static bool TryParseBellFeatures(string raw, out bool system, out bool audio,
        out bool attention, out bool title, out bool border)
    {
        system = false; audio = false; attention = true; title = true; border = false;
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) return true;
        if (StrictBool(trimmed) is bool flag)
        {
            system = audio = attention = title = border = flag;
            return true;
        }
        foreach (string part in trimmed.Split(','))
        {
            string token = part.Trim().ToLowerInvariant();
            bool enabled = true;
            if (token.StartsWith("no-", StringComparison.Ordinal))
            {
                enabled = false;
                token = token[3..];
            }
            switch (token)
            {
                case "system": system = enabled; break;
                case "audio": audio = enabled; break;
                case "attention": attention = enabled; break;
                case "title": title = enabled; break;
                case "border": border = enabled; break;
                default: return false;
            }
        }
        return true;
    }

    public static bool TryParseNotifyAction(string raw, out MacNotifyAction action)
    {
        action = new MacNotifyAction();
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) return true;
        if (StrictBool(trimmed) is bool flag)
        {
            action.Bell = flag;
            action.Notify = flag;
            return true;
        }
        foreach (string part in trimmed.Split(','))
        {
            string token = part.Trim();
            bool enabled = true;
            if (token.StartsWith("no-", StringComparison.Ordinal))
            {
                enabled = false;
                token = token[3..];
            }
            switch (token)
            {
                case "bell": action.Bell = enabled; break;
                case "notify": action.Notify = enabled; break;
                default: return false;
            }
        }
        return true;
    }

    public static ulong? ParseDuration(string raw)
    {
        byte[] bytes = Encoding.UTF8.GetBytes(raw);
        int index = 0;

        static bool IsWhitespace(byte value) => value is 0x20 or 0x09 or 0x0A or 0x0B or 0x0C or 0x0D;

        ulong? total = null;
        while (index < bytes.Length)
        {
            while (index < bytes.Length && IsWhitespace(bytes[index])) index++;
            if (index >= bytes.Length) break;

            int numberStart = index;
            while (index < bytes.Length && bytes[index] >= '0' && bytes[index] <= '9') index++;
            if (index == numberStart) return null;

            ulong number = 0;
            for (int i = numberStart; i < index; i++)
            {
                if (number > (ulong.MaxValue - (ulong)(bytes[i] - '0')) / 10) return null;
                number = number * 10 + (ulong)(bytes[i] - '0');
            }

            while (index < bytes.Length && IsWhitespace(bytes[index])) index++;
            if (index >= bytes.Length)
            {
                if (number == 0)
                {
                    total = 0;
                    break;
                }
                return null;
            }

            (string Name, ulong Factor)[] units =
            {
                ("y", 365UL * 86_400 * 1_000_000_000),
                ("w", 7UL * 86_400 * 1_000_000_000),
                ("d", 86_400UL * 1_000_000_000),
                ("h", 3_600UL * 1_000_000_000),
                ("m", 60UL * 1_000_000_000),
                ("s", 1_000_000_000),
                ("ms", 1_000_000),
                ("µs", 1_000),
                ("us", 1_000),
                ("ns", 1),
            };
            (ulong Factor, int Length)? matched = null;
            foreach ((string name, ulong factor) in units)
            {
                byte[] unitBytes = Encoding.UTF8.GetBytes(name);
                if (index + unitBytes.Length > bytes.Length) continue;
                bool equal = true;
                for (int j = 0; j < unitBytes.Length; j++)
                {
                    if (bytes[index + j] != unitBytes[j]) { equal = false; break; }
                }
                if (!equal) continue;
                if (matched == null || unitBytes.Length > matched.Value.Length)
                    matched = (factor, unitBytes.Length);
            }
            if (matched == null) return null;
            index += matched.Value.Length;

            ulong product = number > ulong.MaxValue / matched.Value.Factor
                ? ulong.MaxValue
                : number * matched.Value.Factor;
            ulong current = total ?? 0;
            total = current > ulong.MaxValue - product ? ulong.MaxValue : current + product;
        }
        return total;
    }

    public static MacCommandSpec? ParseCommandSpec(string raw)
    {
        string trimmed = raw.Trim(' ');
        if (trimmed.Length == 0) return null;
        int colon = trimmed.IndexOf(':');
        if (colon >= 0)
        {
            string prefix = trimmed[..colon];
            string remainder = trimmed[(colon + 1)..];
            if (prefix == "direct")
            {
                var args = new List<string>();
                foreach (string part in remainder.Split(' ', StringSplitOptions.RemoveEmptyEntries)) args.Add(part);
                if (args.Count == 0) return null;
                return new MacCommandSpec { Kind = "direct", Direct = args };
            }
            if (prefix == "shell")
            {
                string command = remainder.Trim(' ');
                if (command.Length == 0) return null;
                return new MacCommandSpec { Kind = "shell", Shell = command };
            }
        }
        return new MacCommandSpec { Kind = "shell", Shell = trimmed };
    }

    public static MacInputSource? ParseInputSource(string raw, out bool invalidEscape)
    {
        invalidEscape = false;
        int colon = raw.IndexOf(':');
        string tag = "raw";
        string body = raw;
        if (colon >= 0)
        {
            string candidate = raw[..colon].Trim();
            if (candidate == "raw" || candidate == "path")
            {
                tag = candidate;
                body = raw[(colon + 1)..];
            }
        }

        if (tag == "path")
        {
            string pathBody = body;
            if (pathBody.Length >= 2 && pathBody.StartsWith("\"", StringComparison.Ordinal) &&
                pathBody.EndsWith("\"", StringComparison.Ordinal))
            {
                pathBody = pathBody[1..^1];
            }
            if (!ConfigString.TryParseBytes(pathBody, out byte[] data, out _))
            {
                invalidEscape = true;
                return null;
            }
            try
            {
                string path = new UTF8Encoding(false, true).GetString(data);
                return new MacInputSource { Kind = "path", Path = path };
            }
            catch (DecoderFallbackException)
            {
                return null;
            }
        }

        if (!ConfigString.TryParseBytes(body, out byte[] rawBytes, out _))
        {
            invalidEscape = true;
            return null;
        }
        return new MacInputSource { Kind = "raw", Base64 = Convert.ToBase64String(rawBytes) };
    }

    public static bool TryParseMouseScrollMultiplier(string raw, out MacMouseScrollMultiplier result)
    {
        result = new MacMouseScrollMultiplier();
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) return true;
        if (TryDouble(trimmed, out double single))
        {
            if (double.IsNaN(single) || double.IsInfinity(single)) return false;
            double clamped = Clamp(single);
            result = new MacMouseScrollMultiplier { Precision = clamped, Discrete = clamped };
            return true;
        }
        if (!trimmed.Contains(':')) return false;
        foreach (string entry in trimmed.Split(','))
        {
            string token = entry.Trim();
            if (token.Length == 0) return false;
            int colon = token.IndexOf(':');
            if (colon < 0) return false;
            string key = token[..colon].Trim();
            string number = token[(colon + 1)..].Trim();
            if (!TryDouble(number, out double value) || double.IsNaN(value) || double.IsInfinity(value))
                return false;
            switch (key)
            {
                case "precision": result.Precision = Clamp(value); break;
                case "discrete": result.Discrete = Clamp(value); break;
                default: return false;
            }
        }
        return true;
    }

    private static double Clamp(double value) => Math.Min(10_000.0, Math.Max(0.01, value));

    public static bool TryParseDecoration(string raw, out string decoration)
    {
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) { decoration = "auto"; return true; }
        if (StrictBool(trimmed) is bool flag) { decoration = flag ? "auto" : "none"; return true; }
        switch (trimmed.ToLowerInvariant())
        {
            case "auto": decoration = "auto"; return true;
            case "client": decoration = "client"; return true;
            case "server": decoration = "server"; return true;
            case "none": decoration = "none"; return true;
            default: decoration = "auto"; return false;
        }
    }

    public static bool TryParseFullscreen(string raw, out string mode)
    {
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) { mode = "false"; return true; }
        if (StrictBool(trimmed) is bool flag) { mode = flag ? "true" : "false"; return true; }
        switch (trimmed.ToLowerInvariant())
        {
            case "false": mode = "false"; return true;
            case "true": mode = "true"; return true;
            case "non-native": mode = "non-native"; return true;
            case "non-native-visible-menu": mode = "non-native-visible-menu"; return true;
            case "non-native-padded-notch": mode = "non-native-padded-notch"; return true;
            default: mode = "false"; return false;
        }
    }

    public static bool TryParseWindowSubtitle(string raw, out string mode)
    {
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) { mode = "false"; return true; }
        string lower = trimmed.ToLowerInvariant();
        if (lower == "false" || lower == "working-directory") { mode = lower; return true; }
        mode = "false";
        return false;
    }

    public static bool TryParseSplitPreserveZoom(string raw, out MacSplitPreserveZoom result)
    {
        result = new MacSplitPreserveZoom();
        string trimmed = raw.Trim();
        if (trimmed.Length == 0) return true;
        if (StrictBool(trimmed) is bool flag)
        {
            result.Navigation = flag;
            return true;
        }
        foreach (string part in trimmed.Split(','))
        {
            string token = part.Trim();
            bool enabled = true;
            if (token.StartsWith("no-", StringComparison.Ordinal))
            {
                enabled = false;
                token = token[3..];
            }
            if (token != "navigation") return false;
            result.Navigation = enabled;
        }
        return true;
    }

    public static bool TryParseFontCodepointMap(string value, out List<MacFontCodepointEntry> entries)
    {
        entries = new List<MacFontCodepointEntry>();
        string trimmed = value.Trim();
        int equals = trimmed.IndexOf('=');
        if (equals < 0) return false;
        string key = trimmed[..equals].Trim();
        string family = trimmed[(equals + 1)..].Trim();
        if (family.Length >= 2 && family.StartsWith("\"", StringComparison.Ordinal) &&
            family.EndsWith("\"", StringComparison.Ordinal))
        {
            family = family[1..^1];
        }
        if (key.Length == 0 || family.Length == 0) return false;
        if (!TryParseCodepointRanges(key, requirePrefix: true, out List<(uint, uint)> ranges)) return false;
        foreach ((uint lower, uint upper) in ranges)
            entries.Add(new MacFontCodepointEntry { Lower = lower, Upper = upper, Family = family });
        return entries.Count > 0;
    }

    public static bool TryParseClipboardCodepointMap(string value, out List<MacClipboardMapEntry> entries)
    {
        entries = new List<MacClipboardMapEntry>();
        int equals = value.IndexOf('=');
        if (equals < 0) return false;
        string key = value[..equals].Trim(' ', '\t');
        string replacementText = value[(equals + 1)..].Trim(' ', '\t');
        if (key.Length == 0) return false;

        string replacementKind;
        uint replacementCodepoint = 0;
        string replacementString = string.Empty;
        if (replacementText.StartsWith("U+", StringComparison.Ordinal))
        {
            string hex = replacementText[2..];
            if (hex.Length == 0)
                return false;
            foreach (char ch in hex)
                if (!IsHex(ch)) return false;
            if (!uint.TryParse(hex, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out uint code) ||
                code > 0x10FFFF || (code >= 0xD800 && code <= 0xDFFF))
                return false;
            replacementKind = "codepoint";
            replacementCodepoint = code;
        }
        else
        {
            replacementKind = "string";
            replacementString = replacementText;
        }

        if (!TryParseCodepointRanges(key, requirePrefix: true, out List<(uint, uint)> ranges)) return false;
        foreach ((uint lower, uint upper) in ranges)
        {
            entries.Add(new MacClipboardMapEntry
            {
                Lower = lower,
                Upper = upper,
                ReplacementKind = replacementKind,
                ReplacementCodepoint = replacementCodepoint,
                Replacement = replacementString,
            });
        }
        return entries.Count > 0;
    }

    private static bool IsHex(char ch) =>
        (ch >= '0' && ch <= '9') || (ch >= 'A' && ch <= 'F') || (ch >= 'a' && ch <= 'f');

    private static bool TryParseCodepointRanges(string key, bool requirePrefix, out List<(uint Lower, uint Upper)> result)
    {
        result = new List<(uint, uint)>();
        byte[] bytes = Encoding.UTF8.GetBytes(key);
        int index = 0;

        static bool IsSpace(byte b) => b == 0x20 || b == 0x09;
        static bool Hex(byte b) =>
            (b >= '0' && b <= '9') || (b >= 'A' && b <= 'F') || (b >= 'a' && b <= 'f');

        uint? ParseCodepoint(bool require)
        {
            if (index < bytes.Length && bytes[index] == (byte)'U')
            {
                index++;
                if (index >= bytes.Length || bytes[index] != (byte)'+') return null;
                index++;
            }
            else if (require)
            {
                return null;
            }
            int start = index;
            while (index < bytes.Length && Hex(bytes[index])) index++;
            if (index == start) return null;
            string text = Encoding.UTF8.GetString(bytes, start, index - start);
            if (!uint.TryParse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out uint value) ||
                value > 0x10FFFF)
                return null;
            return value;
        }

        void SkipSpaces()
        {
            while (index < bytes.Length && IsSpace(bytes[index])) index++;
        }

        SkipSpaces();
        if (index >= bytes.Length) return false;
        while (index < bytes.Length)
        {
            uint? lower = ParseCodepoint(requirePrefix);
            if (lower == null) return false;
            SkipSpaces();
            if (index >= bytes.Length)
            {
                result.Add((lower.Value, lower.Value));
                break;
            }
            if (bytes[index] == (byte)'-')
            {
                index++;
                SkipSpaces();
                uint? upper = ParseCodepoint(false);
                if (upper == null || lower.Value > upper.Value) return false;
                SkipSpaces();
                if (index < bytes.Length && bytes[index] != (byte)',') return false;
                result.Add((lower.Value, upper.Value));
                if (index < bytes.Length)
                {
                    index++;
                    SkipSpaces();
                    if (index >= bytes.Length) return false;
                }
                continue;
            }
            if (index >= bytes.Length || bytes[index] != (byte)',') return false;
            index++;
            SkipSpaces();
            if (index >= bytes.Length) return false;
            result.Add((lower.Value, lower.Value));
        }
        return result.Count > 0;
    }

    public static string StripOuterQuotes(string value)
    {
        if (value.Length >= 2 && value.StartsWith("\"", StringComparison.Ordinal) &&
            value.EndsWith("\"", StringComparison.Ordinal))
        {
            return value[1..^1];
        }
        return value;
    }

    public static string ParseConfigString(string raw)
    {
        string trimmed = raw.Trim();
        if (trimmed.Length < 2 || !trimmed.StartsWith("\"", StringComparison.Ordinal) ||
            !trimmed.EndsWith("\"", StringComparison.Ordinal))
        {
            return raw;
        }
        byte[] body = Encoding.UTF8.GetBytes(trimmed[1..^1]);
        var output = new List<byte>();
        int index = 0;

        static int Hex(byte b) => b switch
        {
            >= 48 and <= 57 => b - 48,
            >= 65 and <= 70 => b - 55,
            >= 97 and <= 102 => b - 87,
            _ => -1,
        };

        while (index < body.Length)
        {
            byte value = body[index];
            if (value != 92 || index + 1 >= body.Length)
            {
                output.Add(value);
                index++;
                continue;
            }
            index++;
            byte escape = body[index];
            index++;
            switch (escape)
            {
                case 110: output.Add(10); break;
                case 114: output.Add(13); break;
                case 116: output.Add(9); break;
                case 92: output.Add(92); break;
                case 34: output.Add(34); break;
                case 39: output.Add(39); break;
                case 48: output.Add(0); break;
                case 120:
                    if (index + 1 < body.Length && Hex(body[index]) >= 0 && Hex(body[index + 1]) >= 0)
                    {
                        output.Add((byte)((Hex(body[index]) << 4) | Hex(body[index + 1])));
                        index += 2;
                    }
                    else
                    {
                        output.Add(120);
                    }
                    break;
                case 117 when index + 1 < body.Length && body[index] == 123:
                {
                    int j = index + 1;
                    uint code = 0;
                    bool valid = false;
                    while (j < body.Length && body[j] != 125)
                    {
                        int digit = Hex(body[j]);
                        if (digit < 0 || code > (0x10FFFF >> 4)) { valid = false; break; }
                        code = (code << 4) | (uint)digit;
                        valid = true;
                        j++;
                    }
                    if (valid && j < body.Length && body[j] == 125 && IsScalar((int)code))
                    {
                        output.AddRange(Encoding.UTF8.GetBytes(char.ConvertFromUtf32((int)code)));
                        index = j + 1;
                    }
                    else
                    {
                        output.Add(117);
                    }
                    break;
                }
                default:
                    output.Add(escape);
                    break;
            }
        }
        try
        {
            return new UTF8Encoding(false, true).GetString(output.ToArray());
        }
        catch (DecoderFallbackException)
        {
            return Encoding.UTF8.GetString(output.ToArray());
        }
    }

    private static bool IsScalar(int codepoint) =>
        codepoint >= 0 && codepoint <= 0x10FFFF && !(codepoint >= 0xD800 && codepoint <= 0xDFFF);

    public static string NormalizeShellMode(string value)
    {
        string text = value.Trim().ToLowerInvariant();
        return text switch
        {
            "" or "detect" or "auto" or "true" => "detect",
            "none" or "false" => "none",
            "nu" or "nushell" => "nushell",
            _ => text,
        };
    }

    public static void ApplyShellFeatures(string? value, out bool cursor, out bool cursorSteady,
        out bool title, out bool sudo, out bool sshEnv, out bool sshTerminfo, out bool path)
    {
        cursor = false; cursorSteady = false; title = true; sudo = false;
        sshEnv = false; sshTerminfo = false; path = true;
        if (value == null) return;
        string lower = value.ToLowerInvariant();
        string[] tokens = lower.Split(new[] { ',', ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (string raw in tokens)
        {
            if (raw == "true")
            {
                cursor = true; title = true; sudo = true; sshEnv = true; sshTerminfo = true; path = true;
                continue;
            }
            if (raw == "false")
            {
                cursor = false; cursorSteady = false; title = false; sudo = false;
                sshEnv = false; sshTerminfo = false; path = false;
                continue;
            }
            string token = raw;
            bool enable = true;
            if (token.StartsWith("no-", StringComparison.Ordinal))
            {
                enable = false;
                token = token[3..];
            }
            bool steady = token.Contains(":steady", StringComparison.Ordinal);
            int colon = token.IndexOf(':');
            if (colon >= 0) token = token[..colon];
            switch (token)
            {
                case "cursor":
                    cursor = enable;
                    cursorSteady = enable && steady;
                    break;
                case "title": title = enable; break;
                case "sudo": sudo = enable; break;
                case "ssh-env": sshEnv = enable; break;
                case "ssh-terminfo": sshTerminfo = enable; break;
                case "path": path = enable; break;
            }
        }
    }
}
