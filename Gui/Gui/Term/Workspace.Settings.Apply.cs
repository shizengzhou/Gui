using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using Microsoft.UI.Xaml;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- live application ----------------

    private void ApplyWindowSaveStateChoice(bool save)
    {
        _config.WindowSaveState = save ? "always" : "never";
        Config.SaveValue("window-save-state", _config.WindowSaveState);
        BroadcastSettingsChange();
    }

    private void ApplyConfirmCloseSurfaceChoice(int index)
    {
        string value = index switch
        {
            1 => "always",
            2 => "false",
            _ => "true",
        };
        _config.ConfirmCloseSurface = value;
        Config.SaveValue("confirm-close-surface", value);
        BroadcastSettingsChange();
    }

    private void ApplyAutoUpdateChoice(bool check)
    {
        _config.AutoUpdate = check ? "check" : "off";
        Config.SaveValue("auto-update", _config.AutoUpdate);
        BroadcastSettingsChange();
    }

    private void ApplyLanguageChoice(string value)
    {
        Config.SaveValue("language", value);
        DeferSettingsChange(ReloadConfigCore);
        BroadcastSettingsChange();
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

    private void ApplyBackgroundOpacityChoice(double opacity)
    {
        _config.BackgroundOpacity = (float)opacity;
        Config.SaveValue("background-opacity", opacity.ToString("0.##", CultureInfo.InvariantCulture));
        ApplyBackgroundOpacity();
        RefreshPaneVisuals();
    }

    private void ApplyWindowBackgroundOpacityChoice(double opacity)
    {
        _config.WindowBackgroundOpacity = (float)Math.Clamp(opacity, 0.0, 1.0);
        Config.SaveValue("window-background-opacity",
            opacity.ToString("0.##", CultureInfo.InvariantCulture));
        ApplyBackgroundOpacity();
        BroadcastSettingsChange();
    }

    private void ApplyWindowBackdropChoice(string value)
    {
        _config.WindowBackdrop = value;
        Config.SaveValue("window-backdrop", value);
        ApplyBackgroundOpacity();
        RefreshPaneVisuals();
    }

    private async System.Threading.Tasks.Task<string?> PickBackgroundImageAsync()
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

    private void ApplyBackgroundImageChoice(string path)
    {
        _config.BackgroundImage = path;
        Config.SaveValue("background-image", path);
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImageOpacityChoice(double opacity)
    {
        _config.BackgroundImageOpacity = (float)Math.Clamp(opacity, 0.0, 1.0);
        Config.SaveValue("background-image-opacity",
            _config.BackgroundImageOpacity.ToString("0.##", CultureInfo.InvariantCulture));
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImagePositionChoice(string position)
    {
        _config.BackgroundImagePosition = position;
        Config.SaveValue("background-image-position", position);
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImageFitChoice(string fit)
    {
        _config.BackgroundImageFit = fit;
        Config.SaveValue("background-image-fit", fit);
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImageRepeatChoice(bool repeat)
    {
        _config.BackgroundImageRepeat = repeat;
        Config.SaveValue("background-image-repeat", repeat ? "true" : "false");
        RefreshPaneVisuals();
    }

    // ---------------- custom shaders ----------------

    private async System.Threading.Tasks.Task<string?> PickShaderAsync()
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

    /// <summary>
    /// One edit to the shader chain: replace the entry at <paramref name="index"/> (or drop it
    /// when the path is empty), or append when the index is negative.
    /// </summary>
    private void ApplyCustomShader(int index, string picked)
    {
        var paths = new List<string>(_config.CustomShaders);
        if (index >= 0 && index < paths.Count)
        {
            if (picked.Length == 0) paths.RemoveAt(index);
            else paths[index] = picked;
        }
        else if (picked.Length > 0)
        {
            paths.Add(picked);
        }

        Config.SaveList("custom-shader", paths);
        _config.ReplaceValues("custom-shader", paths);
        // Re-resolve the way a reload would, so a dropped entry or a file that has since gone
        // missing leaves the chain before the panes pick it up.
        _config.CustomShaders = Config.Load().CustomShaders;
        RefreshPaneVisuals();

        // Adding or removing an entry changes the rows themselves.
        DeferSettingsChange(BuildSettings);
    }

    private void ApplyShaderAnimationChoice(bool animate)
    {
        _config.CustomShaderAnimation = animate ? "true" : "false";
        Config.SaveValue("custom-shader-animation", _config.CustomShaderAnimation);
        RefreshPaneVisuals();
    }

    private void ApplyFontFamilyChoice(string family)
    {
        string name = family.Length > 0 ? family : DefaultFontFamily;
        _config.FontFamily = name;
        _config.FontFamilies.Clear();
        _config.FontFamilies.Add(name);
        Config.SaveValue("font-family", name);
        RefreshPaneFonts();
    }

    private void ApplyFontSizeChoice(double size)
    {
        _config.FontSize = (float)size;
        Config.SaveValue("font-size", size.ToString(CultureInfo.InvariantCulture));
        RefreshPaneFonts();
    }

    private void ApplyFontFeatureList(string value)
    {
        _config.FontFeatures = Config.ParseFontFeatures(new[] { value });
        Config.SaveValue("font-feature", value);
        RefreshPaneFonts();
    }

    private void ApplyNewTabPositionChoice(string position)
    {
        _config.NewTabPosition = position;
        Config.SaveValue("window-new-tab-position", position);
        BroadcastSettingsChange();
    }

    private void ApplyTabInheritWorkingDirectoryChoice(bool inherit)
    {
        _config.TabInheritWorkingDirectory = inherit;
        Config.SaveValue("tab-inherit-working-directory", inherit ? "true" : "false");
        BroadcastSettingsChange();
    }

    private void ApplySplitInheritWorkingDirectoryChoice(bool inherit)
    {
        _config.SplitInheritWorkingDirectory = inherit;
        Config.SaveValue("split-inherit-working-directory", inherit ? "true" : "false");
        BroadcastSettingsChange();
    }

    /// <summary>
    /// "new-tab-profile": the profile new tabs start, offered from the configured profiles.
    /// The value written is the profile's id, so renaming it keeps the choice. Null when the
    /// profile list is empty, because the picker would have nothing to show.
    /// </summary>
    private FrameworkElement? NewTabProfileRow()
    {
        IReadOnlyList<TerminalProfile> profiles = _config.Profiles;
        if (profiles.Count == 0) return null;

        string[] names = profiles.Select(profile => profile.Name).ToArray();
        string? selectedId = DefaultNewTabProfile()?.Id;
        int index = 0;
        for (int i = 0; i < profiles.Count; i++)
        {
            if (string.Equals(profiles[i].Id, selectedId, StringComparison.OrdinalIgnoreCase))
            {
                index = i;
                break;
            }
        }

        return SettingsRow(Strings.SettingsNewTabProfile, null,
            SettingsSelect(names, index, choice => ApplyNewTabProfileChoice(profiles[choice])));
    }

    private void ApplyNewTabProfileChoice(TerminalProfile profile)
    {
        _config.NewTabProfile = profile.Id;
        Config.SaveValue("new-tab-profile", profile.Id);
        BroadcastSettingsChange();
    }

    private void ApplyCursorStyle(string style)
    {
        _config.CursorStyle = style;
        Config.SaveValue("cursor-style", style);
        RefreshPaneFonts();
    }

    private void ApplyCursorBlinkChoice(bool blink)
    {
        _config.CursorBlink = blink;
        Config.SaveValue("cursor-style-blink", blink ? "true" : "false");
        RefreshPaneFonts();
    }

    private void ApplyCopyOnSelectChoice(bool copy)
    {
        _config.CopyOnSelect = copy;
        Config.SaveValue("copy-on-select", copy ? "true" : "false");

        // Split panes and inherited tabs hold a snapshot of the config; the selection code
        // reads it at copy time, so it just has to be pushed across.
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SyncConfig(_config));
        BroadcastSettingsChange();
    }

    private void ApplyScrollbarChoice(string value)
    {
        _config.Scrollbar = value;
        Config.SaveValue("scrollbar", value);
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.ApplyScrollSettings());
        BroadcastSettingsChange();
    }

    private void ApplyRightClickActionChoice(int index)
    {
        string action = index switch
        {
            1 => "paste",
            2 => "copy",
            3 => "copy-or-paste",
            4 => "ignore",
            _ => "context-menu",
        };
        _config.RightClickAction = action;
        Config.SaveValue("right-click-action", action);

        // Panes read the action from their own config snapshot on right-click.
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SyncConfig(_config));
        BroadcastSettingsChange();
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
}
