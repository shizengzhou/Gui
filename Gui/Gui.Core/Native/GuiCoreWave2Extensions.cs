using System;
using System.Text;

namespace Gui.Term.Native;

public static unsafe class GuiCorePureWave2
{
    public static uint ModifierChord(string rules, uint physicalBits)
    {
        byte[] r = GuiCoreNative.Utf8Bytes(rules);
        fixed (byte* rp = r)
        {
            uint result = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_modifier_chord(rp, (nuint)r.Length, physicalBits, &result));
            return result;
        }
    }

    public static string FontFeatureName(string text)
    {
        byte[] b = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = b)
        {
            byte* copy = p;
            nuint len = (nuint)b.Length;
            return Encoding.UTF8.GetString(GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_font_feature_name(copy, len, dst, cap, outLen)));
        }
    }

    public static bool FontFeatureParse(string text, out uint tag, out uint parameter)
    {
        byte[] b = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = b)
        {
            uint t = 0, v = 1;
            int ok = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_font_feature_parse(p, (nuint)b.Length, &t, &v, &ok));
            tag = t;
            parameter = v;
            return ok != 0;
        }
    }

    public static string LinkPathResolve(string text, string? workingDirectory)
    {
        byte[] t = GuiCoreNative.Utf8Bytes(text);
        byte[] cwd = GuiCoreNative.Utf8Bytes(workingDirectory);
        fixed (byte* tp = t)
        fixed (byte* cp = cwd)
        {
            byte* textPtr = tp;
            nuint textLen = (nuint)t.Length;
            byte* cwdPtr = cp;
            nuint cwdLen = (nuint)cwd.Length;
            return Encoding.UTF8.GetString(GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_link_path_resolve(textPtr, textLen, cwdPtr, cwdLen, dst, cap, outLen)));
        }
    }

    public static bool PaletteMatches(string displayLabel, string englishLabel, string query)
    {
        byte[] d = GuiCoreNative.Utf8Bytes(displayLabel);
        byte[] e = GuiCoreNative.Utf8Bytes(englishLabel);
        byte[] q = GuiCoreNative.Utf8Bytes(query);
        fixed (byte* dp = d)
        fixed (byte* ep = e)
        fixed (byte* qp = q)
        {
            int match = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_palette_matches(dp, (nuint)d.Length, ep, (nuint)e.Length, qp, (nuint)q.Length, &match));
            return match != 0;
        }
    }

    public static int PaletteCompareLabels(string left, string right)
    {
        byte[] l = GuiCoreNative.Utf8Bytes(left);
        byte[] r = GuiCoreNative.Utf8Bytes(right);
        fixed (byte* lp = l)
        fixed (byte* rp = r)
        {
            int cmp = 0;
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_palette_compare_labels(lp, (nuint)l.Length, rp, (nuint)r.Length, &cmp));
            return cmp < 0 ? -1 : cmp > 0 ? 1 : 0;
        }
    }

    public static (int Start, int Length)[] PaletteMatchRanges(string text, string query)
    {
        byte[] t = GuiCoreNative.Utf8Bytes(text);
        byte[] q = GuiCoreNative.Utf8Bytes(query);
        fixed (byte* tp = t)
        fixed (byte* qp = q)
        {
            nuint needed = 0;
            int status = GuiCoreNative.gui_palette_match_ranges(tp, (nuint)t.Length, qp, (nuint)q.Length, null, 0, &needed);
            if (status == GuiCoreStatus.Empty || needed == 0) return Array.Empty<(int, int)>();
            GuiCoreNative.ThrowIfError(status);
            uint[] pairs = new uint[checked((int)needed * 2)];
            for (int attempt = 0; attempt < 4; attempt++)
            {
                nuint written = 0;
                fixed (uint* pp = pairs)
                {
                    status = GuiCoreNative.gui_palette_match_ranges(tp, (nuint)t.Length, qp, (nuint)q.Length, pp, (nuint)(pairs.Length / 2), &written);
                }
                if (status == GuiCoreStatus.BufferTooSmall)
                {
                    pairs = new uint[checked((int)written * 2)];
                    continue;
                }
                GuiCoreNative.ThrowIfError(status);
                var result = new (int Start, int Length)[(int)written];
                for (int i = 0; i < result.Length; i++)
                    result[i] = ((int)pairs[i * 2], (int)pairs[i * 2 + 1]);
                return result;
            }
            throw new GuiCoreNativeException(GuiCoreStatus.BufferTooSmall, "palette match ranges retry limit exceeded");
        }
    }

    public static string LaunchArgumentsParseJson(string[] args)
    {
        string joined = string.Join("\n", args);
        byte[] input = GuiCoreNative.Utf8Bytes(joined);
        fixed (byte* p = input)
        {
            byte* ptr = p;
            nuint len = (nuint)input.Length;
            return Encoding.UTF8.GetString(GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_launch_arguments_parse(ptr, len, dst, cap, outLen)));
        }
    }

    public static byte[]? ColorReportApply(byte[] data, string format)
    {
        byte[] fmt = GuiCoreNative.Utf8Bytes(format);
        fixed (byte* dp = data)
        fixed (byte* fp = fmt)
        {
            byte* dataPtr = dp;
            nuint dataLen = (nuint)data.Length;
            byte* fmtPtr = fp;
            nuint fmtLen = (nuint)fmt.Length;
            nuint needed = 0;
            int suppressed = 0;
            int status = GuiCoreNative.gui_color_report_apply(dataPtr, dataLen, fmtPtr, fmtLen, null, 0, &needed, &suppressed);
            if (status == GuiCoreStatus.Empty || suppressed != 0) return null;
            GuiCoreNative.ThrowIfError(status);
            byte[] buffer = new byte[(int)needed];
            nuint written = 0;
            fixed (byte* bp = buffer)
            {
                status = GuiCoreNative.gui_color_report_apply(dataPtr, dataLen, fmtPtr, fmtLen, bp, (nuint)buffer.Length, &written, &suppressed);
            }
            if (status == GuiCoreStatus.Empty || suppressed != 0) return null;
            GuiCoreNative.ThrowIfError(status);
            if ((int)written != buffer.Length) Array.Resize(ref buffer, (int)written);
            return buffer;
        }
    }

    public static string RestoreWithoutDividers(string text)
    {
        byte[] input = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = input)
        {
            byte* ptr = p;
            nuint len = (nuint)input.Length;
            return Encoding.UTF8.GetString(GuiCoreNative.ReadBytes((byte* dst, nuint cap, nuint* outLen) =>
                GuiCoreNative.gui_restore_without_dividers(ptr, len, dst, cap, outLen)));
        }
    }
}

public static unsafe class GuiCoreSessionWave2Extensions
{
    public static void SetEnquiryResponse(this GuiCoreSession session, string text)
    {
        byte[] b = GuiCoreNative.Utf8Bytes(text);
        fixed (byte* p = b)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_enquiry_response(session.NativeHandle, p, (nuint)b.Length));
        }
    }

    public static void SetOscColorReportFormat(this GuiCoreSession session, string format)
    {
        byte[] b = GuiCoreNative.Utf8Bytes(format);
        fixed (byte* p = b)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_osc_color_report_format(session.NativeHandle, p, (nuint)b.Length));
        }
    }

    public static GuiProgramStatus GetProgramStatus(this GuiCoreSession session)
    {
        var native = new GuiProgramStatus { StructSize = (uint)System.Runtime.InteropServices.Marshal.SizeOf<GuiProgramStatus>() };
        unsafe
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_program_status(session.NativeHandle, &native));
        }
        return native;
    }

    public static string? GetProgramStatusField(this GuiCoreSession session, int which)
    {
        ulong h = session.NativeHandle;
        byte[] bytes = ReadOptionalBuffer((byte* dst, nuint cap, nuint* outLen) =>
            GuiCoreNative.gui_session_program_status_text(h, which, dst, cap, outLen));
        return bytes.Length == 0 ? null : Encoding.UTF8.GetString(bytes);
    }

    public static ulong? TickKittyAnimation(this GuiCoreSession session, ulong nowMs)
    {
        ulong h = session.NativeHandle;
        ulong next = 0;
        int playing = 0;
        unsafe
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_kitty_animation_tick(h, nowMs, &next, &playing));
        }
        return playing != 0 ? next : (ulong?)null;
    }

    public static void SetOwnerAttached(this GuiCoreSession session, bool attached)
    {
        ulong h = session.NativeHandle;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_session_set_owner_attached(h, attached ? 1 : 0));
    }

    private static unsafe byte[] ReadOptionalBuffer(NativeBufferWriter writer)
    {
        nuint needed = 0;
        int status = writer(null, 0, &needed);
        if (status == GuiCoreStatus.Empty) return Array.Empty<byte>();
        GuiCoreNative.ThrowIfError(status);
        byte[] buffer = new byte[(int)needed];
        nuint written = 0;
        fixed (byte* bp = buffer)
        {
            status = writer(bp, (nuint)buffer.Length, &written);
        }
        if (status == GuiCoreStatus.Empty) return Array.Empty<byte>();
        GuiCoreNative.ThrowIfError(status);
        if ((int)written != buffer.Length) Array.Resize(ref buffer, (int)written);
        return buffer;
    }
}
