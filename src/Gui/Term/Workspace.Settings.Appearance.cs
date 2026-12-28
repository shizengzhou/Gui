using System;
using System.Collections.Generic;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- appearance ----------------

    private FrameworkElement BuildAppearanceSettingsPage()
    {
        var page = SettingsPageStack();
        AppearanceSettingsViewModel vm = _settings!.Appearance;

        ComboBox language = SettingsSelect(vm.LanguageLabels, vm.LanguageIndex);
        FrameworkElement windowTheme = SettingsSelect(vm.WindowThemeLabels, vm.WindowThemeIndex);
        FrameworkElement placement = SettingsSelect(vm.TabPlacementLabels, vm.TabPlacementIndex);
        FrameworkElement paneHeader = SettingsSelect(vm.PaneHeaderLabels, vm.PaneHeaderIndex);

        page.Children.Add(SettingsGroup(null, SettingsCard(
            SettingsRow(Strings.SettingsLanguage, null, language),
            SettingsRow(Strings.SettingsWindowAppearance, null, windowTheme),
            SettingsRow(Strings.SettingsTabPosition, null, placement),
            SettingsRow(Strings.SettingsPaneHeader, null, paneHeader),
            SettingsRow(Strings.SettingsCompact, Strings.SettingsCompactDescription,
                SettingsSwitch(vm.Compact)))));

        AutoSuggestBox lightBox = SettingsThemeSearch(vm.LightThemes, vm.LightTheme, 220);
        AutoSuggestBox darkBox = SettingsThemeSearch(vm.DarkThemes, vm.DarkTheme, 220);

        page.Children.Add(SettingsGroup(Strings.SettingsThemes, SettingsCard(
            SettingsRow(Strings.SettingsLightTheme, null, lightBox),
            SettingsRow(Strings.SettingsDarkTheme, null, darkBox))));

        FrameworkElement opacityRow = SettingsPercentSlider(vm.BackgroundOpacityPercent);
        FrameworkElement windowOpacityRow = SettingsPercentSlider(vm.WindowOpacityPercent);

        FrameworkElement backdrop = SettingsSelect(vm.BackdropLabels, vm.BackdropIndex);
        backdrop.Width = 100;

        ComboBox imagePosition = SettingsSelect(vm.ImagePositionLabels, vm.ImagePositionIndex);
        ComboBox imageFit = SettingsSelect(vm.ImageFitLabels, vm.ImageFitIndex);
        FrameworkElement imageOpacityRow = SettingsPercentSlider(vm.BackgroundImageOpacityPercent);

        // The image options only mean anything with a picture chosen, so they ride along with
        // the path row and come and go with it.
        var imageOptions = new StackPanel { Spacing = SettingsCardGap };
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImageOpacity, null, imageOpacityRow));
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImagePosition, null, imagePosition));
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImageFit, null, imageFit));
        imageOptions.Children.Add(
            SettingsRow(Strings.SettingsBackgroundImageRepeat, null,
                SettingsSwitch(vm.BackgroundImageRepeat)));
        BindVisibleWhenPath(imageOptions, vm.BackgroundImage);

        var imageSection = new StackPanel { Spacing = SettingsCardGap };
        imageSection.Children.Add(SettingsRow(Strings.SettingsBackgroundImage, null,
            SettingsPathChoice(vm.BackgroundImage, vm.BrowseBackgroundImageCommand,
                _settings.RevealPath)));
        imageSection.Children.Add(imageOptions);

        page.Children.Add(SettingsGroup(Strings.SettingsBackground, SettingsCard(
            SettingsRow(Strings.SettingsWindowBackgroundOpacity,
                Strings.SettingsWindowBackgroundOpacityDescription, windowOpacityRow),
            SettingsRow(Strings.SettingsWindowBackdrop, Strings.SettingsWindowBackdropDescription, backdrop),
            SettingsRow(Strings.SettingsBackgroundOpacity, null, opacityRow),
            imageSection)));

        return page;
    }

    /// <summary>
    /// A theme picker that filters as the user types: 200+ light and 600+ dark themes are too
    /// many for a plain drop-down. Committing a suggestion applies that theme immediately.
    /// </summary>
    private AutoSuggestBox SettingsThemeSearch(
        IReadOnlyList<string> themes, Setting<string> setting, double width)
    {
        var box = new AutoSuggestBox
        {
            Width = width,
            BorderBrush = PanelStrokeBrush(),
            Background = ClearBrush(),
            Text = setting.Value,
            PlaceholderText = Strings.SettingsSearchThemes,
            VerticalAlignment = VerticalAlignment.Center,
        };

        bool fromView = false;
        void Commit(string name)
        {
            if (fromView || name.Length == 0) return;
            box.Text = name;
            if (string.Equals(name, setting.Value, StringComparison.Ordinal)) return;
            fromView = true;
            try
            {
                setting.Value = name;
            }
            finally
            {
                fromView = false;
            }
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
            if (match is null) box.Text = setting.Value;
            else Commit(match);
        };

        // Leaving with a half-typed query restores the theme that is actually configured.
        box.LostFocus += (_, _) =>
        {
            string selected = setting.Value;
            if (!box.Text.Equals(selected, StringComparison.OrdinalIgnoreCase)) box.Text = selected;
            // The drop-down does not follow a focus change by itself; close it on the next
            // turn so a suggestion click raised in this one still commits first.
            _dispatcher?.TryEnqueue(() => box.IsSuggestionListOpen = false);
        };
        setting.PropertyChanged += (_, _) =>
        {
            if (fromView) return;
            string selected = setting.Value;
            if (string.Equals(box.Text, selected, StringComparison.Ordinal)) return;
            fromView = true;
            try
            {
                box.Text = selected;
            }
            finally
            {
                fromView = false;
            }
        };
        return box;
    }
}
