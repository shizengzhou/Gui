using System;
using System.Collections.Generic;
using System.Linq;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- appearance ----------------

    private FrameworkElement BuildAppearanceSettingsPage()
    {
        var page = SettingsPageStack();

        (int Index, string Value)[] languages = { (0, "en"), (1, "zh-CN"), (2, string.Empty) };
        // An unset "language" follows the system language; the selector shows that state
        // instead of pretending the resolved language was configured explicitly.
        bool languageConfigured = _config.Values.ContainsKey("language");
        int languageIndex = !languageConfigured ? 2 : _config.Language == Language.Chinese ? 1 : 0;
        ComboBox language = SettingsSelect(
            new[] { "English", "简体中文", Strings.FollowSystem }, languageIndex,
            index => ApplyLanguageChoice(languages[Math.Clamp(index, 0, 2)].Value));

        int windowThemeIndex = _config.WindowThemeMode switch
        {
            "light" => 1,
            "dark" => 2,
            _ => 0,
        };
        FrameworkElement windowTheme = SettingsSelect(
            new[] { Strings.FollowSystem, Strings.Light, Strings.Dark }, windowThemeIndex,
            index => ApplyWindowThemeChoice(index switch
            {
                1 => "light",
                2 => "dark",
                _ => "system",
            }));

        int placementIndex = _placement switch
        {
            TabPlacement.Left => 1,
            TabPlacement.Right => 2,
            _ => 0,
        };
        FrameworkElement placement = SettingsSelect(
            new[] { Strings.SettingsTabTop, Strings.SettingsTabLeft, Strings.SettingsTabRight },
            placementIndex, index => DeferSettingsChange(() => SetTabPlacement(index switch
            {
                1 => "left",
                2 => "right",
                _ => "top",
            })));

        FrameworkElement paneHeader = SettingsSelect(
            new[] { Strings.SettingsPaneHeaderShow, Strings.SettingsPaneHeaderHidden },
            _config.PaneHeader == "hidden" ? 1 : 0,
            index => ApplyPaneHeaderChoice(index == 1 ? "hidden" : "show"));

        page.Children.Add(SettingsGroup(null, SettingsCard(
            SettingsRow(Strings.SettingsLanguage, null, language),
            SettingsRow(Strings.SettingsWindowAppearance, null, windowTheme),
            SettingsRow(Strings.SettingsTabPosition, null, placement),
            SettingsRow(Strings.SettingsPaneHeader, null, paneHeader),
            SettingsRow(Strings.SettingsCompact, Strings.SettingsCompactDescription,
                SettingsSwitch(_config.Compact, ApplyCompactChoice)))));

        List<(string Name, bool Light)> available = TerminalThemes.Available();
        List<string> lightThemes = available.Where(t => t.Light).Select(t => t.Name).ToList();
        List<string> darkThemes = available.Where(t => !t.Light).Select(t => t.Name).ToList();
        // The built-in design themes are not files in Assets\Themes, so they have to stay in
        // the list explicitly. Otherwise picking a bundled theme makes them unreachable.
        InsertDefaultTheme(lightThemes, Config.LightThemeName);
        InsertDefaultTheme(darkThemes, Config.DarkThemeName);
        EnsureCurrentTheme(lightThemes, _config.ThemeLightName);
        EnsureCurrentTheme(darkThemes, _config.ThemeDarkName);

        AutoSuggestBox lightBox = SettingsThemeSearch(
            lightThemes, _config.ThemeLightName, 220, name => ApplyThemeChoice(name, true));
        AutoSuggestBox darkBox = SettingsThemeSearch(
            darkThemes, _config.ThemeDarkName, 220, name => ApplyThemeChoice(name, false));

        page.Children.Add(SettingsGroup(Strings.SettingsThemes, SettingsCard(
            SettingsRow(Strings.SettingsLightTheme, null, lightBox),
            SettingsRow(Strings.SettingsDarkTheme, null, darkBox))));

        FrameworkElement opacityRow = SettingsPercentSlider(
            Math.Clamp(_config.BackgroundOpacity * 100.0, 0.0, 100.0),
            percent => ApplyBackgroundOpacityChoice(percent / 100.0));

        FrameworkElement windowOpacityRow = SettingsPercentSlider(
            Math.Clamp(_config.WindowBackgroundOpacity * 100.0, 0.0, 100.0),
            percent => ApplyWindowBackgroundOpacityChoice(percent / 100.0));

        // The materials "window-backdrop" accepts, in the order the settings page lists them.
        // Windows 10 has neither Mica nor Mica Alt, so acrylic is the only choice there.
        bool windows11 = Environment.OSVersion.Version.Build >= 22000;
        string[] backdropValues = windows11 ? new[] { "mica", "micaalt", "acrylic" } : new[] { "acrylic" };
        string[] backdropLabels = windows11
            ? new[]
            {
                Strings.SettingsWindowBackdropMica,
                Strings.SettingsWindowBackdropMicaAlt,
                Strings.SettingsWindowBackdropAcrylic,
            }
            : new[] { Strings.SettingsWindowBackdropAcrylic };
        int backdropIndex = Array.IndexOf(backdropValues, _config.WindowBackdrop);
        if (backdropIndex < 0) backdropIndex = backdropValues.Length - 1;
        FrameworkElement backdrop = SettingsSelect(
            backdropLabels,
            backdropIndex,
            index => ApplyWindowBackdropChoice(backdropValues[Math.Clamp(index, 0, backdropValues.Length - 1)]));
        backdrop.Width = 100;

        string[] positionValues =
        {
            "top-left", "top-center", "top-right",
            "center-left", "center", "center-right",
            "bottom-left", "bottom-center", "bottom-right",
        };
        string[] positionLabels =
        {
            Strings.SettingsBackgroundImagePositionTopLeft, Strings.SettingsBackgroundImagePositionTop,
            Strings.SettingsBackgroundImagePositionTopRight, Strings.SettingsBackgroundImagePositionLeft,
            Strings.SettingsBackgroundImagePositionCenter, Strings.SettingsBackgroundImagePositionRight,
            Strings.SettingsBackgroundImagePositionBottomLeft, Strings.SettingsBackgroundImagePositionBottom,
            Strings.SettingsBackgroundImagePositionBottomRight,
        };
        int positionIndex = Array.IndexOf(positionValues, _config.BackgroundImagePosition);
        if (positionIndex < 0) positionIndex = 4;
        ComboBox imagePosition = SettingsSelect(
            positionLabels, positionIndex,
            index => ApplyBackgroundImagePositionChoice(positionValues[index]));

        string[] fitValues = { "contain", "cover", "stretch", "none" };
        string[] fitLabels =
        {
            Strings.SettingsBackgroundImageFitContain, Strings.SettingsBackgroundImageFitCover,
            Strings.SettingsBackgroundImageFitStretch, Strings.SettingsBackgroundImageFitNone,
        };
        int fitIndex = Array.IndexOf(fitValues, _config.BackgroundImageFit);
        if (fitIndex < 0) fitIndex = 0;
        ComboBox imageFit = SettingsSelect(
            fitLabels, fitIndex,
            index => ApplyBackgroundImageFitChoice(fitValues[index]));

        FrameworkElement imageOpacityRow = SettingsPercentSlider(
            Math.Clamp(_config.BackgroundImageOpacity * 100.0, 0.0, 100.0),
            percent => ApplyBackgroundImageOpacityChoice(percent / 100.0));

        // The image options only mean anything with a picture chosen, so they ride along with
        // the path row and come and go with it.
        var imageOptions = new StackPanel
        {
            Spacing = SettingsCardGap,
            Visibility = _config.BackgroundImage.Length > 0 ? Visibility.Visible : Visibility.Collapsed,
        };
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImageOpacity, null, imageOpacityRow));
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImagePosition, null, imagePosition));
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImageFit, null, imageFit));
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImageRepeat, null,
                SettingsSwitch(_config.BackgroundImageRepeat, ApplyBackgroundImageRepeatChoice)));

        var imageSection = new StackPanel { Spacing = SettingsCardGap };
        imageSection.Children.Add(SettingsRow(Strings.SettingsBackgroundImage, null,
            SettingsPathChoice(_config.BackgroundImage, PickBackgroundImageAsync, path =>
            {
                ApplyBackgroundImageChoice(path);
                imageOptions.Visibility = path.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
            })));
        imageSection.Children.Add(imageOptions);

        page.Children.Add(SettingsGroup(Strings.SettingsBackground, SettingsCard(
            SettingsRow(Strings.SettingsWindowBackgroundOpacity,
                Strings.SettingsWindowBackgroundOpacityDescription, windowOpacityRow),
            SettingsRow(Strings.SettingsWindowBackdrop, Strings.SettingsWindowBackdropDescription, backdrop),
            SettingsRow(Strings.SettingsBackgroundOpacity, null, opacityRow),
            imageSection)));

        return page;
    }

    private static void EnsureCurrentTheme(List<string> themes, string current)
    {
        if (current.Length > 0 && !themes.Contains(current)) themes.Insert(0, current);
    }

    private static void InsertDefaultTheme(List<string> themes, string name)
    {
        if (name.Length > 0 && !themes.Contains(name)) themes.Insert(0, name);
    }

    /// <summary>
    /// A theme picker that filters as the user types: 200+ light and 600+ dark themes are too
    /// many for a plain drop-down. Committing a suggestion applies that theme immediately.
    /// </summary>
    private AutoSuggestBox SettingsThemeSearch(
        IReadOnlyList<string> themes, string current, double width, Action<string> changed)
    {
        string selected = current;
        var box = new AutoSuggestBox
        {
            Width = width,
            BorderBrush = PanelStrokeBrush(),
            Background = ClearBrush(),
            Text = selected,
            PlaceholderText = Strings.SettingsSearchThemes,
            VerticalAlignment = VerticalAlignment.Center,
        };

        void Commit(string name)
        {
            if (name.Length == 0) return;
            box.Text = name;
            if (name == selected) return;
            selected = name;
            changed(name);
        }

        box.TextChanged += (_, args) =>
        {
            if (args.Reason != AutoSuggestionBoxTextChangeReason.UserInput) return;
            string query = box.Text.Trim();
            if (query.Length == 0)
            {
                box.ItemsSource = themes;
                box.IsSuggestionListOpen = false;
                return;
            }

            var matches = new List<string>();
            foreach (string name in themes)
            {
                if (name.Contains(query, StringComparison.OrdinalIgnoreCase))
                {
                    matches.Add(name);
                    if (matches.Count >= 40) break;
                }
            }
            box.ItemsSource = matches;
            box.IsSuggestionListOpen = matches.Count > 0;
        };

        box.SuggestionChosen += (_, args) =>
        {
            if (args.SelectedItem is string name) Commit(name);
        };

        box.QuerySubmitted += (_, args) =>
        {
            string query = (args.QueryText ?? string.Empty).Trim();
            string? match = null;
            foreach (string name in themes)
            {
                if (name.Equals(query, StringComparison.OrdinalIgnoreCase))
                {
                    match = name;
                    break;
                }
            }
            if (match is null)
            {
                foreach (string name in themes)
                {
                    if (name.Contains(query, StringComparison.OrdinalIgnoreCase))
                    {
                        match = name;
                        break;
                    }
                }
            }
            if (match is null) box.Text = selected;
            else Commit(match);
        };

        // Leaving with a half-typed query restores the theme that is actually configured.
        box.LostFocus += (_, _) =>
        {
            if (!box.Text.Equals(selected, StringComparison.OrdinalIgnoreCase)) box.Text = selected;
            // The drop-down does not follow a focus change by itself; close it on the next
            // turn so a suggestion click raised in this one still commits first.
            _dispatcher?.TryEnqueue(() => box.IsSuggestionListOpen = false);
        };
        return box;
    }
}
