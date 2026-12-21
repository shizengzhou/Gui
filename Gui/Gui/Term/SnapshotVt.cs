using System;
using System.Text;

namespace Gui.Term;

/// <summary>
/// Turns a saved terminal snapshot into the VT text a restored pane writes at its real grid.
/// </summary>
internal static unsafe class SnapshotVt
{
    /// <summary>
    /// Re-encodes a saved snapshot as VT text that recreates its screen and scrollback, or
    /// null when the snapshot cannot be decoded or formatted.
    /// </summary>
    internal static string? Format(byte[] snapshot)
    {
        if (snapshot.Length == 0) return null;

        IntPtr terminal = IntPtr.Zero;
        IntPtr decoder = IntPtr.Zero;
        IntPtr formatter = IntPtr.Zero;
        try
        {
            fixed (byte* data = snapshot)
            {
                if (GhosttyNative.ghostty_snapshot_decoder_new_buf(
                        IntPtr.Zero, out decoder, data, (nuint)snapshot.Length) != GhosttyNative.SUCCESS)
                    return null;
            }

            if (GhosttyNative.ghostty_snapshot_decoder_decode(decoder, out terminal) != GhosttyNative.SUCCESS ||
                terminal == IntPtr.Zero)
                return null;

            if (GhosttyNative.ghostty_formatter_terminal_new(IntPtr.Zero, out formatter, terminal) != 0)
                return null;
            unsafe
            {
                int emit = GhosttyNative.FORMAT_VT;
                GhosttyNative.ghostty_formatter_set(formatter, GhosttyNative.FMT_OPT_EMIT, &emit);
                uint extras = GhosttyNative.FMT_EXTRAS_RESTORE;
                GhosttyNative.ghostty_formatter_set(formatter, GhosttyNative.FMT_OPT_EXTRAS, &extras);
                // A soft-wrapped row must go back out as one logical line, not as separate
                // physical rows with hard newlines: only then does replaying the text at the
                // real grid re-establish the WRAP flags the link matcher relies on.
                byte unwrap = 1;
                GhosttyNative.ghostty_formatter_set(formatter, GhosttyNative.FMT_OPT_UNWRAP, &unwrap);
            }

            unsafe
            {
                GhosttyNative.ghostty_formatter_format_buf(formatter, null, 0, out nuint needed);
                if (needed == 0) return null;

                var buffer = new byte[(int)needed];
                fixed (byte* p = buffer)
                {
                    if (GhosttyNative.ghostty_formatter_format_buf(formatter, p, (nuint)buffer.Length, out nuint written) != 0)
                        return null;
                    return Encoding.UTF8.GetString(buffer, 0, (int)written);
                }
            }
        }
        catch (Exception error)
        {
            Diag.LogException("Session.formatSnapshot", error);
            return null;
        }
        finally
        {
            if (formatter != IntPtr.Zero) GhosttyNative.ghostty_formatter_free(formatter);
            if (terminal != IntPtr.Zero) GhosttyNative.ghostty_terminal_free(terminal);
            if (decoder != IntPtr.Zero) GhosttyNative.ghostty_snapshot_decoder_free(decoder);
        }
    }
}
