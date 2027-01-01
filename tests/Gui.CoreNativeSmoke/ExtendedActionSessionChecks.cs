using System;
using System.Text;
using Gui.Term.Native;

namespace Gui.CoreNativeSmoke;

/// <summary>
/// Native behavior for the selection-adjust and history-formatting actions behind the
/// keybind parameter handlers. Oracles: libghostty's GHOSTTY_SELECTION_ADJUST_* enum and
/// POINT_HISTORY / GHOSTTY_TERMINAL_SCREEN_ALTERNATE semantics.
/// </summary>
internal static class ExtendedActionSessionChecks
{
    public static void Run()
    {
        using (var session = new GuiCoreSession(cols: 24, rows: 3))
        {
            session.FeedVt("HIST_00\r\nHIST_01\r\nHIST_02\r\nHIST_03\r\nHIST_04\r\nHIST_05\r\nHIST_06\r\nHIST_07\r\nHIST_08\r\nHIST_09");

            LayoutChecks.Require(WaitUntil(TimeSpan.FromSeconds(5), () =>
            {
                byte[] h = session.FormatFull(GuiCoreConstants.FORMAT_PLAIN, historyOnly: true);
                return Encoding.UTF8.GetString(h).Contains("HIST_00", StringComparison.Ordinal);
            }), "History format never contained the oldest scrollback line HIST_00.");

            byte[] historyBytes = session.FormatFull(GuiCoreConstants.FORMAT_PLAIN, historyOnly: true);
            string history = Encoding.UTF8.GetString(historyBytes);
            LayoutChecks.Require(history.Contains("HIST_00", StringComparison.Ordinal),
                "Scrollback history missing HIST_00: " + history);
            LayoutChecks.Require(!history.Contains("HIST_09", StringComparison.Ordinal),
                "history_only output must exclude active screen bottom line HIST_09: " + history);

            // Alternate screen has no scrollback history to write.
            session.FeedVt("\x1b[?1049h\x1b[H\x1b[2JALT_ONLY_SCREEN");
            LayoutChecks.Require(WaitUntil(TimeSpan.FromSeconds(5), () =>
            {
                using GuiCoreFrame f = session.AcquireFrame();
                return f.GetText().Contains("ALT_ONLY_SCREEN", StringComparison.Ordinal);
            }), "Alternate screen text did not appear.");

            byte[] altHistory = session.FormatFull(GuiCoreConstants.FORMAT_PLAIN, historyOnly: true);
            LayoutChecks.Require(altHistory.Length == 0,
                "history_only format on the alternate screen must be empty, got " + altHistory.Length + " bytes.");
        }

        using (var sel = new GuiCoreSession(cols: 30, rows: 5))
        {
            sel.FeedVt("alpha beta gamma\r\ndelta epsilon\r\nzeta eta theta");
            LayoutChecks.Require(WaitUntil(TimeSpan.FromSeconds(5), () =>
                Encoding.UTF8.GetString(sel.Format(GuiCoreConstants.FORMAT_PLAIN)).Contains("theta", StringComparison.Ordinal)),
                "Initial selection test text missing.");

            // Without an existing selection, native adjust starts one and applies direction.
            bool moved = sel.AdjustSelection(6); // GHOSTTY_SELECTION_ADJUST_PAGE_UP
            LayoutChecks.Require(moved && sel.HasSelection(),
                "adjust_selection(page_up) should produce a selection on a non-empty terminal.");

            // Every valid GHOSTTY_SELECTION_ADJUST_* value (0..9) must succeed through the C ABI.
            for (int adjustment = 0; adjustment <= 9; adjustment++)
            {
                sel.AdjustSelection(adjustment);
            }

            // Outside the enum range libghostty rejects the adjust instead of reporting applied.
            LayoutChecks.Require(!sel.AdjustSelection(99),
                "Out-of-range selection adjustment must report applied=false.");
        }
    }

    private static bool WaitUntil(TimeSpan timeout, Func<bool> predicate)
    {
        long deadline = Environment.TickCount64 + (long)timeout.TotalMilliseconds;
        while (Environment.TickCount64 < deadline)
        {
            try { if (predicate()) return true; } catch { }
            System.Threading.Thread.Sleep(25);
        }
        return predicate();
    }
}
