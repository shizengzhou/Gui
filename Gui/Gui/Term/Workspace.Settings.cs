using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using Microsoft.UI;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;
using Windows.System;

namespace Gui.Term;

public sealed partial class Workspace
{
    // The page's text roles are the WinUI TextBlock styles; glyphs keep their own sizes.
    private const double BodySize = 14;
    private const double NoteSize = 12;
    private const string TitleStyle = "TitleTextBlockStyle";
    private const string GroupStyle = "BodyStrongTextBlockStyle";
    private const string BodyStyle = "BodyTextBlockStyle";
    private const string CaptionStyle = "CaptionTextBlockStyle";

    private static readonly Dictionary<string, Style> TextStyles = new();

    /// <summary>
    /// A TextBlock style by key, built from the same metrics as the WinUI styles. Looking the
    /// framework style up through Application.Current.Resources returns a DependencyObject
    /// under Native AOT, so casting it to <see cref="Style"/> fails there; the setters below
    /// keep the page's text ramp independent of that projection.
    /// </summary>
    private static Style TextStyle(string key)
    {
        if (TextStyles.TryGetValue(key, out Style? cached)) return cached;

        (double size, Windows.UI.Text.FontWeight weight) = key switch
        {
            TitleStyle => (28, FontWeights.SemiBold),
            GroupStyle => (BodySize, FontWeights.SemiBold),
            CaptionStyle => (NoteSize, FontWeights.Normal),
            _ => (BodySize, FontWeights.Normal),
        };

        var style = new Style(typeof(TextBlock));
        style.Setters.Add(new Setter(TextBlock.FontSizeProperty, size));
        style.Setters.Add(new Setter(TextBlock.FontWeightProperty, weight));
        TextStyles[key] = style;
        return style;
    }

    /// <summary>A settings label set from one of those styles.</summary>
    private static TextBlock StyledLabel(string text, string styleKey, Brush brush) => new()
    {
        Text = text,
        Style = TextStyle(styleKey),
        Foreground = brush,
        TextTrimming = TextTrimming.CharacterEllipsis,
        VerticalAlignment = VerticalAlignment.Center,
    };

    private sealed class SettingsNavEntry
    {
        public string Page = string.Empty;
        public string Label = string.Empty;
        public ChromeButton Button = null!;
        public TextBlock Text = null!;
        public FontIcon Icon = null!;
        public Border Accent = null!;
    }

    /// <summary>The family the renderer falls back to when "font-family" is unset.</summary>
    private const string DefaultFontFamily = FontCache.DefaultFamily;


    private Grid? _settingsLayer;
    private Button? _settingsFocus;
    private Grid? _settingsPages;
    private string _settingsPage = "general";

    /// <summary>
    /// The focused field's underline. It is a gradient of two fixed colours rather than a
    /// shared themed brush, so a theme change has to recolour its stops in place.
    /// </summary>
    private LinearGradientBrush? _fieldFocusRing;

    /// <summary>A profile dialog is already up; WinUI refuses a second ContentDialog.</summary>
    private bool _profileDialogOpen;

    /// <summary>True while the settings page covers the window body.</summary>
    private bool _settingsActive;

    /// <summary>Another window changed the config while something on this page was being edited.</summary>
    private bool _settingsPageStale;

    private readonly List<SettingsNavEntry> _settingsNavEntries = new();
    private readonly List<(string Title, FrameworkElement View)> _settingsPagesList = new();

    /// <summary>
    /// One builder per page. Pages are built the first time they are selected, so opening
    /// Settings only pays for the page on screen; the search reads its own index instead.
    /// </summary>
    private readonly Dictionary<string, Func<FrameworkElement>> _settingsPageBuilders = new(StringComparer.Ordinal);

    /// <summary>
    /// The page's buttons, also present in the window's chrome list; kept here so a rebuild can
    /// take them back out. A leftover button keeps its whole page alive through the parent
    /// chain, and pages are rebuilt on every open.
    /// </summary>
    private readonly List<ChromeButton> _settingsChromeButtons = new();

    // Every page's rows, with the page that owns them, so the search can find and reveal one.
    private readonly List<(string Page, string Title, string? Description, Border Row)> _settingsRows = new();
    // Rows that live inside a shared card (the About page) rest on the card fill, not their own.
    private static readonly object SettingsInnerRowTag = new();
    private string _settingsBuildingPage = string.Empty;

    /// <summary>Config revision the current layer was built from (see Config.Revision).</summary>
    private int _settingsRevision;
    private int _settingsRebuildGeneration;
    private TextBox? _settingsSearchBox;
    private ScrollViewer? _settingsSearchView;
    private StackPanel? _settingsSearchResults;
    /// <summary>The first hit of the current query; Enter in the field opens it.</summary>
    private (string Page, string Title, int Occurrence)? _settingsFirstHit;

    /// <summary>
    /// The settings page from the design: a card over the window body with a category rail
    /// on the left and one scrolling page on the right. It is not a tab; opening it covers
    /// the tab strip and the panes, and Esc or the header's close button returns.
    /// </summary>
    private void BuildSettings()
    {
        // The page is about to be replaced, so a row that is still waiting for a key has
        // nowhere to paint its result.
        CancelKeybindCapture(restore: false);

        Grid? previous = _settingsLayer;
        if (previous is not null)
        {
            // The page's buttons live in the window's chrome list. A layer that is replaced
            // has to take them with it: each button keeps a reference to its page through the
            // parent chain, so a leftover one would keep the whole old page alive for good.
            if (previous.Parent is Panel owner) owner.Children.Remove(previous);
        }
        foreach (ChromeButton button in _settingsChromeButtons) _chromeButtons.Remove(button);
        _settingsChromeButtons.Clear();
        _settingsLayer = null;
        _settingsNavEntries.Clear();
        _settingsPagesList.Clear();
        _settingsPageBuilders.Clear();
        _settingsRows.Clear();
        _settingsSearchBox = null;
        _settingsSearchView = null;
        _settingsSearchResults = null;
        _settingsFirstHit = null;
        _fieldFocusRing = null;

        _settingsLayer = new Grid
        {
            Visibility = Visibility.Collapsed,
            Background = ClearBrush(),
            Padding = CompactDensity ? new Thickness(0) : new Thickness(6),
        };
        // A press on inert chrome (the card, the rail, the header, blank space) has to take
        // focus off the field that had it. Controls that own a press handle it themselves and
        // never bubble here; the presses that do reach this handler are the inert ones.
        _settingsLayer.PointerPressed += (_, args) =>
        {
            // A press outside the waiting row abandons the capture instead of leaving the
            // next keystroke to change a shortcut the user has moved on from. The repaint
            // is deferred because this handler runs inside the press.
            DeferSettingsChange(() => CancelKeybindCapture());
            // Only inert presses are claimed here: marking a control's press handled would
            // swallow the pointer state its own ComboBox/Button needs while the drop-down opens.
            if (!IsInertPress(args.OriginalSource, _settingsLayer)) return;
            args.Handled = true;
            FocusSettingsOwner();
        };

        // Stock inputs (text box, combo box, number box) draw their border from Fluent's fixed
        // greys and take the accent for the focused state; neither follows a Ghostty theme. Point
        // those resources at the page's own stroke and accent so every field on the page matches
        // the cards around it. The page root carries them, so each control inherits the set.
        Brush fieldStroke = PanelStrokeBrush();
        Brush fieldStrokeStrong = StrokeStrongBrush();
        foreach (string key in new[]
                 {
                     "TextControlBorderBrush", "TextControlBorderBrushDisabled",
                     "ComboBoxBorderBrush", "ComboBoxBorderBrushDisabled",
                 })
        {
            _settingsLayer.Resources[key] = fieldStroke;
        }
        foreach (string key in new[]
                 {
                     "TextControlBorderBrushPointerOver", "ComboBoxBorderBrushPointerOver",
                     "ComboBoxBorderBrushPressed",
                 })
        {
            _settingsLayer.Resources[key] = fieldStrokeStrong;
        }

        // Fluent's focused field is a grey outline with a 2 DIP accent line under the text, and
        // it gets there with a gradient that only paints the bottom edge. A solid accent brush
        // lights the whole outline like a ring instead, so keep the stock gradient shape and
        // swap only its two colours for the theme's accent and stroke.
        var focusedRing = new LinearGradientBrush
        {
            MappingMode = BrushMappingMode.Absolute,
            StartPoint = new Point(0, 0),
            EndPoint = new Point(0, 2),
            RelativeTransform = new ScaleTransform { ScaleY = -1, CenterY = 0.5 },
        };
        focusedRing.GradientStops.Add(new GradientStop { Offset = 1.0, Color = Theme.Accent() });
        focusedRing.GradientStops.Add(new GradientStop { Offset = 1.0, Color = Theme.PanelStroke() });
        _settingsLayer.Resources["TextControlBorderBrushFocused"] = focusedRing;
        _fieldFocusRing = focusedRing;

        // The fill behind a field: one ramp step above its card, and one more under the
        // pointer, so a text box or a drop-down is a layer of the card rather than a second
        // surface cut out of it.
        Brush fieldFill = SettingsFieldFillBrush();
        Brush fieldFillHover = SettingsFieldHoverBrush();
        foreach (string key in new[]
                 {
                     "TextControlBackground", "TextControlBackgroundFocused",
                     "TextControlBackgroundDisabled", "ComboBoxBackground",
                     "ComboBoxBackgroundDisabled",
                 })
        {
            _settingsLayer.Resources[key] = fieldFill;
        }
        foreach (string key in new[]
                 {
                     "TextControlBackgroundPointerOver", "ComboBoxBackgroundPointerOver",
                     "ComboBoxBackgroundPressed",
                 })
        {
            _settingsLayer.Resources[key] = fieldFillHover;
        }

        // Fluent's own text and surface brushes, for the controls the page still borrows from it
        // (the hyperlink, the field popups): take the theme's values so nothing stays neutral
        // black or white next to our tokens. A popup is a card over the terminal content column,
        // so it takes the card step instead of the column's own surface.
        _settingsLayer.Resources["TextFillColorPrimaryBrush"] = TextStrongBrush();
        _settingsLayer.Resources["TextFillColorSecondaryBrush"] = TextBodyBrush();
        _settingsLayer.Resources["TextFillColorTertiaryBrush"] = TextFaintBrush();
        _settingsLayer.Resources["CardBackgroundFillColorDefaultBrush"] = SettingsCardFillBrush();
        _settingsLayer.Resources["CardBackgroundFillColorSecondaryBrush"] = SettingsCardFillBrush();
        _settingsLayer.Resources["CardStrokeColorDefaultBrush"] = PanelStrokeBrush();
        _settingsLayer.Resources["LayerFillColorDefaultBrush"] = SettingsCardFillBrush();

        // The About card's repository link is a HyperlinkButton, which takes the system accent.
        Brush linkAccent = AccentBrush();
        _settingsLayer.Resources["HyperlinkButtonForeground"] = linkAccent;
        _settingsLayer.Resources["HyperlinkButtonForegroundPointerOver"] = linkAccent;
        _settingsLayer.Resources["HyperlinkButtonForegroundPressed"] = linkAccent;

        // The card carries the window surface, which is what the rail shows through: the rail
        // stays transparent and the content column paints the terminal surface on top of it.
        var card = new Border
        {
            CornerRadius = new CornerRadius(CompactDensity ? 0 : Theme.RadiusSurface),
            Background = CardFillBrush(),
            BorderBrush = PanelStrokeBrush(),
            BorderThickness = new Thickness(CompactDensity ? 0 : 1),
            HorizontalAlignment = HorizontalAlignment.Stretch,
            VerticalAlignment = VerticalAlignment.Stretch,
        };

        var columns = new Grid();
        columns.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(220) });
        columns.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        card.Child = columns;

        Border nav = BuildSettingsNav();
        Grid.SetColumn(nav, 0);
        columns.Children.Add(nav);

        Grid main = BuildSettingsMain();
        Grid.SetColumn(main, 1);
        columns.Children.Add(main);

        _settingsLayer.Children.Add(card);

        // Every focus move off a field has to land on something that can hold focus. A
        // ContentControl cannot: Focus() on it engages the first focusable control inside
        // it, which is how the command field picked up the focus when a click or a page
        // switch asked for the page owner. A zero-size, hit-test-transparent button is a
        // real focus owner without being a control anyone can click or see.
        _settingsFocus = new Button
        {
            Width = 1,
            Height = 1,
            Padding = new Thickness(0),
            BorderThickness = new Thickness(0),
            Background = ClearBrush(),
            Opacity = 0,
            IsTabStop = true,
            IsHitTestVisible = false,
            UseSystemFocusVisuals = false,
            HorizontalAlignment = HorizontalAlignment.Left,
            VerticalAlignment = VerticalAlignment.Top,
        };
        _settingsLayer.Children.Add(_settingsFocus);

        // Cover the whole window, header included: the page replaces the tab strip and the
        // panes instead of becoming a tab of its own. The header paints with z-index 1, so
        // the page has to sit above it.
        Canvas.SetZIndex(_settingsLayer, 2);
        Grid.SetRow(_settingsLayer, 0);
        Grid.SetRowSpan(_settingsLayer, Math.Max(1, _shell.RowDefinitions.Count));
        _shell.Children.Add(_settingsLayer);

        SelectSettingsPage(_settingsPage);
        if (_settingsActive)
        {
            _settingsLayer.Visibility = Visibility.Visible;
            // A chrome rebuild activates the pane afterwards; take the focus back once that
            // pass has run so typing stays on the settings page.
            FocusSettingsOwner();
        }

        // What this layer was built from: a later open compares it with Config.Revision and
        // reuses the live controls when nothing changed.
        _settingsRevision = Config.Revision;
    }

    /// <summary>
    /// Hands keyboard focus to the page's own owner instead of the first field inside it. A
    /// page built this turn has no template yet and refuses focus, so the move is repeated
    /// once the dispatcher has run layout. A rebuild driven by another window's change must
    /// not raise this one: focusing a control in a background window activates it, which is
    /// how the settings window used to come to the front while the user kept working in a
    /// terminal window.
    /// </summary>
    private void FocusSettingsOwner()
    {
        if (!_windowActive) return;
        _settingsFocus?.Focus(FocusState.Programmatic);
        _dispatcher?.TryEnqueue(() =>
        {
            if (_windowActive) _settingsFocus?.Focus(FocusState.Programmatic);
        });
    }

    private Border BuildSettingsNav()
    {
        var nav = new Border
        {
            BorderThickness = new Thickness(0, 0, 1, 0),
            BorderBrush = PanelStrokeBrush(),
            Padding = new Thickness(6, 8, 6, 8),
        };

        var panel = new StackPanel { Spacing = 2 };

        panel.Children.Add(new TextBlock
        {
            Text = Strings.SettingsTitle,
            Style = TextStyle(GroupStyle),
            Foreground = TextStrongBrush(),
            Margin = new Thickness(10, 4, 0, 10),
        });

        // Search across every page's rows. The matches replace the page until the field is
        // cleared, and picking one opens its page at that row.
        _settingsSearchBox = new TextBox
        {
            PlaceholderText = Strings.SettingsSearch,
            Height = 32,
            // Leave room for the search glyph inside the field.
            Padding = new Thickness(32, 5, 6, 6),
        };
        AutomationProperties.SetName(_settingsSearchBox, Strings.SettingsSearch);

        // The search field sits on the rail rather than on a card, so it takes the rail's own
        // ramp step. The page-wide field fill is derived from the terminal content column,
        // which would sink the field below the window surface the rail rests on.
        foreach (string key in new[]
                 {
                     "TextControlBackground", "TextControlBackgroundFocused",
                     "TextControlBackgroundDisabled",
                 })
        {
            _settingsSearchBox.Resources[key] = SettingsRailFieldFillBrush();
        }
        _settingsSearchBox.Resources["TextControlBackgroundPointerOver"] = SettingsRailFieldHoverBrush();

        _settingsSearchBox.TextChanged += (_, _) => UpdateSettingsSearch(_settingsSearchBox.Text);
        _settingsSearchBox.KeyDown += (_, args) =>
        {
            // Enter opens the first hit, so the field works without reaching for the pointer.
            if (args.Key != VirtualKey.Enter || _settingsFirstHit is not { } hit) return;
            args.Handled = true;
            RevealSettingsRow(hit.Page, hit.Title, hit.Occurrence);
        };

        FontIcon searchIcon = Glyph('\uE721', 16, SurfaceIconFaintBrush());
        searchIcon.HorizontalAlignment = HorizontalAlignment.Left;
        searchIcon.Margin = new Thickness(10, 0, 0, 0);
        searchIcon.IsHitTestVisible = false;
        var searchHost = new Grid { Margin = new Thickness(4, 0, 4, 8) };
        searchHost.Children.Add(_settingsSearchBox);
        searchHost.Children.Add(searchIcon);
        panel.Children.Add(searchHost);

        panel.Children.Add(SettingsNavItem("general", '\uE713', Strings.SettingsNavGeneral));
        panel.Children.Add(SettingsNavItem("appearance", '\uE790', Strings.SettingsNavAppearance));
        panel.Children.Add(SettingsNavItem("terminal", '\uE756', Strings.SettingsNavTerminal));
        panel.Children.Add(SettingsNavItem("profiles", '\uEF58', Strings.SettingsNavProfiles));
        panel.Children.Add(SettingsNavItem("notifications", '\uE7ED', Strings.SettingsNavNotifications));
        panel.Children.Add(SettingsNavItem("keys", '\uE765', Strings.SettingsNavKeys));
        panel.Children.Add(SettingsNavItem("about", '\uE946', Strings.SettingsNavAbout));

        var footRow = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 9,
            VerticalAlignment = VerticalAlignment.Center,
        };
        footRow.Children.Add(Glyph('\uE8E5', 16, SurfaceIconFaintBrush()));
        footRow.Children.Add(StyledLabel(Strings.SettingsOpenConfig, BodyStyle, TextBodyBrush()));

        var foot = new ChromeButton(footRow, double.NaN, 32, new CornerRadius(Theme.RadiusControl))
        {
            Padding = new Thickness(10, 0, 10, 0),
            Margin = new Thickness(0, 0, 0, 2),
            HorizontalAlignment = HorizontalAlignment.Stretch,
            HorizontalContentAlignment = HorizontalAlignment.Left,
        };
        foot.SetColors(Theme.PaneIconFaint, hoverFill: Theme.ChipHover);
        foot.SetAccessibleName(Strings.SettingsOpenConfig);
        foot.Click += (_, _) => OpenConfig();
        AddSettingsChromeButton(foot);

        // The foot sits at the bottom of the rail regardless of how many categories exist.
        var layout = new Grid();
        layout.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        layout.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        Grid.SetRow(panel, 0);
        layout.Children.Add(panel);
        Grid.SetRow(foot, 1);
        layout.Children.Add(foot);
        nav.Child = layout;
        _settingsNav = nav;

        return nav;
    }

    /// <summary>
    /// Recolours the page resources that were built from theme colours instead of a shared
    /// themed brush, so an open settings page follows a theme change like the rest of the
    /// window (the shared brushes are refreshed by the caller).
    /// </summary>
    private void RefreshSettingsBrushes()
    {
        if (_fieldFocusRing is not { GradientStops.Count: 2 } ring) return;
        ring.GradientStops[0].Color = Theme.Accent();
        ring.GradientStops[1].Color = Theme.PanelStroke();
    }

    private ChromeButton SettingsNavItem(string page, char glyph, string label)
    {
        // The bar keeps its slot whether or not this row is the active one: collapsing it
        // would pull the icon and label 12 DIP to the left and make every row jump sideways
        // as the selection moves.
        var accent = new Border
        {
            Width = 3,
            Height = 16,
            CornerRadius = new CornerRadius(Theme.RadiusPill),
            Background = ClearBrush(),
            VerticalAlignment = VerticalAlignment.Center,
        };
        FontIcon icon = Glyph(glyph, 16, SurfaceIconFaintBrush());
        TextBlock text = StyledLabel(label, BodyStyle, TextBodyBrush());
        text.VerticalAlignment = VerticalAlignment.Center;

        var row = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 9,
            VerticalAlignment = VerticalAlignment.Center,
        };
        row.Children.Add(accent);
        row.Children.Add(icon);
        row.Children.Add(text);

        var button = new ChromeButton(row, double.NaN, 32, new CornerRadius(Theme.RadiusControl))
        {
            Padding = new Thickness(7, 0, 10, 0),
            HorizontalAlignment = HorizontalAlignment.Stretch,
            HorizontalContentAlignment = HorizontalAlignment.Left,
        };
        button.SetColors(Theme.PaneIconFaint, hoverFill: Theme.ChipHover);
        button.SetAccessibleName(label);
        button.Click += (_, _) =>
        {
            // A mouse press does not move focus on a chrome button, so hand it to the page
            // owner before the page being left collapses under the field that had it.
            _settingsFocus?.Focus(FocusState.Programmatic);
            // A category always means "show that page", even while a search is up.
            ClearSettingsSearch();
            SelectSettingsPage(page);
        };
        AddSettingsChromeButton(button);

        _settingsNavEntries.Add(new SettingsNavEntry
        {
            Page = page,
            Label = label,
            Button = button,
            Text = text,
            Icon = icon,
            Accent = accent,
        });
        return button;
    }

    private Grid BuildSettingsMain()
    {
        // The content column carries the terminal surface, so it reads as the terminal content
        // of the page while the rail around it keeps the window surface. Its right corners
        // follow the card's rounding.
        var main = new Grid
        {
            Background = TermBgBrush(),
            CornerRadius = CompactDensity
                ? new CornerRadius(0)
                : new CornerRadius(0, Theme.RadiusSurface, Theme.RadiusSurface, 0),
        };
        AddAutoRow(main);
        AddStarRow(main);

        var head = new Border
        {
            // Exactly the caption buttons' height: the band is only their title bar now, and
            // the page's title lives in the scrolling content below.
            Height = CaptionButtonHeight,
        };

        // The page covers the window header, so it has to carry the three window buttons
        // itself or a settings-only window could not be minimized, maximized or closed.
        var headGrid = new Grid();
        AddStarColumn(headGrid);
        AddAutoColumn(headGrid);

        // Same width and height as the caption buttons in the window header, and flush with
        // the card's top edge like them.
        double captionHeight = CaptionButtonHeight;
        var captions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            VerticalAlignment = VerticalAlignment.Top,
        };

        ChromeButton minimize = CaptionButton('\uE921', CaptionButtonWidth, captionHeight, Theme.ChromeIconBody);
        ChromeButton maximize = CaptionButton('\uE922', CaptionButtonWidth, captionHeight, Theme.ChromeIconBody);
        ChromeButton close = CaptionButton('\uE8BB', CaptionButtonWidth, captionHeight, Theme.ChromeIconBody);
        close.SetColors(Theme.ChromeIconBody, () => Colors.White, hoverFill: Theme.CloseHover);
        // Follow the card's rounded top-right corner, like the header's close button does.
        close.CornerRadius = new CornerRadius(0, CompactDensity ? 0 : Theme.RadiusSurface, 0, 0);

        _settingsCaptionButtons = new[] { minimize, maximize, close };
        foreach (ChromeButton caption in _settingsCaptionButtons) _settingsChromeButtons.Add(caption);
        _settingsMaximizeIcon = maximize.Content as FontIcon;
        UpdateMaximizeIcon();
        UpdateCaptionTips();

        // Win32 owns the pointer for these too (they are the same three non-client regions);
        // the handlers are the keyboard path.
        minimize.Click += (_, _) => MinimizeWindow();
        maximize.Click += (_, _) => ToggleMaximize();
        close.Click += (_, _) =>
        {
            if (_dispatcher is null) RequestClose();
            else _dispatcher.TryEnqueue(RequestClose);
        };

        captions.Children.Add(minimize);
        captions.Children.Add(maximize);
        captions.Children.Add(close);
        Grid.SetColumn(captions, 1);
        headGrid.Children.Add(captions);

        head.Child = headGrid;
        // The page's window-button band and nav column are the caption while it is open.
        _settingsHead = head;
        Grid.SetRow(head, 0);
        main.Children.Add(head);

        _settingsPages = new Grid();
        AddStarRow(_settingsPages);

        AddSettingsPage("general", BuildGeneralSettingsPage);
        AddSettingsPage("profiles", BuildProfilesSettingsPage);
        AddSettingsPage("appearance", BuildAppearanceSettingsPage);
        AddSettingsPage("terminal", BuildTerminalSettingsPage);
        AddSettingsPage("notifications", BuildNotificationsSettingsPage);
        AddSettingsPage("keys", BuildKeysSettingsPage);
        AddSettingsPage("about", BuildAboutSettingsPage);

        // The search results take the grid's only row while the field has text; the pages keep
        // their scrollers so clearing the field puts the current one back without a rebuild.
        _settingsSearchResults = SettingsPageStack();
        _settingsSearchView = new ScrollViewer
        {
            Content = _settingsSearchResults,
            Visibility = Visibility.Collapsed,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            VerticalScrollMode = ScrollMode.Enabled,
            HorizontalScrollMode = ScrollMode.Disabled,
            HorizontalContentAlignment = HorizontalAlignment.Stretch,
        };
        _settingsPages.Children.Add(_settingsSearchView);

        Grid.SetRow(_settingsPages, 1);
        main.Children.Add(_settingsPages);
        return main;
    }

    private void AddSettingsPage(string page, Func<FrameworkElement> build) =>
        _settingsPageBuilders[page] = build;

    /// <summary>
    /// Builds a page the first time it is needed and returns its scroller. The page title goes
    /// at the top of the scrolling content, the way the Windows settings pages carry it: it
    /// scrolls away with the page instead of sitting in the window-button band.
    /// </summary>
    private ScrollViewer? EnsureSettingsPage(string page)
    {
        foreach ((string title, FrameworkElement view) in _settingsPagesList)
        {
            if (title == page) return view as ScrollViewer;
        }
        if (_settingsPages is null || !_settingsPageBuilders.TryGetValue(page, out var build)) return null;

        // Rows record the page that owns them while it is built, for the settings search.
        _settingsBuildingPage = page;
        FrameworkElement content = build();
        if (content is StackPanel stack)
        {
            string title = _settingsNavEntries.FirstOrDefault(entry => entry.Page == page)?.Label ?? string.Empty;
            if (title.Length > 0)
            {
                stack.Children.Insert(0, new TextBlock
                {
                    Text = title,
                    Style = TextStyle(TitleStyle),
                    Foreground = TextStrongBrush(),
                });
            }
        }

        // A tap on the page's inert chrome makes the scroller hand the keyboard to the first
        // field inside it, which is what dropped focus into the command box. Handle the press
        // here, below the scroller, before that happens. Controls that own the press handle it
        // first and never reach this handler.
        content.PointerPressed += (_, args) =>
        {
            if (!IsInertPress(args.OriginalSource, content)) return;
            FocusSettingsOwner();
            args.Handled = true;
        };

        var scroller = new ScrollViewer
        {
            Content = content,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            VerticalScrollMode = ScrollMode.Enabled,
            HorizontalScrollMode = ScrollMode.Disabled,
            HorizontalContentAlignment = HorizontalAlignment.Stretch,
            Visibility = page == _settingsPage ? Visibility.Visible : Visibility.Collapsed,
        };
        _settingsPages.Children.Add(scroller);
        _settingsPagesList.Add((page, scroller));

        // The page's own surface has to be hit-testable and at least viewport-tall, otherwise
        // a press on empty space falls through to the scroller, whose press handling gives
        // the keyboard to the first field instead of the page owner.
        scroller.SizeChanged += (_, _) => content.MinHeight = Math.Max(0, scroller.ViewportHeight);
        return scroller;
    }

    private void SelectSettingsPage(string page)
    {
        _settingsPage = page;
        EnsureSettingsPage(page);

        foreach (SettingsNavEntry entry in _settingsNavEntries)
        {
            bool active = entry.Page == page;
            entry.Button.SetActive(active);
            entry.Text.Foreground = active ? TextStrongBrush() : TextBodyBrush();
            entry.Text.FontWeight = active ? FontWeights.SemiBold : FontWeights.Normal;
            entry.Icon.Foreground = active ? AccentBrush() : SurfaceIconFaintBrush();
            entry.Accent.Background = active ? AccentBrush() : ClearBrush();
        }

        foreach ((string title, FrameworkElement view) in _settingsPagesList)
            view.Visibility = title == page ? Visibility.Visible : Visibility.Collapsed;
        // Selecting a page means leaving the search view.
        if (_settingsSearchView is not null)
            _settingsSearchView.Visibility = Visibility.Collapsed;
    }

    /// <summary>
    /// Filters the search index by title and description and shows the matches in place of
    /// the current page. An empty field brings the page back. The index is independent of the
    /// page builders, so a query no longer has to build every page to find a row.
    /// </summary>
    private void UpdateSettingsSearch(string? query)
    {
        if (_settingsSearchView is null || _settingsSearchResults is null) return;

        string needle = (query ?? string.Empty).Trim();
        if (needle.Length == 0)
        {
            _settingsFirstHit = null;
            _settingsSearchView.Visibility = Visibility.Collapsed;
            SelectSettingsPage(_settingsPage);
            return;
        }

        foreach ((string _, FrameworkElement view) in _settingsPagesList)
            view.Visibility = Visibility.Collapsed;
        _settingsSearchView.Visibility = Visibility.Visible;

        _settingsSearchResults.Children.Clear();
        _settingsFirstHit = null;
        int hits = 0;
        List<SettingsSearchEntry> index = SettingsSearchIndex();
        foreach (SettingsNavEntry entry in _settingsNavEntries)
        {
            var rows = new List<FrameworkElement>();
            foreach (SettingsSearchEntry candidate in index)
            {
                if (candidate.Page != entry.Page) continue;
                if (!SettingsSearchMatches(candidate, needle)) continue;
                rows.Add(SettingsSearchResultRow(candidate.Title, candidate.Description,
                    candidate.Page, candidate.Occurrence));
                _settingsFirstHit ??= (candidate.Page, candidate.Title, candidate.Occurrence);
            }
            if (rows.Count == 0) continue;
            hits += rows.Count;
            _settingsSearchResults.Children.Add(
                SettingsGroup(entry.Label, SettingsCard(rows.ToArray())));
        }

        if (hits == 0)
        {
            _settingsSearchResults.Children.Add(
                StyledLabel(Strings.SettingsSearchNoMatch, BodyStyle, TextFaintBrush()));
        }
    }

    /// <summary>One hit: the row's own title and description, a click opens it.</summary>
    private FrameworkElement SettingsSearchResultRow(
        string title, string? description, string page, int occurrence)
    {
        Border card = SettingsRowCard(SettingsRowCore(title, description, null));
        card.PointerEntered += (_, _) => card.Background = CardHoverBrush();
        card.PointerExited += (_, _) => card.Background = SettingsCardFillBrush();
        card.Tapped += (_, args) =>
        {
            args.Handled = true;
            RevealSettingsRow(page, title, occurrence);
        };
        AutomationProperties.SetName(card, title);
        return card;
    }

    /// <summary>Leaves the search, opens the row's page and scrolls the row into view.</summary>
    private void RevealSettingsRow(string page, string title, int occurrence)
    {
        ClearSettingsSearch();
        SelectSettingsPage(page);
        _settingsFocus?.Focus(FocusState.Programmatic);
        if (_dispatcher is null) return;
        _dispatcher.TryEnqueue(() => Diag.Guard("ws.settings.reveal", () =>
        {
            if (FindSettingsRow(page, title, occurrence) is not { } row)
            {
                // The row disappeared between the search and the page build (a profile was
                // removed, a shader dropped); the page is still the right destination.
                Diag.Warn("ws.settings.reveal", $"row not found: {page} / {title}");
                return;
            }
            ScrollAndFlashSettingsRow(page, row);
        }));
    }

    private void ScrollAndFlashSettingsRow(string page, Border row)
    {
        foreach ((string title, FrameworkElement view) in _settingsPagesList)
        {
            if (title != page || view is not ScrollViewer scroller) continue;
            if (scroller.Content is UIElement content)
            {
                try
                {
                    // The page may have been built by the click that led here, so its extent is
                    // still unmeasured and ChangeView would be dropped, leaving the page at the
                    // top. Measure it first so the offset below is applied.
                    scroller.UpdateLayout();
                    double y = row.TransformToVisual(content)
                        .TransformPoint(new Windows.Foundation.Point(0, 0)).Y;
                    scroller.ChangeView(null, Math.Max(0, y - 24), null, disableAnimation: true);
                }
                catch (Exception error)
                {
                    // A row whose subtree changed under the search simply stays where it is.
                    Diag.Debug("ws.settings.reveal", error.Message);
                }
            }
            break;
        }

        // Flash the row so the eye lands on it after the jump. A row inside a shared card
        // owns no fill of its own, so it goes back to transparent.
        row.Background = CardHoverBrush();
        Brush resting = ReferenceEquals(row.Tag, SettingsInnerRowTag)
            ? ClearBrush()
            : SettingsCardFillBrush();
        if (_dispatcher is null) return;
        var timer = _dispatcher.CreateTimer();
        timer.Interval = TimeSpan.FromMilliseconds(1400);
        timer.IsRepeating = false;
        timer.Tick += (_, _) =>
        {
            timer.Stop();
            row.Background = resting;
        };
        timer.Start();
    }

    /// <summary>Drops the query, if there is one, which puts the current page back.</summary>
    private void ClearSettingsSearch()
    {
        if (_settingsSearchBox is { Text.Length: > 0 } box) box.Text = string.Empty;
    }

    /// <summary>
    /// Opens the settings window. Inside that window it builds the page instead, which is
    /// the whole window there; a terminal window only ever asks for the window.
    /// </summary>
    private async void ShowSettings()
    {
        if (!_settingsOnly)
        {
            SettingsWindow.Open();
            return;
        }

        if (_body is null) return;
        if (_paletteLayer is not null && _paletteLayer.Visibility == Visibility.Visible)
            HideCommandPalette();

        // The layer survives a close, so reopening it is free until a save or a reload has
        // changed what it was built from. This is Windows Terminal's UpdateSettings model at
        // our page granularity: the UI stays up, and a config revision asks for the refresh.
        if (_settingsLayer is not null &&
            ReferenceEquals(_settingsLayer.Parent, _shell) &&
            _settingsRevision == Config.Revision)
        {
            ActivateSettingsTab();
            return;
        }

        // Font enumeration probes every installed face (~600 ms). BuildSettings reads the
        // list synchronously, so make sure it is ready on a background thread first — a
        // cold/expired cache must never block the UI here. Hot path is await-CompletedTask.
        try
        {
            await FontCache.EnsureMonospaceAsync(DefaultFontFamily);
        }
        catch (Exception error)
        {
            // A failed probe leaves the list empty; Settings still opens with the bundled font.
            Diag.LogException("Workspace.ShowSettings.fonts", error);
        }
        if (_body is null) return;

        // The first open, or a config change since the layer was built: rebuild from the
        // live config. An unchanged reopen returned above and never gets here. Guarded: the
        // page builds after an await, so a failure here would otherwise leave the process
        // with an exception nobody can catch.
        Diag.Guard("ws.settings.build", () =>
        {
            _settingsRebuildGeneration++;
            BuildSettings();
            ActivateSettingsTab();
        });
    }

    /// <summary>
    /// Rebuilds the settings page after the font list has been warmed on a worker thread, so a
    /// language change or peer reload with a cold font cache does not enumerate every installed
    /// face on the UI thread and leave the pointer in a busy state. With a warm cache the await
    /// completes synchronously and the rebuild still happens on the next dispatcher turn.
    /// </summary>
    private async Task RebuildSettingsWhenFontsReadyAsync()
    {
        int generation = ++_settingsRebuildGeneration;
        try
        {
            await FontCache.EnsureMonospaceAsync(DefaultFontFamily);
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.SettingsFonts", error);
        }

        if (_body is null) return;
        if (_dispatcher is null)
        {
            Diag.Guard("ws.settings.build", BuildSettings);
            return;
        }

        // Rebuild at the idle end of the queue so the popup closes and the window paints the
        // new state before the control tree is replaced.
        _dispatcher.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Low, () =>
        {
            if (generation != _settingsRebuildGeneration || _body is null) return;
            Diag.Guard("ws.settings.build", BuildSettings);
        });
    }

    /// <summary>
    /// Registers a settings-page button with the window's chrome list while remembering it, so
    /// a rebuild can take it back. A button left behind keeps its page alive through the
    /// parent chain, and the page's controls are recreated on every open.
    /// </summary>
    private void AddSettingsChromeButton(ChromeButton button)
    {
        _chromeButtons.Add(button);
        _settingsChromeButtons.Add(button);
    }

    /// <summary>
    /// True when a press landed on page chrome rather than on an interactive control: every
    /// element on the route from the hit element up to the boundary is a panel or a border.
    /// A press that a control owns either was marked handled or shows up here as a control.
    /// </summary>
    private static bool IsInertPress(object? source, DependencyObject boundary)
    {
        for (DependencyObject? node = source as DependencyObject; node is not null;
             node = VisualTreeHelper.GetParent(node))
        {
            if (node is Control) return false;
            if (ReferenceEquals(node, boundary)) return true;
        }
        return true;
    }

    private void ActivateSettingsTab()
    {
        if (_settingsLayer is null) return;
        _settingsActive = true;
        _shell.Visibility = Visibility.Visible;
        _settingsLayer.Visibility = Visibility.Visible;
        UpdateHeaders();
        // The page takes over the caption: its nav column and title band drag the window and
        // its controls stay clickable.
        InvalidateNonClientRegions();
        FocusSettingsOwner();
    }

    private void DeactivateSettings()
    {
        _settingsActive = false;
        if (_settingsLayer is not null) _settingsLayer.Visibility = Visibility.Collapsed;
        InvalidateNonClientRegions();
    }

    /// <summary>True while a dialog, a flyout or a shortcut capture owns the page.</summary>
    private bool IsSettingsPageBusy() =>
        _profileDialogOpen || _textPromptOpen || _keybindCaptureAction is not null;

    /// <summary>
    /// Rebuilds a page another window left stale, once nothing on it is being edited. The
    /// settings window asks for this when it is activated again and after a dialog closes.
    /// </summary>
    internal void RefreshSettingsPageIfStale()
    {
        if (!_settingsPageStale || IsSettingsPageBusy()) return;
        _settingsPageStale = false;
        DeferSettingsChange(() => _ = RebuildSettingsWhenFontsReadyAsync());
    }

    /// <summary>
    /// Another window changed something this page displays (a theme, a process-wide
    /// setting). The rebuild waits while a dialog, a flyout or a shortcut capture owns the
    /// page, so an edit in progress is never thrown away.
    /// </summary>
    private void RefreshSettingsPageAfterPeerChange()
    {
        if (!_settingsOnly || !_settingsActive) return;
        if (IsSettingsPageBusy()) _settingsPageStale = true;
        else DeferSettingsChange(() => _ = RebuildSettingsWhenFontsReadyAsync());
    }


    // ---------------- general ----------------

    private FrameworkElement BuildGeneralSettingsPage()
    {
        var page = SettingsPageStack();

        int confirmCloseIndex = _config.ConfirmCloseSurface switch
        {
            "always" => 1,
            "false" => 2,
            _ => 0,
        };
        FrameworkElement confirmClose = SettingsSelect(
            new[]
            {
                Strings.SettingsConfirmCloseRunning, Strings.SettingsConfirmCloseAlways,
                Strings.SettingsConfirmCloseNever,
            },
            confirmCloseIndex, ApplyConfirmCloseSurfaceChoice);

        page.Children.Add(SettingsGroup(Strings.SettingsWindow, SettingsCard(
            SettingsRow(Strings.SettingsWindowSaveState, null,
                SettingsSwitch(_config.WindowSaveState != "never", ApplyWindowSaveStateChoice)),
            SettingsRow(Strings.SettingsConfirmClose, null,
                confirmClose))));

        page.Children.Add(SettingsGroup(Strings.SettingsUpdates, SettingsCard(
            SettingsRow(Strings.SettingsAutoUpdate, null,
                SettingsSwitch(_config.AutoUpdate != "off", ApplyAutoUpdateChoice)))));

        return page;
    }

    // ---------------- terminal ----------------

    private FrameworkElement BuildTerminalSettingsPage()
    {
        var page = SettingsPageStack();

        // Show what the config file holds, not the resolved value: an absent "font-feature"
        // would otherwise be filled with the parsed defaults the user never set.
        Config stored = Config.Load();

        var startupRows = new List<FrameworkElement>(4);
        if (NewTabProfileRow() is { } profileRow) startupRows.Add(profileRow);
        startupRows.Add(SettingsRow(Strings.SettingsNewTabPosition, null,
            SettingsSelect(
                new[] { Strings.SettingsNewTabPositionCurrent, Strings.SettingsNewTabPositionEnd },
                _config.NewTabPosition == "end" ? 1 : 0,
                index => ApplyNewTabPositionChoice(index == 1 ? "end" : "current"))));
        startupRows.Add(SettingsRow(Strings.SettingsTabInheritWorkingDirectory, null,
            SettingsSwitch(_config.TabInheritWorkingDirectory, ApplyTabInheritWorkingDirectoryChoice)));
        startupRows.Add(SettingsRow(Strings.SettingsSplitInheritWorkingDirectory, null,
            SettingsSwitch(_config.SplitInheritWorkingDirectory, ApplySplitInheritWorkingDirectoryChoice)));
        page.Children.Add(SettingsGroup(Strings.SettingsStartup, SettingsCard(startupRows.ToArray())));

        IReadOnlyList<FontCache.FontFamilyChoice> families = MonospaceFontFamilies();
        ComboBox fontFamilies = SettingsFontSelect(
            families,
            _config.FontFamily.Length > 0 ? _config.FontFamily : DefaultFontFamily,
            ApplyFontFamilyChoice);

        page.Children.Add(SettingsGroup(Strings.SettingsFont, SettingsCard(
            SettingsRow(Strings.SettingsFontFamily, null, fontFamilies),
            SettingsRow(Strings.SettingsFontSize, null,
                SettingsNumber(_config.FontSize, Config.MinFontSizePoints, Config.MaxFontSizePoints,
                    ApplyFontSizeChoice)),
            SettingsRow(Strings.SettingsFontFeatures, null,
                SettingsText(StoredValue(stored, "font-feature"), "ss01, -calt", 180,
                    ApplyFontFeatureList)))));

        int cursorIndex = _config.CursorStyle switch
        {
            "block_hollow" => 1,
            "bar" => 2,
            "underline" => 3,
            _ => 0,
        };
        FrameworkElement cursorShape = SettingsSelect(
            new[]
            {
                Strings.SettingsCursorBlock, Strings.SettingsCursorBlockHollow,
                Strings.SettingsCursorBar, Strings.SettingsCursorUnderline,
            },
            cursorIndex, index => ApplyCursorStyle(index switch
            {
                1 => "block_hollow",
                2 => "bar",
                3 => "underline",
                _ => "block",
            }));

        page.Children.Add(SettingsGroup(Strings.SettingsCursor, SettingsCard(
            SettingsRow(Strings.SettingsCursorShape, null, cursorShape),
            SettingsRow(Strings.SettingsCursorBlink, null,
                SettingsSwitch(_config.CursorBlink != false, ApplyCursorBlinkChoice)))));

        string[] rightClickActions =
        {
            Strings.SettingsRightClickContextMenu, Strings.SettingsRightClickPaste,
            Strings.SettingsRightClickCopy, Strings.SettingsRightClickCopyOrPaste,
            Strings.SettingsRightClickIgnore,
        };
        int rightClickIndex = _config.RightClickAction switch
        {
            "paste" => 1,
            "copy" => 2,
            "copy-or-paste" => 3,
            "ignore" => 4,
            _ => 0,
        };

        page.Children.Add(SettingsGroup(Strings.SettingsSelection, SettingsCard(
            SettingsRow(Strings.SettingsCopyOnSelect, null,
                SettingsSwitch(_config.CopyOnSelect, ApplyCopyOnSelectChoice)),
            SettingsRow(Strings.SettingsRightClickAction, null,
                SettingsSelect(rightClickActions, rightClickIndex, ApplyRightClickActionChoice)))));

        page.Children.Add(SettingsGroup(Strings.SettingsScrolling, SettingsCard(
            SettingsRow(Strings.SettingsScrollbar, null,
                SettingsSelect(
                    new[] { Strings.SettingsScrollbarSystem, Strings.SettingsScrollbarNever },
                    _config.Scrollbar == "never" ? 1 : 0,
                    index => ApplyScrollbarChoice(index == 1 ? "never" : "system"))))));

        // "custom-shader" is repeatable, so the chain is one row per shader plus an add row;
        // the animation switch is the same one Ghostty puts beside it.
        var shaderRows = new List<FrameworkElement>();
        IReadOnlyList<string> shaderPaths = _config.CustomShaders;
        for (int i = 0; i < shaderPaths.Count; i++)
        {
            int index = i;
            shaderRows.Add(SettingsRow(Strings.SettingsCustomShader, null,
                SettingsPathChoice(shaderPaths[i], PickShaderAsync,
                    picked => ApplyCustomShader(index, picked))));
        }
        shaderRows.Add(SettingsRow(Strings.SettingsAddShader, null,
            SettingsTextButton(Strings.SettingsBrowse, async () =>
            {
                string? picked = await PickShaderAsync();
                if (!string.IsNullOrEmpty(picked)) ApplyCustomShader(-1, picked!);
            })));
        shaderRows.Add(SettingsRow(Strings.SettingsShaderAnimation, null,
            SettingsSwitch(_config.CustomShaderAnimation != "false", ApplyShaderAnimationChoice)));

        page.Children.Add(SettingsGroup(Strings.SettingsShaders, SettingsCard(shaderRows.ToArray())));

        return page;
    }

    // ---------------- about ----------------

    /// <summary>The public repository, shown (and copyable) in the About card.</summary>
    private const string RepositoryUrl = "https://github.com/shizengzhou/Gui";

    private FrameworkElement BuildAboutSettingsPage()
    {
        var page = SettingsPageStack();

        // The About card is one surface: the identity header sits above the repository and
        // license rows, which are separated by hairlines instead of becoming cards of their own.
        var body = new StackPanel { Visibility = Visibility.Collapsed };

        var icon = new Image
        {
            Width = 20,
            Height = 20,
            Source = new Microsoft.UI.Xaml.Media.Imaging.BitmapImage(
                new Uri(Path.Combine(AppContext.BaseDirectory, "Assets", "Square44x44Logo.scale-200.png"))),
        };

        var titles = new StackPanel { Spacing = 1, VerticalAlignment = VerticalAlignment.Center };
        titles.Children.Add(StyledLabel("Gui", GroupStyle, TextStrongBrush()));
        titles.Children.Add(StyledLabel(Strings.AboutCopyright(DateTime.Now.Year), CaptionStyle, TextFaintBrush()));

        // The version sits at the end of the header row, where the toolkit expander put its
        // content, rather than inside the part that opens.
        TextBlock version = StyledLabel(AppVersion(), CaptionStyle, TextFaintBrush());

        FontIcon chevron = Glyph('\uE76C', NoteSize, TextFaintBrush());
        chevron.VerticalAlignment = VerticalAlignment.Center;

        var headerGrid = new Grid
        {
            Padding = new Thickness(16, 0, 16, 0),
            MinHeight = SettingsCardHeight,
            ColumnSpacing = 10,
        };
        AddAutoColumn(headerGrid);
        AddStarColumn(headerGrid);
        AddAutoColumn(headerGrid);
        AddAutoColumn(headerGrid);
        headerGrid.Children.Add(icon);
        Grid.SetColumn(titles, 1);
        headerGrid.Children.Add(titles);
        Grid.SetColumn(version, 2);
        headerGrid.Children.Add(version);
        Grid.SetColumn(chevron, 3);
        headerGrid.Children.Add(chevron);

        var header = new Border
        {
            Background = ClearBrush(),
            CornerRadius = new CornerRadius(Theme.RadiusCard),
            Child = headerGrid,
        };
        header.PointerEntered += (_, _) => header.Background = CardHoverBrush();
        header.PointerExited += (_, _) => header.Background = ClearBrush();
        header.PointerReleased += (_, args) =>
        {
            if (!IsPrimaryRelease(args, header)) return;
            bool open = body.Visibility != Visibility.Visible;
            body.Visibility = open ? Visibility.Visible : Visibility.Collapsed;
            // The header is the whole card while closed; with the body open it is only the
            // top edge, so its hover fill must be square where the separator follows.
            header.CornerRadius = open
                ? new CornerRadius(Theme.RadiusCard, Theme.RadiusCard, 0, 0)
                : new CornerRadius(Theme.RadiusCard);
            chevron.Glyph = open ? "\uE70D" : "\uE76C";
        };

        body.Children.Add(AboutRow(Strings.AboutRepository, RepositoryControl(), last: false));
        body.Children.Add(AboutRow(Strings.AboutLicense,
            StyledLabel("MIT License", BodyStyle, TextFaintBrush()), last: true));

        var stack = new StackPanel();
        stack.Children.Add(header);
        stack.Children.Add(body);

        page.Children.Add(new Border
        {
            CornerRadius = new CornerRadius(Theme.RadiusCard),
            BorderThickness = new Thickness(1),
            BorderBrush = PanelStrokeBrush(),
            Background = SettingsCardFillBrush(),
            Child = stack,
        });
        return page;
    }

    /// <summary>One row inside the About card, separated from the row above by a hairline.</summary>
    private FrameworkElement AboutRow(string title, FrameworkElement control, bool last)
    {
        Grid grid = SettingsRowCore(title, null, control);
        grid.Padding = new Thickness(16, 0, 16, 0);
        grid.MinHeight = SettingsCardHeight;
        var host = new Border
        {
            Child = grid,
            Tag = SettingsInnerRowTag,
            CornerRadius = last
                ? new CornerRadius(0, 0, Theme.RadiusCard, Theme.RadiusCard)
                : new CornerRadius(0),
        };
        _settingsRows.Add((_settingsBuildingPage, title, null, host));
        return new Border
        {
            BorderThickness = new Thickness(0, 1, 0, 0),
            BorderBrush = PanelStrokeBrush(),
            Child = host,
        };
    }

    /// <summary>The repository link and the copy button the toolkit card used to provide.</summary>
    private FrameworkElement RepositoryControl()
    {
        var link = new HyperlinkButton
        {
            Content = RepositoryUrl,
            NavigateUri = new Uri(RepositoryUrl),
            FontFamily = new FontFamily("Cascadia Mono"),
            Foreground = AccentBrush(),
            Padding = new Thickness(0),
            MinWidth = 0,
            VerticalAlignment = VerticalAlignment.Center,
        };

        FontIcon copyIcon = Glyph('\uE8C8', BodySize, TextFaintBrush());
        var copy = new ChromeButton(copyIcon, 26, 26, new CornerRadius(Theme.RadiusControl))
        {
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(8, 0, 0, 0),
        };
        copy.SetColors(Theme.TextFaint, hoverFill: Theme.ChipHover);
        copy.SetAccessibleName(Strings.AboutCopyRepository);
        Tips.Set(copy, Strings.AboutCopyRepository);
        copy.Click += (_, _) => ClipboardAccess.TryWriteText(RepositoryUrl);
        AddSettingsChromeButton(copy);

        var row = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            VerticalAlignment = VerticalAlignment.Center,
        };
        row.Children.Add(link);
        row.Children.Add(copy);
        return row;
    }

    /// <summary>The version stamped into the build, pre-release suffix included.</summary>
    private static string AppVersion()
    {
        string? version = typeof(Workspace).Assembly
            .GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion;
        if (string.IsNullOrEmpty(version))
            return typeof(Workspace).Assembly.GetName().Version?.ToString(3) ?? "dev";
        int plus = version.IndexOf('+');
        return plus < 0 ? version : version[..plus];
    }
}
