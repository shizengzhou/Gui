using System;
using System.Collections.Generic;
using System.Globalization;
using System.Windows.Input;

namespace Gui.Term;

/// <summary>The Notifications page: command-finish notifications, program status, desktop and bell.</summary>
internal sealed partial class NotificationsSettingsViewModel : SettingsPageViewModel
{
    private string _notifyAfter;

    public NotificationsSettingsViewModel(SettingsViewModel owner) : base(owner)
    {
        Config stored = Config.Load();
        _notifyAfter = StoredValue(stored, "notify-on-command-finish-after");

        NotifyModeIndex = new Setting<int>(
            () => Cfg.NotifyOnCommandFinish switch
            {
                "always" => 2,
                "never" => 0,
                _ => 1,
            },
            index =>
            {
                string mode = index switch
                {
                    2 => "always",
                    0 => "never",
                    _ => "unfocused",
                };
                Cfg.NotifyOnCommandFinish = mode;
                Config.SaveValue(ConfigFile, "notify-on-command-finish", mode);
                Host.Broadcast();
            });

        NotifyAfter = new Setting<string>(
            () => _notifyAfter,
            value =>
            {
                _notifyAfter = value;
                Config.SaveValue(ConfigFile, "notify-on-command-finish-after", value);
                Cfg.NotifyOnCommandFinishAfter =
                    Config.ParseDuration(value, TimeSpan.FromSeconds(5));
                Host.Broadcast();
            });

        NotifyBell = new Setting<bool>(
            () => Cfg.NotifyOnCommandFinishBell,
            on =>
            {
                Cfg.NotifyOnCommandFinishBell = on;
                SaveNotifyAction();
            });

        NotifyToast = new Setting<bool>(
            () => Cfg.NotifyOnCommandFinishToast,
            on =>
            {
                Cfg.NotifyOnCommandFinishToast = on;
                SaveNotifyAction();
            });

        ProgramBlock = new Setting<bool>(
            () => Cfg.NotifyOnProgramBlock,
            on =>
            {
                Cfg.NotifyOnProgramBlock = on;
                SaveProgramStatusNotify();
            });

        ProgramDone = new Setting<bool>(
            () => Cfg.NotifyOnProgramDone,
            on =>
            {
                Cfg.NotifyOnProgramDone = on;
                SaveProgramStatusNotify();
            });

        ProgramFail = new Setting<bool>(
            () => Cfg.NotifyOnProgramFail,
            on =>
            {
                Cfg.NotifyOnProgramFail = on;
                SaveProgramStatusNotify();
            });

        DesktopNotifications = new Setting<bool>(
            () => Cfg.DesktopNotifications,
            enabled =>
            {
                Cfg.DesktopNotifications = enabled;
                Config.SaveValue(ConfigFile, "desktop-notifications", enabled ? "true" : "false");
                Host.Broadcast();
            });

        BellSystem = new Setting<bool>(
            () => Cfg.BellSystem,
            on => { Cfg.BellSystem = on; SaveBellFeatures(); });
        BellAudio = new Setting<bool>(
            () => Cfg.BellAudio,
            on => { Cfg.BellAudio = on; SaveBellFeatures(); });
        BellAttention = new Setting<bool>(
            () => Cfg.BellAttention,
            on => { Cfg.BellAttention = on; SaveBellFeatures(); });
        BellTitle = new Setting<bool>(
            () => Cfg.BellTitle,
            on => { Cfg.BellTitle = on; SaveBellFeatures(); });
        BellBorder = new Setting<bool>(
            () => Cfg.BellBorder,
            on => { Cfg.BellBorder = on; SaveBellFeatures(); });

        BellAudioPath = new Setting<string>(
            () => Cfg.BellAudioPath,
            path =>
            {
                Cfg.BellAudioPath = path;
                Config.SaveValue(ConfigFile, "bell-audio-path", path);
                Host.SyncPaneConfig();
                Host.Broadcast();
            });

        BellVolumePercent = new Setting<double>(
            () => Math.Round(Math.Clamp(Cfg.BellAudioVolume * 100.0, 0.0, 100.0), 2),
            percent =>
            {
                float volume = Math.Clamp((float)(percent / 100.0), 0f, 1f);
                Cfg.BellAudioVolume = volume;
                Config.SaveValue(ConfigFile, "bell-audio-volume",
                    volume.ToString("0.##", CultureInfo.InvariantCulture));
                Host.Broadcast();
            });

        BrowseBellAudioCommand = new AsyncRelayCommand(async () =>
        {
            string? picked = await Host.PickBellAudioAsync();
            if (picked is null) return;
            BellAudioPath.Value = picked;
        });
    }

    public IReadOnlyList<string> NotifyModeLabels { get; } = new[]
    {
        Strings.SettingsNotifyNever, Strings.SettingsNotifyUnfocused, Strings.SettingsNotifyAlways,
    };

    public Setting<int> NotifyModeIndex { get; }
    public Setting<string> NotifyAfter { get; }
    public Setting<bool> NotifyBell { get; }
    public Setting<bool> NotifyToast { get; }
    public Setting<bool> ProgramBlock { get; }
    public Setting<bool> ProgramDone { get; }
    public Setting<bool> ProgramFail { get; }
    public Setting<bool> DesktopNotifications { get; }
    public Setting<bool> BellSystem { get; }
    public Setting<bool> BellAudio { get; }
    public Setting<bool> BellAttention { get; }
    public Setting<bool> BellTitle { get; }
    public Setting<bool> BellBorder { get; }
    public Setting<string> BellAudioPath { get; }
    public Setting<double> BellVolumePercent { get; }
    public ICommand BrowseBellAudioCommand { get; }

    /// <summary>
    /// "notify-on-command-finish-action" is a list with "no-" negations. Both tokens are
    /// written, otherwise the omitted one keeps its default and a switch would lie.
    /// </summary>
    private void SaveNotifyAction()
    {
        string action = (Cfg.NotifyOnCommandFinishBell ? "bell" : "no-bell") + "," +
                        (Cfg.NotifyOnCommandFinishToast ? "notify" : "no-notify");
        Config.SaveValue(ConfigFile, "notify-on-command-finish-action", action);
        Host.Broadcast();
    }

    /// <summary>
    /// "notify-on-program-status" is a list with "no-" negations. Every token is written,
    /// otherwise the omitted one keeps its default and a switch would lie.
    /// </summary>
    private void SaveProgramStatusNotify()
    {
        string action = (Cfg.NotifyOnProgramBlock ? "block" : "no-block") + "," +
                        (Cfg.NotifyOnProgramDone ? "done" : "no-done") + "," +
                        (Cfg.NotifyOnProgramFail ? "fail" : "no-fail");
        Config.SaveValue(ConfigFile, "notify-on-program-status", action);
        Host.Broadcast();
    }

    /// <summary>
    /// "bell-features" starts from Ghostty's defaults and only names what changes, so every
    /// token is written: the checkboxes then describe the whole state instead of a delta.
    /// </summary>
    private void SaveBellFeatures()
    {
        var parts = new List<string>(5)
        {
            Cfg.BellSystem ? "system" : "no-system",
            Cfg.BellAudio ? "audio" : "no-audio",
            Cfg.BellAttention ? "attention" : "no-attention",
            Cfg.BellTitle ? "title" : "no-title",
            Cfg.BellBorder ? "border" : "no-border",
        };
        Config.SaveValue(ConfigFile, "bell-features", string.Join(",", parts));
        Host.Broadcast();
    }
}