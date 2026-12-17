using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Graphics;

namespace Gui.Term;

/// <summary>
/// The settings page in a window of its own. It is a plain window rather than a
/// <see cref="Gui.MainWindow"/>: it runs no shell, so it must stay out of
/// "window-save-state" and out of the window "gui +new-tab" targets. One instance is kept —
/// a second request brings the open window to the front instead of opening another one that
/// would write the same file.
/// </summary>
internal sealed class SettingsWindow
{
    private const int DefaultWidthDip = 980;
    private const int DefaultHeightDip = 680;

    private static SettingsWindow? _instance;

    private Window? _window;
    private Grid? _root;
    private Workspace? _workspace;

    /// <summary>Set while the app tears the window down, so no change is broadcast into it.</summary>
    private bool _quitting;

    private SettingsWindow()
    {
    }

    /// <summary>Opens the settings window, or brings the open one to the front.</summary>
    public static void Open()
    {
        _instance ??= new SettingsWindow();
        _instance.OpenCore();
    }

    /// <summary>
    /// Closes the settings window without broadcasting into the windows that are going away
    /// with it; used by "quit" and when the last terminal window closes.
    /// </summary>
    public static void CloseIfOpen()
    {
        if (_instance is not { _window: { } window } settings) return;
        settings._quitting = true;
        try
        {
            window.Close();
        }
        catch (Exception error)
        {
            Diag.LogException("settings.close", error);
        }
    }

    /// <summary>The theme is process-wide; the settings window repaints with the other windows.</summary>
    public static void ApplyThemeFrom(Config config, Workspace source)
    {
        if (_instance?._workspace is not { } workspace || ReferenceEquals(workspace, source)) return;
        workspace.ApplyThemeFrom(config);
    }

    /// <summary>The OS appearance changed; follow it when this window uses "system".</summary>
    public static void ApplySystemTheme() => _instance?._workspace?.ApplySystemTheme();

    /// <summary>A peer window persisted a process-wide setting; re-read the file here too.</summary>
    public static void ReloadFromPeer(Workspace source)
    {
        if (_instance?._workspace is not { } workspace || ReferenceEquals(workspace, source)) return;
        // Peer changes are reported by the window that made them; a settings page only
        // re-reads the values without popping another config-problems dialog.
        workspace.ReloadFromPeer(reportProblems: false);
    }

    // ---------------- window ----------------

    private void OpenCore()
    {
        if (_window is { } existing)
        {
            IntPtr open = WinRT.Interop.WindowNative.GetWindowHandle(existing);
            if (open != IntPtr.Zero && IsIconic(open)) Win32.ShowWindow(open, SW_RESTORE);
            existing.Activate();
            return;
        }

        _window = new Window();
        // Subscribed before the workspace exists: a failure while Attach builds it would
        // otherwise leave a window with timers that nothing ever closes.
        _window.Closed += (_, _) => OnClosed();
        _root = new Grid();
        _window.Content = _root;

        try
        {
            SizeAndCenter(_window);
            // The settings window resolves the launch flags the terminal window did, and keeps
            // them for its reloads: a page rebuild driven by another window re-applies them
            // instead of falling back to the file, which would flip the process-wide language.
            Config config = Config.Load();
            if (App.LaunchOverrides.Count > 0) config.ApplyOverrides(App.LaunchOverrides);
            _workspace = new Workspace(config, settingsOnly: true, launchOverrides: App.LaunchOverrides);
            _workspace.Attach(_root, _window);

            _window.AppWindow.Title = Strings.SettingsTitle;
            string icon = Path.Combine(AppContext.BaseDirectory, "Assets", "app.ico");
            if (File.Exists(icon))
            {
                _window.AppWindow.SetIcon(icon);
                _window.AppWindow.SetTaskbarIcon(icon);
            }
        }
        catch (Exception error)
        {
            Diag.LogException("settings.open", error);
            Window? broken = _window;
            OnClosed();
            // Guarded: Close() raises Closed, which re-enters the null-safe OnClosed above.
            if (broken is not null) Diag.Guard("settings.close", broken.Close);
            return;
        }

        // Another window may have changed the config while this page was being edited; the
        // rebuild waits until nothing on it is in use.
        _window.Activated += (_, args) =>
        {
            if (args.WindowActivationState == WindowActivationState.Deactivated) return;
            _workspace?.RefreshSettingsPageIfStale();
        };

        _window.Activate();
    }

    private void OnClosed()
    {
        Workspace? workspace = _workspace;
        bool quitting = _quitting;
        _workspace = null;
        _root = null;
        _window = null;
        _quitting = false;

        try
        {
            // A change still waiting on its debounce has to reach the terminal windows; the
            // ones the app is closing along with this window would only be rebuilt for nothing.
            if (!quitting) workspace?.FlushSettingsBroadcast();
            workspace?.Close();
        }
        catch (Exception error)
        {
            Diag.LogException("settings.closed", error);
        }
    }

    /// <summary>Sizes the window to the settings page's default size in DIPs and centers it.</summary>
    private static void SizeAndCenter(Window window)
    {
        IntPtr hwnd = WinRT.Interop.WindowNative.GetWindowHandle(window);
        double scale = hwnd == IntPtr.Zero ? 1.0 : Win32.GetDpiForWindow(hwnd) / 96.0;

        DisplayArea area = DisplayArea.GetFromWindowId(window.AppWindow.Id, DisplayAreaFallback.Primary);
        RectInt32 work = area.WorkArea;

        int width = (int)Math.Min(DefaultWidthDip * scale, work.Width * 0.95);
        int height = (int)Math.Min(DefaultHeightDip * scale, work.Height * 0.95);
        int x = work.X + Math.Max(0, (work.Width - width) / 2);
        int y = work.Y + Math.Max(0, (work.Height - height) / 2);

        window.AppWindow.Resize(new SizeInt32(width, height));
        window.AppWindow.Move(new PointInt32(x, y));
    }

    private const int SW_RESTORE = 9;

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hwnd);
}
