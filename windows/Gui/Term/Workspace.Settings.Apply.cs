using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Threading.Tasks;
using Microsoft.UI.Xaml;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- live application ----------------

    /// <summary>The public repository, shown (and copyable) in the About card and dialog.</summary>
    private const string RepositoryUrl = "https://github.com/shizengzhou/Gui";

    /// <summary>The version stamped into the build, pre-release suffix included.</summary>
    private static string AppVersion()
    {
        string? version = typeof(Workspace).Assembly
            .GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion;
        if (string.IsNullOrEmpty(version))
            return typeof(Workspace).Assembly.GetName().Version?.ToString(3) ?? "dev";
        int plus = version.IndexOf('+');
        return plus < 0 ? version : version[..plus];
    }

    /// <summary>Every installed monospaced family plus the bundled face, cached in FontCache.</summary>
    private static IReadOnlyList<FontFamilyChoice> MonospaceFontFamilies() =>
        FontCache.MonospaceFamilies(DefaultFontFamily);

    /// <summary>The command palette's language picker uses the same save-and-reload path.</summary>
    private void ApplyLanguageChoice(string value)
    {
        Config.SaveValue("language", value);
        DeferSettingsChange(ReloadConfigCore);
        // The language is process-wide. The settings window's own change reaches the peer
        // windows through the debounced settings broadcast; a palette switch in a terminal
        // window has to send the peer reload itself, or the settings window (and the other
        // terminal windows) keep drawing the old language.
        if (_settingsOnly)
        {
            BroadcastSettingsChange();
        }
        else
        {
            DeferSettingsChange(() =>
            {
                if (!_applyingConfig) App.ReloadOtherWindows(this);
            });
        }
    }

    private void ApplyWindowThemeChoice(string mode)
    {
        ApplyWindowThemeMode(mode);
        Config.SaveValue("window-theme", mode);
        BroadcastTheme();
    }

    private void ApplyCompactChoice(bool compact)
    {
        SetDensity(compact);

        // The page's own padding, corner radius and border follow the density, so the layer
        // is rebuilt after the click handler unwinds.
        DeferSettingsChange(() =>
        {
            BuildSettings();
            _settingsFocus?.Focus(FocusState.Programmatic);
        });
    }

    private void ApplyPaneHeaderChoice(string value)
    {
        _config.PaneHeader = value;
        Config.SaveValue("pane-header", value);

        // Split panes keep their own config copy, so the choice is pushed into each one;
        // like the tab rail and density it is a layout setting every window shares.
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SetPaneHeader(value));
        // With the band gone the caption buttons need the plate behind them.
        UpdateCaptionCorner();
        // And the bars that dragged the window by the empty band have to go with it.
        InvalidateNonClientRegions();
        if (!_applyingConfig) App.ReloadOtherWindows(this);
    }

    private async Task<string?> PickBackgroundImageAsync()
    {
        try
        {
            var picker = new Windows.Storage.Pickers.FileOpenPicker
            {
                SuggestedStartLocation = Windows.Storage.Pickers.PickerLocationId.PicturesLibrary,
            };
            picker.FileTypeFilter.Add(".png");
            picker.FileTypeFilter.Add(".jpg");
            picker.FileTypeFilter.Add(".jpeg");
            picker.FileTypeFilter.Add(".bmp");
            picker.FileTypeFilter.Add(".gif");
            picker.FileTypeFilter.Add(".webp");
            if (_hwnd != IntPtr.Zero) WinRT.Interop.InitializeWithWindow.Initialize(picker, _hwnd);

            Windows.Storage.StorageFile? file = await picker.PickSingleFileAsync();
            return file?.Path;
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.PickBackgroundImage", error);
            return null;
        }
    }

    private async Task<string?> PickShaderAsync()
    {
        try
        {
            var picker = new Windows.Storage.Pickers.FileOpenPicker
            {
                SuggestedStartLocation = Windows.Storage.Pickers.PickerLocationId.DocumentsLibrary,
            };
            // Shadertoy-style GLSL, the syntax Ghostty's own "custom-shader" takes.
            picker.FileTypeFilter.Add(".glsl");
            if (_hwnd != IntPtr.Zero) WinRT.Interop.InitializeWithWindow.Initialize(picker, _hwnd);

            Windows.Storage.StorageFile? file = await picker.PickSingleFileAsync();
            return file?.Path;
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.PickShader", error);
            return null;
        }
    }

    private void RefreshPaneFonts()
    {
        foreach (Tab tab in _tabs)
        {
            ForEachPane(tab, pane =>
            {
                pane.SyncConfig(_config);
                pane.ApplyFont();
            });
        }
        BroadcastSettingsChange();
    }

    private void RefreshPaneVisuals()
    {
        foreach (Tab tab in _tabs)
        {
            ForEachPane(tab, pane =>
            {
                pane.SyncConfig(_config);
                pane.ApplyFont();
                pane.ApplyTheme();
            });
        }
        BroadcastSettingsChange();
    }

    /// <summary>
    /// Runs a change that rebuilds the chrome on the next dispatcher turn. Rebuilding inside
    /// the pointer handler of a settings control would remove that control mid-event.
    /// </summary>
    private void DeferSettingsChange(Action action)
    {
        if (_dispatcher is null)
        {
            action();
            return;
        }
        _dispatcher.TryEnqueue(() => Diag.Guard("ws.settings", action));
    }

    /// <summary>Selects the file in Explorer, or opens its folder when the file is gone.</summary>
    private static void RevealPath(string path)
    {
        // Explorer only accepts /select when the quote starts after the comma, which is
        // why the command line is spelled out instead of using ArgumentList.
        if (File.Exists(path))
        {
            App.Platform.Launcher.Start(new ProcessStartInfo("explorer.exe")
            {
                UseShellExecute = true,
                Arguments = "/select,\"" + path.Replace("\"", string.Empty) + "\"",
            }, "Workspace.RevealPath");
            return;
        }
        string? folder = Path.GetDirectoryName(path);
        if (string.IsNullOrEmpty(folder) || !Directory.Exists(folder)) return;
        App.Platform.Launcher.Start(new ProcessStartInfo("explorer.exe")
        {
            UseShellExecute = true,
            Arguments = "\"" + folder.Replace("\"", string.Empty) + "\"",
        }, "Workspace.RevealPath");
    }

    // ---------------- broadcast to the terminal windows ----------------

    private Microsoft.UI.Dispatching.DispatcherQueueTimer? _settingsBroadcastTimer;

    /// <summary>
    /// Tells the terminal windows to pick up a setting this page just saved. The settings
    /// window has no panes of its own to refresh, so without this the change would only live
    /// in the file until the next restart. Slider and number fields fire on every step, so
    /// the reload is debounced instead of running once per value.
    /// </summary>
    private void BroadcastSettingsChange()
    {
        if (!_settingsOnly) return;

        if (_dispatcher is null)
        {
            App.ReloadOtherWindows(this);
            return;
        }

        if (_settingsBroadcastTimer is null)
        {
            _settingsBroadcastTimer = _dispatcher.CreateTimer();
            _settingsBroadcastTimer.Interval = TimeSpan.FromMilliseconds(250);
            _settingsBroadcastTimer.IsRepeating = false;
            _settingsBroadcastTimer.Tick += (_, _) =>
                Diag.Guard("ws.settings.broadcast", () => App.ReloadOtherWindows(this));
        }

        _settingsBroadcastTimer.Stop();
        _settingsBroadcastTimer.Start();
    }

    /// <summary>Sends a change still waiting on the debounce; a closing window must not lose it.</summary>
    internal void FlushSettingsBroadcast()
    {
        if (_settingsBroadcastTimer is null || !_settingsBroadcastTimer.IsRunning) return;
        _settingsBroadcastTimer.Stop();
        Diag.Guard("ws.settings.broadcast", () => App.ReloadOtherWindows(this));
    }

    /// <summary>
    /// The workspace side of the settings view-model: the live config plus the UI effects a
    /// change triggers. Nested so it can reach the workspace's private helpers without
    /// widening their surface.
    /// </summary>
    private sealed class SettingsHost : ISettingsHost
    {
        private readonly Workspace _ws;

        public SettingsHost(Workspace workspace) => _ws = workspace;

        public Config Config => _ws._config;
        public string ConfigFile => Term.Config.ConfigFile();
        public string DefaultFontFamily => FontCache.DefaultFamily;
        public IReadOnlyList<FontFamilyChoice> MonospaceFontFamilies() =>
            FontCache.MonospaceFamilies(FontCache.DefaultFamily);
        public ActionLabelContext LabelContext => _ws.LabelContext;
        public string CurrentTabPosition => _ws._placement switch
        {
            TabPlacement.Left => "left",
            TabPlacement.Right => "right",
            _ => "top",
        };

        public void Broadcast() => _ws.BroadcastSettingsChange();

        public void RefreshPaneFonts() => _ws.RefreshPaneFonts();

        public void RefreshPaneVisuals() => _ws.RefreshPaneVisuals();

        public void SyncPaneConfig()
        {
            foreach (Tab tab in _ws._tabs)
                ForEachPane(tab, pane => pane.SyncConfig(_ws._config));
        }

        public void ApplyScrollSettings()
        {
            foreach (Tab tab in _ws._tabs)
                ForEachPane(tab, pane => pane.ApplyScrollSettings());
        }

        public void ApplyBackgroundOpacity() => _ws.ApplyBackgroundOpacity();

        public void ApplyThemeChoice(string name, bool light) =>
            _ws.ApplyThemeChoice(name, light);

        public void ApplyWindowThemeChoice(string mode) => _ws.ApplyWindowThemeChoice(mode);

        public void ApplyTabPlacementChoice(string value) =>
            _ws.DeferSettingsChange(() => _ws.SetTabPlacement(value));

        public void ApplyPaneHeaderChoice(string value) => _ws.ApplyPaneHeaderChoice(value);

        public void ApplyCompactChoice(bool compact) => _ws.ApplyCompactChoice(compact);

        public void ReloadConfig() => _ws.DeferSettingsChange(_ws.ReloadConfigCore);

        public void RefreshKeybinds() => _ws.RefreshKeybinds();

        public void Rebuild() => _ws.DeferSettingsChange(_ws.BuildSettings);

        public void ReloadOtherWindows()
        {
            if (!_ws._applyingConfig) App.ReloadOtherWindows(_ws);
        }

        public void OpenConfig() => _ws.OpenConfig();

        public void RevealPath(string path) => Workspace.RevealPath(path);

        public void CopyText(string text) => App.Platform.Clipboard.TryWriteText(text);

        public Task<string?> PickBackgroundImageAsync() => _ws.PickBackgroundImageAsync();

        public Task<string?> PickBellAudioAsync() => _ws.PickBellAudioAsync();

        public Task<string?> PickShaderAsync() => _ws.PickShaderAsync();

        public Task<TerminalProfile?> ShowProfileDialogAsync(TerminalProfile? existing) =>
            _ws.ShowProfileDialogAsync(existing);

        public Task<bool> AskKeybindConflictAsync(string chord, string owner) =>
            _ws.AskKeybindConflictAsync(chord, owner);
    }
}