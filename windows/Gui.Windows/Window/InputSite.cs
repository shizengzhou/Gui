using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace Gui.Term;

/// <summary>
/// Silences the system beep that WinUI produces for Alt combinations.
///
/// WinUI hands WM_SYSCHAR from its child "InputSiteWindowClass" windows to DefWindowProc,
/// which plays the default system sound for any Alt chord that produced a character.
/// Alt+Shift+Plus / Alt+Shift+Minus and Alt+1..9 (tab switching) are swallowed at that
/// window, so those chords never beep. The flag is armed only by those keys, so Alt+Space
/// and other Alt combinations keep their normal behaviour.
///
/// These windows are also where the keyboard has to sit, since WinUI routes every key
/// through them: the frame's own WM_SETFOCUS hands the keyboard here, the way Windows
/// Terminal's IslandWindow does for its XAML island.
/// </summary>
internal static class InputSite
{
    private const int WM_SETFOCUS = 0x0007;
    private const int WM_SYSKEYDOWN = 0x0104;
    private const int WM_SYSKEYUP = 0x0105;
    private const int WM_SYSCHAR = 0x0106;
    private const int WM_KILLFOCUS = 0x0008;

    private const int VK_OEM_PLUS = 0xBB;
    private const int VK_OEM_MINUS = 0xBD;
    private const int VK_ADD = 0x6B;
    private const int VK_SUBTRACT = 0x6D;
    private const int VK_1 = 0x31;
    private const int VK_9 = 0x39;

    private const uint SubclassId = 1;
    private const uint RootSubclassId = 2;

    // One entry per top-level window: the input-site children WinUI created under it. A
    // process can host several terminal windows, and each hands its own keyboard over.
    private static readonly Dictionary<IntPtr, List<IntPtr>> Sites = new();
    private static bool _armed;

    // The delegate must outlive the subclass registration.
    private static readonly Win32.SubclassProc Proc = OnMessage;
    private static readonly Win32.SubclassProc FrameProc = OnFrameMessage;
    private static readonly EnumWindowsProc EnumProc = OnChildWindow;

    /// <summary>
    /// Subclasses every existing input-site window of one frame, and the frame itself. Safe
    /// to call repeatedly: a window that attaches before WinUI built its input site is
    /// retried once the site exists.
    /// </summary>
    public static int Install(IntPtr root)
    {
        if (root == IntPtr.Zero) return 0;
        if (!Sites.TryGetValue(root, out List<IntPtr>? sites))
        {
            sites = new List<IntPtr>();
            Sites[root] = sites;
            Win32.SetWindowSubclass(root, FrameProc, RootSubclassId, IntPtr.Zero);
        }
        if (sites.Count > 0) return sites.Count;
        EnumChildWindows(root, EnumProc, root);
        return sites.Count;
    }

    /// <summary>Unhooks one window; the other windows of the process keep their own sites.</summary>
    public static void Release(IntPtr root)
    {
        if (!Sites.Remove(root, out List<IntPtr>? sites)) return;
        foreach (IntPtr hwnd in sites)
        {
            if (Win32.IsWindow(hwnd)) Win32.RemoveWindowSubclass(hwnd, Proc, SubclassId);
        }
        if (Win32.IsWindow(root)) Win32.RemoveWindowSubclass(root, FrameProc, RootSubclassId);
        _armed = false;
    }

    /// <summary>
    /// Hands the keyboard to the XAML input site. Windows Terminal's IslandWindow does the
    /// same from its WM_SETFOCUS: WinUI only feeds keys to that child window, so a tool that
    /// calls SetFocus on this process's top-level window (PowerToys' Alt+` / Window Hopper
    /// does exactly that) would otherwise leave the keyboard parked on the frame, where no
    /// routed XAML key event — shortcut or keystroke — can run.
    /// </summary>
    public static bool FocusInputSite(IntPtr root)
    {
        if (!Sites.TryGetValue(root, out List<IntPtr>? sites)) return false;
        foreach (IntPtr hwnd in sites)
        {
            if (!Win32.IsWindow(hwnd)) continue;
            if (Win32.SetFocus(hwnd) != IntPtr.Zero) return true;
        }
        return false;
    }

    private static bool OnChildWindow(IntPtr hwnd, IntPtr root)
    {
        if (!Sites.TryGetValue(root, out List<IntPtr>? sites)) return true;
        var name = new StringBuilder(128);
        if (Win32.GetClassName(hwnd, name, name.Capacity) > 0 &&
            name.ToString() == "InputSiteWindowClass" &&
            Win32.SetWindowSubclass(hwnd, Proc, SubclassId, IntPtr.Zero))
        {
            sites.Add(hwnd);
        }
        return true;
    }

    private static bool IsSilencedKey(int key) =>
        key is VK_OEM_PLUS or VK_OEM_MINUS or VK_ADD or VK_SUBTRACT ||
        (key is >= VK_1 and <= VK_9);

    /// <summary>
    /// The frame's own messages. A window procedure that hosts a XAML island hands the
    /// keyboard to it on WM_SETFOCUS instead of keeping it on the frame; Windows Terminal's
    /// IslandWindow does the same. Without it, anything that calls SetFocus on the frame
    /// (PowerToys' Alt+` / Window Hopper does: BringWindowToTop, SetForegroundWindow,
    /// SetFocus) parks the keyboard outside the island and every key is lost — typing and
    /// shortcuts alike, until a click puts the focus back on the input site.
    /// </summary>
    private static IntPtr OnFrameMessage(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam,
        IntPtr id, IntPtr data)
    {
        // Swallowed, as Windows Terminal does: the frame itself never holds the keyboard.
        if (message == WM_SETFOCUS && FocusInputSite(hwnd)) return IntPtr.Zero;
        return Win32.DefSubclassProc(hwnd, message, wParam, lParam);
    }

    private static IntPtr OnMessage(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam,
        IntPtr id, IntPtr data)
    {
        switch (message)
        {
            case WM_SYSKEYDOWN when IsSilencedKey(wParam.ToInt32()):
                _armed = true;
                break;
            case WM_SYSKEYUP when IsSilencedKey(wParam.ToInt32()):
                _armed = false;
                break;
            case WM_SYSCHAR when _armed:
                _armed = false;
                return IntPtr.Zero;
            case WM_KILLFOCUS:
                _armed = false;
                break;
        }
        return Win32.DefSubclassProc(hwnd, message, wParam, lParam);
    }

    private delegate bool EnumWindowsProc(IntPtr hwnd, IntPtr lParam);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool EnumChildWindows(IntPtr parent, EnumWindowsProc callback, IntPtr lParam);
}
