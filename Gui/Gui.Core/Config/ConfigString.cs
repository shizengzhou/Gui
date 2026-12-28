using System;
using System.Collections.Generic;
using System.Text;

namespace Gui.Term;

/// <summary>Error kinds of Ghostty's Zig string-literal parser.</summary>
public enum ConfigStringError
{
    InvalidEscape = 1,
    InvalidUnicode = 2,
    InvalidUTF8 = 3,
}

/// <summary>
/// Decodes Ghostty's Zig string-literal escapes (src/config/string.zig): \n \r \t \\ \' \"
/// \xNN (one raw byte) and \u{...} (UTF-8 encoded codepoint). Shared by keybind "text:"
/// actions, "input", link rules and "selection-word-chars".
/// </summary>
public static class ConfigString
{
    public static bool TryParseBytes(string raw, out byte[] bytes, out ConfigStringError error)
    {
        byte[] input = Encoding.UTF8.GetBytes(raw);
        var output = new List<byte>(input.Length);
        int index = 0;
        bytes = Array.Empty<byte>();
        error = default;

        while (index < input.Length)
        {
            byte value = input[index];
            if (value != (byte)'\\')
            {
                output.Add(value);
                index++;
                continue;
            }

            index++;
            if (index >= input.Length)
            {
                error = ConfigStringError.InvalidEscape;
                return false;
            }

            byte escape = input[index++];
            switch (escape)
            {
                case (byte)'n': output.Add(0x0A); break;
                case (byte)'r': output.Add(0x0D); break;
                case (byte)'t': output.Add(0x09); break;
                case (byte)'\\': output.Add(0x5C); break;
                case (byte)'\'': output.Add(0x27); break;
                case (byte)'"': output.Add(0x22); break;

                case (byte)'x':
                {
                    if (index + 1 >= input.Length ||
                        !TryHex(input[index], out int high) || !TryHex(input[index + 1], out int low))
                    {
                        error = ConfigStringError.InvalidEscape;
                        return false;
                    }
                    output.Add((byte)((high << 4) | low));
                    index += 2;
                    break;
                }

                case (byte)'u':
                {
                    if (index >= input.Length || input[index] != (byte)'{')
                    {
                        error = ConfigStringError.InvalidEscape;
                        return false;
                    }
                    index++;
                    int start = index;
                    while (index < input.Length && input[index] != (byte)'}') index++;
                    if (index >= input.Length || index == start)
                    {
                        error = ConfigStringError.InvalidEscape;
                        return false;
                    }

                    int digits = index - start;
                    if (digits > 6)
                    {
                        error = ConfigStringError.InvalidUnicode;
                        return false;
                    }

                    int codepoint = 0;
                    for (int i = start; i < index; i++)
                    {
                        if (!TryHex(input[i], out int digit))
                        {
                            error = ConfigStringError.InvalidEscape;
                            return false;
                        }
                        codepoint = (codepoint << 4) | digit;
                    }

                    index++; // consume }
                    if (!IsScalar(codepoint))
                    {
                        error = ConfigStringError.InvalidUnicode;
                        return false;
                    }
                    output.AddRange(Encoding.UTF8.GetBytes(char.ConvertFromUtf32(codepoint)));
                    break;
                }

                default:
                    error = ConfigStringError.InvalidEscape;
                    return false;
            }
        }

        bytes = output.ToArray();
        return true;
    }

    public static bool TryParseString(string raw, out string value, out ConfigStringError error)
    {
        value = string.Empty;
        if (!TryParseBytes(raw, out byte[] bytes, out error)) return false;
        try
        {
            value = new UTF8Encoding(false, true).GetString(bytes);
            return true;
        }
        catch (DecoderFallbackException)
        {
            error = ConfigStringError.InvalidUTF8;
            return false;
        }
    }

    public static bool TryParseCodepoints(string raw, out uint[] codepoints, out ConfigStringError error)
    {
        byte[] input = Encoding.UTF8.GetBytes(raw);
        var result = new List<uint>();
        int index = 0;
        codepoints = Array.Empty<uint>();
        error = default;

        while (index < input.Length)
        {
            byte value = input[index];
            if (value == (byte)'\\')
            {
                index++;
                if (index >= input.Length)
                {
                    error = ConfigStringError.InvalidEscape;
                    return false;
                }

                byte escape = input[index++];
                switch (escape)
                {
                    case (byte)'n': result.Add(0x0A); break;
                    case (byte)'r': result.Add(0x0D); break;
                    case (byte)'t': result.Add(0x09); break;
                    case (byte)'\\': result.Add(0x5C); break;
                    case (byte)'\'': result.Add(0x27); break;
                    case (byte)'"': result.Add(0x22); break;

                    case (byte)'x':
                    {
                        if (index + 1 >= input.Length ||
                            !TryHex(input[index], out int high) || !TryHex(input[index + 1], out int low))
                        {
                            error = ConfigStringError.InvalidEscape;
                            return false;
                        }
                        result.Add((uint)((high << 4) | low));
                        index += 2;
                        break;
                    }

                    case (byte)'u':
                    {
                        if (index >= input.Length || input[index] != (byte)'{')
                        {
                            error = ConfigStringError.InvalidEscape;
                            return false;
                        }
                        index++;
                        int start = index;
                        while (index < input.Length && input[index] != (byte)'}') index++;
                        if (index >= input.Length || index == start)
                        {
                            error = ConfigStringError.InvalidEscape;
                            return false;
                        }

                        int digits = index - start;
                        if (digits > 6)
                        {
                            error = ConfigStringError.InvalidUnicode;
                            return false;
                        }

                        int codepoint = 0;
                        for (int i = start; i < index; i++)
                        {
                            if (!TryHex(input[i], out int digit))
                            {
                                error = ConfigStringError.InvalidEscape;
                                return false;
                            }
                            codepoint = (codepoint << 4) | digit;
                        }

                        index++; // consume }
                        if (!IsScalar(codepoint))
                        {
                            error = ConfigStringError.InvalidUnicode;
                            return false;
                        }
                        result.Add((uint)codepoint);
                        break;
                    }

                    default:
                        error = ConfigStringError.InvalidEscape;
                        return false;
                }
                continue;
            }

            int length;
            if (value < 0x80) length = 1;
            else if ((value & 0xE0) == 0xC0) length = 2;
            else if ((value & 0xF0) == 0xE0) length = 3;
            else if ((value & 0xF8) == 0xF0) length = 4;
            else
            {
                error = ConfigStringError.InvalidUnicode;
                return false;
            }

            if (index + length > input.Length)
            {
                error = ConfigStringError.InvalidUnicode;
                return false;
            }

            var slice = new ReadOnlySpan<byte>(input, index, length);
            try
            {
                string text = new UTF8Encoding(false, true).GetString(slice);
                if (text.Length == 0 || !Rune.TryGetRuneAt(text, 0, out Rune rune) || rune.Utf16SequenceLength != text.Length)
                {
                    error = ConfigStringError.InvalidUnicode;
                    return false;
                }
                result.Add((uint)rune.Value);
            }
            catch (DecoderFallbackException)
            {
                error = ConfigStringError.InvalidUnicode;
                return false;
            }
            index += length;
        }

        codepoints = result.ToArray();
        return true;
    }

    private static bool IsScalar(int codepoint) =>
        codepoint >= 0 && codepoint <= 0x10FFFF && !(codepoint >= 0xD800 && codepoint <= 0xDFFF);

    private static bool TryHex(byte value, out int result)
    {
        if (value >= (byte)'0' && value <= (byte)'9') { result = value - (byte)'0'; return true; }
        if (value >= (byte)'A' && value <= (byte)'F') { result = value - (byte)'A' + 10; return true; }
        if (value >= (byte)'a' && value <= (byte)'f') { result = value - (byte)'a' + 10; return true; }
        result = -1;
        return false;
    }
}
