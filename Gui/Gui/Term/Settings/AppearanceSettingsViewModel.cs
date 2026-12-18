using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows.Input;

namespace Gui.Term;

/// <summary>The Appearance page: language, window chrome, themes, backdrop and background image.</summary>
internal sealed partial class AppearanceSettingsViewModel : SettingsPageViewModel
{
    private readonly (int Index, string Value)[] _languages =
    {
        (0, "en"), (1, "zh-CN"), (2, string.Empty),
    };

    private readonly string[] _backdropValues;
    private readonly string[] _backdropLabels;
    private readonly string[] _positionValues;
    private readonly string[] _positionLabels;
    private readonly string[] _fitValues;
    private readonly string[] _fitLabels;
    private readonly IReadOnlyList<string> _lightThemes;
    private readonly IReadOnlyList<string> _darkThemes;

    public AppearanceSettingsViewModel(SettingsViewModel owner) : base(owner)
    {
        // An unset "language" follows the system language; the selector shows that state
        // instead of pretending the resolved language was configured explicitly.
        LanguageIndex = new Setting<int>(
            () =>
            {
                if (!Cfg.Values.ContainsKey("language")) return 2;
                return Cfg.Language == Language.Chinese ? 1 : 0;
            },
            index =>
            {
                string value = _languages[Math.Clamp(index, 0, 2)].Value;
                Config.SaveValue(ConfigFile, "language", value);
                Host.ReloadConfig();
                Host.Broadcast();
            });

        WindowThemeIndex = new Setting<int>(
            () => Cfg.WindowThemeMode switch
            {
                "light" => 1,
                "dark" => 2,
                _ => 0,
            },
            index => Host.ApplyWindowThemeChoice(index switch
            {
                1 => "light",
                2 => "dark",
                _ => "system",
            }));

        TabPlacementIndex = new Setting<int>(
            () => Host.CurrentTabPosition switch
            {
                "left" => 1,
                "right" => 2,
                _ => 0,
            },
            index => Host.ApplyTabPlacementChoice(index switch
            {
                1 => "left",
                2 => "right",
                _ => "top",
            }));

        PaneHeaderIndex = new Setting<int>(
            () => Cfg.PaneHeader == "hidden" ? 1 : 0,
            index => Host.ApplyPaneHeaderChoice(index == 1 ? "hidden" : "show"));

        Compact = new Setting<bool>(
            () => Cfg.Compact,
            compact => Host.ApplyCompactChoice(compact));

        List<(string Name, bool Light)> available = TerminalThemes.Available();
        var light = available.Where(t => t.Light).Select(t => t.Name).ToList();
        var dark = available.Where(t => !t.Light).Select(t => t.Name).ToList();
        // The built-in design themes are not files in Assets\Themes, so they have to stay in
        // the list explicitly. Otherwise picking a bundled theme makes them unreachable.
        InsertDefaultTheme(light, Config.LightThemeName);
        InsertDefaultTheme(dark, Config.DarkThemeName);
        EnsureCurrentTheme(light, Cfg.ThemeLightName);
        EnsureCurrentTheme(dark, Cfg.ThemeDarkName);
        _lightThemes = light;
        _darkThemes = dark;

        LightTheme = new Setting<string>(
            () => Cfg.ThemeLightName,
            name => Host.ApplyThemeChoice(name, true));
        DarkTheme = new Setting<string>(
            () => Cfg.ThemeDarkName,
            name => Host.ApplyThemeChoice(name, false));

        BackgroundOpacityPercent = new Setting<double>(
            () => Math.Round(Math.Clamp(Cfg.BackgroundOpacity * 100.0, 0.0, 100.0), 2),
            percent =>
            {
                double opacity = Math.Clamp(percent / 100.0, 0.0, 1.0);
                Cfg.BackgroundOpacity = (float)opacity;
                Config.SaveValue(ConfigFile, "background-opacity",
                    opacity.ToString("0.##", CultureInfo.InvariantCulture));
                Host.ApplyBackgroundOpacity();
                Host.RefreshPaneVisuals();
            });

        WindowOpacityPercent = new Setting<double>(
            () => Math.Round(Math.Clamp(Cfg.WindowBackgroundOpacity * 100.0, 0.0, 100.0), 2),
            percent =>
            {
                double opacity = Math.Clamp(percent / 100.0, 0.0, 1.0);
                Cfg.WindowBackgroundOpacity = (float)opacity;
                Config.SaveValue(ConfigFile, "window-background-opacity",
                    opacity.ToString("0.##", CultureInfo.InvariantCulture));
                Host.ApplyBackgroundOpacity();
                Host.Broadcast();
            });

        // The materials "window-backdrop" accepts, in the order the settings page lists them.
        // Windows 10 has neither Mica nor Mica Alt, so acrylic is the only choice there.
        bool windows11 = Environment.OSVersion.Version.Build >= 22000;
        _backdropValues = windows11 ? new[] { "mica", "micaalt", "acrylic" } : new[] { "acrylic" };
        _backdropLabels = windows11
            ? new[]
            {
                Strings.SettingsWindowBackdropMica,
                Strings.SettingsWindowBackdropMicaAlt,
                Strings.SettingsWindowBackdropAcrylic,
            }
            : new[] { Strings.SettingsWindowBackdropAcrylic };
        BackdropIndex = new Setting<int>(
            () =>
            {
                int index = Array.IndexOf(_backdropValues, Cfg.WindowBackdrop);
                return index < 0 ? _backdropValues.Length - 1 : index;
            },
            index =>
            {
                string value = _backdropValues[Math.Clamp(index, 0, _backdropValues.Length - 1)];
                Cfg.WindowBackdrop = value;
                Config.SaveValue(ConfigFile, "window-backdrop", value);
                Host.ApplyBackgroundOpacity();
                Host.RefreshPaneVisuals();
            });

        BackgroundImage = new Setting<string>(
            () => Cfg.BackgroundImage,
            path =>
            {
                Cfg.BackgroundImage = path;
                Config.SaveValue(ConfigFile, "background-image", path);
                Host.RefreshPaneVisuals();
            });

        BackgroundImageOpacityPercent = new Setting<double>(
            () => Math.Round(Math.Clamp(Cfg.BackgroundImageOpacity * 100.0, 0.0, 100.0), 2),
            percent =>
            {
                Cfg.BackgroundImageOpacity = (float)Math.Clamp(percent / 100.0, 0.0, 1.0);
                Config.SaveValue(ConfigFile, "background-image-opacity",
                    Cfg.BackgroundImageOpacity.ToString("0.##", CultureInfo.InvariantCulture));
                Host.RefreshPaneVisuals();
            });

        _positionValues = new[]
        {
            "top-left", "top-center", "top-right",
            "center-left", "center", "center-right",
            "bottom-left", "bottom-center", "bottom-right",
        };
        _positionLabels = new[]
        {
            Strings.SettingsBackgroundImagePositionTopLeft, Strings.SettingsBackgroundImagePositionTop,
            Strings.SettingsBackgroundImagePositionTopRight, Strings.SettingsBackgroundImagePositionLeft,
            Strings.SettingsBackgroundImagePositionCenter, Strings.SettingsBackgroundImagePositionRight,
            Strings.SettingsBackgroundImagePositionBottomLeft, Strings.SettingsBackgroundImagePositionBottom,
            Strings.SettingsBackgroundImagePositionBottomRight,
        };
        ImagePositionIndex = new Setting<int>(
            () =>
            {
                int index = Array.IndexOf(_positionValues, Cfg.BackgroundImagePosition);
                return index < 0 ? 4 : index;
            },
            index =>
            {
                string position = _positionValues[Math.Clamp(index, 0, _positionValues.Length - 1)];
                Cfg.BackgroundImagePosition = position;
                Config.SaveValue(ConfigFile, "background-image-position", position);
                Host.RefreshPaneVisuals();
            });

        _fitValues = new[] { "contain", "cover", "stretch", "none" };
        _fitLabels = new[]
        {
            Strings.SettingsBackgroundImageFitContain, Strings.SettingsBackgroundImageFitCover,
            Strings.SettingsBackgroundImageFitStretch, Strings.SettingsBackgroundImageFitNone,
        };
        ImageFitIndex = new Setting<int>(
            () =>
            {
                int index = Array.IndexOf(_fitValues, Cfg.BackgroundImageFit);
                return index < 0 ? 0 : index;
            },
            index =>
            {
                string fit = _fitValues[Math.Clamp(index, 0, _fitValues.Length - 1)];
                Cfg.BackgroundImageFit = fit;
                Config.SaveValue(ConfigFile, "background-image-fit", fit);
                Host.RefreshPaneVisuals();
            });

        BackgroundImageRepeat = new Setting<bool>(
            () => Cfg.BackgroundImageRepeat,
            repeat =>
            {
                Cfg.BackgroundImageRepeat = repeat;
                Config.SaveValue(ConfigFile, "background-image-repeat", repeat ? "true" : "false");
                Host.RefreshPaneVisuals();
            });

        BrowseBackgroundImageCommand = new AsyncRelayCommand(async () =>
        {
            string? picked = await Host.PickBackgroundImageAsync();
            if (picked is null) return;
            BackgroundImage.Value = picked;
        });
    }

    public IReadOnlyList<string> LanguageLabels { get; } = new[]
    {
        "English", "简体中文", Strings.FollowSystem,
    };

    public IReadOnlyList<string> WindowThemeLabels { get; } = new[]
    {
        Strings.FollowSystem, Strings.Light, Strings.Dark,
    };

    public IReadOnlyList<string> TabPlacementLabels { get; } = new[]
    {
        Strings.SettingsTabTop, Strings.SettingsTabLeft, Strings.SettingsTabRight,
    };

    public IReadOnlyList<string> PaneHeaderLabels { get; } = new[]
    {
        Strings.SettingsPaneHeaderShow, Strings.SettingsPaneHeaderHidden,
    };

    public IReadOnlyList<string> BackdropLabels => _backdropLabels;
    public IReadOnlyList<string> ImagePositionLabels => _positionLabels;
    public IReadOnlyList<string> ImageFitLabels => _fitLabels;
    public IReadOnlyList<string> LightThemes => _lightThemes;
    public IReadOnlyList<string> DarkThemes => _darkThemes;

    public Setting<int> LanguageIndex { get; }
    public Setting<int> WindowThemeIndex { get; }
    public Setting<int> TabPlacementIndex { get; }
    public Setting<int> PaneHeaderIndex { get; }
    public Setting<bool> Compact { get; }
    public Setting<string> LightTheme { get; }
    public Setting<string> DarkTheme { get; }
    public Setting<double> BackgroundOpacityPercent { get; }
    public Setting<double> WindowOpacityPercent { get; }
    public Setting<int> BackdropIndex { get; }
    public Setting<string> BackgroundImage { get; }
    public Setting<double> BackgroundImageOpacityPercent { get; }
    public Setting<int> ImagePositionIndex { get; }
    public Setting<int> ImageFitIndex { get; }
    public Setting<bool> BackgroundImageRepeat { get; }
    public ICommand BrowseBackgroundImageCommand { get; }

    /// <summary>Re-raises the settings whose backing values a peer's theme change replaced.</summary>
    internal void RefreshTheme()
    {
        LightTheme.Refresh();
        DarkTheme.Refresh();
        WindowThemeIndex.Refresh();
    }

    private static void EnsureCurrentTheme(List<string> themes, string current)
    {
        if (current.Length > 0 && !themes.Contains(current)) themes.Insert(0, current);
    }

    private static void InsertDefaultTheme(List<string> themes, string name)
    {
        if (name.Length > 0 && !themes.Contains(name)) themes.Insert(0, name);
    }
}