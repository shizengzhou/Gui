using System;
using System.Collections.Generic;
using System.Linq;
using Microsoft.UI.Xaml;

namespace Gui;

/// <summary>
/// Application object. Resolves the config and theme before the first window exists,
/// because WinUI applies the requested theme to chrome, scrollbars and flyouts at
/// creation time.
/// </summary>
public partial class App : Application
{
    /// <summary>
    /// Every open window is referenced here: WinUI drops a Window that nothing holds, and the
    /// Closed handler removes it again so closing the last one lets the process exit.
    /// </summary>
    private readonly List<Window> _windows = new();

    /// <summary>
    /// The window `gui +new-tab` targets: the last one that was activated. Null until the
    /// first window appears, at which point the newest window is used instead.
    /// </summary>
    private MainWindow? _active;

    /// <summary>
    /// The last activated window's workspace. "global:" bindings fire while another
    /// application has the focus, so they run against the window the user last used.
    /// </summary>
    internal static Term.Workspace? ActiveWorkspace =>
        Application.Current is App { _active: { } window } ? window.Workspace : null;

    /// <summary>
    /// Runs a global chord's action on the last activated window. "global:" implies "all:",
    /// so the action is applied to the whole application. The quick terminal is the one
    /// action that works without a window.
    /// </summary>
    private static void FireGlobalAction(string action)
    {
        if (ActiveWorkspace is { } workspace)
        {
            workspace.RunGlobalAction(action);
            return;
        }

        if (string.Equals(action, "toggle_quick_terminal", StringComparison.Ordinal))
        {
            Term.QuickTerminal.Toggle();
            return;
        }

        Diag.Debug("hotkey", $"'{action}' has no window to run on");
    }

    /// <summary>The CLI control channel, started with the first window.</summary>
    private Term.IpcServer? _ipc;

    /// <summary>
    /// Windows' own light/dark appearance, watched so "window-theme = system" follows the OS
    /// without a restart. ColorValuesChanged arrives on a worker thread, so the repaint is
    /// marshalled through <see cref="_uiQueue"/>.
    /// </summary>
    private Windows.UI.ViewManagement.UISettings? _uiSettings;
    private Microsoft.UI.Dispatching.DispatcherQueue? _uiQueue;

    /// <summary>The config read at startup; "window-save-state" and language live here.</summary>
    private readonly Term.Config _config;

    /// <summary>"-e COMMAND" from the command line, when "gui +new-tab" started this process.</summary>
    private readonly string? _launchCommand;

    /// <summary>"--working-directory=DIR" from the command line.</summary>
    private readonly string? _launchDirectory;

    /// <summary>
    /// Ghostty's launch flags ("--background=282c34") as "key=value" lines. They belong to the
    /// process the way the config file does: the theme, the chrome and every window built here
    /// see them, because this app resolves its palette once per process.
    /// </summary>
    private readonly List<string> _launchOverrides;

    /// <summary>
    /// Those flags, for the windows that build their own workspace (settings, quick terminal):
    /// a reload has to put them back on top of the file, as the main window does, or the
    /// process-wide language it selected here would flip to the file's on the first peer reload.
    /// </summary>
    internal static IReadOnlyList<string> LaunchOverrides =>
        Current is App app ? app._launchOverrides : Array.Empty<string>();

    /// <summary>
    /// Set for a second instance started by "gui --key=value" while another Gui is running:
    /// its windows are a scratch view, so they must not overwrite the saved session of the
    /// instance the user is actually working in.
    /// </summary>
    private readonly bool _noSessionSave;

    /// <summary>
    /// The marker Windows appends when it starts the exe to deliver a toast click. An
    /// unpackaged app's notification activator is the exe itself, so the click arrives as a
    /// second launch rather than as an event in the process that raised the notification.
    /// </summary>
    internal const string NotificationActivationPrefix = "----AppNotificationActivated:";

    /// <summary>Set when this process was started by a toast click instead of by the user.</summary>
    private readonly bool _notificationActivation;

    /// <summary>
    /// Windows are laid out (and so marked dirty) while a restored pane is still printing its
    /// saved output. Saving during that window would overwrite the session with a blank one,
    /// so the first seconds after launch are ignored. Closing a window always saves.
    /// </summary>
    private const long LaunchGraceMilliseconds = 6000;
    private readonly long _launchTicks = Environment.TickCount64;

    /// <summary>The platform services every terminal session and shell lookup uses.</summary>
    internal static Term.ITerminalPlatform Platform { get; private set; } = null!;

    /// <summary>Process-wide global-chord registration for the "global:" keybind lines.</summary>
    internal static Term.GlobalKeys GlobalKeys { get; private set; } = null!;

    public App()
    {
        // The composition root builds the platform once; Core has no OS implementation.
        Platform = new Term.WindowsTerminalPlatform();
        GlobalKeys = new Term.GlobalKeys(Platform.GlobalHotkeys, FireGlobalAction);

        // The platform appearance probe has to be installed before the first config load:
        // "window-theme = system" resolves through it.
        Term.SystemAppearance.UsesLightTheme = () => Platform.SystemAppearance.UsesLightTheme;

        // The bundled faces have to be known to DirectWrite before any window (and with it
        // Win2D's text stack) exists, or the terminal falls back to a system font even though
        // the font ships next to the exe.
        Term.FontCache.RegisterBundledFonts();

        InitializeComponent();

        Diag.InstallHandlers();

        // Launch flags are read first: they are config lines for this process, so the theme
        // and every window built later have to see them.
        string[] args = Environment.GetCommandLineArgs();
        ParseLaunchArgs(args,
            out string? launchCommand, out string? launchDirectory, out List<string> launchOverrides,
            out List<string> launchConfigFiles, out bool launchDefaultFiles, out bool noSessionSave);
        _launchCommand = launchCommand;
        _launchDirectory = launchDirectory;
        _launchOverrides = launchOverrides;
        _noSessionSave = noSessionSave;
        _notificationActivation = Array.Exists(args,
            arg => arg.StartsWith(NotificationActivationPrefix, StringComparison.Ordinal));

        // Which files to read are inputs to the config load, not overrides of it, so they are
        // recorded before the first load and every later load sees the same set.
        Term.Config.ConfigureStartup(launchConfigFiles, launchDefaultFiles);
        Term.Config config = Term.Config.Load();
        if (_launchOverrides.Count > 0)
        {
            config.ApplyOverrides(_launchOverrides);
            Diag.Log("launch", $"overrides={_launchOverrides.Count}");
        }
        _config = config;
        LogConfigDiagnostics(config);
        Strings.Use(config.Language);
        Term.Theme.Light = config.LightTheme;
        Term.Theme.WindowLight = config.WindowLight;
        Term.Theme.Terminal = config.TerminalTheme;
        RequestedTheme = config.LightTheme ? ApplicationTheme.Light : ApplicationTheme.Dark;

        // The debug tap records the raw byte stream; the environment variable is a shortcut
        // for "just this once" without touching the config file.
        Term.Tap.Enabled = config.DebugTap || Environment.GetEnvironmentVariable("GUI_TAP") is "1";

        // A XAML fail-fast leaves no managed stack, so ask Windows for a full dump.
        if (config.CrashDumps) Platform.CrashDumps.Enable();

        UnhandledException += (_, args) =>
        {
            Diag.Error("App.UnhandledException", args.Exception?.ToString() ?? args.Message);
        };
    }

    /// <summary>
    /// Every Ghostty option is accepted, so a config written for Ghostty loads without
    /// errors; unknown keys, invalid values and options this build cannot honor are
    /// recorded once at startup instead of failing silently.
    /// </summary>
    private static void LogConfigDiagnostics(Term.Config config)
    {
        foreach (Term.ConfigDiagnostic diagnostic in config.Diagnostics)
        {
            string where = $"config:{diagnostic.Line} {diagnostic.Key}";
            if (diagnostic.Severity == Term.ConfigSeverity.Warning)
                Diag.Warn(where, diagnostic.Message);
            else
                Diag.Debug(where, diagnostic.Message);
        }
    }

    /// <summary>
    /// Reads "-e COMMAND", "--working-directory=DIR", the config inputs ("--config-file=PATH",
    /// "--config-default-files=BOOL") and Ghostty's launch flags ("--background=282c34") from the
    /// command line. "gui +new-tab" passes the first two when
    /// nothing was running and it had to start the app itself; "gui --key=value" passes the
    /// flags. Every other argument (WinUI passes its own) is ignored, and so is anything
    /// shaped like a flag whose key the config schema does not know.
    /// </summary>
    private static void ParseLaunchArgs(string[] args, out string? command, out string? directory,
        out List<string> overrides, out List<string> configFiles, out bool defaultFiles,
        out bool noSessionSave)
    {
        command = null;
        directory = null;
        overrides = new List<string>();
        configFiles = new List<string>();
        defaultFiles = true;
        noSessionSave = false;

        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i];
            if (arg is "-e" or "--command")
            {
                if (i + 1 < args.Length) command = args[++i];
            }
            else if (arg.StartsWith("--command=", StringComparison.Ordinal))
            {
                command = arg["--command=".Length..];
            }
            else if (arg.StartsWith("--working-directory=", StringComparison.Ordinal))
            {
                directory = arg["--working-directory=".Length..];
            }
            else if (arg == "--no-session-save")
            {
                // Internal switch the CLI adds when it starts a second instance: that window
                // set is scratch and must not replace the running instance's saved session.
                noSessionSave = true;
            }
            else if (arg.StartsWith("--config-file=", StringComparison.Ordinal))
            {
                // Ghostty's pair for choosing the config itself: a file to read instead of (or
                // after) %APPDATA%\gui\config, and whether that default file is read at all.
                configFiles.Add(arg["--config-file=".Length..]);
            }
            else if (arg.StartsWith("--config-default-files=", StringComparison.Ordinal) &&
                bool.TryParse(arg["--config-default-files=".Length..], out bool flag))
            {
                defaultFiles = flag;
            }
            else if (arg.StartsWith("--", StringComparison.Ordinal) && arg.IndexOf('=') > 2)
            {
                string key = arg[2..arg.IndexOf('=')];
                if (Term.ConfigSchema.IsKnown(key)) overrides.Add(arg[2..]);
            }
        }
    }

    protected override void OnLaunched(LaunchActivatedEventArgs args)
    {
        try
        {
            // A toast click belongs to the window that raised it, so hand it to the running
            // instance and leave before anything is built. No pipe answering means the app
            // was closed after the toast was posted, and this becomes an ordinary launch.
            if (_notificationActivation && TryFocusRunningInstance())
            {
                Diag.Log("launch", "toast activation forwarded to the running instance");
                Exit();
                return;
            }

            // Global chords belong to the process, not to a window: they have to work while
            // another application has the focus, so the set is registered here rather than
            // when a window or the drop-down is first shown.
            Term.QuickTerminal.Install(_config);
            GlobalKeys.Apply(_config);
            ListenForSystemTheme();

            // Read the shell's icon while the first window is still being built: the chip of a
            // restored background tab is drawn long before its shell starts, and a cold icon
            // extraction would land after it. Warming the cache here lets the chip take the
            // finished icon straight out of it.
            _ = Term.ShellIcon.GetAsync(Platform.Shells.PreferredShellPath(_config.Command));

            // "gui +new-tab" starts this process with -e when no window was running, and the
            // window it opens runs that command instead of restoring the saved session (the
            // same way "wt new-tab" opens a window rather than failing). A launch flag does the
            // same: the process was started for that request, so the saved session is skipped.
            if (_launchCommand is not null || _launchOverrides.Count > 0)
            {
                Diag.Log("launch",
                    $"command={_launchCommand ?? "-"} cwd={_launchDirectory ?? "-"} overrides={_launchOverrides.Count}");
                ShowWindow(_launchDirectory, null, null, _launchCommand);
            }
            else
            {
                // "window-save-state": reopen exactly what was on screen when the last window
                // closed. A missing or unreadable file falls back to one fresh window.
                List<Term.WindowState>? restored =
                    _config.WindowSaveState == "never" ? null : Term.WindowStateStore.Load();
                if (restored is { Count: > 0 })
                {
                    Diag.Log("window-state", $"launch: restoring {restored.Count} window(s)");
                    foreach (Term.WindowState state in restored) ShowWindow(null, null, state);
                }
                else
                {
                    ShowWindow(null);
                }
            }
            Microsoft.UI.Dispatching.DispatcherQueue? queue =
                Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread();
            if (queue is not null)
                _ipc = Term.IpcServer.Start(Term.IpcProtocol.PipeName(),
                    action => queue.TryEnqueue(() => action()), HandleIpcRequest);

            Diag.Log("App.OnLaunched", "activated");
        }
        catch (Exception error)
        {
            Diag.LogException("App.OnLaunched", error);
            throw;
        }
    }

    /// <summary>
    /// Opens another window, optionally started in <paramref name="workingDirectory"/>
    /// (Ctrl+Shift+N, the command palette and "window-inherit-working-directory"), or
    /// adopting a tab that "move tab to new window" handed over.
    /// </summary>
    internal static void OpenWindow(string? workingDirectory = null,
        Term.Workspace.MovedTab? movedTab = null, string? command = null)
    {
        if (Current is App app) app.ShowWindow(workingDirectory, movedTab, null, command);
    }

    /// <summary>
    /// Closes every window ("quit"). A copy is walked because each close removes its window
    /// from the list; the last close is what lets the process exit.
    /// </summary>
    internal static void CloseAllWindows()
    {
        if (Current is not App app) return;

        var windows = new Window[app._windows.Count];
        app._windows.CopyTo(windows);

        // "quit" is one action: ask once, in the window that can show the dialog, then
        // close the rest without their own prompts.
        foreach (Window window in windows)
        {
            if (window is MainWindow { Workspace: { } workspace } && workspace.WantsCloseConfirmation())
            {
                _ = workspace.ConfirmQuitAsync(windows);
                return;
            }
        }

        foreach (Window window in windows)
        {
            if (window is MainWindow { Workspace: { } workspace })
                workspace.CloseWithoutConfirmation();
            else
                window.Close();
        }

        // The drop-down is not in the window list, so it needs its own teardown.
        Term.QuickTerminal.CloseIfOpen();
        Term.SettingsWindow.CloseIfOpen();
    }

    /// <summary>
    /// Runs one CLI request on the UI thread. The returned string is what the CLI prints
    /// on stderr; null means the request succeeded.
    /// </summary>
    private string? HandleIpcRequest(Term.IpcProtocol.Request request)
    {
        if (string.Equals(request.Action, "gc", StringComparison.Ordinal))
        {
            // tests/perf-gui.ps1 asks for this before it reads the churn's retained bytes:
            // without a collection that number only shows the XAML trees and wrappers that
            // are still waiting for the next Gen2 GC, so a leak and GC lag look alike.
            GC.Collect();
            GC.WaitForPendingFinalizers();
            GC.Collect();
            return null;
        }

        if (string.Equals(request.Action, "render-sample", StringComparison.Ordinal))
        {
            if (string.IsNullOrEmpty(request.Family) || string.IsNullOrEmpty(request.Output))
                return "render-sample needs family and output";

            // The pane knows the cell size the terminal is drawing with right now, so a zoom
            // or a font reload is reflected without asking the CLI to track it.
            MainWindow? window = _active ?? _windows.OfType<MainWindow>().LastOrDefault();
            Term.TerminalPane? pane = window?.Workspace?.FocusedPane;
            if (pane is null) return "no focused pane";

            Term.CellMetrics cell = pane.CellMetricsPhysical;
            return Term.SampleImage.Render(request.Family, request.Columns, (int)cell.Width,
                (int)cell.Height, request.Foreground, request.Output);
        }

        if (string.Equals(request.Action, "focus", StringComparison.Ordinal))
        {
            MainWindow? existing = _active ?? _windows.OfType<MainWindow>().LastOrDefault();
            if (existing is null) return "no window is open";

            // A toast names the session that raised it, which may sit in another window or on
            // a tab the user has since switched away from.
            if (request.Session != Guid.Empty)
            {
                foreach (MainWindow window in _windows.OfType<MainWindow>())
                {
                    if (window.Workspace is not { } owner || !owner.FocusSessionById(request.Session)) continue;
                    existing = window;
                    break;
                }
            }

            existing.BringToFront();
            Diag.Log("ipc", $"focus session={request.Session}");
            return null;
        }

        if (!string.Equals(request.Action, "new-tab", StringComparison.Ordinal))
            return $"unknown action '{request.Action}'";

        MainWindow? target = _active ?? _windows.OfType<MainWindow>().LastOrDefault();
        if (target?.Workspace is not { } workspace) return "no window is open";

        workspace.OpenTab(request.WorkingDirectory, request.Command, request.Title);
        target.Activate();
        Diag.Log("ipc",
            $"new-tab cwd={request.WorkingDirectory ?? "-"} command={request.Command ?? "-"} title={request.Title ?? "-"}");
        return null;
    }

    /// <summary>
    /// Asks the running instance to come to the front, over the pipe the CLI already uses.
    /// False when nothing answered, which is how a toast clicked after the app closed turns
    /// back into an ordinary launch.
    /// </summary>
    private static bool TryFocusRunningInstance()
    {
        string pipeName = Term.IpcProtocol.PipeName();
        try
        {
            using var pipe = new System.IO.Pipes.NamedPipeClientStream(".", pipeName,
                System.IO.Pipes.PipeDirection.InOut);
            pipe.Connect(2000);

            // The click gave this process the right to set the foreground; the window that
            // actually comes forward is the running instance, so hand the right over first.
            // Without it the running instance may only manage to flash its taskbar button.
            if (GetNamedPipeServerProcessId(pipe.SafePipeHandle, out uint owner) && owner != 0)
            {
                bool granted = AllowSetForegroundWindow(owner);
                Diag.Log("launch", $"foreground grant pid={owner} ok={granted}");
            }

            byte[] payload = System.Text.Encoding.UTF8.GetBytes(
                Term.IpcProtocol.Serialize(new Term.IpcProtocol.Request
                {
                    Action = "focus",
                    Session = NotificationSession(),
                }) + "\n");
            pipe.Write(payload, 0, payload.Length);
            pipe.Flush();

            using var reader = new System.IO.StreamReader(pipe, System.Text.Encoding.UTF8);
            string? line = reader.ReadLine();
            if (line is not null && Term.IpcProtocol.ParseResponse(line) is { Ok: true }) return true;

            Diag.Log("launch", $"instance on {pipeName} did not take the activation: {line ?? "no reply"}");
            return false;
        }
        catch (Exception error)
        {
            Diag.Log("launch", $"no running instance on {pipeName}: {error.Message}");
            return false;
        }
    }

    [System.Runtime.InteropServices.DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetNamedPipeServerProcessId(
        System.Runtime.InteropServices.SafeHandle pipe, out uint serverProcessId);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern bool AllowSetForegroundWindow(uint processId);

    /// <summary>
    /// The session named by the clicked toast. Arguments arrive as "key=value" pairs joined by
    /// '&amp;'; an empty guid means the click carried no session, so the window comes forward
    /// as it is.
    /// </summary>
    private static Guid NotificationSession()
    {
        if (Program.NotificationArgument is not { } argument) return Guid.Empty;
        foreach (string pair in argument.Split('&'))
        {
            int split = pair.IndexOf('=');
            if (split > 0 && pair[..split] == "session" && Guid.TryParse(pair[(split + 1)..], out Guid id))
                return id;
        }
        return Guid.Empty;
    }

    private void ShowWindow(string? workingDirectory, Term.Workspace.MovedTab? movedTab = null,
        Term.WindowState? restore = null, string? command = null)
    {
        MainWindow window;
        try
        {
            window = new MainWindow(workingDirectory, movedTab, restore, command, _launchOverrides);
        }
        catch (Exception error) when (movedTab is not null)
        {
            // The tab already left its old window, so no pane can ever adopt these sessions.
            // Without this they would keep buffering their shells' output for good.
            Diag.LogException("App.ShowWindow", error);
            Term.Workspace.DiscardMovedTab(movedTab!);
            return;
        }

        _windows.Add(window);
        window.Closed += (_, _) => OnWindowClosed(window);
        window.Activated += (_, args) =>
        {
            if (args.WindowActivationState != WindowActivationState.Deactivated) _active = window;
        };

        window.Activate();
        MarkSessionDirty();
    }

    /// <summary>
    /// Persists "window-save-state" after a window goes away. Closing the last window is how
    /// the app exits, so that window's own snapshot is what the next launch reopens; closing
    /// one of several windows instead saves the remaining ones.
    /// </summary>
    private void OnWindowClosed(Window window)
    {
        var closed = window as MainWindow;
        _windows.Remove(window);

        // _active must not outlive its window: it would pin the closed window, its XAML tree
        // and the workspace behind it until some other window happens to be activated, and
        // "gui +new-tab" would target the dead window instead of a live one.
        if (ReferenceEquals(_active, window)) _active = null;

        // The drop-down is not a workspace: when the last real window goes, it goes too.
        // Leaving it alive would keep the process running with no main window at all, and
        // once it hides itself there would be nothing on screen and no way back except the
        // global hotkey. The settings window would keep the process alive just the same.
        if (_windows.Count == 0)
        {
            Term.QuickTerminal.CloseIfOpen();
            Term.SettingsWindow.CloseIfOpen();
        }

        // A scratch instance started with launch flags leaves the saved session alone.
        if (_noSessionSave) return;

        // Re-read the config: "window-save-state" may have been changed and reloaded while
        // the app was running (Ctrl+Shift+,), and the startup snapshot would be stale.
        if (Term.Config.Load().WindowSaveState == "never")
        {
            Diag.Log("window-state", "close: skipped, window-save-state = never");
            return;
        }

        var states = new List<Term.WindowState>(_windows.Count + 1);
        foreach (Window other in _windows)
        {
            if (other is MainWindow main && main.CaptureState() is { } state) states.Add(state);
        }

        // The closing window is normally captured from AppWindow.Closing; a close that never
        // raised it (a forced shutdown, or the workspace already torn down) still gets one
        // chance here while the workspace is alive.
        if (states.Count == 0)
        {
            Term.WindowState? last = closed?.Snapshot ?? closed?.CaptureState();
            if (last is not null) states.Add(last);
        }

        // Nothing usable (window never finished loading): keep the previous session file.
        if (states.Count == 0)
        {
            Diag.Log("window-state", "close: no capturable window, previous session kept");
            return;
        }

        Term.WindowStateStore.Save(states);
        Diag.Log("window-state", $"close: saved {states.Count} window(s)");
    }

    private Microsoft.UI.Dispatching.DispatcherQueueTimer? _sessionTimer;

    /// <summary>
    /// Debounced session save for anything that changes the layout while the app stays open:
    /// opening or closing a tab or split, zooming, moving a tab to another window. Without it a
    /// crash, a forced kill or an unusual exit path would lose the session, because the last
    /// write only happens when a window closes.
    /// </summary>
    internal static void MarkSessionDirty()
    {
        if (Current is App app && !app._noSessionSave &&
            Environment.TickCount64 - app._launchTicks >= LaunchGraceMilliseconds)
            app.ScheduleSessionSave();
    }

    private void ScheduleSessionSave()
    {
        if (_sessionTimer is null)
        {
            Microsoft.UI.Dispatching.DispatcherQueue? queue =
                Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread();
            if (queue is null) return;

            Microsoft.UI.Dispatching.DispatcherQueueTimer timer = queue.CreateTimer();
            timer.Interval = TimeSpan.FromSeconds(2);
            timer.IsRepeating = false;
            timer.Tick += (_, _) => SaveSessionNow();
            _sessionTimer = timer;
        }

        _sessionTimer.Stop();
        _sessionTimer.Start();
    }

    private void SaveSessionNow()
    {
        if (_windows.Count == 0 || _noSessionSave) return;
        if (Term.Config.Load().WindowSaveState == "never") return;

        var states = new List<Term.WindowState>(_windows.Count);
        foreach (Window window in _windows)
        {
            if (window is MainWindow main && main.CaptureState() is { } state) states.Add(state);
        }
        if (states.Count == 0) return;

        Term.WindowStateStore.Save(states);
    }

    /// <summary>
    /// The theme lives in process-wide statics, so the window that commits a change has to
    /// repaint the others: they copy the theme fields and refresh their own brushes.
    /// </summary>
    internal static void ApplyThemeToOtherWindows(Term.Workspace source, Term.Config config)
    {
        if (Current is not App app) return;
        foreach (Window window in app._windows)
        {
            if (window is MainWindow main && !ReferenceEquals(main.Workspace, source))
                main.Workspace?.ApplyThemeFrom(config);
        }

        Term.QuickTerminal.ApplyThemeFrom(config);
        Term.SettingsWindow.ApplyThemeFrom(config, source);
    }

    /// <summary>
    /// Subscribes to Windows' light/dark appearance so "window-theme = system" follows it
    /// live. UISettings raises the event on a worker thread; the repaint has to run on the
    /// window's UI thread.
    /// </summary>
    private void ListenForSystemTheme()
    {
        _uiQueue ??= Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread();
        if (_uiSettings is not null || _uiQueue is null) return;

        try
        {
            _uiSettings = new Windows.UI.ViewManagement.UISettings();
            _uiSettings.ColorValuesChanged += (_, _) => _uiQueue.TryEnqueue(ApplySystemTheme);
            Diag.Log("theme", "listening for system appearance changes");
        }
        catch (Exception error)
        {
            Diag.Warn("theme", $"system appearance listener unavailable: {error.Message}");
        }
    }

    /// <summary>Repaints every window that follows the OS appearance after it changed.</summary>
    private void ApplySystemTheme()
    {
        foreach (Window window in _windows)
        {
            if (window is MainWindow main) main.Workspace?.ApplySystemTheme();
        }

        Term.QuickTerminal.ApplySystemTheme();
        Term.SettingsWindow.ApplySystemTheme();
    }

    /// <summary>
    /// Re-reads the config in the other windows after one of them persisted a setting that
    /// belongs to the whole process (tab rail placement, compact density, theme, ...).
    /// </summary>
    internal static void ReloadOtherWindows(Term.Workspace source)
    {
        if (Current is not App app) return;

        // A setting edited in the settings window reports its own config problems there;
        // the terminal windows behind it reload silently instead of showing a duplicate dialog.
        bool fromSettings = source.SettingsOnly;
        if (fromSettings) source.CheckSettingsConfigProblems();

        foreach (Window window in app._windows)
        {
            if (window is MainWindow main && !ReferenceEquals(main.Workspace, source))
                main.Workspace?.ReloadFromPeer(reportProblems: !fromSettings);
        }

        Term.QuickTerminal.ReloadFromPeer();
        Term.SettingsWindow.ReloadFromPeer(source);
    }
}
