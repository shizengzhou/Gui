using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows.Input;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Windows.System;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- controls ----------------

    private StackPanel SettingsPageStack()
    {
        return new StackPanel
        {
            Spacing = 20,
            // Transparent but hit-testable: presses on empty page space have to land on the
            // page, not fall through to the scroller behind it.
            Background = ClearBrush(),
            HorizontalAlignment = HorizontalAlignment.Stretch,
            Padding = new Thickness(14, 14, 16, 18),
        };
    }

    private static T? FirstDescendant<T>(DependencyObject root) where T : DependencyObject
    {
        int count = VisualTreeHelper.GetChildrenCount(root);
        for (int i = 0; i < count; i++)
        {
            DependencyObject child = VisualTreeHelper.GetChild(root, i);
            if (child is T match) return match;
            if (FirstDescendant<T>(child) is { } nested) return nested;
        }
        return null;
    }

    // Settings combo boxes size to their text; these minimums only keep very short items
    // from collapsing, the font picker's being wider because it carries a family name.
    private const double SettingsSelectMinWidth = 80;
    private const double SettingsFontMinWidth = 120;

    /// <summary>
    /// A drop-down bound two-way to a view-model setting. The getters/setters only fire for a
    /// real user change, and a change pushed from the view-model skips the echo.
    /// </summary>
    private ComboBox SettingsSelect(IReadOnlyList<string> items, Setting<int> setting)
    {
        var box = new ComboBox
        {
            MinWidth = SettingsSelectMinWidth,
            BorderBrush = PanelStrokeBrush(),
            VerticalAlignment = VerticalAlignment.Center,
        };
        foreach (string item in items) box.Items.Add(item);

        int Selected()
        {
            int value = setting.Value;
            return value >= 0 && value < items.Count ? value : -1;
        }

        int initial = Selected();
        if (initial >= 0) box.SelectedIndex = initial;

        bool fromView = false;
        box.SelectionChanged += (_, _) =>
        {
            if (fromView || box.SelectedIndex < 0) return;
            if (box.SelectedIndex == setting.Value) return;
            fromView = true;
            try
            {
                setting.Value = box.SelectedIndex;
            }
            finally
            {
                fromView = false;
            }
        };
        setting.PropertyChanged += (_, _) =>
        {
            if (fromView) return;
            int index = Selected();
            if (box.SelectedIndex == index) return;
            fromView = true;
            try
            {
                box.SelectedIndex = index;
            }
            finally
            {
                fromView = false;
            }
        };
        return box;
    }

    /// <summary>
    /// The font face picker. The items show each family's localized name, the way Windows
    /// Terminal shows its list, while the value written to the config stays the en-us family
    /// name the renderer resolves; a name typed by hand is taken literally.
    /// </summary>
    private ComboBox SettingsFontSelect(
        IReadOnlyList<FontCache.FontFamilyChoice> items, Setting<string> setting)
    {
        var box = new ComboBox
        {
            MinWidth = SettingsFontMinWidth,
            BorderBrush = PanelStrokeBrush(),
            IsEditable = true,
            VerticalAlignment = VerticalAlignment.Center,
        };
        foreach (FontCache.FontFamilyChoice item in items) box.Items.Add(item.DisplayName);

        // The text has to be set after the items: adding to an empty editable ComboBox
        // clears whatever Text was assigned in the initializer.
        string display = DisplayNameFor(items, setting.Value);
        box.Text = display;
        if (items.Any(item => string.Equals(item.DisplayName, display, StringComparison.Ordinal)))
            box.SelectedItem = display;

        bool fromView = false;
        void Commit(string text)
        {
            if (fromView) return;
            text = text.Trim();
            if (text.Length == 0) return;

            string name = NameFor(items, text);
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

        box.LostFocus += (_, _) => Commit(box.Text);
        box.KeyDown += (_, args) =>
        {
            if (args.Key != VirtualKey.Enter) return;
            args.Handled = true;
            Commit(box.Text);
        };
        box.SelectionChanged += (_, _) =>
        {
            if (box.SelectedItem is string selected) Commit(selected);
        };
        setting.PropertyChanged += (_, _) =>
        {
            if (fromView) return;
            string current = DisplayNameFor(items, setting.Value);
            if (box.Text == current) return;
            fromView = true;
            try
            {
                box.Text = current;
                if (items.Any(item => string.Equals(item.DisplayName, current, StringComparison.Ordinal)))
                    box.SelectedItem = current;
                else
                    box.SelectedItem = null;
            }
            finally
            {
                fromView = false;
            }
        };
        return box;
    }

    /// <summary>The localized name of a family, or the value itself when it is not listed.</summary>
    private static string DisplayNameFor(IReadOnlyList<FontCache.FontFamilyChoice> items, string name)
    {
        foreach (FontCache.FontFamilyChoice item in items)
        {
            if (string.Equals(item.Name, name, StringComparison.Ordinal)) return item.DisplayName;
        }
        return name;
    }

    /// <summary>
    /// The family name a picker entry stands for. A typed name matches a displayed name first
    /// (the list shows localized names), then a family name, and otherwise is kept as typed so
    /// a family the enumeration missed can still be used.
    /// </summary>
    private static string NameFor(IReadOnlyList<FontCache.FontFamilyChoice> items, string text)
    {
        foreach (FontCache.FontFamilyChoice item in items)
        {
            if (string.Equals(item.DisplayName, text, StringComparison.Ordinal)) return item.Name;
        }
        foreach (FontCache.FontFamilyChoice item in items)
        {
            if (string.Equals(item.Name, text, StringComparison.Ordinal)) return item.Name;
        }
        return text;
    }

    private ToggleSwitch SettingsSwitch(Setting<bool> setting)
    {
        var toggle = new ToggleSwitch
        {
            IsOn = setting.Value,
            // The card has no room for the On/Off captions the stock switch carries.
            OnContent = string.Empty,
            OffContent = string.Empty,
            // The template keeps a 12 DIP column for that caption; pin the width to the
            // 40 DIP pill so the switch still ends flush with the fields above it.
            Width = 40,
            MinWidth = 0,
            VerticalAlignment = VerticalAlignment.Center,
        };
        // The template puts 10 DIP above and below the 20 DIP track. Trim both to 6 so
        // the control is 32 DIP high like the fields in the rows around it.
        toggle.Resources["ToggleSwitchPreContentMargin"] = 6.0;
        toggle.Resources["ToggleSwitchPostContentMargin"] = 6.0;
        // The off state keeps Fluent's own neutral fill and stroke; only the on state takes
        // the terminal theme's accent, so the switch matches the rest of the chrome. These
        // six keys are brushes in the template, so a brush override is the right type.
        Brush accent = AccentBrush();
        foreach (string key in new[]
                 {
                     "ToggleSwitchFillOn", "ToggleSwitchFillOnPointerOver",
                     "ToggleSwitchFillOnPressed", "ToggleSwitchStrokeOn",
                     "ToggleSwitchStrokeOnPointerOver", "ToggleSwitchStrokeOnPressed",
                 })
        {
            toggle.Resources[key] = accent;
        }

        SnapToggleState(toggle);

        bool syncing = false, fromView = false;
        toggle.Toggled += (_, _) =>
        {
            if (syncing || fromView) return;
            fromView = true;
            try
            {
                setting.Value = toggle.IsOn;
            }
            finally
            {
                fromView = false;
            }
        };
        setting.PropertyChanged += (_, _) =>
        {
            if (fromView) return;
            if (toggle.IsOn == setting.Value) return;
            syncing = true;
            try
            {
                toggle.IsOn = setting.Value;
            }
            finally
            {
                syncing = false;
            }
        };
        return toggle;
    }

    /// <summary>
    /// The stock ToggleSwitch template plays its Off-to-On RepositionThemeAnimation when the
    /// initial VisualState is applied after the page is built inside the collapsed settings
    /// layer, so a switch whose value is already on visibly slides from off to on when the
    /// page appears. Snap the initial state once the control is loaded, without transitions;
    /// later value changes still animate normally.
    /// </summary>
    private static void SnapToggleState(ToggleSwitch toggle)
    {
        void OnLoaded(object sender, RoutedEventArgs args)
        {
            toggle.Loaded -= OnLoaded;
            VisualStateManager.GoToState(toggle, toggle.IsOn ? "On" : "Off",
                useTransitions: false);
        }
        toggle.Loaded += OnLoaded;
    }

    private NumberBox SettingsNumber(Setting<double> setting, double min, double max)
    {
        var box = new NumberBox
        {
            Value = setting.Value,
            Minimum = min,
            Maximum = max,
            SmallChange = 1,
            LargeChange = 5,
            SpinButtonPlacementMode = NumberBoxSpinButtonPlacementMode.Inline,
            Width = 150,
            BorderBrush = PanelStrokeBrush(),
            VerticalAlignment = VerticalAlignment.Center,
        };
        bool syncing = false, fromView = false;
        box.ValueChanged += (_, args) =>
        {
            // A cleared or half-typed field evaluates to NaN; keep the last good size.
            if (syncing || fromView || double.IsNaN(args.NewValue)) return;
            if (args.NewValue == args.OldValue) return;
            fromView = true;
            try
            {
                setting.Value = args.NewValue;
            }
            finally
            {
                fromView = false;
            }
        };
        setting.PropertyChanged += (_, _) =>
        {
            if (fromView) return;
            if (double.IsNaN(box.Value) || box.Value == setting.Value) return;
            syncing = true;
            try
            {
                box.Value = setting.Value;
            }
            finally
            {
                syncing = false;
            }
        };
        return box;
    }

    /// <summary>A number field with its unit beside it; NumberBox has no suffix of its own.</summary>
    private FrameworkElement SettingsUnit(NumberBox box, string unit)
    {
        var row = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 6,
            VerticalAlignment = VerticalAlignment.Center,
        };
        row.Children.Add(box);
        row.Children.Add(StyledLabel(unit, CaptionStyle, TextFaintBrush()));
        return row;
    }

    /// <summary>
    /// A 0..100 slider paired with a small number field, for percentage settings. The slider
    /// and the field drive the same value; each guards against echoing the other's update.
    /// </summary>
    private FrameworkElement SettingsPercentSlider(Setting<double> setting)
    {
        var value = new NumberBox
        {
            Value = Math.Clamp(Math.Round(setting.Value), 0, 100),
            Minimum = 0,
            Maximum = 100,
            SmallChange = 1,
            LargeChange = 5,
            SpinButtonPlacementMode = NumberBoxSpinButtonPlacementMode.Hidden,
            // Wide enough that the value stays readable while the clear button is showing.
            Width = 80,
            BorderBrush = PanelStrokeBrush(),
            VerticalAlignment = VerticalAlignment.Center,
        };
        var slider = new Slider
        {
            Minimum = 0,
            Maximum = 100,
            Value = Math.Clamp(setting.Value, 0.0, 100.0),
            StepFrequency = 1,
            Width = 150,
            VerticalAlignment = VerticalAlignment.Center,
        };
        // The stock slider paints its value from the system accent, which follows Windows'
        // personalisation, and the plate under its thumb from Fluent's fixed whites; neither
        // follows a Ghostty theme. Take the theme's accent for everything that reads as the
        // value (the same brush the switch takes when it is on) and the card's own surface and
        // stroke for the plate around the thumb and its rim.
        Brush sliderAccent = AccentBrush();
        Brush sliderPlate = SettingsCardFillBrush();
        Brush sliderRim = PanelStrokeBrush();
        slider.Foreground = sliderAccent;
        foreach (string key in new[]
                 {
                     "SliderTrackValueFill", "SliderTrackValueFillPointerOver",
                     "SliderTrackValueFillPressed", "SliderThumbBackground",
                     "SliderThumbBackgroundPointerOver", "SliderThumbBackgroundPressed",
                     "SliderThumbBackgroundThemeBrush", "SliderThumbPointerOverBackgroundThemeBrush",
                     "SliderThumbPressedBackgroundThemeBrush",
                 })
        {
            slider.Resources[key] = sliderAccent;
        }
        foreach (string key in new[]
                 {
                     "SliderOuterThumbBackground", "SliderOuterThumbBackgroundPointerOver",
                     "SliderOuterThumbBackgroundPressed",
                 })
        {
            slider.Resources[key] = sliderPlate;
        }
        foreach (string key in new[] { "SliderThumbBorderBrush", "SliderThumbBorderThemeBrush" })
        {
            slider.Resources[key] = sliderRim;
        }

        bool syncing = false, fromView = false;
        void Apply(double percent)
        {
            fromView = true;
            try
            {
                setting.Value = percent;
            }
            finally
            {
                fromView = false;
            }
        }
        slider.ValueChanged += (_, e) =>
        {
            if (syncing || fromView) return;
            syncing = true;
            value.Value = Math.Round(e.NewValue);
            syncing = false;
            Apply(e.NewValue);
        };
        value.ValueChanged += (_, e) =>
        {
            // A cleared or half-typed field evaluates to NaN; keep the last good value.
            if (syncing || fromView || double.IsNaN(e.NewValue)) return;
            double percentValue = Math.Round(e.NewValue);
            if (percentValue == e.OldValue) return;
            syncing = true;
            slider.Value = percentValue;
            syncing = false;
            Apply(percentValue);
        };
        setting.PropertyChanged += (_, _) =>
        {
            if (fromView) return;
            double current = setting.Value;
            syncing = true;
            try
            {
                if (slider.Value != current) slider.Value = current;
                double rounded = Math.Clamp(Math.Round(current), 0, 100);
                if (value.Value != rounded) value.Value = rounded;
            }
            finally
            {
                syncing = false;
            }
        };

        var row = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            VerticalAlignment = VerticalAlignment.Center,
        };
        row.Children.Add(slider);
        row.Children.Add(SettingsUnit(value, "%"));
        return row;
    }

    private TextBox SettingsText(Setting<string> setting, string placeholder, double width)
    {
        string initial = setting.Value;
        var box = new TextBox
        {
            Text = initial,
            PlaceholderText = placeholder,
            Width = width,
            BorderBrush = PanelStrokeBrush(),
            Background = ClearBrush(),
            VerticalContentAlignment = VerticalAlignment.Center,
        };

        // Commit only a real edit: leaving the field untouched must not rewrite the key, or
        // opening the page would persist a stale, inherited value.
        bool fromView = false;
        void Commit()
        {
            if (fromView) return;
            string text = box.Text.Trim();
            if (text == initial) return;
            initial = text;
            fromView = true;
            try
            {
                setting.Value = text;
            }
            finally
            {
                fromView = false;
            }
        }
        box.LostFocus += (_, _) => Commit();
        box.KeyDown += (_, args) =>
        {
            if (args.Key != VirtualKey.Enter) return;
            args.Handled = true;
            Commit();
        };
        setting.PropertyChanged += (_, _) =>
        {
            if (fromView) return;
            string current = setting.Value;
            if (box.Text == current) return;
            fromView = true;
            try
            {
                box.Text = current;
                initial = current;
            }
            finally
            {
                fromView = false;
            }
        };
        return box;
    }

    /// <summary>
    /// A file path with Browse/Remove, shared by the background image, shader and bell audio
    /// rows. The path is a value preview, so it takes the small token and one width on all
    /// rows; clicking it selects the file in Explorer.
    /// </summary>
    private FrameworkElement SettingsPathChoice(
        Setting<string> path, ICommand browse, Action<string> reveal)
    {
        TextBlock label = StyledLabel(string.Empty, CaptionStyle, TextFaintBrush());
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
            if (path.Value.Length > 0) label.Foreground = body;
        };
        link.PointerExited += (_, _) => label.Foreground = faint;
        link.Click += (_, _) =>
        {
            string current = path.Value;
            if (current.Length > 0) reveal(current);
        };

        Button remove = SettingsTextButton(Strings.SettingsRemove,
            () => path.Value = string.Empty);
        Button browseButton = SettingsTextButton(Strings.SettingsBrowse,
            () => browse.Execute(null));

        var row = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            VerticalAlignment = VerticalAlignment.Center,
        };
        row.Children.Add(link);
        row.Children.Add(browseButton);
        row.Children.Add(remove);

        void UpdatePath()
        {
            string current = path.Value;
            label.Text = current.Length > 0 ? current : "—";
            link.IsEnabled = current.Length > 0;
            if (current.Length == 0) label.Foreground = faint;
            // The path is gone, so this action has nothing left to remove.
            remove.Visibility = current.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
        }
        UpdatePath();
        path.PropertyChanged += (_, _) => UpdatePath();
        return row;
    }

    /// <summary>Shows or collapses an element from a boolean view-model setting.</summary>
    private static void BindVisibility(FrameworkElement element, Setting<bool> visible)
    {
        void Apply() => element.Visibility = visible.Value ? Visibility.Visible : Visibility.Collapsed;
        Apply();
        visible.PropertyChanged += (_, _) => Apply();
    }

    /// <summary>Shows or collapses an element while a path setting is non-empty.</summary>
    private static void BindVisibleWhenPath(FrameworkElement element, Setting<string> path)
    {
        void Apply() => element.Visibility = path.Value.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
        Apply();
        path.PropertyChanged += (_, _) => Apply();
    }

    /// <summary>
    /// A small text button on the card (Browse/Remove style). It is a Button so it can take
    /// focus and run from the keyboard; the Fluent brushes are overridden to the card's own
    /// colours so it keeps the quiet look.
    /// </summary>
    private Button SettingsTextButton(string text, Action clicked)
    {
        var label = new TextBlock
        {
            Text = text,
            Style = TextStyle(BodyStyle),
            TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center,
        };

        Brush fill = ChipHoverBrush();
        Brush clear = ClearBrush();
        Brush stroke = PanelStrokeBrush();
        var button = new Button
        {
            Content = label,
            MinWidth = 0,
            BorderBrush = stroke,
            Background = clear,
            Foreground = TextBodyBrush(),
            HorizontalContentAlignment = HorizontalAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        };

        // The template swaps in its own theme brushes for hover and press; point them at
        // the card's colours instead of a stock grey button.
        foreach (string key in new[]
                 {
                     "ButtonBackground", "ButtonBackgroundDisabled",
                 })
        {
            button.Resources[key] = clear;
        }
        foreach (string key in new[]
                 {
                     "ButtonBackgroundPointerOver", "ButtonBackgroundPressed",
                 })
        {
            button.Resources[key] = fill;
        }
        foreach (string key in new[]
                 {
                     "ButtonBorderBrush", "ButtonBorderBrushPointerOver",
                     "ButtonBorderBrushPressed", "ButtonBorderBrushDisabled",
                 })
        {
            button.Resources[key] = stroke;
        }
        foreach (string key in new[]
                 {
                     "ButtonForeground", "ButtonForegroundDisabled",
                 })
        {
            button.Resources[key] = TextBodyBrush();
        }
        foreach (string key in new[]
                 {
                     "ButtonForegroundPointerOver", "ButtonForegroundPressed",
                 })
        {
            button.Resources[key] = TextStrongBrush();
        }

        button.Click += (_, _) => clicked();
        AutomationProperties.SetName(button, text);
        return button;
    }

    /// <summary>Width shared by every shortcut field, so the column lines up row to row.</summary>
    private const double KeybindCapWidth = 142;

    /// <summary>Width of the add-chord button that follows an action's caps.</summary>
    private const double KeybindAddWidth = 30;

    /// <summary>
    /// One key cap on the card, used whenever a shortcut is not being edited. It is a
    /// Button so it can take focus and be activated from the keyboard; its Fluent brushes
    /// are overridden so the normal state still looks like the original cap.
    /// </summary>
    private Button SettingsKbd(string text) =>
        KbdButton(new TextBlock
        {
            Text = text,
            Style = TextStyle(CaptionStyle),
            Foreground = TextStrongBrush(),
            TextAlignment = TextAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Stretch,
        }, text, KeybindCapWidth);

    /// <summary>A key-cap button whose content is a glyph instead of a chord.</summary>
    private Button SettingsKbdIcon(char glyph, string name, double width)
    {
        FontIcon icon = Glyph(glyph, NoteSize, TextStrongBrush());
        // The chord caps get the caption line box (16 DIP) from their TextBlock; give the
        // glyph the same height so the add cap keeps their 30x26 size.
        icon.Height = 16;
        return KbdButton(icon, name, width);
    }

    private Button KbdButton(UIElement content, string name, double width)
    {
        Brush fill = ChipHoverBrush();
        Brush stroke = PanelStrokeBrush();
        var button = new Button
        {
            Content = content,
            Width = width,
            MinWidth = 0,
            MinHeight = 0,
            Padding = new Thickness(8, 4, 8, 4),
            BorderThickness = new Thickness(1),
            BorderBrush = stroke,
            Background = fill,
            HorizontalContentAlignment = HorizontalAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        };

        // The template swaps in its own theme brushes for hover, press and focus; point
        // them at the cap's colours so it never repaints as a stock grey button.
        foreach (string key in new[]
                 {
                     "ButtonBackground", "ButtonBackgroundPointerOver",
                     "ButtonBackgroundPressed", "ButtonBackgroundDisabled",
                 })
        {
            button.Resources[key] = fill;
        }
        foreach (string key in new[]
                 {
                     "ButtonBorderBrush", "ButtonBorderBrushPointerOver",
                     "ButtonBorderBrushPressed", "ButtonBorderBrushDisabled",
                 })
        {
            button.Resources[key] = stroke;
        }
        foreach (string key in new[]
                 {
                     "ButtonForeground", "ButtonForegroundPointerOver",
                     "ButtonForegroundPressed", "ButtonForegroundDisabled",
                 })
        {
            button.Resources[key] = TextStrongBrush();
        }

        AutomationProperties.SetName(button, name);
        return button;
    }

    /// <summary>The read-only field shown only while a shortcut is being recorded.</summary>
    private TextBox KeybindBox(string text, double width)
    {
        return new TextBox
        {
            Text = text,
            IsReadOnly = true,
            IsTabStop = true,
            Width = width,
            FontSize = NoteSize,
            TextAlignment = TextAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
            BorderThickness = new Thickness(1),
            BorderBrush = PanelStrokeBrush(),
            Background = ClearBrush(),
            IsSpellCheckEnabled = false,
            IsTextPredictionEnabled = false,
            VerticalAlignment = VerticalAlignment.Center,
        };
    }
}
