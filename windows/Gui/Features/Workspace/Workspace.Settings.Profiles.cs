using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- profiles ----------------

    private FrameworkElement BuildProfilesSettingsPage()
    {
        var page = SettingsPageStack();
        ProfilesSettingsViewModel vm = _settings!.Profiles;

        page.Children.Add(new TextBlock
        {
            Text = Strings.SettingsProfilesDescription,
            Style = TextStyle(CaptionStyle),
            Foreground = TextFaintBrush(),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(2, 0, 2, 0),
        });

        IReadOnlyList<ProfileItemViewModel> profiles = vm.Profiles;
        var rows = new List<FrameworkElement>(profiles.Count + 1);
        foreach (ProfileItemViewModel item in profiles)
        {
            var actions = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Spacing = 2,
                VerticalAlignment = VerticalAlignment.Center,
            };
            Button edit = SettingsIconButton('\uE70F', Strings.SettingsProfileEdit);
            edit.Click += (_, _) => item.EditCommand.Execute(null);
            actions.Children.Add(edit);

            Button delete = SettingsIconButton('\uE74D', Strings.SettingsProfileDelete);
            delete.Click += (_, _) => ShowDeleteProfileFlyout(delete, item);
            actions.Children.Add(delete);

            rows.Add(SettingsRow(item.Name, item.Summary, actions,
                item.Administrator ? '\uE7EF' : null, rightInset: 8));
        }

        // The add action sits under the card as an ordinary button: the rows stay inert and
        // only the button itself is clickable.
        var list = new StackPanel { Spacing = 8 };
        if (rows.Count > 0) list.Children.Add(SettingsCard(rows.ToArray()));

        Button add = SettingsTextButton(Strings.SettingsProfileAdd,
            () => vm.AddCommand.Execute(null));
        add.HorizontalAlignment = HorizontalAlignment.Left;
        add.Margin = new Thickness(2, 0, 0, 0);
        add.Padding = new Thickness(14, 6, 14, 6);
        AutomationProperties.SetName(add, Strings.SettingsProfileAdd);
        list.Children.Add(add);

        page.Children.Add(list);
        return page;
    }

    /// <summary>
    /// The add/edit dialog; returns the profile to save, or null when cancelled. The dialog
    /// owns the modal flags because it is a ContentDialog outside the settings layer.
    /// </summary>
    private async Task<TerminalProfile?> ShowProfileDialogAsync(TerminalProfile? existing)
    {
        XamlRoot? root = _root.XamlRoot;
        if (root is null || _profileDialogOpen) return null;
        _profileDialogOpen = true;
        // The dialog's text boxes sit in a popup, outside the settings layer, so the page's
        // key handling would otherwise swallow every keystroke instead of passing it on.
        _textPromptOpen = true;
        try
        {
            var name = ProfileField(Strings.SettingsProfileName + " *", existing?.Name ?? string.Empty, "cmd");
            var command = ProfileField(Strings.SettingsProfileCommand + " *",
                existing?.Command ?? string.Empty, "cmd.exe");
            var directory = ProfileField(Strings.SettingsProfileWorkingDirectory,
                existing?.WorkingDirectory ?? string.Empty, Strings.SettingsProfileDirectoryPlaceholder);
            var administrator = new ToggleSwitch
            {
                Header = Strings.SettingsProfileAdministrator,
                IsOn = existing?.Administrator ?? false,
            };
            SnapToggleState(administrator);

            var content = new StackPanel { Spacing = 12, Width = 380 };
            content.Children.Add(name);
            content.Children.Add(command);
            content.Children.Add(directory);
            content.Children.Add(administrator);
            content.Children.Add(new TextBlock
            {
                Text = Strings.SettingsProfileAdminHint,
                Style = TextStyle(CaptionStyle),
                Foreground = TextFaintBrush(),
                TextWrapping = TextWrapping.Wrap,
            });

            var dialog = new ContentDialog
            {
                XamlRoot = root,
                RequestedTheme = Theme.Light ? ElementTheme.Light : ElementTheme.Dark,
                Title = existing is null
                    ? Strings.SettingsProfileAddTitle
                    : Strings.SettingsProfileEditTitle,
                Content = content,
                PrimaryButtonText = Strings.SettingsProfileSave,
                CloseButtonText = Strings.Cancel,
                // Primary is assigned by Validate only once the form is valid: a disabled
                // default button still receives AccentButtonStyle, whose BackgroundTransition
                // animates the enabled accent fill into the disabled one when the dialog
                // opens, which reads as a flash from enabled to disabled.
                DefaultButton = ContentDialogButton.None,
            };
            void Validate()
            {
                bool valid = name.Text.Trim().Length > 0 && command.Text.Trim().Length > 0;
                dialog.DefaultButton = valid
                    ? ContentDialogButton.Primary
                    : ContentDialogButton.None;
                dialog.IsPrimaryButtonEnabled = valid;
            }
            name.TextChanged += (_, _) => Validate();
            command.TextChanged += (_, _) => Validate();
            Validate();

            if (await dialog.ShowAsync() != ContentDialogResult.Primary) return null;

            return existing is null
                ? new TerminalProfile(name.Text.Trim(), command.Text.Trim(),
                    directory.Text.Trim(), administrator.IsOn)
                : existing with
                {
                    Name = name.Text.Trim(),
                    Command = command.Text.Trim(),
                    WorkingDirectory = directory.Text.Trim(),
                    Administrator = administrator.IsOn,
                };
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.profileEditor", error);
            return null;
        }
        finally
        {
            _profileDialogOpen = false;
            _textPromptOpen = false;
            RefreshSettingsPageIfStale();
        }
    }

    private TextBox ProfileField(string header, string value, string placeholder) => new()
    {
        Header = header,
        Text = value,
        PlaceholderText = placeholder,
        BorderBrush = PanelStrokeBrush(),
        Background = ClearBrush(),
    };

    /// <summary>Asks before removing a profile; a mis-click must not drop a configured shell.</summary>
    private void ShowDeleteProfileFlyout(FrameworkElement anchor, ProfileItemViewModel item)
    {
        var content = new StackPanel { Spacing = 10, Width = 280 };
        content.Children.Add(new TextBlock
        {
            Text = Strings.SettingsProfileDeleteTitle,
            Style = TextStyle(GroupStyle),
            Foreground = TextStrongBrush(),
        });

        var flyout = new Flyout { Content = content };
        // The flyout lives in a popup outside the settings layer; without this the page
        // would eat the keys that belong to its buttons.
        bool promptWasOpen = _textPromptOpen;
        _textPromptOpen = true;
        flyout.Closed += (_, _) =>
        {
            _textPromptOpen = promptWasOpen;
            RefreshSettingsPageIfStale();
        };
        var buttons = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            HorizontalAlignment = HorizontalAlignment.Right,
        };
        buttons.Children.Add(SettingsTextButton(Strings.Cancel, () => flyout.Hide()));
        buttons.Children.Add(DangerButton(Strings.SettingsProfileDelete, () =>
        {
            flyout.Hide();
            _settings?.Profiles.Delete(item.Index);
        }));
        content.Children.Add(buttons);

        flyout.ShowAt(anchor);
    }

    /// <summary>
    /// A destructive action in WinUI's danger colours: WinUI 1.8 has no named "delete" or
    /// "danger" button style, so the fill is its critical red with a white label and darker
    /// hover/press shades.
    /// </summary>
    private Button DangerButton(string text, Action clicked)
    {
        Button button = SettingsTextButton(text, clicked);
        Windows.UI.Color danger = Theme.Danger();
        Brush fill = new SolidColorBrush(danger);
        Brush hover = new SolidColorBrush(Shade(danger, 0.88));
        Brush pressed = new SolidColorBrush(Shade(danger, 0.78));
        Brush label = new SolidColorBrush(Microsoft.UI.Colors.White);

        button.Background = fill;
        button.Foreground = label;
        button.BorderBrush = fill;
        button.Resources["ButtonBackground"] = fill;
        button.Resources["ButtonBackgroundDisabled"] = fill;
        button.Resources["ButtonBackgroundPointerOver"] = hover;
        button.Resources["ButtonBackgroundPressed"] = pressed;
        foreach (string key in new[]
                 {
                     "ButtonBorderBrush", "ButtonBorderBrushPointerOver",
                     "ButtonBorderBrushPressed", "ButtonBorderBrushDisabled",
                 })
        {
            button.Resources[key] = fill;
        }
        foreach (string key in new[]
                 {
                     "ButtonForeground", "ButtonForegroundPointerOver",
                     "ButtonForegroundPressed", "ButtonForegroundDisabled",
                 })
        {
            button.Resources[key] = label;
        }
        return button;
    }

    /// <summary>Multiplies a colour towards black, for the danger button's hover states.</summary>
    private static Windows.UI.Color Shade(Windows.UI.Color color, double factor) =>
        Windows.UI.Color.FromArgb(
            color.A, (byte)(color.R * factor), (byte)(color.G * factor), (byte)(color.B * factor));

    /// <summary>A square icon button for an action on a row (edit, delete).</summary>
    private Button SettingsIconButton(char glyph, string label)
    {
        var icon = new FontIcon
        {
            Glyph = glyph.ToString(),
            FontSize = NoteSize,
            Foreground = TextBodyBrush(),
        };
        var button = new Button
        {
            Content = icon,
            Width = 30,
            Height = 30,
            MinWidth = 0,
            MinHeight = 0,
            Padding = new Thickness(0),
            BorderThickness = new Thickness(0),
            Background = ClearBrush(),
            HorizontalContentAlignment = HorizontalAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        };

        // Same treatment as the small text buttons: the card's own colours on hover, no
        // stock grey fill and no border.
        Brush hover = ChipHoverBrush();
        Brush clear = ClearBrush();
        foreach (string key in new[] { "ButtonBackground", "ButtonBackgroundDisabled" })
            button.Resources[key] = clear;
        foreach (string key in new[] { "ButtonBackgroundPointerOver", "ButtonBackgroundPressed" })
            button.Resources[key] = hover;
        foreach (string key in new[]
                 {
                     "ButtonBorderBrush", "ButtonBorderBrushPointerOver",
                     "ButtonBorderBrushPressed", "ButtonBorderBrushDisabled",
                 })
        {
            button.Resources[key] = clear;
        }
        foreach (string key in new[] { "ButtonForeground", "ButtonForegroundPointerOver", "ButtonForegroundPressed" })
            button.Resources[key] = TextStrongBrush();

        AutomationProperties.SetName(button, label);
        ToolTipService.SetToolTip(button, label);
        return button;
    }
}
