using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace Gui.Term;

public sealed partial class Workspace
{
    /// <summary>
    /// Card metrics: at least 64 DIP tall, 4 DIP apart, 16 DIP side padding and 12 DIP vertical
    /// padding so a description that wraps to two lines grows the card instead of squeezing it.
    /// </summary>
    private const double SettingsCardHeight = 64;
    private const double SettingsCardVerticalPadding = 12;
    private const double SettingsCardGap = 4;

    private FrameworkElement SettingsGroup(string? title, FrameworkElement cards)
    {
        var group = new StackPanel { Spacing = 4 };
        if (!string.IsNullOrEmpty(title))
        {
            group.Children.Add(new TextBlock
            {
                Text = title,
                Style = TextStyle(GroupStyle),
                Foreground = TextStrongBrush(),
            });
        }
        group.Children.Add(cards);
        return group;
    }

    /// <summary>
    /// The rows of one group, each already a card, stacked the way Windows Terminal spaces
    /// its setting containers. A caller may also pass a sub-stack of cards (the background
    /// image options) and it keeps its own gap.
    /// </summary>
    private StackPanel SettingsCard(params FrameworkElement[] rows)
    {
        var stack = new StackPanel { Spacing = SettingsCardGap };
        foreach (FrameworkElement row in rows) stack.Children.Add(row);
        return stack;
    }

    private FrameworkElement SettingsRow(string title, string? description, FrameworkElement? control,
        char? glyph = null, double rightInset = 16)
    {
        Border card = SettingsRowCard(
            SettingsRowCore(title, description, control, glyph), rightInset);
        // Recorded against the page being built, so the search can find and reveal this row.
        _settingsRows.Add((_settingsBuildingPage, title, description, card));
        return card;
    }

    /// <summary>One setting's card: a rounded, filled surface around a single row.</summary>
    private Border SettingsRowCard(FrameworkElement row, double rightInset = 16)
    {
        return new Border
        {
            MinHeight = SettingsCardHeight,
            // The container's own inset: 16 DIP before the header, with a per-page right inset;
            // the vertical padding is the breathing room that lets wrapped descriptions raise
            // the card above its minimum height.
            Padding = new Thickness(16, SettingsCardVerticalPadding, rightInset, SettingsCardVerticalPadding),
            CornerRadius = new CornerRadius(Theme.RadiusCard),
            BorderThickness = new Thickness(1),
            BorderBrush = PanelStrokeBrush(),
            Background = SettingsCardFillBrush(),
            Child = row,
        };
    }

    private Grid SettingsRowCore(string title, string? description, FrameworkElement? control,
        char? glyph = null)
    {
        var grid = new Grid
        {
            // The card supplies the 16 DIP inset; the header keeps Windows Terminal's
            // 24 DIP gap before the control column.
            ColumnSpacing = 24,
        };
        AddStarColumn(grid);
        AddAutoColumn(grid);

        var label = new StackPanel { Spacing = 2, VerticalAlignment = VerticalAlignment.Center };
        var titleBlock = new TextBlock
        {
            Text = title,
            Style = TextStyle(BodyStyle),
            Foreground = TextStrongBrush(),
            TextWrapping = TextWrapping.Wrap,
            VerticalAlignment = VerticalAlignment.Center,
        };
        if (glyph is { } badge)
        {
            // A small badge in front of the title, the way Windows Terminal marks an
            // elevated profile instead of writing "administrator" into the row.
            var head = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Spacing = 6,
                VerticalAlignment = VerticalAlignment.Center,
            };
            FontIcon icon = Glyph(badge, NoteSize, TextBodyBrush());
            icon.VerticalAlignment = VerticalAlignment.Center;
            head.Children.Add(icon);
            head.Children.Add(titleBlock);
            label.Children.Add(head);
        }
        else
        {
            label.Children.Add(titleBlock);
        }
        if (!string.IsNullOrEmpty(description))
        {
            label.Children.Add(new TextBlock
            {
                Text = description,
                Style = TextStyle(CaptionStyle),
                Foreground = TextFaintBrush(),
                TextWrapping = TextWrapping.Wrap,
            });
        }
        grid.Children.Add(label);

        if (control is not null)
        {
            control.VerticalAlignment = VerticalAlignment.Center;
            control.HorizontalAlignment = HorizontalAlignment.Right;
            Grid.SetColumn(control, 1);
            grid.Children.Add(control);
        }

        return grid;
    }
}
