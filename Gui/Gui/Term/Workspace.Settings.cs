﻿using System;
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

    /// <summary>The OSC 7577 command whitelist editor is open.</summary>
    private bool _resumeWhitelistDialogOpen;

    /// <summary>True while the settings page covers the window body.</summary>
    private bool _settingsActive;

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
            args.Handled = true;
            // A press outside the waiting row abandons the capture instead of leaving the
            // next keystroke to change a shortcut the user has moved on from. The repaint
            // is deferred because this handler runs inside the press.
            DeferSettingsChange(() => CancelKeybindCapture());
            if (IsInertPress(args.OriginalSource, _settingsLayer)) FocusSettingsOwner();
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
        // black or white next to our tokens.
        _settingsLayer.Resources["TextFillColorPrimaryBrush"] = TextStrongBrush();
        _settingsLayer.Resources["TextFillColorSecondaryBrush"] = TextBodyBrush();
        _settingsLayer.Resources["TextFillColorTertiaryBrush"] = TextFaintBrush();
        _settingsLayer.Resources["CardBackgroundFillColorDefaultBrush"] = TermBgBrush();
        _settingsLayer.Resources["CardBackgroundFillColorSecondaryBrush"] = TermBgBrush();
        _settingsLayer.Resources["CardStrokeColorDefaultBrush"] = PanelStrokeBrush();
        _settingsLayer.Resources["LayerFillColorDefaultBrush"] = TermBgBrush();

        // The About card's repository link is a HyperlinkButton, which takes the system accent.
        Brush linkAccent = AccentBrush();
        _settingsLayer.Resources["HyperlinkButtonForeground"] = linkAccent;
        _settingsLayer.Resources["HyperlinkButtonForegroundPointerOver"] = linkAccent;
        _settingsLayer.Resources["HyperlinkButtonForegroundPressed"] = linkAccent;

        var card = new Border
        {
            CornerRadius = new CornerRadius(CompactDensity ? 0 : Theme.RadiusSurface),
            Background = TermBgBrush(),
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
    /// once the dispatcher has run layout.
    /// </summary>
    private void FocusSettingsOwner()
    {
        _settingsFocus?.Focus(FocusState.Programmatic);
        _dispatcher?.TryEnqueue(() => _settingsFocus?.Focus(FocusState.Programmatic));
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

        var backRow = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 9,
            VerticalAlignment = VerticalAlignment.Center,
        };
        backRow.Children.Add(Glyph('\uE72B', 16, SurfaceIconFaintBrush()));
        backRow.Children.Add(StyledLabel(Strings.SettingsBack, BodyStyle, TextBodyBrush()));

        // The page closes on release, not on press: collapsing it under the pointer would
        // leave the release to hit-test whatever the page covered. A button already works
        // that way, so Click carries the whole rule.
        var back = new ChromeButton(backRow, double.NaN, 32, new CornerRadius(Theme.RadiusControl))
        {
            Padding = new Thickness(10, 0, 10, 0),
            Margin = new Thickness(0, 0, 0, 6),
            // The row owns the whole column, like every other row in the nav: a button
            // sized to its content would leave the hover fill hugging the label.
            HorizontalAlignment = HorizontalAlignment.Stretch,
            HorizontalContentAlignment = HorizontalAlignment.Left,
        };
        back.SetColors(Theme.PaneIconFaint, hoverFill: Theme.ChipHover);
        back.SetAccessibleName(Strings.SettingsBack);
        back.Click += (_, _) => HideSettings();
        AddSettingsChromeButton(back);
        panel.Children.Add(back);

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
        // ramp step. The page-wide field fill is derived from the content column, which would
        // put a grey slab on the near-black dark rail.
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
        // The content column sits on the window background (the same surface the chrome and
        // the content island use), so it reads as part of the window while the rail and the
        // rows keep the terminal surface. Its right corners follow the card's rounding.
        var main = new Grid
        {
            Background = CardFillBrush(),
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
    /// Opens the settings page over the window body. Esc or the header's close button
    /// returns to the terminal.
    /// </summary>
    private async void ShowSettings()
    {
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
        // live config. An unchanged reopen returned above and never gets here.
        BuildSettings();
        ActivateSettingsTab();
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

    private void HideSettings()
    {
        CancelKeybindCapture(restore: false);
        // A reopened page must not come back on the old query: the layer is now kept, so the
        // search view would otherwise still be the visible one.
        ClearSettingsSearch();
        DeactivateSettings();
        if (_tabs.Count > 0) FocusKeyboardAnchor();
    }

    private void ActivateSettingsTab()
    {
        if (_settingsLayer is null) return;
        _settingsActive = true;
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

    private bool OnSettingsKey(KeyRoutedEventArgs args)
    {
        // Esc stays inside the page: it closes an open drop-down, it never leaves settings.
        // Keys pressed inside a setting belong to that control (text box, combo box, slider);
        // with any other focus the page swallows them so nothing leaks to the shell.
        return !IsSettingsFocused();
    }

    private bool IsSettingsFocused()
    {
        if (_root.XamlRoot is null || _settingsLayer is null) return false;
        object? focused = FocusManager.GetFocusedElement(_root.XamlRoot);
        for (DependencyObject? node = focused as DependencyObject; node is not null;
             node = VisualTreeHelper.GetParent(node))
        {
            if (ReferenceEquals(node, _settingsLayer)) return true;
        }
        return false;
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

        int programResumeIndex = _config.ProgramResume switch
        {
            "auto" => 1,
            "whitelist" => 2,
            "never" => 3,
            _ => 0,
        };
        FrameworkElement programResume = SettingsSelect(
            new[]
            {
                Strings.SettingsProgramResumeAsk, Strings.SettingsProgramResumeAuto,
                Strings.SettingsProgramResumeWhitelist, Strings.SettingsProgramResumeOff,
            },
            programResumeIndex, ApplyProgramResumeChoice);

        page.Children.Add(SettingsGroup(Strings.SettingsWindow, SettingsCard(
            SettingsRow(Strings.SettingsWindowSaveState, null,
                SettingsSwitch(_config.WindowSaveState != "never", ApplyWindowSaveStateChoice)),
            SettingsRow(Strings.SettingsProgramResume, null, programResume),
            SettingsRow(Strings.SettingsProgramResumeCommands, null,
                SettingsTextButton(Strings.SettingsConfigure,
                    () => _ = EditProgramResumeWhitelistAsync())),
            SettingsRow(Strings.SettingsConfirmClose, null,
                confirmClose))));

        page.Children.Add(SettingsGroup(Strings.SettingsUpdates, SettingsCard(
            SettingsRow(Strings.SettingsAutoUpdate, null,
                SettingsSwitch(_config.AutoUpdate != "off", ApplyAutoUpdateChoice)))));

        return page;
    }

    // ---------------- profiles ----------------

    private FrameworkElement BuildProfilesSettingsPage()
    {
        var page = SettingsPageStack();

        page.Children.Add(new TextBlock
        {
            Text = Strings.SettingsProfilesDescription,
            Style = TextStyle(CaptionStyle),
            Foreground = TextFaintBrush(),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(2, 0, 2, 0),
        });

        IReadOnlyList<TerminalProfile> profiles = _config.Profiles;
        var rows = new List<FrameworkElement>(profiles.Count + 1);
        for (int i = 0; i < profiles.Count; i++)
        {
            TerminalProfile profile = profiles[i];
            int index = i;
            var actions = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Spacing = 2,
                VerticalAlignment = VerticalAlignment.Center,
            };
            Button edit = SettingsIconButton('\uE70F', Strings.SettingsProfileEdit);
            edit.Click += (_, _) => _ = EditProfileAsync(index, profile);
            actions.Children.Add(edit);

            Button delete = SettingsIconButton('\uE74D', Strings.SettingsProfileDelete);
            delete.Click += (_, _) => ShowDeleteProfileFlyout(delete, index);
            actions.Children.Add(delete);

            rows.Add(SettingsRow(profile.Name, ProfileSummary(profile), actions,
                profile.Administrator ? '\uE7EF' : null, rightInset: 8));
        }

        // The add action sits under the card as an ordinary button: the rows stay inert and
        // only the button itself is clickable.
        var list = new StackPanel { Spacing = 8 };
        if (rows.Count > 0) list.Children.Add(SettingsCard(rows.ToArray()));

        Button add = SettingsTextButton(Strings.SettingsProfileAdd, () => _ = EditProfileAsync(-1, null));
        add.HorizontalAlignment = HorizontalAlignment.Left;
        add.Margin = new Thickness(2, 0, 0, 0);
        add.Padding = new Thickness(14, 6, 14, 6);
        AutomationProperties.SetName(add, Strings.SettingsProfileAdd);
        list.Children.Add(add);

        page.Children.Add(list);
        return page;
    }

    /// <summary>The line under a profile's name: its command and starting directory.</summary>
    private static string ProfileSummary(TerminalProfile profile)
    {
        string summary = profile.Command;
        if (profile.WorkingDirectory.Length > 0) summary += "  ·  " + profile.WorkingDirectory;
        return summary;
    }

    /// <summary>The add/edit dialog; <paramref name="index"/> of -1 appends a new profile.</summary>
    private async Task EditProfileAsync(int index, TerminalProfile? existing)
    {
        XamlRoot? root = _root.XamlRoot;
        if (root is null || _profileDialogOpen) return;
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
                DefaultButton = ContentDialogButton.Primary,
            };
            void Validate() => dialog.IsPrimaryButtonEnabled =
                name.Text.Trim().Length > 0 && command.Text.Trim().Length > 0;
            name.TextChanged += (_, _) => Validate();
            command.TextChanged += (_, _) => Validate();
            Validate();

            if (await dialog.ShowAsync() != ContentDialogResult.Primary) return;

            var updated = existing is null
                ? new TerminalProfile(name.Text.Trim(), command.Text.Trim(),
                    directory.Text.Trim(), administrator.IsOn)
                : existing with
                {
                    Name = name.Text.Trim(),
                    Command = command.Text.Trim(),
                    WorkingDirectory = directory.Text.Trim(),
                    Administrator = administrator.IsOn,
                };
            var profiles = new List<TerminalProfile>(_config.Profiles);
            if (index >= 0 && index < profiles.Count) profiles[index] = updated;
            else profiles.Add(updated);
            SaveProfiles(profiles);
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.profileEditor", error);
        }
        finally
        {
            _profileDialogOpen = false;
            _textPromptOpen = false;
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

    private void DeleteProfile(int index)
    {
        var profiles = new List<TerminalProfile>(_config.Profiles);
        if (index < 0 || index >= profiles.Count) return;
        profiles.RemoveAt(index);
        SaveProfiles(profiles);
    }

    /// <summary>Asks before removing a profile; a mis-click must not drop a configured shell.</summary>
    private void ShowDeleteProfileFlyout(FrameworkElement anchor, int index)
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
        flyout.Closed += (_, _) => _textPromptOpen = promptWasOpen;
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
            DeleteProfile(index);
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

    /// <summary>Writes the profiles and their ids, then refreshes the page and the peer windows.</summary>
    private void SaveProfiles(List<TerminalProfile> profiles)
    {
        string directory = _config.ProfilesDirectory;
        if (directory.Length == 0) directory = TerminalProfiles.DirectoryFor(Config.ConfigFile());

        List<TerminalProfile> saved = TerminalProfiles.Save(profiles, directory);
        _config.Profiles = saved;
        // One "profile = <id>" line per file; the cleared marker keeps the built-ins from
        // coming back when the list is empty.
        Config.SaveList(TerminalProfiles.Key, TerminalProfiles.Lines(saved));
        DeferSettingsChange(BuildSettings);
        if (!_applyingConfig) App.ReloadOtherWindows(this);
    }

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
            SettingsRow(Strings.SettingsBackgroundOpacity, null, opacityRow),
            SettingsRow(Strings.SettingsBackgroundBlur, null,
                SettingsSwitch(_config.BackgroundBlur, ApplyBackgroundBlurChoice)),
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

    // ---------------- notifications ----------------

    private FrameworkElement BuildNotificationsSettingsPage()
    {
        var page = SettingsPageStack();

        Config stored = Config.Load();

        int mode = _config.NotifyOnCommandFinish switch
        {
            "always" => 2,
            "never" => 0,
            _ => 1,
        };
        FrameworkElement when = SettingsSelect(
            new[] { Strings.SettingsNotifyNever, Strings.SettingsNotifyUnfocused, Strings.SettingsNotifyAlways },
            mode, index => ApplyNotifyMode(index switch
            {
                2 => "always",
                0 => "never",
                _ => "unfocused",
            }));

        TextBox after = SettingsText(
            StoredValue(stored, "notify-on-command-finish-after"), "5s", 100,
            ApplyNotifyAfterChoice);

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyCommand, SettingsCard(
            SettingsRow(Strings.SettingsNotifyOnFinish, Strings.SettingsNotifyOnFinishDescription, when),
            SettingsRow(Strings.SettingsNotifyAfter, null, after))));

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyAction, SettingsCard(
            SettingsRow(Strings.SettingsNotifyBell, null,
                SettingsSwitch(_config.NotifyOnCommandFinishBell, on =>
                {
                    _config.NotifyOnCommandFinishBell = on;
                    SaveNotifyAction();
                })),
            SettingsRow(Strings.SettingsNotifyToast, null,
                SettingsSwitch(_config.NotifyOnCommandFinishToast, on =>
                {
                    _config.NotifyOnCommandFinishToast = on;
                    SaveNotifyAction();
                })))));

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyProgram, SettingsCard(
            SettingsRow(Strings.SettingsNotifyProgramBlock, Strings.SettingsNotifyProgramDescription,
                SettingsSwitch(_config.NotifyOnProgramBlock, on =>
                {
                    _config.NotifyOnProgramBlock = on;
                    SaveProgramStatusNotify();
                })),
            SettingsRow(Strings.SettingsNotifyProgramDone, null,
                SettingsSwitch(_config.NotifyOnProgramDone, on =>
                {
                    _config.NotifyOnProgramDone = on;
                    SaveProgramStatusNotify();
                })),
            SettingsRow(Strings.SettingsNotifyProgramFail, null,
                SettingsSwitch(_config.NotifyOnProgramFail, on =>
                {
                    _config.NotifyOnProgramFail = on;
                    SaveProgramStatusNotify();
                })))));

        page.Children.Add(SettingsGroup(Strings.SettingsDesktopNotifications, SettingsCard(
            SettingsRow(Strings.SettingsDesktopNotificationsAllow,
                Strings.SettingsDesktopNotificationsDescription,
                SettingsSwitch(_config.DesktopNotifications, ApplyDesktopNotificationsChoice)))));

        // The path and volume are only meaningful with "bell-features = audio", so the whole
        // group follows that switch (the switch flips its Visibility below). Declared first so
        // the audio switch's handler can capture it.
        FrameworkElement bellAudioGroup = SettingsGroup(Strings.SettingsBellAudioGroup, SettingsCard(
            SettingsRow(Strings.SettingsBellAudioPath, null,
                SettingsPathChoice(_config.BellAudioPath, PickBellAudioAsync, ApplyBellAudioPathChoice)),
            SettingsRow(Strings.SettingsBellVolume, null,
                SettingsUnit(SettingsNumber(
                    Math.Round(_config.BellAudioVolume * 100), 0, 100, ApplyBellVolumeChoice), "%"))));
        bellAudioGroup.Visibility = _config.BellAudio ? Visibility.Visible : Visibility.Collapsed;

        page.Children.Add(SettingsGroup(Strings.SettingsBell, SettingsCard(
            SettingsRow(Strings.SettingsBellSystem, null,
                BellFeatureSwitch(_config.BellSystem, on => _config.BellSystem = on)),
            SettingsRow(Strings.SettingsBellAudio, null,
                BellFeatureSwitch(_config.BellAudio, on =>
                {
                    _config.BellAudio = on;
                    bellAudioGroup.Visibility = on ? Visibility.Visible : Visibility.Collapsed;
                })),
            SettingsRow(Strings.SettingsBellAttention, null,
                BellFeatureSwitch(_config.BellAttention, on => _config.BellAttention = on)),
            SettingsRow(Strings.SettingsBellTitle, null,
                BellFeatureSwitch(_config.BellTitle, on => _config.BellTitle = on)),
            SettingsRow(Strings.SettingsBellBorder, null,
                BellFeatureSwitch(_config.BellBorder, on => _config.BellBorder = on)))));

        page.Children.Add(bellAudioGroup);

        return page;
    }

    private FrameworkElement BellFeatureSwitch(bool value, Action<bool> set) =>
        SettingsSwitch(value, on =>
        {
            set(on);
            SaveBellFeatures();
        });

    /// <summary>
    /// A file path with Browse/Remove, shared by the background image and bell audio rows.
    /// The path is a value preview, so it takes the small token and one width on both rows;
    /// clicking it selects the file in Explorer.
    /// </summary>
    private FrameworkElement SettingsPathChoice(string path, Func<Task<string?>> pick, Action<string> apply)
    {
        string current = path;
        TextBlock label = StyledLabel(path.Length > 0 ? path : "—", CaptionStyle, TextFaintBrush());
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
            IsEnabled = path.Length > 0,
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
            if (current.Length > 0) label.Foreground = body;
        };
        link.PointerExited += (_, _) => label.Foreground = faint;
        link.Click += (_, _) =>
        {
            if (current.Length > 0) RevealPath(current);
        };

        Button remove = null!;
        remove = SettingsTextButton(Strings.SettingsRemove, () =>
        {
            current = string.Empty;
            label.Text = "—";
            label.Foreground = faint;
            link.IsEnabled = false;
            apply(string.Empty);
            // The path is gone, so this action has nothing left to remove.
            remove.Visibility = Visibility.Collapsed;
        });
        remove.Visibility = path.Length > 0 ? Visibility.Visible : Visibility.Collapsed;

        Button browse = SettingsTextButton(Strings.SettingsBrowse, async () =>
        {
            string? picked = await pick();
            if (picked is null) return;
            current = picked;
            label.Text = picked;
            link.IsEnabled = true;
            remove.Visibility = Visibility.Visible;
            apply(picked);
        });

        var row = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            VerticalAlignment = VerticalAlignment.Center,
        };
        row.Children.Add(link);
        row.Children.Add(browse);
        row.Children.Add(remove);
        return row;
    }

    /// <summary>Selects the file in Explorer, or opens its folder when the file is gone.</summary>
    private static void RevealPath(string path)
    {
        try
        {
            // Explorer only accepts /select when the quote starts after the comma, which is
            // why the command line is spelled out instead of using ArgumentList.
            if (File.Exists(path))
            {
                Process.Start(new ProcessStartInfo("explorer.exe")
                {
                    UseShellExecute = true,
                    Arguments = "/select,\"" + path.Replace("\"", string.Empty) + "\"",
                });
                return;
            }
            string? folder = Path.GetDirectoryName(path);
            if (string.IsNullOrEmpty(folder) || !Directory.Exists(folder)) return;
            Process.Start(new ProcessStartInfo("explorer.exe")
            {
                UseShellExecute = true,
                Arguments = "\"" + folder.Replace("\"", string.Empty) + "\"",
            });
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.RevealPath", error);
        }
    }

    private async System.Threading.Tasks.Task<string?> PickBellAudioAsync()
    {
        try
        {
            var picker = new Windows.Storage.Pickers.FileOpenPicker
            {
                SuggestedStartLocation = Windows.Storage.Pickers.PickerLocationId.MusicLibrary,
            };
            picker.FileTypeFilter.Add(".wav");
            picker.FileTypeFilter.Add(".mp3");
            picker.FileTypeFilter.Add(".m4a");
            picker.FileTypeFilter.Add(".ogg");
            picker.FileTypeFilter.Add(".flac");
            if (_hwnd != IntPtr.Zero) WinRT.Interop.InitializeWithWindow.Initialize(picker, _hwnd);

            Windows.Storage.StorageFile? file = await picker.PickSingleFileAsync();
            return file?.Path;
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.PickBellAudio", error);
            return null;
        }
    }

    private void ApplyBellAudioPathChoice(string path)
    {
        _config.BellAudioPath = path;
        Config.SaveValue("bell-audio-path", path);
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SyncConfig(_config));
    }

    private void ApplyNotifyMode(string mode)
    {
        _config.NotifyOnCommandFinish = mode;
        Config.SaveValue("notify-on-command-finish", mode);
    }

    /// <summary>
    /// "notify-on-command-finish-action" is a list with "no-" negations. Both tokens are
    /// written, otherwise the omitted one keeps its default and a switch would lie.
    /// </summary>
    private void SaveNotifyAction()
    {
        string action = (_config.NotifyOnCommandFinishBell ? "bell" : "no-bell") + "," +
                        (_config.NotifyOnCommandFinishToast ? "notify" : "no-notify");
        Config.SaveValue("notify-on-command-finish-action", action);
    }

    /// <summary>
    /// "notify-on-program-status" is a list with "no-" negations. Every token is written,
    /// otherwise the omitted one keeps its default and a switch would lie.
    /// </summary>
    private void SaveProgramStatusNotify()
    {
        string action = (_config.NotifyOnProgramBlock ? "block" : "no-block") + "," +
                        (_config.NotifyOnProgramDone ? "done" : "no-done") + "," +
                        (_config.NotifyOnProgramFail ? "fail" : "no-fail");
        Config.SaveValue("notify-on-program-status", action);
    }

    private void ApplyNotifyAfterChoice(string value)
    {
        Config.SaveValue("notify-on-command-finish-after", value);
        _config.NotifyOnCommandFinishAfter =
            Config.ParseDuration(value, TimeSpan.FromSeconds(5));
    }

    private void ApplyDesktopNotificationsChoice(bool enabled)
    {
        _config.DesktopNotifications = enabled;
        Config.SaveValue("desktop-notifications", enabled ? "true" : "false");
    }

    /// <summary>
    /// "bell-features" starts from Ghostty's defaults and only names what changes, so every
    /// token is written: the checkboxes then describe the whole state instead of a delta.
    /// </summary>
    private void SaveBellFeatures()
    {
        var parts = new List<string>(5)
        {
            _config.BellSystem ? "system" : "no-system",
            _config.BellAudio ? "audio" : "no-audio",
            _config.BellAttention ? "attention" : "no-attention",
            _config.BellTitle ? "title" : "no-title",
            _config.BellBorder ? "border" : "no-border",
        };
        Config.SaveValue("bell-features", string.Join(",", parts));
    }

    private void ApplyBellVolumeChoice(double percent)
    {
        float volume = Math.Clamp((float)(percent / 100.0), 0f, 1f);
        _config.BellAudioVolume = volume;
        Config.SaveValue("bell-audio-volume",
            volume.ToString("0.##", CultureInfo.InvariantCulture));
    }

    // ---------------- key bindings ----------------

    /// <summary>The action whose shortcut cap is waiting for a key press, if any.</summary>
    private string? _keybindCaptureAction;

    /// <summary>The clicked chord, or null when the press adds one to an empty action.</summary>
    private string? _keybindCaptureChord;

    /// <summary>The row that owns the field being edited, so a cancel can repaint it.</summary>
    private StackPanel? _keybindCaptureKeys;

    /// <summary>The read-only field swapped in for the clicked shortcut while editing.</summary>
    private TextBox? _keybindCaptureBox;

    /// <summary>The "+" cap swapped out of its slot while a chord is being added.</summary>
    private Button? _keybindCaptureAdd;

    /// <summary>The slot that holds the "+" cap and the field replacing it.</summary>
    private Border? _keybindCaptureAddArea;

    /// <summary>
    /// The capture field whose LostFocus the "already in use" dialog caused. While set, that
    /// focus loss must not end the capture: the dialog's answer decides what happens.
    /// </summary>
    private TextBox? _keybindConflictBox;

    /// <summary>The chord column of every action row, so an overwrite can repaint both rows.</summary>
    private readonly Dictionary<string, StackPanel> _keybindRows = new(StringComparer.Ordinal);

    /// <summary>Re-runs the keys page search, because an edit can change which rows match.</summary>
    private Action? _keybindFilter;

    private FrameworkElement BuildKeysSettingsPage()
    {
        var page = SettingsPageStack();
        _keybindRows.Clear();
        page.Children.Add(StyledLabel(Strings.SettingsKeysHint, CaptionStyle, TextFaintBrush()));

        var search = new TextBox
        {
            PlaceholderText = Strings.SettingsKeysSearch,
            Height = 32,
            MinHeight = 32,
            BorderBrush = PanelStrokeBrush(),
            Background = ClearBrush(),
            HorizontalAlignment = HorizontalAlignment.Stretch,
        };
        page.Children.Add(search);

        var list = new StackPanel { Spacing = 16 };
        page.Children.Add(list);

        TextBlock noMatch = StyledLabel(Strings.SettingsKeysNoMatch, BodyStyle, TextFaintBrush());
        noMatch.Visibility = Visibility.Collapsed;
        page.Children.Add(noMatch);

        Dictionary<string, string> labels = KeybindActionLabels();
        var listed = new HashSet<string>(StringComparer.Ordinal);
        var groups = new List<(FrameworkElement View, List<(FrameworkElement Row, Func<string> Text)> Rows)>();

        // Every action this build can run, grouped the way the commands are used. The action
        // ids are the ones a "keybind" line names; the labels and the chords both come from
        // the live configuration, so the page always shows what is actually bound.
        foreach ((string title, string[] actions) in KeybindGroupDefinitions())
        {
            var rows = new List<(FrameworkElement Row, Func<string> Text)>();
            var elements = new List<FrameworkElement>();
            foreach (string action in actions)
            {
                listed.Add(action);
                FrameworkElement row = KeybindRow(KeybindLabel(labels, action), action);
                elements.Add(row);
                // The chords are read when the query runs, so editing a shortcut is matched
                // by its new keys without rebuilding the page.
                rows.Add((row, () => KeybindSearchText(labels, action)));
            }
            FrameworkElement group = SettingsGroup(title, SettingsCard(elements.ToArray()));
            list.Children.Add(group);
            groups.Add((group, rows));
        }

        // Safety net: a bindable action the groups above forgot still shows up instead of
        // disappearing from the page. Only bound ones are added, so the section stays empty
        // in the normal case.
        var extraActions = new List<string>();
        foreach (KeyValuePair<string, string> entry in labels)
        {
            if (listed.Contains(entry.Key) || _keybinds.Chords(entry.Key).Count == 0) continue;
            extraActions.Add(entry.Key);
        }
        if (extraActions.Count > 0)
        {
            var rows = new List<(FrameworkElement Row, Func<string> Text)>();
            var elements = new List<FrameworkElement>();
            foreach (string action in extraActions)
            {
                FrameworkElement row = KeybindRow(KeybindLabel(labels, action), action);
                elements.Add(row);
                rows.Add((row, () => KeybindSearchText(labels, action)));
            }
            FrameworkElement group = SettingsGroup(Strings.SettingsKeysGroupOther,
                SettingsCard(elements.ToArray()));
            list.Children.Add(group);
            groups.Add((group, rows));
        }

        // Filtering hides rows instead of rebuilding them: the caps keep their capture
        // state, and a page with ~100 rows stays cheap on every keystroke.
        Action applyFilter = () =>
        {
            string query = search.Text.Trim();
            int visible = 0;
            foreach ((FrameworkElement view, List<(FrameworkElement Row, Func<string> Text)> rows) in groups)
            {
                // Each row is its own card, so hiding it takes its whole surface with it and
                // the card stack closes the gap.
                int shown = 0;
                foreach ((FrameworkElement row, Func<string> text) in rows)
                {
                    bool match = query.Length == 0 ||
                        text().Contains(query, StringComparison.OrdinalIgnoreCase);
                    row.Visibility = match ? Visibility.Visible : Visibility.Collapsed;
                    if (match) shown++;
                }
                view.Visibility = shown > 0 ? Visibility.Visible : Visibility.Collapsed;
                visible += shown;
            }
            noMatch.Visibility = visible == 0 ? Visibility.Visible : Visibility.Collapsed;
        };

        _keybindFilter = applyFilter;
        search.TextChanged += (_, _) => applyFilter();

        return page;
    }

    /// <summary>
    /// The shortcut page's groups and the actions each one lists. Both the page and the
    /// search index walk this table, so a new action cannot land on one and miss the other.
    /// </summary>
    private static (string Title, string[] Actions)[] KeybindGroupDefinitions() => new[]
    {
        (Strings.SettingsKeysGroupTabs, new[]
        {
            "new_tab", "next_tab", "previous_tab", "last_tab", "move_tab:-1", "move_tab:1",
            "move_tab_to_new_window",
            "goto_tab:1", "goto_tab:2", "goto_tab:3", "goto_tab:4",
            "goto_tab:5", "goto_tab:6", "goto_tab:7", "goto_tab:8",
            "close_tab:this", "close_tab:other", "close_tab:right",
        }),
        (Strings.SettingsKeysGroupPanes, new[]
        {
            "new_split:right", "new_split:down", "new_split:left", "new_split:up",
            "goto_split:previous", "goto_split:next",
            "goto_split:left", "goto_split:right", "goto_split:up", "goto_split:down",
            "resize_split:left", "resize_split:right", "resize_split:up", "resize_split:down",
            "toggle_split_zoom", "toggle_readonly", "equalize_splits", "close_surface",
        }),
        (Strings.SettingsKeysGroupTerminal, new[]
        {
            "increase_font_size:1", "decrease_font_size:1", "reset_font_size",
            "scroll_to_top", "scroll_to_bottom", "scroll_to_selection",
            "scroll_page_up", "scroll_page_down",
            "jump_to_prompt:-1", "jump_to_prompt:1",
            "select_all",
            "adjust_selection:left", "adjust_selection:right",
            "adjust_selection:up", "adjust_selection:down",
            "clear_screen", "reset",
        }),
        (Strings.SettingsKeysGroupClipboard, new[]
        {
            "copy_to_clipboard", "copy_to_clipboard:plain", "copy_to_clipboard:vt",
            "copy_to_clipboard:html", "copy_url_to_clipboard", "copy_title_to_clipboard",
            "paste_from_clipboard", "paste_from_selection",
            "write_screen_file:copy", "write_screen_file:paste", "write_screen_file:open",
        }),
        (Strings.SettingsKeysGroupSearch, new[]
        {
            "start_search", "search_selection", "end_search",
            "navigate_search:next", "navigate_search:previous",
        }),
        (Strings.SettingsKeysGroupWindow, new[]
        {
            "new_window", "toggle_sidebar", "toggle_maximize", "toggle_fullscreen",
            "toggle_window_float_on_top", "reset_window_size", "show_on_screen_keyboard",
            "toggle_mouse_reporting", "toggle_background_opacity",
            "prompt_surface_title", "prompt_tab_title", "prompt_window_title",
            "close_window", "close_all_windows",
        }),
        (Strings.SettingsKeysGroupApp, new[]
        {
            "toggle_command_palette", "open_config", "open_config:new_window",
            "open_config_file", "reload_config", "quit",
        }),
    };

    /// <summary>The text a shortcut row is matched against: label, action id and current chords.</summary>
    private string KeybindSearchText(Dictionary<string, string> labels, string action) =>
        KeybindLabel(labels, action) + " " + action + " " + string.Join(' ', _keybinds.Chords(action));

    /// <summary>
    /// Action id to the label the palette shows for it. The palette rows are the one place
    /// that pairs a localized label with the action a "keybind" line names, so the shortcut
    /// list is built from them instead of a second label table that could drift.
    /// </summary>
    private Dictionary<string, string> KeybindActionLabels()
    {
        var labels = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (PaletteItem item in _paletteItems)
        {
            string? action = KeybindActionForLabel(item.Label);
            if (action is not null) labels[action] = item.Label;
        }

        // Actions that only ever ran as chords: the palette has no row to take a label from.
        labels["toggle_command_palette"] = Strings.CommandPalette;
        labels["jump_to_prompt:-1"] = Strings.JumpToPreviousPrompt;
        labels["jump_to_prompt:1"] = Strings.JumpToNextPrompt;
        labels["adjust_selection:left"] = Strings.AdjustSelectionLeft;
        labels["adjust_selection:right"] = Strings.AdjustSelectionRight;
        labels["adjust_selection:up"] = Strings.AdjustSelectionUp;
        labels["adjust_selection:down"] = Strings.AdjustSelectionDown;
        for (int slot = 1; slot <= 8; slot++) labels[$"goto_tab:{slot}"] = Strings.GoToTab(slot);
        return labels;
    }

    private static string KeybindLabel(Dictionary<string, string> labels, string action) =>
        labels.TryGetValue(action, out string? label) ? label : action;

    /// <summary>
    /// One shortcut row: the action's label, a leading add button and every chord the config
    /// leaves bound, each drawn as the usual key cap. Clicking a cap swaps it for a
    /// read-only field; only that focused field records the next press. The add button only
    /// appears while the pointer is over the row.
    /// </summary>
    private FrameworkElement KeybindRow(string label, string action)
    {
        var keys = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 6,
            VerticalAlignment = VerticalAlignment.Center,
        };
        // An overwrite has to repaint the row the chord was taken from too.
        _keybindRows[action] = keys;
        FillKeybindChips(keys, action);

        // Kept in the layout at zero opacity, so revealing it does not shift the caps. The
        // transparent wrapper keeps its slot hoverable while the button itself is invisible.
        Button add = SettingsKbdIcon('\uE710', "+", KeybindAddWidth);
        ShowAddChip(add, false);

        var addArea = new Border
        {
            Background = ClearBrush(),
            VerticalAlignment = VerticalAlignment.Center,
            Child = add,
        };
        add.Click += (_, _) => BeginAddKeybindCapture(action, keys, add, addArea);
        // Keep the page's inert-press handler from cancelling a capture the click started.
        add.PointerPressed += (_, args) => args.Handled = true;

        // The add slot, the gap after it and the caps are one hover surface: moving from
        // "+" to a cap must not cross dead space where the button would disappear.
        var host = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 6,
            Background = ClearBrush(),
            VerticalAlignment = VerticalAlignment.Center,
        };
        host.Children.Add(addArea);
        host.Children.Add(keys);

        // The "+" belongs to its own slot and to the caps, not to the whole row: hovering
        // the label leaves it hidden. Tag remembers the state for the post-capture restore.
        bool overRow = false, addFocused = false;
        void RefreshAdd()
        {
            bool shown = overRow || addFocused;
            // The tag keeps the plain pointer state; the button also stays visible while it
            // is the capture target, but that must not survive into the restore.
            add.Tag = shown;
            ShowAddChip(add, shown || ReferenceEquals(_keybindCaptureAdd, add));
        }

        add.GotFocus += (_, _) =>
        {
            addFocused = true;
            RefreshAdd();
        };
        add.LostFocus += (_, _) =>
        {
            addFocused = false;
            RefreshAdd();
        };

        // A Button marks its pointer events handled, so the panel's ordinary "+=" handler
        // never sees them; listen with handledEventsToo so the caps keep "+" visible too.
        host.AddHandler(UIElement.PointerEnteredEvent, new PointerEventHandler((_, _) =>
        {
            overRow = true;
            RefreshAdd();
        }), true);
        host.AddHandler(UIElement.PointerExitedEvent, new PointerEventHandler((_, _) =>
        {
            overRow = false;
            RefreshAdd();
        }), true);

        return SettingsRow(label, null, host);
    }

    /// <summary>Paints one row's chords as key caps; a click swaps one for the editor.</summary>
    private void FillKeybindChips(StackPanel keys, string action)
    {
        keys.Children.Clear();
        List<string> chords = _keybinds.CanonicalChords(action);
        if (chords.Count == 0)
        {
            // The cap keeps the column aligned and is the target that adds a shortcut.
            keys.Children.Add(KeybindChip(Strings.SettingsKeysUnbound, action, null, keys));
            return;
        }

        foreach (string chord in chords)
        {
            keys.Children.Add(KeybindChip(Keybinds.Display(chord), action, chord, keys));
        }
    }

    /// <summary>One clickable cap; its chord is what the editor replaces.</summary>
    private Button KeybindChip(string text, string action, string? chord, StackPanel keys)
    {
        Button cap = SettingsKbd(text);
        cap.Click += (_, _) => BeginKeybindCapture(action, chord, text, keys, cap);
        // Keep the page's inert-press handler from cancelling a capture the click started.
        cap.PointerPressed += (_, args) => args.Handled = true;
        return cap;
    }

    /// <summary>
    /// Swaps the clicked cap for a focused read-only field. The field owns the capture:
    /// keys only count while it has focus, and its LostFocus puts the cap back.
    /// </summary>
    private void BeginKeybindCapture(string action, string? chord, string text, StackPanel keys, Button cap)
    {
        int index = keys.Children.IndexOf(cap);
        if (index < 0) return;

        // Swapping inside the cap's own click can fail-fast WinUI, so it lands on the next
        // dispatcher turn like every other chrome rebuild here.
        DeferSettingsChange(() =>
        {
            if (keys.Children.IndexOf(cap) != index) return;
            TextBox field = KeybindEditor(cap.ActualWidth, cap.ActualHeight);
            field.LostFocus += (_, _) => DeferSettingsChange(() =>
            {
                // The conflict dialog borrowed the keyboard: its answer decides. A stale
                // focus loss queued while it was open must not end a capture that came back.
                if (ReferenceEquals(_keybindConflictBox, field)) return;
                if (field.FocusState != FocusState.Unfocused) return;
                // Restore only this slot: another cap in the same row may already be under
                // the pointer, and repainting the row would destroy it before its Click.
                if (ReferenceEquals(_keybindCaptureBox, field)) CancelKeybindCapture(restore: false);
                RestoreKeybindChip(field, text, action, chord, keys);
            });
            keys.Children.RemoveAt(index);
            keys.Children.Insert(index, field);
            _keybindCaptureAction = action;
            _keybindCaptureChord = chord;
            _keybindCaptureKeys = keys;
            _keybindCaptureBox = field;
            _keybindCaptureAdd = null;
            _keybindCaptureAddArea = null;
            field.Focus(FocusState.Programmatic);
        });
    }

    /// <summary>Starts the capture from the leading "+", which becomes the prompt itself.</summary>
    private void BeginAddKeybindCapture(string action, StackPanel keys, Button add, Border addArea)
    {
        DeferSettingsChange(() =>
        {
            TextBox field = KeybindEditor(KeybindCapWidth, add.ActualHeight);
            field.LostFocus += (_, _) => DeferSettingsChange(() =>
            {
                if (ReferenceEquals(_keybindConflictBox, field)) return;
                if (field.FocusState != FocusState.Unfocused) return;
                if (ReferenceEquals(_keybindCaptureBox, field)) CancelKeybindCapture(restore: false);
                else if (ReferenceEquals(addArea.Child, field))
                {
                    addArea.Child = add;
                    RestoreAddChip(add);
                }
            });
            addArea.Child = field;
            _keybindCaptureAction = action;
            _keybindCaptureChord = null;
            _keybindCaptureKeys = keys;
            _keybindCaptureBox = field;
            _keybindCaptureAdd = add;
            _keybindCaptureAddArea = addArea;
            field.Focus(FocusState.Programmatic);
        });
    }

    /// <summary>
    /// The read-only prompt shown only while a shortcut is being recorded. It takes the
    /// clicked cap's width and height so the row does not move when the field appears, and
    /// the text sits in the same centre the cap uses.
    /// </summary>
    private TextBox KeybindEditor(double width, double height)
    {
        TextBox field = KeybindBox(Strings.SettingsKeysPress, width);
        // The template's default minimum would make the field taller than the cap.
        field.MinWidth = 0;
        field.MinHeight = 0;
        if (height > 0) field.Height = height;
        field.Padding = new Thickness(8, 4, 8, 4);
        field.HorizontalContentAlignment = HorizontalAlignment.Center;
        field.VerticalContentAlignment = VerticalAlignment.Center;
        field.TextAlignment = TextAlignment.Center;
        // A press on the field must not reach the page's inert-press handler, which would
        // cancel the capture the press just started.
        field.PointerPressed += (_, args) => args.Handled = true;
        return field;
    }

    private void CancelKeybindCapture(bool restore = true)
    {
        string? action = _keybindCaptureAction;
        StackPanel? keys = _keybindCaptureKeys;
        Button? add = _keybindCaptureAdd;
        Border? addArea = _keybindCaptureAddArea;
        _keybindCaptureAction = null;
        _keybindCaptureChord = null;
        _keybindCaptureKeys = null;
        _keybindCaptureBox = null;
        _keybindCaptureAdd = null;
        _keybindCaptureAddArea = null;

        if (add is not null && addArea is not null)
        {
            addArea.Child = add;
            RestoreAddChip(add);
        }
        if (restore && action is not null && keys is not null) FillKeybindChips(keys, action);
    }

    /// <summary>Puts the caps back when an editor lost focus without a commit.</summary>
    private void RestoreKeybindChip(TextBox field, string text, string action, string? chord, StackPanel keys)
    {
        int index = keys.Children.IndexOf(field);
        if (index < 0) return;
        keys.Children.RemoveAt(index);
        keys.Children.Insert(index, KeybindChip(text, action, chord, keys));
    }

    /// <summary>Returns the "+" to its narrow, hover-only form after a capture ends.</summary>
    private static void RestoreAddChip(Button add)
    {
        if (add.Content is TextBlock label) label.Text = "+";
        add.Width = KeybindAddWidth;
        ShowAddChip(add, add.Tag is true);
    }

    private static void ShowAddChip(FrameworkElement add, bool show)
    {
        add.Opacity = show ? 1.0 : 0.0;
        add.IsHitTestVisible = show;
    }

    /// <summary>
    /// The key press that answers an open shortcut capture: Esc cancels, Delete clears the
    /// focused chord, and any other key replaces it. Tab is left to the page so focus moves
    /// on, which ends the capture through the field's LostFocus.
    /// </summary>
    private bool OnKeybindCaptureKey(KeyRoutedEventArgs args)
    {
        // Tab moves focus out of the field instead of becoming a shortcut. Only the capture
        // is dropped, with no repaint: the field's LostFocus puts its cap back.
        if (args.Key == VirtualKey.Tab)
        {
            CancelKeybindCapture(restore: false);
            return false;
        }

        if (args.Key == VirtualKey.Escape)
        {
            CancelKeybindCapture();
            FocusSettingsOwner();
            return true;
        }

        // A modifier alone never completes a shortcut.
        if (IsModifierKey(args.Key)) return true;

        string action = _keybindCaptureAction!;
        string? oldChord = _keybindCaptureChord;
        if (args.Key == VirtualKey.Back || args.Key == VirtualKey.Delete)
        {
            ApplyKeybind(action, oldChord, null);
            return true;
        }

        string? chord = Keybinds.Format(CurrentMods(), args.Key, KeyMap.UnshiftedCodepoint(args.Key));
        if (chord is null) return true;

        // A chord another action already fires would silently shadow that shortcut, so the
        // user is asked before it moves over.
        string? owner = _keybinds.ActionForChord(chord);
        if (owner is not null && !string.Equals(owner, action, StringComparison.Ordinal))
        {
            _ = ResolveKeybindConflictAsync(action, oldChord, chord, owner);
            return true;
        }

        ApplyKeybind(action, oldChord, chord);
        return true;
    }

    /// <summary>
    /// Asks what to do with a chord another action owns: overwrite takes it away from that
    /// action and binds it here, anything else empties the prompt so another chord can be
    /// pressed.
    /// </summary>
    private async Task ResolveKeybindConflictAsync(
        string action, string? oldChord, string chord, string owner)
    {
        TextBox? field = _keybindCaptureBox;
        bool overwrite;
        _keybindConflictBox = field;
        try
        {
            overwrite = await AskKeybindConflictAsync(chord, owner);
        }
        finally
        {
            _keybindConflictBox = null;
        }

        if (overwrite)
        {
            ApplyKeybind(action, oldChord, chord, owner);
            return;
        }

        // "No" keeps the capture open but empties it, so the next press starts over.
        if (field is null || !ReferenceEquals(_keybindCaptureBox, field)) return;
        field.Text = Strings.SettingsKeysPress;
        field.Focus(FocusState.Programmatic);
    }

    /// <summary>Shows the "already in use" question; true answers "overwrite".</summary>
    private async Task<bool> AskKeybindConflictAsync(string chord, string owner)
    {
        XamlRoot? root = _root.XamlRoot;
        if (root is null) return false;
        try
        {
            var dialog = new ContentDialog
            {
                XamlRoot = root,
                RequestedTheme = Theme.Light ? ElementTheme.Light : ElementTheme.Dark,
                Title = Strings.SettingsKeysInUseTitle,
                Content = new TextBlock
                {
                    Text = Strings.SettingsKeysInUseBody(Keybinds.Display(chord),
                        KeybindLabel(KeybindActionLabels(), owner)),
                    TextWrapping = TextWrapping.Wrap,
                    MaxWidth = 420,
                },
                PrimaryButtonText = Strings.SettingsKeysOverwrite,
                CloseButtonText = Strings.Cancel,
                DefaultButton = ContentDialogButton.Close,
            };
            return await dialog.ShowAsync() == ContentDialogResult.Primary;
        }
        catch (Exception error)
        {
            // A dialog that cannot show must not take the chord away from its owner.
            Diag.LogException("Workspace.keybindConflict", error);
            return false;
        }
    }

    /// <summary>
    /// Replaces (or clears, when <paramref name="chord"/> is null) one chord of an action;
    /// the action's other chords stay bound. <paramref name="owner"/> is the action the chord
    /// is taken away from when the user chose to overwrite.
    /// </summary>
    private void ApplyKeybind(string action, string? oldChord, string? chord, string? owner = null)
    {
        StackPanel? keys = _keybindCaptureKeys;
        StackPanel? ownerKeys = owner is not null && _keybindRows.TryGetValue(owner, out StackPanel? row)
            ? row
            : null;
        CancelKeybindCapture(restore: false);

        var lines = new List<string>();
        if (_config.Values.TryGetValue("keybind", out List<string>? current)) lines.AddRange(current);
        lines = owner is not null && chord is not null
            ? KeybindEdit.StealBinding(lines, owner, action, oldChord, chord)
            : KeybindEdit.SetBinding(lines, action, oldChord, chord);

        Config.SaveList("keybind", lines);
        _config.ReplaceValues("keybind", lines);
        RefreshKeybinds();

        // The edited row can now match a different query (the new chord was nowhere on the
        // page before), so the filter runs again instead of leaving stale results. An
        // overwrite also repaints the row the chord was taken from.
        DeferSettingsChange(() =>
        {
            if (keys is not null) FillKeybindChips(keys, action);
            if (ownerKeys is not null && owner is not null) FillKeybindChips(ownerKeys, owner);
            _keybindFilter?.Invoke();
            // The field that recorded the press is gone after the repaint; hand the keyboard
            // back to the page rather than leaving focus on a detached element.
            FocusSettingsOwner();
        });
    }

    /// <summary>True while the field that started the capture still owns keyboard focus.</summary>
    private bool IsKeybindCaptureFocused()
    {
        if (_keybindCaptureBox is null || _root.XamlRoot is null) return false;
        object? focused = FocusManager.GetFocusedElement(_root.XamlRoot);
        for (DependencyObject? node = focused as DependencyObject; node is not null;
             node = VisualTreeHelper.GetParent(node))
        {
            if (ReferenceEquals(node, _keybindCaptureBox)) return true;
        }
        return false;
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

    // ---------------- live application ----------------

    private void ApplyWindowSaveStateChoice(bool save)
    {
        _config.WindowSaveState = save ? "always" : "never";
        Config.SaveValue("window-save-state", _config.WindowSaveState);
    }

    private void ApplyProgramResumeChoice(int index)
    {
        _config.ProgramResume = index switch
        {
            1 => "auto",
            2 => "whitelist",
            3 => "never",
            _ => "ask",
        };
        Config.SaveValue("program-resume", _config.ProgramResume);
    }

    /// <summary>
    /// Edits "program-resume-commands" as one command per line. The dialog's TextBox lives in
    /// a popup outside the settings layer, so the page's key handling has to pass keys through.
    /// </summary>
    private async Task EditProgramResumeWhitelistAsync()
    {
        XamlRoot? root = _root.XamlRoot;
        if (root is null || _resumeWhitelistDialogOpen) return;
        _resumeWhitelistDialogOpen = true;
        bool promptWasOpen = _textPromptOpen;
        _textPromptOpen = true;
        try
        {
            var box = new TextBox
            {
                Text = string.Join("\r\n", _config.ProgramResumeCommands),
                AcceptsReturn = true,
                TextWrapping = TextWrapping.Wrap,
                Height = 180,
                BorderBrush = PanelStrokeBrush(),
                Background = ClearBrush(),
            };
            var content = new StackPanel { Spacing = 12, Width = 440 };
            content.Children.Add(new TextBlock
            {
                Text = Strings.SettingsProgramResumeCommandsHint,
                Style = TextStyle(CaptionStyle),
                Foreground = TextFaintBrush(),
                TextWrapping = TextWrapping.Wrap,
            });
            content.Children.Add(box);

            var dialog = new ContentDialog
            {
                XamlRoot = root,
                RequestedTheme = Theme.Light ? ElementTheme.Light : ElementTheme.Dark,
                Title = Strings.SettingsProgramResumeCommands,
                Content = content,
                PrimaryButtonText = Strings.SettingsDone,
                CloseButtonText = Strings.Cancel,
                DefaultButton = ContentDialogButton.Primary,
            };
            if (await dialog.ShowAsync() != ContentDialogResult.Primary) return;

            var commands = new List<string>();
            var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (string line in box.Text.Split('\n'))
            {
                string command = line.Trim();
                if (command.Length == 0 || !seen.Add(command)) continue;
                commands.Add(command);
            }
            _config.ProgramResumeCommands = commands;
            Config.SaveList("program-resume-commands", commands);
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.resumeWhitelist", error);
        }
        finally
        {
            _textPromptOpen = promptWasOpen;
            _resumeWhitelistDialogOpen = false;
        }
    }

    private void ApplyConfirmCloseSurfaceChoice(int index)
    {
        string value = index switch
        {
            1 => "always",
            2 => "false",
            _ => "true",
        };
        _config.ConfirmCloseSurface = value;
        Config.SaveValue("confirm-close-surface", value);
    }

    private void ApplyAutoUpdateChoice(bool check)
    {
        _config.AutoUpdate = check ? "check" : "off";
        Config.SaveValue("auto-update", _config.AutoUpdate);
    }

    private void ApplyLanguageChoice(string value)
    {
        Config.SaveValue("language", value);
        DeferSettingsChange(ReloadConfigCore);
    }

    private void ApplyWindowThemeChoice(string mode)
    {
        ApplyWindowThemeMode(mode);
        Config.SaveValue("window-theme", mode);
        BroadcastTheme();
    }

    private void ApplyCompactChoice(bool compact)
    {
        SetDensity(compact);

        // The page's own padding, corner radius and border follow the density, so the layer
        // is rebuilt after the click handler unwinds.
        DeferSettingsChange(() =>
        {
            BuildSettings();
            _settingsFocus?.Focus(FocusState.Programmatic);
        });
    }

    private void ApplyPaneHeaderChoice(string value)
    {
        _config.PaneHeader = value;
        Config.SaveValue("pane-header", value);

        // Split panes keep their own config copy, so the choice is pushed into each one;
        // like the tab rail and density it is a layout setting every window shares.
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SetPaneHeader(value));
        // With the band gone the caption buttons need the plate behind them.
        UpdateCaptionCorner();
        // And the bars that dragged the window by the empty band have to go with it.
        InvalidateNonClientRegions();
        if (!_applyingConfig) App.ReloadOtherWindows(this);
    }

    private void ApplyBackgroundOpacityChoice(double opacity)
    {
        _config.BackgroundOpacity = (float)opacity;
        Config.SaveValue("background-opacity", opacity.ToString("0.##", CultureInfo.InvariantCulture));
        ApplyBackgroundOpacity();
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundBlurChoice(bool blur)
    {
        _config.BackgroundBlur = blur;
        Config.SaveValue("background-blur", blur ? "true" : "false");
        ApplyBackgroundOpacity();
        RefreshPaneVisuals();
    }

    private async System.Threading.Tasks.Task<string?> PickBackgroundImageAsync()
    {
        try
        {
            var picker = new Windows.Storage.Pickers.FileOpenPicker
            {
                SuggestedStartLocation = Windows.Storage.Pickers.PickerLocationId.PicturesLibrary,
            };
            picker.FileTypeFilter.Add(".png");
            picker.FileTypeFilter.Add(".jpg");
            picker.FileTypeFilter.Add(".jpeg");
            picker.FileTypeFilter.Add(".bmp");
            picker.FileTypeFilter.Add(".gif");
            picker.FileTypeFilter.Add(".webp");
            if (_hwnd != IntPtr.Zero) WinRT.Interop.InitializeWithWindow.Initialize(picker, _hwnd);

            Windows.Storage.StorageFile? file = await picker.PickSingleFileAsync();
            return file?.Path;
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.PickBackgroundImage", error);
            return null;
        }
    }

    private void ApplyBackgroundImageChoice(string path)
    {
        _config.BackgroundImage = path;
        Config.SaveValue("background-image", path);
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImageOpacityChoice(double opacity)
    {
        _config.BackgroundImageOpacity = (float)Math.Clamp(opacity, 0.0, 1.0);
        Config.SaveValue("background-image-opacity",
            _config.BackgroundImageOpacity.ToString("0.##", CultureInfo.InvariantCulture));
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImagePositionChoice(string position)
    {
        _config.BackgroundImagePosition = position;
        Config.SaveValue("background-image-position", position);
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImageFitChoice(string fit)
    {
        _config.BackgroundImageFit = fit;
        Config.SaveValue("background-image-fit", fit);
        RefreshPaneVisuals();
    }

    private void ApplyBackgroundImageRepeatChoice(bool repeat)
    {
        _config.BackgroundImageRepeat = repeat;
        Config.SaveValue("background-image-repeat", repeat ? "true" : "false");
        RefreshPaneVisuals();
    }

    // ---------------- custom shaders ----------------

    private async System.Threading.Tasks.Task<string?> PickShaderAsync()
    {
        try
        {
            var picker = new Windows.Storage.Pickers.FileOpenPicker
            {
                SuggestedStartLocation = Windows.Storage.Pickers.PickerLocationId.DocumentsLibrary,
            };
            // Shadertoy-style GLSL, the syntax Ghostty's own "custom-shader" takes.
            picker.FileTypeFilter.Add(".glsl");
            if (_hwnd != IntPtr.Zero) WinRT.Interop.InitializeWithWindow.Initialize(picker, _hwnd);

            Windows.Storage.StorageFile? file = await picker.PickSingleFileAsync();
            return file?.Path;
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.PickShader", error);
            return null;
        }
    }

    /// <summary>
    /// One edit to the shader chain: replace the entry at <paramref name="index"/> (or drop it
    /// when the path is empty), or append when the index is negative.
    /// </summary>
    private void ApplyCustomShader(int index, string picked)
    {
        var paths = new List<string>(_config.CustomShaders);
        if (index >= 0 && index < paths.Count)
        {
            if (picked.Length == 0) paths.RemoveAt(index);
            else paths[index] = picked;
        }
        else if (picked.Length > 0)
        {
            paths.Add(picked);
        }

        Config.SaveList("custom-shader", paths);
        _config.ReplaceValues("custom-shader", paths);
        // Re-resolve the way a reload would, so a dropped entry or a file that has since gone
        // missing leaves the chain before the panes pick it up.
        _config.CustomShaders = Config.Load().CustomShaders;
        RefreshPaneVisuals();

        // Adding or removing an entry changes the rows themselves.
        DeferSettingsChange(BuildSettings);
    }

    private void ApplyShaderAnimationChoice(bool animate)
    {
        _config.CustomShaderAnimation = animate ? "true" : "false";
        Config.SaveValue("custom-shader-animation", _config.CustomShaderAnimation);
        RefreshPaneVisuals();
    }

    private void ApplyFontFamilyChoice(string family)
    {
        string name = family.Length > 0 ? family : DefaultFontFamily;
        _config.FontFamily = name;
        _config.FontFamilies.Clear();
        _config.FontFamilies.Add(name);
        Config.SaveValue("font-family", name);
        RefreshPaneFonts();
    }

    private void ApplyFontSizeChoice(double size)
    {
        _config.FontSize = (float)size;
        Config.SaveValue("font-size", size.ToString(CultureInfo.InvariantCulture));
        RefreshPaneFonts();
    }

    private void ApplyFontFeatureList(string value)
    {
        _config.FontFeatures = Config.ParseFontFeatures(new[] { value });
        Config.SaveValue("font-feature", value);
        RefreshPaneFonts();
    }

    private void ApplyNewTabPositionChoice(string position)
    {
        _config.NewTabPosition = position;
        Config.SaveValue("window-new-tab-position", position);
    }

    private void ApplyTabInheritWorkingDirectoryChoice(bool inherit)
    {
        _config.TabInheritWorkingDirectory = inherit;
        Config.SaveValue("tab-inherit-working-directory", inherit ? "true" : "false");
    }

    private void ApplySplitInheritWorkingDirectoryChoice(bool inherit)
    {
        _config.SplitInheritWorkingDirectory = inherit;
        Config.SaveValue("split-inherit-working-directory", inherit ? "true" : "false");
    }

    /// <summary>
    /// "new-tab-profile": the profile new tabs start, offered from the configured profiles.
    /// The value written is the profile's id, so renaming it keeps the choice. Null when the
    /// profile list is empty, because the picker would have nothing to show.
    /// </summary>
    private FrameworkElement? NewTabProfileRow()
    {
        IReadOnlyList<TerminalProfile> profiles = _config.Profiles;
        if (profiles.Count == 0) return null;

        string[] names = profiles.Select(profile => profile.Name).ToArray();
        string? selectedId = DefaultNewTabProfile()?.Id;
        int index = 0;
        for (int i = 0; i < profiles.Count; i++)
        {
            if (string.Equals(profiles[i].Id, selectedId, StringComparison.OrdinalIgnoreCase))
            {
                index = i;
                break;
            }
        }

        return SettingsRow(Strings.SettingsNewTabProfile, null,
            SettingsSelect(names, index, choice => ApplyNewTabProfileChoice(profiles[choice])));
    }

    private void ApplyNewTabProfileChoice(TerminalProfile profile)
    {
        _config.NewTabProfile = profile.Id;
        Config.SaveValue("new-tab-profile", profile.Id);
    }

    private void ApplyCursorStyle(string style)
    {
        _config.CursorStyle = style;
        Config.SaveValue("cursor-style", style);
        RefreshPaneFonts();
    }

    private void ApplyCursorBlinkChoice(bool blink)
    {
        _config.CursorBlink = blink;
        Config.SaveValue("cursor-style-blink", blink ? "true" : "false");
        RefreshPaneFonts();
    }

    private void ApplyCopyOnSelectChoice(bool copy)
    {
        _config.CopyOnSelect = copy;
        Config.SaveValue("copy-on-select", copy ? "true" : "false");

        // Split panes and inherited tabs hold a snapshot of the config; the selection code
        // reads it at copy time, so it just has to be pushed across.
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SyncConfig(_config));
    }

    private void ApplyScrollbarChoice(string value)
    {
        _config.Scrollbar = value;
        Config.SaveValue("scrollbar", value);
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.ApplyScrollSettings());
    }

    private void ApplyRightClickActionChoice(int index)
    {
        string action = index switch
        {
            1 => "paste",
            2 => "copy",
            3 => "copy-or-paste",
            4 => "ignore",
            _ => "context-menu",
        };
        _config.RightClickAction = action;
        Config.SaveValue("right-click-action", action);

        // Panes read the action from their own config snapshot on right-click.
        foreach (Tab tab in _tabs)
            ForEachPane(tab, pane => pane.SyncConfig(_config));
    }

    private void RefreshPaneFonts()
    {
        foreach (Tab tab in _tabs)
        {
            ForEachPane(tab, pane =>
            {
                pane.SyncConfig(_config);
                pane.ApplyFont();
            });
        }
    }

    private void RefreshPaneVisuals()
    {
        foreach (Tab tab in _tabs)
        {
            ForEachPane(tab, pane =>
            {
                pane.SyncConfig(_config);
                pane.ApplyFont();
                pane.ApplyTheme();
            });
        }
    }

    /// <summary>
    /// Runs a change that rebuilds the chrome on the next dispatcher turn. Rebuilding inside
    /// the pointer handler of a settings control would remove that control mid-event.
    /// </summary>
    private void DeferSettingsChange(Action action)
    {
        if (_dispatcher is null)
        {
            action();
            return;
        }
        _dispatcher.TryEnqueue(() => Diag.Guard("ws.settings", action));
    }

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
