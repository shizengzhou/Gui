using System;
using Microsoft.UI;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Shapes;
using Windows.Foundation;
using Windows.UI;

namespace Gui.Term;

/// <summary>
/// An icon button for the window chrome: a real <see cref="Button"/>, so Tab reaches it, Enter
/// and Space press it, and accessibility tools see a button rather than a painted rectangle.
///
/// Every visual state paints the same brush instance, which the pointer handlers recolour.
/// The face is owned by this class, so a template state the input system strands (a slow
/// pointer exit, or a click whose exit is processed first) can only show the face that was
/// last written: no state carries a colour of its own.
/// </summary>
internal sealed partial class ChromeButton : Button
{
    private readonly SolidColorBrush _fill = new();
    private readonly SolidColorBrush _hoverFill = new();
    private readonly SolidColorBrush _iconBrush = new();
    private readonly SolidColorBrush _hoverIconBrush = new();

    private readonly FontIcon? _glyph;
    private readonly Path? _path;

    private Func<Color> _icon = Theme.ChromeIconFaint;
    private Func<Color>? _hoverIcon;
    private Func<Color>? _fillColor;
    private Func<Color>? _hoverFillColor;
    private bool _hovered;
    private bool _active;

    public ChromeButton(UIElement icon, double width, double height, CornerRadius radius)
    {
        Width = width;
        Height = height;
        // The template's padding and minimums would make a 24px row button taller than the row.
        Padding = new Thickness(0);
        MinWidth = 0;
        MinHeight = 0;
        BorderThickness = new Thickness(0);
        CornerRadius = radius;
        HorizontalContentAlignment = HorizontalAlignment.Center;
        VerticalContentAlignment = VerticalAlignment.Center;
        // A press on the chrome must not move the keyboard out of the terminal; Tab can
        // still reach the button, and Space or Enter then press it.
        AllowFocusOnInteraction = false;
        Content = icon;

        _glyph = icon as FontIcon;
        _path = icon as Path;

        // Every state paints the same brush instance. The pressed colour is the hover colour
        // anyway (no caller asks for a distinct one), so nothing is lost: the handlers below
        // paint the face, and whichever state the template is left in shows it.
        Resources["ButtonBackground"] = _fill;
        Resources["ButtonBackgroundPointerOver"] = _fill;
        Resources["ButtonBackgroundPressed"] = _fill;
        Resources["ButtonBackgroundDisabled"] = _fill;
        Resources["ButtonBorderBrush"] = _fill;
        Resources["ButtonBorderBrushPointerOver"] = _fill;
        Resources["ButtonBorderBrushPressed"] = _fill;
        Resources["ButtonBorderBrushDisabled"] = _fill;
        Resources["ButtonForeground"] = _iconBrush;
        Resources["ButtonForegroundPointerOver"] = _hoverIconBrush;
        Resources["ButtonForegroundPressed"] = _hoverIconBrush;
        Background = _fill;

        PointerEntered += (_, _) =>
        {
            _hovered = true;
            ApplyFill();
            PaintIcon(_hoverIcon is null ? _iconBrush : _hoverIconBrush);
        };
        PointerExited += (_, _) =>
        {
            _hovered = false;
            ApplyFill();
            PaintIcon(_iconBrush);
        };

        ApplyTheme();
    }

    /// <summary>
    /// The colours this button draws its three faces with. <paramref name="hoverIcon"/> null
    /// keeps the icon colour on hover, which is what a rail tool button does; the fills default
    /// to no fill and to the fill for the hover state.
    /// </summary>
    public void SetColors(Func<Color> icon, Func<Color>? hoverIcon = null,
        Func<Color>? fill = null, Func<Color>? hoverFill = null)
    {
        _icon = icon;
        _hoverIcon = hoverIcon;
        _fillColor = fill;
        _hoverFillColor = hoverFill;
        ApplyTheme();
    }

    /// <summary>The name accessibility tools read out; the tooltip shows the same words.</summary>
    public void SetAccessibleName(string name) => AutomationProperties.SetName(this, name);

    /// <summary>
    /// Keeps the button in its hover fill while what it opened (a menu) is still on screen,
    /// the way a pressed caption or menu button stays lit until the flyout closes.
    /// </summary>
    public void SetActive(bool active)
    {
        if (_active == active) return;
        _active = active;
        ApplyTheme();
    }

    /// <summary>
    /// Returns the button to its resting face for a hide, and reports whether it was hovered.
    /// Collapsing an element under the pointer raises no PointerExited, so the hover would
    /// otherwise be the face a hidden host re-presents for the first moments of its next show.
    /// </summary>
    public bool ResetHover()
    {
        bool hovered = _hovered;
        _hovered = false;
        ApplyTheme();
        return hovered;
    }

    /// <summary>
    /// Drops a hover the pointer never left. Deactivating the window raises no PointerExited,
    /// so a chip under the pointer would stay lit until the pointer moves again; only the
    /// pointer state is cleared, and the hover colour is kept for the next hover.
    /// </summary>
    public void ClearHover()
    {
        _hovered = false;
        ApplyFill();
        PaintIcon(_iconBrush);
    }

    /// <summary>
    /// Drops the hover when the pointer is not over the button. A pointer that hops onto a
    /// native child window (a caption drag bar) can leave without a PointerExited, so the
    /// chrome sweeps its hovered buttons against the real cursor as a backstop.
    /// </summary>
    public void ClearHoverOutside(Point pointInRoot, UIElement root)
    {
        if (!_hovered) return;
        if (XamlRoot is null || !ReferenceEquals(XamlRoot, root.XamlRoot))
        {
            ClearHover();
            return;
        }
        Rect bounds = TransformToVisual(root)
            .TransformBounds(new Rect(0, 0, ActualWidth, ActualHeight));
        if (!bounds.Contains(pointInRoot)) ClearHover();
    }

    /// <summary>Re-reads every colour. Called from the chrome's theme pass.</summary>
    public void ApplyTheme()
    {
        _fill.Color = _fillColor?.Invoke() ?? Colors.Transparent;
        _hoverFill.Color = _hoverFillColor?.Invoke() ?? _fill.Color;
        // An active button owns the open menu: its resting state is the hover state.
        if (_active) _fill.Color = _hoverFill.Color;
        _iconBrush.Color = _icon();
        _hoverIconBrush.Color = _hoverIcon?.Invoke() ?? _iconBrush.Color;
        // A button whose hover is driven from outside keeps the fill it was showing.
        ApplyFill();
        PaintIcon((_active || _hovered) && _hoverIcon is not null ? _hoverIconBrush : _iconBrush);
    }

    /// <summary>
    /// Writes the face every template state paints. Its Color - not the Button's Background
    /// property - is what the states read, because resources hand them this brush instance.
    /// </summary>
    private void ApplyFill() =>
        _fill.Color = _hovered || _active ? _hoverFill.Color : _fillColor?.Invoke() ?? Colors.Transparent;

    private void PaintIcon(Brush brush)
    {
        if (_glyph is not null) _glyph.Foreground = brush;
        else if (_path is not null) _path.Stroke = brush;
    }
}
