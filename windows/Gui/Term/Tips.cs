using System;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Windows.UI.Text;

namespace Gui.Term;

/// <summary>
/// Hover labels for the chrome: one shape everywhere, the action's name over the key chord
/// it is bound to. The blocks come back so a caller can retitle them later (the maximize
/// button, and the pane's copy/paste rows, follow the window and buffer state).
/// </summary>
internal static class Tips
{
    // Shared brushes, recolored when the theme changes: a brush captured per call would keep
    // the old theme's color.
    private static readonly SolidColorBrush TitleBrush = new(Theme.TextStrong());
    private static readonly SolidColorBrush ChordBrush = new(Theme.TextFaint());

    /// <summary>
    /// The chord is read through <paramref name="chord"/> every time the tip opens: editing a
    /// shortcut in Settings repaints no chrome, so a chord captured here would keep showing
    /// the old keys.
    /// </summary>
    public static (TextBlock Title, TextBlock Chord) Set(
        FrameworkElement target, string title, Func<string?>? chord = null)
    {
        var titleBlock = new TextBlock
        {
            Text = title,
            FontSize = Theme.FontBody,
            Foreground = TitleBrush,
        };
        var chordBlock = new TextBlock
        {
            FontSize = Theme.FontSmall,
            FontStyle = FontStyle.Italic,
            Foreground = ChordBrush,
        };
        SetChord(chordBlock, chord?.Invoke());

        var body = new StackPanel { Spacing = 2 };
        body.Children.Add(titleBlock);
        body.Children.Add(chordBlock);

        var tip = new ToolTip { Content = body };
        if (chord is not null)
        {
            void Refresh() => SetChord(chordBlock, chord());
            // Refreshing on the pointer entering also beats the tooltip's own delay, so the
            // first frame it shows already carries the current chord.
            tip.Opened += (_, _) => Refresh();
            target.PointerEntered += (_, _) => Refresh();
        }
        ToolTipService.SetToolTip(target, tip);
        return (titleBlock, chordBlock);
    }

    /// <summary>
    /// A tip whose title is read through <paramref name="title"/> every time it opens, so a
    /// runtime language change reaches the label without rebuilding the owning control.
    /// </summary>
    public static (TextBlock Title, TextBlock Chord) Set(
        FrameworkElement target, Func<string> title, Func<string?>? chord = null)
    {
        var titleBlock = new TextBlock
        {
            Text = title(),
            FontSize = Theme.FontBody,
            Foreground = TitleBrush,
        };
        var chordBlock = new TextBlock
        {
            FontSize = Theme.FontSmall,
            FontStyle = FontStyle.Italic,
            Foreground = ChordBrush,
        };
        void Refresh()
        {
            titleBlock.Text = title();
            SetChord(chordBlock, chord?.Invoke());
        }
        Refresh();

        var body = new StackPanel { Spacing = 2 };
        body.Children.Add(titleBlock);
        body.Children.Add(chordBlock);

        var tip = new ToolTip { Content = body };
        // Refreshing on the pointer entering also beats the tooltip's own delay, so the
        // first frame it shows already carries the current language and chord.
        tip.Opened += (_, _) => Refresh();
        target.PointerEntered += (_, _) => Refresh();
        ToolTipService.SetToolTip(target, tip);
        return (titleBlock, chordBlock);
    }

    private static void SetChord(TextBlock block, string? chord)
    {
        block.Text = chord ?? string.Empty;
        block.Visibility = string.IsNullOrEmpty(chord) ? Visibility.Collapsed : Visibility.Visible;
    }

    public static void RefreshBrushes()
    {
        TitleBrush.Color = Theme.TextStrong();
        ChordBrush.Color = Theme.TextFaint();
    }
}
