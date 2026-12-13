using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Threading.Tasks;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- notifications ----------------

    private FrameworkElement BuildNotificationsSettingsPage()
    {
        var page = SettingsPageStack();

        Config stored = Config.Load();

        int mode = _config.NotifyOnCommandFinish switch
        {
            "always" => 2,
            "never" => 0,
            _ => 1,
        };
        FrameworkElement when = SettingsSelect(
            new[] { Strings.SettingsNotifyNever, Strings.SettingsNotifyUnfocused, Strings.SettingsNotifyAlways },
            mode, index => ApplyNotifyMode(index switch
            {
                2 => "always",
                0 => "never",
                _ => "unfocused",
            }));

        TextBox after = SettingsText(
            StoredValue(stored, "notify-on-command-finish-after"), "5s", 100,
            ApplyNotifyAfterChoice);

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyCommand, SettingsCard(
            SettingsRow(Strings.SettingsNotifyOnFinish, Strings.SettingsNotifyOnFinishDescription, when),
            SettingsRow(Strings.SettingsNotifyAfter, null, after))));

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyAction, SettingsCard(
            SettingsRow(Strings.SettingsNotifyBell, null,
                SettingsSwitch(_config.NotifyOnCommandFinishBell, on =>
                {
                    _config.NotifyOnCommandFinishBell = on;
                    SaveNotifyAction();
                })),
            SettingsRow(Strings.SettingsNotifyToast, null,
                SettingsSwitch(_config.NotifyOnCommandFinishToast, on =>
                {
                    _config.NotifyOnCommandFinishToast = on;
                    SaveNotifyAction();
                })))));

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyProgram, SettingsCard(
            SettingsRow(Strings.SettingsNotifyProgramBlock, Strings.SettingsNotifyProgramDescription,
                SettingsSwitch(_config.NotifyOnProgramBlock, on =>
                {
                    _config.NotifyOnProgramBlock = on;
                    SaveProgramStatusNotify();
                })),
            SettingsRow(Strings.SettingsNotifyProgramDone, null,
                SettingsSwitch(_config.NotifyOnProgramDone, on =>
                {
                    _config.NotifyOnProgramDone = on;
                    SaveProgramStatusNotify();
                })),
            SettingsRow(Strings.SettingsNotifyProgramFail, null,
                SettingsSwitch(_config.NotifyOnProgramFail, on =>
                {
                    _config.NotifyOnProgramFail = on;
                    SaveProgramStatusNotify();
                })))));

        page.Children.Add(SettingsGroup(Strings.SettingsDesktopNotifications, SettingsCard(
            SettingsRow(Strings.SettingsDesktopNotificationsAllow,
                Strings.SettingsDesktopNotificationsDescription,
                SettingsSwitch(_config.DesktopNotifications, ApplyDesktopNotificationsChoice)))));

        // The path and volume are only meaningful with "bell-features = audio", so the whole
        // group follows that switch (the switch flips its Visibility below). Declared first so
        // the audio switch's handler can capture it.
        FrameworkElement bellAudioGroup = SettingsGroup(Strings.SettingsBellAudioGroup, SettingsCard(
            SettingsRow(Strings.SettingsBellAudioPath, null,
                SettingsPathChoice(_config.BellAudioPath, PickBellAudioAsync, ApplyBellAudioPathChoice)),
            SettingsRow(Strings.SettingsBellVolume, null,
                SettingsUnit(SettingsNumber(
                    Math.Round(_config.BellAudioVolume * 100), 0, 100, ApplyBellVolumeChoice), "%"))));
        bellAudioGroup.Visibility = _config.BellAudio ? Visibility.Visible : Visibility.Collapsed;

        page.Children.Add(SettingsGroup(Strings.SettingsBell, SettingsCard(
            SettingsRow(Strings.SettingsBellSystem, null,
                BellFeatureSwitch(_config.BellSystem, on => _config.BellSystem = on)),
            SettingsRow(Strings.SettingsBellAudio, null,
                BellFeatureSwitch(_config.BellAudio, on =>
                {
                    _config.BellAudio = on;
                    bellAudioGroup.Visibility = on ? Visibility.Visible : Visibility.Collapsed;
                })),
            SettingsRow(Strings.SettingsBellAttention, null,
                BellFeatureSwitch(_config.BellAttention, on => _config.BellAttention = on)),
            SettingsRow(Strings.SettingsBellTitle, null,
                BellFeatureSwitch(_config.BellTitle, on => _config.BellTitle = on)),
            SettingsRow(Strings.SettingsBellBorder, null,
                BellFeatureSwitch(_config.BellBorder, on => _config.BellBorder = on)))));

        page.Children.Add(bellAudioGroup);

        return page;
    }

    private FrameworkElement BellFeatureSwitch(bool value, Action<bool> set) =>
        SettingsSwitch(value, on =>
        {
            set(on);
            SaveBellFeatures();
        });

    /// <summary>
    /// A file path with Browse/Remove, shared by the background image and bell audio rows.
    /// The path is a value preview, so it takes the small token and one width on both rows;
    /// clicking it selects the file in Explorer.
    /// </summary>
    private FrameworkElement SettingsPathChoice(string path, Func<Task<string?>> pick, Action<string> apply)
    {
        string current = path;
        TextBlock label = StyledLabel(path.Length > 0 ? path : "—", CaptionStyle, TextFaintBrush());
        label.MaxWidth = 150;

        Brush faint = TextFaintBrush();
        Brush body = TextBodyBrush();
        var link = new HyperlinkButton
        {
            Content = label,
            // A link-sized hit target, not the 32 DIP field height the Fluent button keeps
            // around its text: the row already carries that height.
            MinHeight = 32,
            Height = 32,
            MinWidth = 0,
            Padding = new Thickness(0),
            BorderThickness = new Thickness(0),
            Background = ClearBrush(),
            HorizontalContentAlignment = HorizontalAlignment.Left,
            VerticalContentAlignment = VerticalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
            IsEnabled = path.Length > 0,
        };
        // The path reads as quiet metadata, not an accent link; the same faint colour in
        // every state keeps the template's accent off it, and hover only lifts the text.
        foreach (string key in new[]
                 {
                     "HyperlinkButtonForeground", "HyperlinkButtonForegroundPointerOver",
                     "HyperlinkButtonForegroundPressed", "HyperlinkButtonForegroundDisabled",
                     "HyperlinkButtonBorderBrush", "HyperlinkButtonBorderBrushPointerOver",
                     "HyperlinkButtonBorderBrushPressed", "HyperlinkButtonBorderBrushDisabled",
                 })
        {
            link.Resources[key] = key.Contains("Border") ? ClearBrush() : faint;
        }
        foreach (string key in new[]
                 {
                     "HyperlinkButtonBackground", "HyperlinkButtonBackgroundPointerOver",
                     "HyperlinkButtonBackgroundPressed", "HyperlinkButtonBackgroundDisabled",
                 })
        {
            link.Resources[key] = ClearBrush();
        }
        link.PointerEntered += (_, _) =>
        {
            if (current.Length > 0) label.Foreground = body;
        };
        link.PointerExited += (_, _) => label.Foreground = faint;
        link.Click += (_, _) =>
        {
            if (current.Length > 0) RevealPath(current);
        };

        Button remove = null!;
        remove = SettingsTextButton(Strings.SettingsRemove, () =>
        {
            current = string.Empty;
            label.Text = "—";
            label.Foreground = faint;
            link.IsEnabled = false;
            apply(string.Empty);
            // The path is gone, so this action has nothing left to remove.
            remove.Visibility = Visibility.Collapsed;
        });
        remove.Visibility = path.Length > 0 ? Visibility.Visible : Visibility.Collapsed;

        Button browse = SettingsTextButton(Strings.SettingsBrowse, async () =>
        {
            string? picked = await pick();
            if (picked is null) return;
            current = picked;
            label.Text = picked;
            link.IsEnabled = true;
            remove.Visibility = Visibility.Visible;
            apply(picked);
        });

        var row = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            VerticalAlignment = VerticalAlignment.Center,
        };
        row.Children.Add(link);
        row.Children.Add(browse);
        row.Children.Add(remove);
        return row;
    }

    /// <summary>Selects the file in Explorer, or opens its folder when the file is gone.</summary>
    private static void RevealPath(string path)
    {
        try
        {
            // Explorer only accepts /select when the quote starts after the comma, which is
            // why the command line is spelled out instead of using ArgumentList.
            if (File.Exists(path))
            {
                Process.Start(new ProcessStartInfo("explorer.exe")
                {
                    UseShellExecute = true,
                    Arguments = "/select,\"" + path.Replace("\"", string.Empty) + "\"",
                });
                return;
            }
            string? folder = Path.GetDirectoryName(path);
            if (string.IsNullOrEmpty(folder) || !Directory.Exists(folder)) return;
            Process.Start(new ProcessStartInfo("explorer.exe")
            {
                UseShellExecute = true,
                Arguments = "\"" + folder.Replace("\"", string.Empty) + "\"",
            });
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.RevealPath", error);
        }
    }

    private async System.Threading.Tasks.Task<string?> PickBellAudioAsync()
    {
        try
        {
            var picker = new Windows.Storage.Pickers.FileOpenPicker
            {
                SuggestedStartLocation = Windows.Storage.Pickers.PickerLocationId.MusicLibrary,
            };
            picker.FileTypeFilter.Add(".wav");
            picker.FileTypeFilter.Add(".mp3");
            picker.FileTypeFilter.Add(".m4a");
            picker.FileTypeFilter.Add(".ogg");
            picker.FileTypeFilter.Add(".flac");
            if (_hwnd != IntPtr.Zero) WinRT.Interop.InitializeWithWindow.Initialize(picker, _hwnd);

            Windows.Storage.StorageFile? file = await picker.PickSingleFileAsync();
            return file?.Path;
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.PickBellAudio", error);
            return null;
        }
    }

    private void ApplyBellAudioPathChoice(string path)
    {
        _config.BellAudioPath = path;
        Config.SaveValue("bell-audio-path", path);
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SyncConfig(_config));
        BroadcastSettingsChange();
    }

    private void ApplyNotifyMode(string mode)
    {
        _config.NotifyOnCommandFinish = mode;
        Config.SaveValue("notify-on-command-finish", mode);
        BroadcastSettingsChange();
    }

    /// <summary>
    /// "notify-on-command-finish-action" is a list with "no-" negations. Both tokens are
    /// written, otherwise the omitted one keeps its default and a switch would lie.
    /// </summary>
    private void SaveNotifyAction()
    {
        string action = (_config.NotifyOnCommandFinishBell ? "bell" : "no-bell") + "," +
                        (_config.NotifyOnCommandFinishToast ? "notify" : "no-notify");
        Config.SaveValue("notify-on-command-finish-action", action);
        BroadcastSettingsChange();
    }

    /// <summary>
    /// "notify-on-program-status" is a list with "no-" negations. Every token is written,
    /// otherwise the omitted one keeps its default and a switch would lie.
    /// </summary>
    private void SaveProgramStatusNotify()
    {
        string action = (_config.NotifyOnProgramBlock ? "block" : "no-block") + "," +
                        (_config.NotifyOnProgramDone ? "done" : "no-done") + "," +
                        (_config.NotifyOnProgramFail ? "fail" : "no-fail");
        Config.SaveValue("notify-on-program-status", action);
        BroadcastSettingsChange();
    }

    private void ApplyNotifyAfterChoice(string value)
    {
        Config.SaveValue("notify-on-command-finish-after", value);
        _config.NotifyOnCommandFinishAfter =
            Config.ParseDuration(value, TimeSpan.FromSeconds(5));
        BroadcastSettingsChange();
    }

    private void ApplyDesktopNotificationsChoice(bool enabled)
    {
        _config.DesktopNotifications = enabled;
        Config.SaveValue("desktop-notifications", enabled ? "true" : "false");
        BroadcastSettingsChange();
    }

    /// <summary>
    /// "bell-features" starts from Ghostty's defaults and only names what changes, so every
    /// token is written: the checkboxes then describe the whole state instead of a delta.
    /// </summary>
    private void SaveBellFeatures()
    {
        var parts = new List<string>(5)
        {
            _config.BellSystem ? "system" : "no-system",
            _config.BellAudio ? "audio" : "no-audio",
            _config.BellAttention ? "attention" : "no-attention",
            _config.BellTitle ? "title" : "no-title",
            _config.BellBorder ? "border" : "no-border",
        };
        Config.SaveValue("bell-features", string.Join(",", parts));
        BroadcastSettingsChange();
    }

    private void ApplyBellVolumeChoice(double percent)
    {
        float volume = Math.Clamp((float)(percent / 100.0), 0f, 1f);
        _config.BellAudioVolume = volume;
        Config.SaveValue("bell-audio-volume",
            volume.ToString("0.##", CultureInfo.InvariantCulture));
        BroadcastSettingsChange();
    }
}
