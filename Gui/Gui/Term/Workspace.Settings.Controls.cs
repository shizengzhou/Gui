using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using Microsoft.UI;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;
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

    private ComboBox SettingsSelect(
        IReadOnlyList<string> items, int selectedIndex, Action<int> changed)
    {
        var box = new ComboBox
        {
            MinWidth = SettingsSelectMinWidth,
            BorderBrush = PanelStrokeBrush(),
            VerticalAlignment = VerticalAlignment.Center,
        };
        foreach (string item in items) box.Items.Add(item);
        if (selectedIndex >= 0 && selectedIndex < items.Count) box.SelectedIndex = selectedIndex;
        box.SelectionChanged += (_, _) =>
        {
            if (box.SelectedIndex >= 0) changed(box.SelectedIndex);
        };
        return box;
    }

    /// <summary>
    /// The font face picker. The items show each family's localized name, the way Windows
    /// Terminal shows its list, while the value written to the config stays the en-us family
    /// name the renderer resolves; a name typed by hand is taken literally.
    /// </summary>
    private ComboBox SettingsFontSelect(
        IReadOnlyList<FontCache.FontFamilyChoice> items, string current, Action<string> changed)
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
        string display = DisplayNameFor(items, current);
        box.Text = display;
        if (items.Any(item => string.Equals(item.DisplayName, display, StringComparison.Ordinal)))
            box.SelectedItem = display;

        void Commit(string text)
        {
            text = text.Trim();
            if (text.Length == 0) return;

            string name = NameFor(items, text);
            if (string.Equals(name, current, StringComparison.Ordinal)) return;
            current = name;
            changed(name);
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

    private FrameworkElement SettingsSwitch(bool value, Action<bool> changed)
    {
        var toggle = new ToggleSwitch
        {
            IsOn = value,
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
        toggle.Toggled += (_, _) => changed(toggle.IsOn);
        return toggle;
    }

    private NumberBox SettingsNumber(double value, double min, double max, Action<double> changed)
    {
        var box = new NumberBox
        {
            Value = value,
            Minimum = min,
            Maximum = max,
            SmallChange = 1,
            LargeChange = 5,
            SpinButtonPlacementMode = NumberBoxSpinButtonPlacementMode.Inline,
            Width = 150,
            BorderBrush = PanelStrokeBrush(),
            VerticalAlignment = VerticalAlignment.Center,
        };
        box.ValueChanged += (_, args) =>
        {
            // A cleared or half-typed field evaluates to NaN; keep the last good size.
            if (double.IsNaN(args.NewValue)) return;
            if (args.NewValue != args.OldValue) changed(args.NewValue);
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
    private FrameworkElement SettingsPercentSlider(double percent, Action<double> changed)
    {
        var value = new NumberBox
        {
            Value = Math.Clamp(Math.Round(percent), 0, 100),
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
            Value = Math.Clamp(percent, 0.0, 100.0),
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

        bool syncing = false;
        slider.ValueChanged += (_, e) =>
        {
            if (syncing) return;
            syncing = true;
            value.Value = Math.Round(e.NewValue);
            syncing = false;
            changed(e.NewValue);
        };
        value.ValueChanged += (_, e) =>
        {
            // A cleared or half-typed field evaluates to NaN; keep the last good value.
            if (syncing || double.IsNaN(e.NewValue)) return;
            double percentValue = Math.Round(e.NewValue);
            if (percentValue == e.OldValue) return;
            syncing = true;
            slider.Value = percentValue;
            syncing = false;
            changed(percentValue);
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

    /// <summary>
    /// Every installed family DirectWrite marks as monospaced, with its localized name, plus
    /// the bundled text face. The enumeration is done once in FontCache and shared with the
    /// renderer, so opening Settings only reads that cached list.
    /// </summary>
    private static IReadOnlyList<FontCache.FontFamilyChoice> MonospaceFontFamilies() =>
        FontCache.MonospaceFamilies(DefaultFontFamily);

    /// <summary>
    /// The value written in the config file for a key, without any resolved default: an unset
    /// key reads as an empty string so the field shows its placeholder.
    /// </summary>
    private static string StoredValue(Config config, string key) =>
        config.Values.TryGetValue(key, out List<string>? values) && values.Count > 0
            ? values[^1]
            : string.Empty;

    private TextBox SettingsText(string value, string placeholder, double width, Action<string> commit)
    {
        var box = new TextBox
        {
            Text = value,
            PlaceholderText = placeholder,
            Width = width,
            BorderBrush = PanelStrokeBrush(),
            Background = ClearBrush(),
            VerticalContentAlignment = VerticalAlignment.Center,
        };

        // Commit only a real edit: leaving the field untouched must not rewrite the key, or
        // opening the page would persist a stale, inherited value.
        string initial = value;
        void Commit()
        {
            string text = box.Text.Trim();
            if (text == initial) return;
            initial = text;
            commit(text);
        }
        box.LostFocus += (_, _) => Commit();
        box.KeyDown += (_, args) =>
        {
            if (args.Key != VirtualKey.Enter) return;
            args.Handled = true;
            Commit();
        };
        return box;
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
