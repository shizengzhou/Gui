using System;
using System.Globalization;
using System.Text.RegularExpressions;
using DispatcherQueue = Microsoft.UI.Dispatching.DispatcherQueue;
using DispatcherQueueTimer = Microsoft.UI.Dispatching.DispatcherQueueTimer;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.Graphics.Canvas.UI.Xaml;
using Microsoft.UI.Input;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Animation;
using Microsoft.UI.Xaml.Shapes;
using Windows.Foundation;
using Windows.System;
using Windows.UI;

namespace Gui.Term;

/// <summary>
/// One terminal surface: a focusable host control holding a Win2D canvas, with its own
/// ConPTY session and renderer. The workspace owns focus and the keyboard anchor, so keys
/// and committed text are pushed in for the focused pane only.
/// </summary>
[System.Diagnostics.CodeAnalysis.SuppressMessage("Design", "CA1001:Types that own disposable fields should be disposable",
    Justification = "The pane's lifetime is Close(), which tears the canvas, timers and session down on the UI thread; a WinUI control is never handed to using/Dispose.")]
public sealed partial class TerminalPane
{
    private readonly Config _config;
    private float _fontSizeDip = 13.0f;
    private TerminalSession _session;
    private readonly TerminalRenderer _renderer = new();

    /// <summary>Divider written above the new shell when this pane came from a snapshot.</summary>
    private readonly string? _restoreBanner;

    /// <summary>
    /// Session file this pane was restored from. A pane in a background tab has not started
    /// (and has no terminal content yet), so a save reuses this file instead of losing it.
    /// </summary>
    public string? RestoredSnapshotName { get; }

    /// <summary>
    /// True for a pane rebuilt from window state. Such a pane may carry a one-off command,
    /// so its exit is treated more carefully than a fresh shell's.
    /// </summary>
    public bool Restored { get; init; }

    /// <summary>
    /// How soon after a restored shell starts its exit is still blamed on the saved
    /// command. An interactive shell cannot end that fast, and losing the window over a
    /// one-off command is worse than leaving the pane on screen.
    /// </summary>
    private static readonly TimeSpan RestoredExitHold = TimeSpan.FromSeconds(3);

    private readonly ContentControl _host;
    /// <summary>
    /// The element the workspace places in a split cell. It only ever wraps the pane's
    /// content, so a close animation can shrink this host without re-parenting the canvas
    /// (a mid-animation re-parent reloads the Win2D canvas and blanks its content).
    /// </summary>
    private readonly Grid _visual = new();
    private readonly Border _frame;
    private readonly Grid _frameRoot;
    private readonly CanvasControl _canvas;

    /// <summary>
    /// The "background-image" layer. It spans the whole frame, so the picture runs behind
    /// the header band and the padding as well, and the grid canvas clears itself
    /// transparently while it is up. Created on the first image and collapsed without one,
    /// so a pane with no picture keeps its old surface stack.
    /// </summary>
    private CanvasControl? _backdrop;
    private int _backdropGeneration = -1;

    private readonly Border _dim;
    private readonly ScrollBar _scrollBar;
    private readonly TextBlock _pathText;
    private readonly Image _shellIcon;

    /// <summary>OSC 7501 status dot on the header's shell icon, matching the tab chip.</summary>
    private Ellipse? _iconStatusDot;
    private Path? _zoomIcon;
    private ChromeButton? _zoomButton;
    private ChromeButton? _closeButton;
    private StackPanel? _actions;
    private MenuFlyout? _contextMenu;
    private double _actionsInset = -1;
    private Grid? _info;
    private double _infoInset = -1;
    private Grid? _iconSlot;
    private DragHeader? _headerBar;

    /// <summary>
    /// Three dots at the top centre of the surface: with "pane-header = hidden" the band is
    /// gone, so this stands in as the split's grab handle the way Ghostty's does. It is only
    /// painted while the pointer is in the pane's top hover band (or while it is being
    /// dragged), so the first rows stay unobstructed.
    /// </summary>
    private DragHeader? _grip;

    /// <summary>True while the pointer is inside the band that reveals the grab handle.</summary>
    private bool _gripRevealed;

    /// <summary>The element that holds the pane drag's pointer capture (band or grip).</summary>
    private FrameworkElement? _dragBar;
    private bool _dragEnabled;
    private bool _handlePressed;
    private bool _handleDragging;
    private Point _handlePressPoint;
    private readonly List<ActionVisual> _actionVisuals = new();
    private Keybinds _keybinds = null!;

    // Handlers parked on child controls. A control the UI still holds keeps its event
    // delegates, and each delegate that captures `this` keeps this pane alive with it.
    // Record how to remove every one and do so at the end of Close().
    private readonly List<Action> _unsubscribes = new();

    /// <summary>Ghostty's limit on how many key tables one surface can nest.</summary>
    private const int MaxKeyTables = 8;

    /// <summary>
    /// The named key tables active on this surface, innermost last. Keys are matched
    /// against the innermost table first, then outward, then the default bindings.
    /// </summary>
    private readonly List<(string Name, bool Once)> _keyTables = new();

    /// <summary>The active table names, in the same order, cached for the key handler.</summary>
    private string[] _keyTableNames = Array.Empty<string>();

    private readonly DispatcherQueue? _dispatcher;
    private DispatcherQueueTimer? _blinkTimer;

    /// <summary>Coalesces the grid/PTY resize while a divider or the window is being dragged.</summary>
    private DispatcherQueueTimer? _resizeTimer;
    private ushort _resizeCols;
    private ushort _resizeRows;
    private bool _resizePending;

    private const int ResizeCoalesceMs = 25;
    private DispatcherQueueTimer? _cwdTimer;
    private DispatcherQueueTimer? _imageTimer;
    private DispatcherQueueTimer? _shaderTimer;

    private string _workingDirectory;
    private string _shellIconPath = string.Empty;
    private ImageSource? _shellIconSource;
    private bool _cursorOn = true;
    /// <summary>Raised from the reader thread when the buffer mutates; consumed by Redraw.</summary>
    private volatile bool _blinkPhaseReset;
    private bool _redrawPending;
    private bool _loaded;
    private bool _ready;

    /// <summary>True once the session was handed to another pane (a tab that moved windows).</summary>
    private bool _sessionReleased;

    /// <summary>True once the pane stopped its shell; Close is idempotent.</summary>
    private bool _closed;
    private bool _focused;
    /// <summary>True while the owning window holds the foreground; a background window keeps a steady caret.</summary>
    private bool _windowActive = true;
    private bool _hovered;
    private bool _selecting;
    private bool _updatingScrollbar;
    private bool _mouseReportedPress;
    private bool _anyMouseButton;
    /// <summary>The right press went to a mouse-aware program; its release follows it there.</summary>
    private bool _mouseReportedRight;
    private bool _cursorHidden;
    private string? _hoverUrl;
    private bool _hoverOsc8;
    private Point _hoverPoint;
    private ushort _hoverX;
    private ushort _hoverY;
    private bool _hoverHadCtrl;
    private bool _pointerInside;
    /// <summary>Click repeats and the press-drag flag, kept out of the event handlers.</summary>
    private readonly PointerGesture _gestures = new();

    /// <summary>
    /// True while a finished surface is waiting for a key or a click: the shell exited and
    /// "wait-after-command", the abnormal-exit notice, or a restored command that ended at
    /// once is holding the pane open.
    /// </summary>
    public bool HoldingAfterExit { get; private set; }

    private readonly List<LinkRun> _hoverRuns = new();
    private readonly List<Border> _linkUnderlines = new();
    private Grid? _underlineLayer;
    private CursorGrid? _canvasHost;
    private string _baseTitle = string.Empty;
    private bool _bellTitle;
    private bool _bellBorder;
    private Border? _linkPreview;
    private TextBlock? _linkPreviewText;
    private Border? _searchBar;
    private Border? _searchField;
    private TextBox? _searchBox;
    private TextBlock? _searchCount;
    /// <summary>The find bar's previous/next/close buttons, so a theme pass can recolour them.</summary>
    private readonly List<ChromeButton> _searchButtons = new();
    private DispatcherQueueTimer? _searchTimer;
    private bool _searchActive;
    private bool _searchCollapsePending;
    private int _searchCollapseSkips;
    private bool _searchSelectPending;
    private bool _searchComposing;
    private string _searchQuery = string.Empty;
    private static Windows.Media.Playback.MediaPlayer? _bellPlayer;

    // Ghostty's default URL/path matcher (src/config/url.zig). Keeping the grammar in sync
    // matters: it decides which cells become links, what the preview shows and what is
    // handed to the system opener.
    private const string UrlSchemes =
        @"https?://|mailto:|ftp://|file:|ssh:|git://|ssh://|tel:|magnet:|ipfs://|ipns://|gemini://|gopher://|news:";
    private const string Ipv6UrlPattern = @"(?:\[[:0-9a-fA-F]+(?:[:0-9a-fA-F]*)+\](?::[0-9]+)?)";
    private const string SchemeUrlChars = @"[\w\-.~:/?#@!$&*+,;=%]";
    private const string PathChars = @"[\w\-.~:/?#@!$&*+;=%]";
    private const string OptionalBracketedWordSuffix = @"(?:[\(\[]\w*[\)\]])?";
    private const string NoTrailingPunctuation = @"(?<![,.])";
    private const string NoTrailingColon = @"(?<!:)";
    private const string DottedPathLookahead = @"(?=[\w\-.~:/?#@!$&*+;=%]*\.)";
    private const string NonDottedPathLookahead = @"(?![\w\-.~:/?#@!$&*+;=%]*\.)";
    private const string DottedPathSpaceSegments =
        @"(?:(?<!:) (?!\w+://)(?!\.{0,2}/)(?!~/)[\w\-.~:/?#@!$&*+;=%]*[/.])*";
    private const string AnyPathSpaceSegments =
        @"(?:(?<!:) (?!\w+://)(?!\.{0,2}/)(?!~/)[\w\-.~:/?#@!$&*+;=%]+)*";

    private static readonly Regex UrlPattern = new(
        "(?:" + UrlSchemes + ")" +
        "(?:" + Ipv6UrlPattern + "|" + SchemeUrlChars + "+" + OptionalBracketedWordSuffix + ")+" +
        NoTrailingPunctuation +
        @"|\bwww\.[\w\-.~:/?#@!$&*+,;=%]+" + NoTrailingPunctuation +
        @"|(?:" +
        @"(?:\.\./|\./|(?<!\w)~/|(?:[\w][\w\-.]*/)*(?<!\w)\$[A-Za-z_]\w*/|\.[\w][\w\-.]*/|(?<![\w~/])/(?!/))" +
        "(?:" + DottedPathLookahead + PathChars + "+" + DottedPathSpaceSegments + NoTrailingColon +
        "|" + NonDottedPathLookahead + PathChars + "+" + AnyPathSpaceSegments + NoTrailingColon + ")" +
        @"|" + DottedPathLookahead + @"(?<!\$\d*)(?<!\w)[\w][\w\-.]*/" + PathChars + "+" + NoTrailingColon +
        ")",
        RegexOptions.Compiled,
        TimeSpan.FromMilliseconds(100));

    // Distinguishes a scheme match from a path match; only paths are resolved against the
    // terminal's working directory before opening.
    private static readonly Regex UrlSchemePattern = new(
        "^(?:" + UrlSchemes + ")", RegexOptions.Compiled);
    private int _layoutSuspended;
    private bool _drawHooked;
    private XamlRoot? _hookedRoot;
    private double _appliedScale = 1.0;
    private ushort _anchorX;
    private ushort _anchorY;
    private uint _anchorScreenY;
    private DispatcherQueueTimer? _selectScrollTimer;
    private int _selectScrollDirection; // -1: toward older rows, +1: toward newer, 0: idle
    private double _selectPointerX;
    private double _selectPointerY;
    private ushort _cols = 80;
    private ushort _rows = 24;
    private bool _sized;

    // "progress-style": OSC 9;4 progress drawn across the top of the terminal surface.
    private readonly ProgressBar _progressBar;
    private int _progressState;   // 0 none, 1 normal, 2 error, 3 indeterminate, 4 paused
    private int _progressValue;

    // OSC 7501: what the running program says it is doing, shown in the header.
    private const double StatusBadgeGap = 8.0;
    private StackPanel? _statusBadge;
    private FontIcon? _statusIcon;
    private TextBlock? _statusText;

    /// <summary>Spin applied to the status icon while a program reports work in progress.</summary>
    private readonly RotateTransform _statusIconSpin = new();
    private Storyboard? _statusSpin;
    private bool _statusSpinning;

    // Read-only state: a lock badge in the header's right corner, shown while input is blocked.
    private Border? _readOnlyBadge;

    public string Title = string.Empty;

    /// <summary>Identity of the session this pane shows; it outlives the pane across a move.</summary>
    internal Guid SessionId => _session.Id;

    /// <summary>
    /// A title the user pinned by hand ("Change Terminal Title…"). While it is set the
    /// shell's own title reports no longer replace it.
    /// </summary>
    private string? _titleOverride;

    /// <summary>True while Shift+arrows extend a keyboard selection.</summary>
    private bool _keyboardSelecting;
    /// <summary>
    /// True while the keyboard selection started at the terminal cursor and the plain arrow
    /// key is forwarded so the program's real cursor moves along with the selection endpoint.
    /// </summary>
    private bool _keyboardSelectingFromCursor;
    /// <summary>
    /// Cursor-boundary positions (flat screen cell boundaries) for a selection started from
    /// the cursor: the anchor boundary is where selection began and the end boundary follows
    /// the moving cursor. Selected cells lie between them, excluding the cell under the anchor.
    /// </summary>
    private long _selectAnchorBoundary;
    private long _selectEndBoundary;
    private ushort _selectAnchorX;
    private uint _selectAnchorY;
    private ushort _selectEndX;
    private uint _selectEndY;

    /// <summary>
    /// Keys whose press was sent to the shell, kept until their release: the kitty protocol
    /// reports releases/repeats and needs the modifiers and codepoint the press carried.
    /// </summary>
    private readonly Dictionary<VirtualKey, SentKey> _sentKeys = new();

    private struct SentKey
    {
        public int Key;
        public int Mods;
        public uint Unshifted;
    }

    /// <summary>
    /// The text key whose character the IME is about to type. With "report all keys" the
    /// plain text the IME produces is re-encoded as the key event that produced it, so a
    /// composition (Chinese pinyin, dead keys) still reaches the IME untouched.
    /// </summary>
    private PendingText? _pendingText;

    private struct PendingText
    {
        public VirtualKey Pressed;
        public int Key;
        public int Mods;
        public uint Unshifted;
        public string Text;
        public bool Repeat;

        /// <summary>
        /// The key was released before the IME produced its character, so the release has to
        /// follow the press that is sent from CommitText.
        /// </summary>
        public bool ReleasePending;
    }

    /// <summary>
    /// A high surrogate whose low half has not arrived yet. WinUI hands a character outside the
    /// BMP (an emoji, a rare CJK ideograph) to the text box as two edits, so the halves reach
    /// this pane as two commits; the first one is held here until the second completes it.
    /// </summary>
    private char _pendingSurrogate;

    /// <summary>True blocks keyboard input, IME text and pasting ("Toggle Read-Only Mode").</summary>
    public bool ReadOnly
    {
        get => _readOnly;
        set
        {
            if (_readOnly == value) return;
            _readOnly = value;
            UpdateReadOnlyBadge();
        }
    }
    private bool _readOnly;

    /// <summary>False stops forwarding pointer input to a mouse-tracking program.</summary>
    public bool MouseReportingEnabled = true;

    public Action<TerminalPane>? OnTitle;
    public Action<TerminalPane>? OnExit;
    public Action<TerminalPane>? OnFocus;

    /// <summary>
    /// Raised on a header/grip press so the workspace can close menus whose light dismiss never
    /// sees a press the drag consumes (Handled + pointer capture).
    /// </summary>
    public Action? OnDismissFlyouts;
    public Action<TerminalPane>? OnSplitRight;
    public Action<TerminalPane>? OnSplitDown;
    public Action<TerminalPane>? OnSplitLeft;
    public Action<TerminalPane>? OnSplitUp;
    public Action<TerminalPane>? OnMaximize;
    public Action<TerminalPane>? OnClosePane;
    public Action<TerminalPane>? OnShellIcon;
    public Action<TerminalPane>? OnBellAttention;
    public Action<TerminalPane, int, TimeSpan>? OnCommandFinished;
    public Action<TerminalPane>? OnSearchFocusReleased;

    /// <summary>CSI 8 t resize request ("vt-window-resize-allowed"): rows, then columns.</summary>
    public Action<TerminalPane, int, int>? OnResizeWindow;

    /// <summary>OSC 9 / OSC 777 desktop notification ("desktop-notifications"): title, body.</summary>
    public Action<TerminalPane, string, string>? OnDesktopNotification;

    // Split drag and drop ("drag-handle"): the pane hands the pointer to the workspace,
    // which owns the split tree and the drop overlay. Points are in this pane's visual.
    public Action<TerminalPane>? OnDragHandleStart;
    public Action<TerminalPane, Point>? OnDragHandleMove;
    public Action<TerminalPane>? OnDragHandleDrop;
    public Action<TerminalPane>? OnDragHandleCancel;

    /// <summary>A modal dialog opened by the pane (paste protection) owns the keyboard; true
    /// while it is up, so the workspace lets its buttons see Enter/Cancel instead of the shell.</summary>
    public Action<bool>? OnModalDialog;

    /// <summary>The real pointer in root DIPs, for checking hover after a native drag bar
    /// above the XAML island takes the pointer away from the pane.</summary>
    public Func<Point?>? PointerInRoot;

    private sealed class ActionVisual
    {
        public ChromeButton Button = null!;
        public TextBlock TipTitle = null!;
        public Func<string> Tip = () => string.Empty;
    }

    /// <summary>
    /// The pane header doubles as the split drag handle. WinUI keeps the cursor behind a
    /// protected member of UIElement, so the band has to be a small subclass to show the
    /// move cursor while (and only while) dragging is enabled.
    /// </summary>
    private sealed partial class DragHeader : Grid
    {
        private static readonly InputCursor MoveCursor =
            InputSystemCursor.Create(InputSystemCursorShape.SizeAll);

        private static readonly InputCursor ArrowCursor =
            InputSystemCursor.Create(InputSystemCursorShape.Arrow);

        private bool _move;

        public DragHeader() => ProtectedCursor = ArrowCursor;

        public void ShowMoveCursor(bool move)
        {
            if (_move == move) return;
            _move = move;
            ProtectedCursor = move ? MoveCursor : ArrowCursor;
        }
    }

    /// <summary>
    /// Keeps the arrow over the header actions instead of the band's move cursor, and gives
    /// the terminal surface a hand while a link is hovered.
    /// </summary>
    private sealed partial class CursorGrid : Grid
    {
        private static readonly InputCursor ArrowCursor =
            InputSystemCursor.Create(InputSystemCursorShape.Arrow);

        private static readonly InputCursor HandCursor =
            InputSystemCursor.Create(InputSystemCursorShape.Hand);

        private bool _hand;

        public CursorGrid(InputSystemCursorShape shape)
        {
            _hand = shape == InputSystemCursorShape.Hand;
            ProtectedCursor = _hand ? HandCursor : ArrowCursor;
        }

        public void ShowHand(bool hand)
        {
            if (_hand == hand) return;
            _hand = hand;
            ProtectedCursor = hand ? HandCursor : ArrowCursor;
        }
    }

    /// <summary>
    /// Refreshes this pane's config snapshot from the live config so a reload also reaches
    /// panes created by a split. The running session keeps its command and directory.
    /// </summary>
    internal void SyncConfig(Config config)
    {
        // The first pane shares the live Config instance; copying it onto itself would clear
        // the raw values. Split panes keep their own session command and directory.
        if (ReferenceEquals(config, _config)) return;

        string command = _config.Command;
        string workingDirectory = _config.WorkingDirectory;
        _config.CopyFrom(config);
        _config.Command = command;
        _config.WorkingDirectory = workingDirectory;
        ApplyPaneHeader();
        UpdateProgressBar();
        UpdateBlinkAnimation();
    }

    public TerminalPane(Config config, byte[]? snapshot = null, string? restoreBanner = null,
        string? restoredSnapshot = null)
    {
        _config = config;
        _keybinds = new Keybinds(config);
        _restoreBanner = restoreBanner;
        RestoredSnapshotName = restoredSnapshot;
        if (config.FontSize > 0) _fontSizeDip = config.FontSizeDip;

        _session = new TerminalSession(snapshot);
        _session.SetScrollbackLimit(config.ScrollbackLimit);
        _session.SetScrollbackLimitLines(config.ScrollbackLimitLines);
        _session.SetKittyImageStorageLimit(config.ImageStorageLimit);
        _session.SetTitleReport(config.TitleReport);
        _session.SetEnquiryResponse(config.EnquiryResponse);
        _session.SetOscColorReportFormat(config.OscColorReportFormat);
        _session.SetXtChecksumExtension(config.XtChecksumExtension);
        _session.SetXtChecksumReport(config.XtChecksumReport);
        _dispatcher = DispatcherQueue.GetForCurrentThread();

        _canvas = new CanvasControl
        {
            UseSharedDevice = true,
            ClearColor = CanvasClearColor(),
        };
        // XamlRoot is not attached yet, so this first pass uses scale 1. Layout recomputes
        // the margins through BalancePadding as soon as the pane is ready.
        _canvas.Margin = new Thickness(PadLeft, PadTop, PadRight, PadBottom);

        _dim = new Border
        {
            // Spans the whole frame like the background image does, so an unfocused pane
            // dims its header band and padding with the grid instead of only the grid.
            Background = new SolidColorBrush(DimFillColor()),
            IsHitTestVisible = false,
            Opacity = 0.0,
        };

        // "link-previews": a compact URL badge that follows the pointer while a link is
        // hovered. It never takes input, so the Ctrl+click underneath keeps working.
        _linkPreviewText = new TextBlock
        {
            FontSize = Theme.FontBody,
            Foreground = new SolidColorBrush(Theme.TextStrong()),
            TextTrimming = TextTrimming.CharacterEllipsis,
            MaxLines = 1,
            MaxWidth = 420,
        };
        _linkPreview = new Border
        {
            HorizontalAlignment = HorizontalAlignment.Left,
            VerticalAlignment = VerticalAlignment.Top,
            IsHitTestVisible = false,
            Visibility = Visibility.Collapsed,
            CornerRadius = new CornerRadius(Theme.RadiusControl),
            Padding = new Thickness(8, 4, 8, 4),
            Background = new SolidColorBrush(Theme.PaletteBg()),
            BorderBrush = new SolidColorBrush(Theme.Stroke()),
            BorderThickness = new Thickness(1),
            Child = _linkPreviewText,
        };

        // Ghostty underlines the hovered link. The terminal grid is painted outside XAML,
        // so the underline is a thin overlay aligned to the cell runs instead of a cell
        // style; a wrapped link needs one border per row.
        _underlineLayer = new Grid { IsHitTestVisible = false };

        // "search": a compact find bar over the top-right of the surface.
        _searchBox = new TextBox
        {
            MinWidth = 90,
            Height = 26,
            MinHeight = 26,
            FontSize = Theme.FontBody,
            BorderThickness = new Thickness(0),
            Background = new SolidColorBrush(Color.FromArgb(0, 0, 0, 0)),
            Foreground = new SolidColorBrush(Theme.TextStrong()),
            PlaceholderForeground = new SolidColorBrush(Theme.TextFaint()),
            PlaceholderText = Strings.FindPlaceholder,
            // The TextBox template draws its line at the top of the content box; symmetric
            // padding keeps the text and caret on the bar's center line. The right inset is
            // widened only while the inline match counter has text.
            Padding = new Thickness(8, 5, 10, 5),
            // Match the 24 DIP navigation buttons on the same row; the TextBox template's
            // default height is taller and would leave the text sitting at the top.
            VerticalAlignment = VerticalAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
            IsSpellCheckEnabled = false,
        };
        // The stock template paints a white field and an accent underline on focus; the
        // find bar keeps the palette's flat look.
        _searchBox.Resources["TextControlBackground"] = TransparentBrush();
        _searchBox.Resources["TextControlBackgroundFocused"] = TransparentBrush();
        _searchBox.Resources["TextControlBackgroundPointerOver"] = TransparentBrush();
        _searchBox.Resources["TextControlBackgroundPressed"] = TransparentBrush();
        _searchBox.Resources["TextControlBorderThemeThicknessFocused"] = new Thickness(0);
        _searchBox.Resources["TextControlBorderBrushFocused"] = TransparentBrush();
        RoutedEventHandler searchLoaded = (_, _) => HideSearchClearButton();
        _searchBox.Loaded += searchLoaded;
        _unsubscribes.Add(() => _searchBox.Loaded -= searchLoaded);

        TextChangedEventHandler searchTextChanged = (_, _) =>
        {
            // The counter owns the field's trailing edge; the template's own clear button
            // would sit on top of it and is hidden after every text change.
            HideSearchClearButtonSoon();
            // IME composition text is pinyin, not the query; wait for the commit.
            if (!_searchActive || _searchComposing) return;
            _searchQuery = _searchBox.Text;
            RestartSearch();
            UpdateSearchFieldPadding();
        };
        _searchBox.TextChanged += searchTextChanged;
        _unsubscribes.Add(() => _searchBox.TextChanged -= searchTextChanged);

        TypedEventHandler<TextBox, TextCompositionStartedEventArgs> compositionStarted =
            (_, _) => _searchComposing = true;
        _searchBox.TextCompositionStarted += compositionStarted;
        _unsubscribes.Add(() => _searchBox.TextCompositionStarted -= compositionStarted);

        TypedEventHandler<TextBox, TextCompositionEndedEventArgs> compositionEnded = (_, _) =>
        {
            _searchComposing = false;
            if (!_searchActive) return;
            _searchQuery = _searchBox.Text;
            RestartSearch();
            UpdateSearchFieldPadding();
        };
        _searchBox.TextCompositionEnded += compositionEnded;
        _unsubscribes.Add(() => _searchBox.TextCompositionEnded -= compositionEnded);

        _searchBox.KeyDown += OnSearchKeyDown;
        _unsubscribes.Add(() => _searchBox.KeyDown -= OnSearchKeyDown);
        // Like Ghostty, the overlay is not dismissed just because focus moved: it stays
        // visible with its results until Esc on an empty query or the close button.

        _searchCount = new TextBlock
        {
            FontSize = Theme.FontSmall,
            Foreground = new SolidColorBrush(Theme.TextFaint()),
            HorizontalAlignment = HorizontalAlignment.Right,
            VerticalAlignment = VerticalAlignment.Center,
            TextAlignment = TextAlignment.Right,
            Margin = new Thickness(0, 0, 8, 0),
            IsHitTestVisible = false,
        };

        // macOS-style field: the counter is pinned to the trailing edge, overlaying the
        // TextBox's reserved padding.
        var searchFieldGrid = new Grid { Height = 26, VerticalAlignment = VerticalAlignment.Center };
        searchFieldGrid.Children.Add(_searchBox);
        searchFieldGrid.Children.Add(_searchCount);

        // macOS gives the text field a subtle filled surface inside the floating bar.
        _searchField = new Border
        {
            Height = 26,
            VerticalAlignment = VerticalAlignment.Center,
            CornerRadius = new CornerRadius(Theme.RadiusControl),
            Background = new SolidColorBrush(Theme.ChipHover()),
            Child = searchFieldGrid,
        };

        var searchRow = new Grid
        {
            VerticalAlignment = VerticalAlignment.Center,
            ColumnSpacing = 4,
        };
        searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        for (int i = 0; i < 3; i++)
            searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        Grid.SetColumn(_searchField, 0);
        searchRow.Children.Add(_searchField);

        ChromeButton previous = SearchButton('\uE70E', Strings.SearchPrevious, () => NavigateSearch(false));
        Grid.SetColumn(previous, 1);
        searchRow.Children.Add(previous);

        ChromeButton next = SearchButton('\uE70D', Strings.SearchNext, () => NavigateSearch(true));
        Grid.SetColumn(next, 2);
        searchRow.Children.Add(next);

        ChromeButton close = SearchButton('\uE711', Strings.SearchClose, HideSearch);
        Grid.SetColumn(close, 3);
        searchRow.Children.Add(close);

        _searchBar = new Border
        {
            HorizontalAlignment = HorizontalAlignment.Right,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 8, 40, 0),
            Padding = new Thickness(8, 5, 3, 5),
            CornerRadius = new CornerRadius(Theme.RadiusSurface),
            Background = new SolidColorBrush(Theme.PaletteTint()),
            BorderBrush = new SolidColorBrush(Theme.Stroke()),
            BorderThickness = new Thickness(1),
            Visibility = Visibility.Collapsed,
            Child = searchRow,
        };

        // Scrollbar: the stock WinUI control, as an overlay flush with the pane's right edge.
        // With padding this small there is no gutter to sit in, so it must not take layout
        // width: appearing would otherwise shrink the canvas, change the column count and
        // reflow the shell on every scroll. The resting indicator is a thin line that fits
        // inside the right padding; it only widens over the last cells while hovered, like
        // Windows Terminal. It owns the thumb sizing, the drag, the page clicks and the hover
        // treatment; this class only maps its Value to a scrollback row.
        _scrollBar = new ScrollBar
        {
            Orientation = Orientation.Vertical,
            IndicatorMode = ScrollingIndicatorMode.MouseIndicator,
            HorizontalAlignment = HorizontalAlignment.Right,
            VerticalAlignment = VerticalAlignment.Stretch,
            // Track the band the canvas draws its rows in; zero on the right so the thin
            // resting indicator sits inside the right padding rather than over a cell.
            Margin = new Thickness(0, PadTop, 0, PadBottom),
            // The terminal owns the keyboard; a focusable bar would take Tab away from it.
            IsTabStop = false,
            Visibility = Visibility.Collapsed,
        };
        RangeBaseValueChangedEventHandler scrollValueChanged = (_, _) =>
        {
            // UpdateScrollbar writes the value back from the terminal's state; that write is
            // not a user scroll and must not be echoed into the terminal.
            if (_updatingScrollbar || !_ready) return;
            _session.ScrollTo((ulong)Math.Round(_scrollBar.Value));
            if (_searchActive) _searchTimer?.Start();
        };
        _scrollBar.ValueChanged += scrollValueChanged;
        _unsubscribes.Add(() => _scrollBar.ValueChanged -= scrollValueChanged);
        // The control does not take the wheel itself, so scrolling over the bar has to reach
        // the terminal the same way it does over the surface.
        _scrollBar.PointerWheelChanged += OnPointerWheel;
        _unsubscribes.Add(() => _scrollBar.PointerWheelChanged -= OnPointerWheel);
        SizeChangedEventHandler scrollSizeChanged = (_, _) => UpdateScrollbar();
        _scrollBar.SizeChanged += scrollSizeChanged;
        _unsubscribes.Add(() => _scrollBar.SizeChanged -= scrollSizeChanged);

        // "progress-style": a hairline across the top of the surface, above the first row,
        // inside the pane's padding. Ghostty draws its OSC 9;4 report in the same place.
        _progressBar = new ProgressBar
        {
            Height = 2,
            Minimum = 0,
            Maximum = 100,
            VerticalAlignment = VerticalAlignment.Top,
            HorizontalAlignment = HorizontalAlignment.Stretch,
            Background = TransparentBrush(),
            Foreground = new SolidColorBrush(Theme.Accent()),
            IsHitTestVisible = false,
            Visibility = Visibility.Collapsed,
        };

        var faint = new SolidColorBrush(Theme.TextFaint());
        // Action glyphs stay neutral whatever terminal theme is selected; only the surface
        // brightness decides between the dark and light grey.
        var iconFaint = new SolidColorBrush(Theme.PaneIconFaint());
        // Header row: cwd on the left, pane actions on the right. It lives inside the same
        // frame as the surface so focus and rounded corners stay unified.
        var header = new DragHeader { Height = 32 };
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var info = new Grid { Margin = new Thickness(10, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
        _info = info;
        _infoInset = 0.0;
        info.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        info.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var iconSlot = new Grid { Width = 16, Height = 16 };
        _iconSlot = iconSlot;

        _shellIcon = new Image
        {
            Width = 16,
            Height = 16,
            Stretch = Stretch.Uniform,
            Visibility = Visibility.Collapsed,
        };
        iconSlot.Children.Add(_shellIcon);

        // Same OSC 7501 dot that the tab chip draws on this icon: the pane header keeps the
        // shell icon and cwd, so the program's state belongs on that corner rather than in
        // another badge.
        _iconStatusDot = new Ellipse
        {
            Width = 6,
            Height = 6,
            HorizontalAlignment = HorizontalAlignment.Right,
            VerticalAlignment = VerticalAlignment.Bottom,
            Margin = new Thickness(0, 0, -1, -1),
            Visibility = Visibility.Collapsed,
            IsHitTestVisible = false,
        };
        iconSlot.Children.Add(_iconStatusDot);
        info.Children.Add(iconSlot);

        _workingDirectory = DefaultWorkingDirectory(config);
        _pathText = new TextBlock
        {
            Text = _workingDirectory,
            FontSize = Theme.FontSmall,
            Foreground = faint,
            TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center,
            // Left instead of stretch: the block then measures to the visible text, which is
            // what the split drag area follows (a stretched block would claim the whole band).
            HorizontalAlignment = HorizontalAlignment.Left,
            Margin = new Thickness(7, 0, 0, 0),
        };
        Grid.SetColumn(_pathText, 1);
        info.Children.Add(_pathText);

        header.Children.Add(info);

        _actions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 2,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 0, 6, 0),
        };
        _actionsInset = 0.0;

        AddAction(SplitIcon(true, iconFaint, 12.0), () => Strings.SplitRight, "new_split:right", "ctrl+shift+o",
            () => OnSplitRight?.Invoke(this));
        AddAction(SplitIcon(false, iconFaint, 12.0), () => Strings.SplitDown, "new_split:down", "ctrl+shift+e",
            () => OnSplitDown?.Invoke(this));

        _zoomIcon = StyledIcon(iconFaint, 12.0);
        _zoomIcon.Data = ZoomGeometry(false, 12.0);
        _zoomButton = AddAction(_zoomIcon, () => Strings.ToggleZoom, "toggle_split_zoom", "ctrl+shift+enter",
            () => OnMaximize?.Invoke(this));
        _closeButton = AddAction(CloseIcon(iconFaint, 12.0), () => Strings.ClosePane, "close_surface", "ctrl+shift+w",
            () => OnClosePane?.Invoke(this));

        // The action buttons keep the arrow cursor: the header's move cursor stops at this
        // host, which covers the whole actions area.
        var actionHost = new CursorGrid(InputSystemCursorShape.Arrow)
        {
            VerticalAlignment = VerticalAlignment.Center,
        };
        actionHost.Children.Add(_actions);

        // OSC 7501: the program's own account of what it is doing, directly after the cwd
        // so it reads as part of the pane's title. It shares the path's column and the path
        // reserves its width, so a long cwd trims before the badge instead of under it.
        var statusBadge = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 5,
            HorizontalAlignment = HorizontalAlignment.Left,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(7, 0, 0, 0),
            IsHitTestVisible = false,
            Visibility = Visibility.Collapsed,
        };
        _statusBadge = statusBadge;
        Grid.SetColumn(statusBadge, 1);
        info.Children.Add(statusBadge);
        SizeChangedEventHandler statusSizeChanged = (_, _) => UpdateStatusBadgeLayout();
        statusBadge.SizeChanged += statusSizeChanged;
        _pathText.SizeChanged += statusSizeChanged;
        _unsubscribes.Add(() => statusBadge.SizeChanged -= statusSizeChanged);
        _unsubscribes.Add(() => _pathText.SizeChanged -= statusSizeChanged);
        _statusIcon = new FontIcon
        {
            Glyph = "\uE73E",
            FontFamily = new FontFamily("Segoe MDL2 Assets"),
            FontSize = Theme.FontSmall,
            Foreground = faint,
            VerticalAlignment = VerticalAlignment.Center,
            // Spins around its centre while the report is "working".
            RenderTransformOrigin = new Point(0.5, 0.5),
            RenderTransform = _statusIconSpin,
        };
        _statusText = new TextBlock
        {
            FontSize = Theme.FontSmall,
            FontWeight = FontWeights.SemiBold,
            Foreground = faint,
            MaxWidth = 240,
            TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center,
        };
        statusBadge.Children.Add(_statusIcon);
        statusBadge.Children.Add(_statusText);

        // Lock badge for read-only mode, at the very right edge of the header. The glyph and
        // text carry the warning colour so a blocked-input pane reads at a glance; the plate
        // stays neutral so it does not fight the terminal theme.
        var readOnlyBadge = new Border
        {
            CornerRadius = new CornerRadius(Theme.RadiusChip),
            Padding = new Thickness(6, 3, 6, 3),
            Background = new SolidColorBrush(Theme.ChipHover()),
            VerticalAlignment = VerticalAlignment.Center,
            IsHitTestVisible = false,
            Visibility = Visibility.Collapsed,
        };
        _readOnlyBadge = readOnlyBadge;
        Tips.Set(readOnlyBadge, () => Strings.ReadOnlyStatus);
        var readOnlyRow = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 4,
            VerticalAlignment = VerticalAlignment.Center,
        };
        readOnlyRow.Children.Add(new FontIcon
        {
            Glyph = "\uE72E",  // Lock
            FontFamily = new FontFamily("Segoe MDL2 Assets"),
            FontSize = Theme.FontSmall,
            Foreground = new SolidColorBrush(Theme.Warning()),
            VerticalAlignment = VerticalAlignment.Center,
        });
        readOnlyRow.Children.Add(new TextBlock
        {
            Text = Strings.ReadOnlyStatus,
            FontSize = Theme.FontSmall,
            FontWeight = FontWeights.SemiBold,
            Foreground = new SolidColorBrush(Theme.Warning()),
            VerticalAlignment = VerticalAlignment.Center,
        });
        readOnlyBadge.Child = readOnlyRow;

        var rightHost = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            VerticalAlignment = VerticalAlignment.Center,
        };
        rightHost.Children.Add(readOnlyBadge);
        rightHost.Children.Add(actionHost);
        Grid.SetColumn(rightHost, 1);
        header.Children.Add(rightHost);

        // Ghostty's split handle is the split's own title bar: grabbing the shell icon or
        // the working directory drags the pane. Only that content is the grab area, so it
        // tracks the text instead of spanning the whole band, and the rest of the header
        // keeps the plain arrow.
        _headerBar = header;
        ApplyPaneHeader();
        header.Background = TransparentBrush();
        header.PointerPressed += OnHeaderDragPressed;
        _unsubscribes.Add(() => header.PointerPressed -= OnHeaderDragPressed);
        header.PointerMoved += OnHeaderDragMoved;
        _unsubscribes.Add(() => header.PointerMoved -= OnHeaderDragMoved);
        header.PointerReleased += OnHeaderDragReleased;
        _unsubscribes.Add(() => header.PointerReleased -= OnHeaderDragReleased);
        PointerEventHandler headerExited = (_, _) =>
        {
            if (_handlePressed) return;
            _headerBar?.ShowMoveCursor(false);
        };
        header.PointerExited += headerExited;
        _unsubscribes.Add(() => header.PointerExited -= headerExited);
        header.PointerCaptureLost += OnDragCaptureLost;
        _unsubscribes.Add(() => header.PointerCaptureLost -= OnDragCaptureLost);

        _frameRoot = new Grid();
        _frameRoot.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        _frameRoot.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        _frameRoot.Children.Add(header);
        // The host owns the cursor: the canvas is a sealed Win2D control, and the pointer
        // shape for a hovered link has to be set on a class we can add ProtectedCursor to.
        _canvasHost = new CursorGrid(InputSystemCursorShape.Arrow);
        _canvasHost.Children.Add(_canvas);
        Grid.SetRow(_canvasHost, 1);
        _frameRoot.Children.Add(_canvasHost);

        // The hidden header's grab handle: three faint dots over the first rows of the grid.
        // The handle is exactly the dots and nothing else: 3 dots of 3 DIP with 5 DIP between
        // them, so only the 19x3 DIP the dots cover starts a drag and the rest of the surface
        // keeps its own input (selection, links, mouse reporting).
        var grip = new DragHeader
        {
            Width = 19,
            Height = 3,
            Margin = new Thickness(0, 3, 0, 0),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Visibility = Visibility.Collapsed,
            Background = TransparentBrush(),
        };
        var gripDots = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 5,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            IsHitTestVisible = false,
        };
        var gripBrush = new SolidColorBrush(Theme.TextFaint());
        for (int i = 0; i < 3; i++)
            gripDots.Children.Add(new Ellipse { Width = 3, Height = 3, Fill = gripBrush });
        grip.Children.Add(gripDots);
        Grid.SetRow(grip, 1);
        _frameRoot.Children.Add(grip);
        _grip = grip;
        grip.PointerPressed += OnGripDragPressed;
        _unsubscribes.Add(() => grip.PointerPressed -= OnGripDragPressed);
        grip.PointerMoved += OnGripDragMoved;
        _unsubscribes.Add(() => grip.PointerMoved -= OnGripDragMoved);
        grip.PointerReleased += OnGripDragReleased;
        _unsubscribes.Add(() => grip.PointerReleased -= OnGripDragReleased);
        grip.PointerCaptureLost += OnDragCaptureLost;
        _unsubscribes.Add(() => grip.PointerCaptureLost -= OnDragCaptureLost);
        // Built after the header's own ApplyPaneHeader ran, so settle the handle's state here.
        ApplyPaneHeader();
        Grid.SetRow(_scrollBar, 1);
        _frameRoot.Children.Add(_scrollBar);
        Grid.SetRow(_progressBar, 1);
        _frameRoot.Children.Add(_progressBar);
        Grid.SetRow(_dim, 0);
        Grid.SetRowSpan(_dim, 2);
        _frameRoot.Children.Add(_dim);
        Grid.SetRow(_underlineLayer, 1);
        _frameRoot.Children.Add(_underlineLayer);
        Grid.SetRow(_linkPreview, 1);
        _frameRoot.Children.Add(_linkPreview);
        Grid.SetRow(_searchBar, 1);
        _frameRoot.Children.Add(_searchBar);

        _frame = new Border
        {
            // Matches the content island's radius: the pane runs to the island's edges, and a
            // tighter radius would leave a crescent of island colour at every shared corner.
            CornerRadius = new CornerRadius(Theme.RadiusSurface),
            Background = new SolidColorBrush(SurfaceColor()),
            BorderThickness = new Thickness(1),
            BorderBrush = new SolidColorBrush(Theme.PaneStroke()),
            Child = _frameRoot,
        };
        _frame.PointerEntered += OnFramePointerEntered;
        _unsubscribes.Add(() => _frame.PointerEntered -= OnFramePointerEntered);
        _frame.PointerMoved += OnFramePointerMoved;
        _unsubscribes.Add(() => _frame.PointerMoved -= OnFramePointerMoved);
        _frame.PointerExited += OnFramePointerExited;
        _unsubscribes.Add(() => _frame.PointerExited -= OnFramePointerExited);

        // The hidden header's handle follows the pointer, and the canvas marks its own moves
        // handled (hover, mouse reporting), so these have to be listened to regardless.
        PointerEventHandler revealMoved = (_, args) =>
            UpdateGripReveal(args.GetCurrentPoint(_frame).Position);
        _frame.AddHandler(UIElement.PointerMovedEvent, revealMoved, true);
        _unsubscribes.Add(() => _frame.RemoveHandler(UIElement.PointerMovedEvent, revealMoved));
        PointerEventHandler revealEntered = (_, args) =>
            UpdateGripReveal(args.GetCurrentPoint(_frame).Position);
        _frame.AddHandler(UIElement.PointerEnteredEvent, revealEntered, true);
        _unsubscribes.Add(() => _frame.RemoveHandler(UIElement.PointerEnteredEvent, revealEntered));
        PointerEventHandler revealExited = (_, _) => UpdateGripReveal(null);
        _frame.AddHandler(UIElement.PointerExitedEvent, revealExited, true);
        _unsubscribes.Add(() => _frame.RemoveHandler(UIElement.PointerExitedEvent, revealExited));

        _host = new ContentControl
        {
            IsTabStop = true,
            Padding = new Thickness(0),
            BorderThickness = new Thickness(0),
            HorizontalContentAlignment = HorizontalAlignment.Stretch,
            VerticalContentAlignment = VerticalAlignment.Stretch,
            Background = new SolidColorBrush(Color.FromArgb(0, 0, 0, 0)),
            Content = _frame,
        };
        _visual.Children.Add(_host);

        // Subscribe before the config lands: a cached background image is handed over
        // synchronously, and the pane still has to repaint once it is ready.
        _renderer.NeedsRedraw += Redraw;
        _renderer.ApplyConfig(config);
        SyncBackdrop();
        // Shaders compile in the background, so the chain may arrive after ApplyConfig.
        _renderer.ShadersChanged += OnShadersChanged;

        _canvas.PointerWheelChanged += OnPointerWheel;
        _unsubscribes.Add(() => _canvas.PointerWheelChanged -= OnPointerWheel);
        _canvas.PointerPressed += OnPointerPressed;
        _unsubscribes.Add(() => _canvas.PointerPressed -= OnPointerPressed);
        _canvas.PointerMoved += OnPointerMoved;
        _unsubscribes.Add(() => _canvas.PointerMoved -= OnPointerMoved);
        _canvas.PointerReleased += OnPointerReleased;
        _unsubscribes.Add(() => _canvas.PointerReleased -= OnPointerReleased);
        PointerEventHandler canvasCaptureLost = (_, _) =>
        {
            _selecting = false;
            StopSelectionScroll();
        };
        _canvas.PointerCaptureLost += canvasCaptureLost;
        _unsubscribes.Add(() => _canvas.PointerCaptureLost -= canvasCaptureLost);
        PointerEventHandler canvasEntered = (_, _) => _pointerInside = true;
        _canvas.PointerEntered += canvasEntered;
        _unsubscribes.Add(() => _canvas.PointerEntered -= canvasEntered);
        PointerEventHandler canvasExited = (_, _) =>
        {
            _pointerInside = false;
            SetHoverUrl(null);
            ShowPointer();
        };
        _canvas.PointerExited += canvasExited;
        _unsubscribes.Add(() => _canvas.PointerExited -= canvasExited);
        SizeChangedEventHandler canvasSizeChanged = (_, _) => Diag.Guard("pane.layout", () =>
        {
            // Starting the shell before the canvas has its real size creates the
            // pseudoconsole at the 80x24 seed. The later resize can lose the race with
            // the shell's console initialization, which leaves the session at 80 columns
            // and a blank band on the right.
            if (_loaded && !_ready) TryStart();
            else Layout();
        });
        _canvas.SizeChanged += canvasSizeChanged;
        _unsubscribes.Add(() => _canvas.SizeChanged -= canvasSizeChanged);
        RoutedEventHandler canvasLoaded = (_, _) => Diag.Guard("pane.start", () =>
        {
            HookXamlRoot();
            _loaded = true;
            TryStart();
        });
        _canvas.Loaded += canvasLoaded;
        _unsubscribes.Add(() => _canvas.Loaded -= canvasLoaded);

        if (_dispatcher is not null)
        {
            // Each timer is captured in a local for the matching unsubscribe: Close() detaches
            // after the fields are cleared, so a closure over _blinkTimer and friends would
            // either miss or need Close() to keep a fragile ordering.
            DispatcherQueueTimer blinkTimer = _dispatcher.CreateTimer();
            _blinkTimer = blinkTimer;
            blinkTimer.Interval = TimeSpan.FromMilliseconds(530);
            TypedEventHandler<DispatcherQueueTimer, object> blinkTick = (_, _) => Diag.Guard("pane.blink", () =>
            {
                _cursorOn = !_cursorOn;
                Redraw();
            });
            blinkTimer.Tick += blinkTick;
            _unsubscribes.Add(() => blinkTimer.Tick -= blinkTick);
            // Started by SetFocused(true): an unfocused pane keeps a steady caret.

            DispatcherQueueTimer searchTimer = _dispatcher.CreateTimer();
            _searchTimer = searchTimer;
            searchTimer.Interval = TimeSpan.FromMilliseconds(25);
            TypedEventHandler<DispatcherQueueTimer, object> searchTick = (_, _) => Diag.Guard("pane.search", StepSearch);
            searchTimer.Tick += searchTick;
            _unsubscribes.Add(() => searchTimer.Tick -= searchTick);

            // One-shot chain for Kitty animations: each draw asks the library when the next
            // frame is due, and the timer brings the pane back at that time.
            DispatcherQueueTimer imageTimer = _dispatcher.CreateTimer();
            _imageTimer = imageTimer;
            imageTimer.IsRepeating = false;
            TypedEventHandler<DispatcherQueueTimer, object> imageTick = (_, _) => Diag.Guard("pane.image", () =>
            {
                if (!_closed) Redraw();
            });
            imageTimer.Tick += imageTick;
            _unsubscribes.Add(() => imageTimer.Tick -= imageTick);

            // "custom-shader-animation": a fixed frame cadence for iTime-driven shaders.
            DispatcherQueueTimer shaderTimer = _dispatcher.CreateTimer();
            _shaderTimer = shaderTimer;
            shaderTimer.Interval = TimeSpan.FromMilliseconds(16);
            shaderTimer.IsRepeating = true;
            TypedEventHandler<DispatcherQueueTimer, object> shaderTick = (_, _) => Diag.Guard("pane.shader", () =>
            {
                if (!_closed) Redraw();
            });
            shaderTimer.Tick += shaderTick;
            _unsubscribes.Add(() => shaderTimer.Tick -= shaderTick);

            // The injected PowerShell shell integration reports its location over OSC 7
            // (see Term/ShellIntegration.cs); cmd.exe has no such report, so the shell
            // process itself is polled as the fallback and mirrored in the header.
            DispatcherQueueTimer cwdTimer = _dispatcher.CreateTimer();
            _cwdTimer = cwdTimer;
            cwdTimer.Interval = TimeSpan.FromMilliseconds(300);
            TypedEventHandler<DispatcherQueueTimer, object> cwdTick = (_, _) => Diag.Guard("pane.cwd", UpdateLocation);
            cwdTimer.Tick += cwdTick;
            _unsubscribes.Add(() => cwdTimer.Tick -= cwdTick);

            // "selection auto-scroll": while the left button drags past the top or bottom
            // edge, the viewport follows so the selection can extend into the scrollback.
            DispatcherQueueTimer selectScrollTimer = _dispatcher.CreateTimer();
            _selectScrollTimer = selectScrollTimer;
            selectScrollTimer.Interval = TimeSpan.FromMilliseconds(40);
            TypedEventHandler<DispatcherQueueTimer, object> selectScrollTick = (_, _) => Diag.Guard("pane.selectscroll", StepSelectionScroll);
            selectScrollTimer.Tick += selectScrollTick;
            _unsubscribes.Add(() => selectScrollTimer.Tick -= selectScrollTick);
        }

        UpdateShaderAnimation();
        ApplyFocusState();

        // A background tab's shell is started only when the tab is opened, but its chip still
        // needs the shell icon, so resolve it from the configured command right away.
        UpdateShellIcon();
    }

    public FrameworkElement Visual => _visual;

    /// <summary>The pane's own content, pinned inside <see cref="Visual"/> during a close.</summary>
    internal FrameworkElement PaneContent => _host;

    /// <summary>Icon of the shell this pane spawned, shared with the tab chip.</summary>
    public ImageSource? ShellIconSource =>
        _shellIconSource ?? (_shellIconPath.Length > 0 ? ShellIcon.TryGetCached(_shellIconPath) : null);

    public CellMetrics CellMetricsDip => _renderer.CellMetrics;
    public int Columns => _cols;
    public int Rows => _rows;

    /// <summary>True once a real layout pass has produced a grid, not the 80x24 seed.</summary>
    public bool LaidOut { get; private set; }

    private static string DefaultWorkingDirectory(Config config)
    {
        if (!string.IsNullOrEmpty(config.WorkingDirectory)) return config.WorkingDirectory;
        string profile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        return profile.Length > 0 ? profile : "~";
    }

    // ---------------- pane header ----------------

    /// <summary>
    /// Turns the header into a grab bar (or not). The workspace decides, so the policy lives
    /// with the "drag-handle" option and the tab's split count; with dragging off the header
    /// behaves like ordinary chrome again.
    /// </summary>
    /// <summary>The header band, for the workspace's caption drag.</summary>
    internal FrameworkElement? HeaderElement => _headerBar;

    /// <summary>
    /// "pane-header": hiding the band collapses it, so the grid fills the frame from the
    /// top edge and the header actions travel with it.
    /// </summary>
    public void ApplyPaneHeader()
    {
        if (_headerBar is null) return;
        bool hidden = _config.PaneHeader == "hidden";
        _headerBar.Visibility = hidden
            ? Visibility.Collapsed
            : Visibility.Visible;
        ApplyGrip(hidden);
    }

    /// <summary>
    /// The grip only means something with the band hidden, the pane draggable, and the
    /// pointer in the hover band Ghostty reveals the handle from. While a press is held the
    /// handle stays up: hiding it would drop the drag's pointer capture.
    /// </summary>
    private void ApplyGrip(bool headerHidden)
    {
        if (_grip is null) return;
        bool show = headerHidden && _dragEnabled && (_gripRevealed || _handlePressed);
        _grip.Visibility = show ? Visibility.Visible : Visibility.Collapsed;
        _grip.ShowMoveCursor(show);
    }

    /// <summary>
    /// Ghostty's reveal band: the top 20% of the pane, but never less than the handle's own
    /// 12 DIP, so a short split still has a band to aim at (SurfaceGrabHandle.swift).
    /// </summary>
    private double GripRevealHeight() =>
        Math.Min(_frame.ActualHeight, Math.Max(12.0, _frame.ActualHeight * 0.20));

    /// <summary>
    /// Reveals or hides the grab handle for the pointer's place in the pane. A null position
    /// means the pointer left the pane. Skipped while a drag is being pressed so the captured
    /// handle cannot collapse under the drag.
    /// </summary>
    private void UpdateGripReveal(Point? position)
    {
        if (_handlePressed) return;

        bool inside = position is { } point && point.Y <= GripRevealHeight();
        if (inside == _gripRevealed) return;
        _gripRevealed = inside;
        ApplyGrip(_config.PaneHeader == "hidden");
    }

    /// <summary>Applies a live "pane-header" change to this pane's own config copy.</summary>
    public void SetPaneHeader(string value)
    {
        _config.PaneHeader = value;
        ApplyPaneHeader();
    }

    /// <summary>
    /// The empty part of the header band in its own coordinates: after the split grab content
    /// (the icon and the cwd) and before the action buttons. The workspace puts the native drag
    /// bar there, so a press in that gap moves the window the way a title bar does.
    /// </summary>
    internal Rect HeaderDragGap()
    {
        // A collapsed band has no gap. Its ActualWidth/Height can still hold the last arranged
        // size, which would otherwise place a native drag bar over the pane's first rows --
        // on top of the hidden header's grab handle.
        if (_headerBar is not { Visibility: Visibility.Visible } ||
            _actions is null || _iconSlot is null || _pathText is null)
        {
            return Rect.Empty;
        }

        Rect icon = DragBounds(_iconSlot);
        Rect text = DragBounds(_pathText);
        Rect actions = DragBounds(_actions);
        double left = Math.Max(icon.Right, text.Right) + 6.0;
        // An unfocused pane hides its action buttons; the strip then runs to the header edge.
        double right = actions.Width > 0 ? actions.X - 6.0 : _headerBar.ActualWidth - 6.0;
        return new Rect(left, 0, Math.Max(0.0, right - left), _headerBar.ActualHeight);
    }

    public void SetDragEnabled(bool enabled)
    {
        _dragEnabled = enabled;
        if (!enabled) _headerBar?.ShowMoveCursor(false);
        ApplyGrip(_config.PaneHeader == "hidden");
    }

    /// <summary>
    /// Returns the pane's icon buttons to rest when the window is deactivated: the pointer
    /// never leaves them, so no PointerExited is raised and the chip under it would stay lit.
    /// </summary>
    public void ClearHover()
    {
        foreach (ActionVisual action in _actionVisuals) action.Button.ClearHover();
        foreach (ChromeButton button in _searchButtons) button.ClearHover();
    }

    /// <summary>Clears the pane buttons whose hover the pointer has already left.</summary>
    public void ClearHoverOutside(Point pointInRoot, UIElement root)
    {
        foreach (ActionVisual action in _actionVisuals) action.Button.ClearHoverOutside(pointInRoot, root);
        foreach (ChromeButton button in _searchButtons) button.ClearHoverOutside(pointInRoot, root);
    }


    /// <summary>
    /// The grab area is the icon and the cwd text, not the whole header band: the text
    /// block measures to its visible glyphs, so a longer path widens it and a shorter one
    /// shrinks it. A little padding makes the thin glyph line easier to hit.
    /// </summary>
    private bool IsOverDragContent(Point position)
    {
        if (_headerBar is null || _pathText is null || _iconSlot is null) return false;

        Rect icon = DragBounds(_iconSlot);
        Rect text = DragBounds(_pathText);
        double left = Math.Min(icon.X, text.X) - 4.0;
        double top = Math.Min(icon.Y, text.Y) - 4.0;
        double right = Math.Max(icon.Right, text.Right) + 4.0;
        double bottom = Math.Max(icon.Bottom, text.Bottom) + 4.0;
        return new Rect(left, top, Math.Max(0.0, right - left), Math.Max(0.0, bottom - top))
            .Contains(position);
    }

    private Rect DragBounds(FrameworkElement element)
    {
        Point origin = element.TransformToVisual(_headerBar!).TransformPoint(new Point(0, 0));
        return new Rect(origin.X, origin.Y, element.ActualWidth, element.ActualHeight);
    }

    private void ShowDragCursor(Point position) =>
        _headerBar?.ShowMoveCursor(_dragEnabled && IsOverDragContent(position));

    private void OnHeaderDragPressed(object sender, PointerRoutedEventArgs args)
    {
        DismissMenusForDragPress();
        BeginPaneDrag(_headerBar, args, overContentOnly: true);
    }

    private void OnGripDragPressed(object sender, PointerRoutedEventArgs args)
    {
        DismissMenusForDragPress();
        BeginPaneDrag(_grip, args, overContentOnly: false);
    }

    /// <summary>
    /// A press that starts a pane drag is consumed and takes the pointer, so a flyout that was
    /// open never gets its light dismiss. Close the pane's own menu and let the workspace close
    /// its tab and chrome menus.
    /// </summary>
    private void DismissMenusForDragPress()
    {
        HideContextMenu();
        OnDismissFlyouts?.Invoke();
    }

    /// <summary>Starts a pane drag from the header band or from the hidden header's grip.</summary>
    private void BeginPaneDrag(FrameworkElement? bar, PointerRoutedEventArgs args, bool overContentOnly)
    {
        if (!_dragEnabled || bar is null) return;

        PointerPoint point = args.GetCurrentPoint(bar);
        // Right and middle presses belong to the shell (context menu, paste).
        if (point.Properties.IsRightButtonPressed || point.Properties.IsMiddleButtonPressed) return;
        // On the band only the icon and the path drag; the grip is drag content itself.
        if (overContentOnly && !IsOverDragContent(point.Position)) return;

        // Swallow the press so it cannot start a selection, then take the focus the way a
        // click on the pane would before the drag can begin.
        args.Handled = true;
        OnFocus?.Invoke(this);
        if (bar is DragHeader drag) drag.ShowMoveCursor(true);
        _dragBar = bar;
        _handlePressed = true;
        _handleDragging = false;
        _handlePressPoint = args.GetCurrentPoint(_host).Position;
        bar.CapturePointer(args.Pointer);
    }

    private void OnHeaderDragMoved(object sender, PointerRoutedEventArgs args)
    {
        if (!_handlePressed)
        {
            // Hovering only: the move cursor follows the content, so it changes width with
            // the path under a live pointer (cd, OSC 7, and so on).
            if (_headerBar is not null) ShowDragCursor(args.GetCurrentPoint(_headerBar).Position);
            return;
        }
        ContinuePaneDrag(args);
    }

    private void OnGripDragMoved(object sender, PointerRoutedEventArgs args)
    {
        if (_handlePressed) ContinuePaneDrag(args);
    }

    private void ContinuePaneDrag(PointerRoutedEventArgs args)
    {
        args.Handled = true;

        Point position = args.GetCurrentPoint(_host).Position;
        if (!_handleDragging)
        {
            double dx = position.X - _handlePressPoint.X;
            double dy = position.Y - _handlePressPoint.Y;
            // Button-sized slop, so a click on the header does not flick the pane around.
            if (dx * dx + dy * dy < 16.0) return;
            _handleDragging = true;
            OnDragHandleStart?.Invoke(this);
        }
        OnDragHandleMove?.Invoke(this, position);
    }

    private void OnHeaderDragReleased(object sender, PointerRoutedEventArgs args) => EndPaneDrag(args);

    private void OnGripDragReleased(object sender, PointerRoutedEventArgs args) => EndPaneDrag(args);

    private void EndPaneDrag(PointerRoutedEventArgs args)
    {
        if (!_handlePressed || _dragBar is null) return;
        args.Handled = true;

        bool dragging = _handleDragging;
        _handlePressed = false;
        _handleDragging = false;
        FrameworkElement bar = _dragBar;
        _dragBar = null;
        // Release before the drop: the workspace re-parents this pane, and a capture held
        // across that surgery would be lost anyway.
        bar.ReleasePointerCapture(args.Pointer);
        if (bar is DragHeader drag) drag.ShowMoveCursor(bar == _grip && _dragEnabled);
        // The pointer may have left the reveal band while the press held the handle up.
        UpdateGripReveal(args.GetCurrentPoint(_frame).Position);
        if (dragging) OnDragHandleDrop?.Invoke(this);
    }

    private void OnDragCaptureLost(object sender, PointerRoutedEventArgs args)
    {
        _dragBar = null;
        _handlePressed = false;
        if (!_handleDragging) return;
        _handleDragging = false;
        OnDragHandleCancel?.Invoke(this);
    }

    /// <summary>
    /// Takes the window's bindings, which the action tooltips read when they open. The
    /// instance is shared read-only, so a keybind edit shows up without repainting the pane.
    /// </summary>
    internal void ApplyKeybinds(Keybinds keybinds)
    {
        _keybinds = keybinds;
    }

    private ChromeButton AddAction(Path icon, Func<string> tip, string actionId, string shortcut, Action handler)
    {
        var button = new ChromeButton(icon, 24, 24, new CornerRadius(Theme.RadiusControl));
        // The pane's own palette: hover lifts the icon, which follows the terminal surface
        // rather than the window chrome.
        button.SetColors(Theme.PaneIconFaint, Theme.PaneIconStrong, hoverFill: Theme.ChipHover);

        // Hover tooltip: the action and the keys it is bound to, read live when it opens.
        var (tipTitle, _) = Tips.Set(button, tip(), () => _keybinds.Label(actionId, shortcut));
        button.SetAccessibleName(tip());

        RoutedEventHandler actionClick = (_, _) =>
        {
            OnFocus?.Invoke(this);
            handler();
        };
        button.Click += actionClick;
        _unsubscribes.Add(() => button.Click -= actionClick);

        _actions!.Children.Add(button);
        _actionVisuals.Add(new ActionVisual
        {
            Button = button,
            TipTitle = tipTitle,
            Tip = tip,
        });
        return button;
    }

    /// <summary>Small icon button used by the find bar (previous, next, close).</summary>
    private ChromeButton SearchButton(char glyph, string name, Action handler)
    {
        var icon = new FontIcon
        {
            Glyph = glyph.ToString(),
            FontFamily = new FontFamily("Segoe MDL2 Assets"),
            FontSize = Theme.FontSmall,
        };
        var button = new ChromeButton(icon, 24, 24, new CornerRadius(Theme.RadiusChip));
        // Same treatment as the pane's header icon buttons: neutral chrome icons that follow
        // the window's brightness, not the terminal theme's colours.
        button.SetColors(Theme.PaneIconFaint, Theme.PaneIconStrong, hoverFill: Theme.ChipHover);
        button.SetAccessibleName(name);
        _searchButtons.Add(button);
        RoutedEventHandler searchButtonClick = (_, _) => handler();
        button.Click += searchButtonClick;
        _unsubscribes.Add(() => button.Click -= searchButtonClick);
        return button;
    }

    // ---------------- program status (OSC 7501) ----------------

    /// <summary>The OSC 7501 report to show, or null when the program reported nothing.</summary>
    public ProgramStatusInfo? ProgramStatus => _session?.ProgramStatus;

    /// <summary>Raised when the visible OSC 7501 report changed, so tab chips can follow.</summary>
    public Action<TerminalPane>? OnProgramStatusChanged;

    /// <summary>Raised when an OSC 7501 record reports blocked, done or error, if enabled.</summary>
    public Action<TerminalPane, ProgramStatusInfo>? OnProgramAttention;

    /// <summary>
    /// Draws the reported program state in the header as a short state name, with the
    /// program's own completion percentage while it works. What the program is doing in
    /// detail belongs to the program, not to a header that must stay one glance wide.
    /// An idle program shows nothing.
    /// </summary>
    private void UpdateStatusBadge()
    {
        if (_statusBadge is null || _statusIcon is null || _statusText is null) return;

        ProgramStatusInfo? reported = _session?.ProgramStatus;
        if (reported is not { } status || status.State == ProgramState.Idle)
        {
            _statusBadge.Visibility = Visibility.Collapsed;
            if (_iconStatusDot is not null) _iconStatusDot.Visibility = Visibility.Collapsed;
            SetStatusSpin(false);
            UpdateStatusBadgeLayout();
            return;
        }

        if (_iconStatusDot is not null)
        {
            _iconStatusDot.Visibility = Visibility.Visible;
            _iconStatusDot.Fill = new SolidColorBrush(Theme.ProgramStatusColor(status.State));
        }

        string text = status.State switch
        {
            ProgramState.Working => status.Progress >= 0
                ? $"{Strings.ProgramStatusWorking} {status.Progress}%"
                : Strings.ProgramStatusWorking,
            ProgramState.Blocked => Strings.ProgramStatusBlocked,
            ProgramState.Error => Strings.ProgramStatusFailed,
            _ => Strings.ProgramStatusDone,
        };

        _statusBadge.Visibility = Visibility.Visible;
        _statusIcon.Glyph = StatusGlyph(status.State);
        _statusIcon.Foreground = new SolidColorBrush(Theme.ProgramStatusColor(status.State));
        _statusText.Text = text;
        _statusText.Foreground = new SolidColorBrush(Theme.ProgramStatusColor(status.State));
        _statusText.Visibility = Visibility.Visible;
        SetStatusSpin(status.State == ProgramState.Working);
        UpdateStatusBadgeLayout();
    }

    /// <summary>
    /// Keeps the status badge just past the cwd text. Both share one grid cell; the path
    /// reserves the badge's width on its right margin so a long path trims instead of
    /// running underneath it.
    /// </summary>
    private void UpdateStatusBadgeLayout()
    {
        if (_statusBadge is null || _pathText is null) return;
        bool shown = _statusBadge.Visibility == Visibility.Visible;
        double reserve = shown ? _statusBadge.ActualWidth + StatusBadgeGap : 0.0;
        Thickness pathMargin = _pathText.Margin;
        if (Math.Abs(pathMargin.Right - reserve) > 0.01)
            _pathText.Margin = new Thickness(pathMargin.Left, pathMargin.Top, reserve, pathMargin.Bottom);
        if (!shown) return;
        double left = pathMargin.Left + _pathText.ActualWidth + StatusBadgeGap;
        Thickness badgeMargin = _statusBadge.Margin;
        if (Math.Abs(badgeMargin.Left - left) > 0.01)
            _statusBadge.Margin = new Thickness(left, badgeMargin.Top, badgeMargin.Right, badgeMargin.Bottom);
    }

    /// <summary>Runs the status icon's spin only while the report says work is in progress.</summary>
    private void SetStatusSpin(bool spin)
    {
        if (spin == _statusSpinning) return;
        _statusSpinning = spin;
        if (spin)
        {
            _statusSpin ??= BuildStatusSpin();
            _statusSpin.Begin();
            return;
        }

        _statusSpin?.Stop();
        _statusIconSpin.Angle = 0;
    }

    private Storyboard BuildStatusSpin()
    {
        var turn = new DoubleAnimation
        {
            From = 0,
            To = 360,
            Duration = new Duration(TimeSpan.FromSeconds(1.1)),
            RepeatBehavior = RepeatBehavior.Forever,
            // A render-transform animation runs on the UI thread; without this flag the
            // storyboard silently declines to animate it.
            EnableDependentAnimation = true,
        };
        Storyboard.SetTarget(turn, _statusIconSpin);
        Storyboard.SetTargetProperty(turn, "Angle");

        var storyboard = new Storyboard();
        storyboard.Children.Add(turn);
        return storyboard;
    }

    private void UpdateReadOnlyBadge()
    {
        if (_readOnlyBadge is null) return;

        _readOnlyBadge.Visibility = _readOnly ? Visibility.Visible : Visibility.Collapsed;
        _readOnlyBadge.Background = new SolidColorBrush(Theme.ChipHover());
        if (_readOnlyBadge.Child is StackPanel row)
        {
            Brush brush = new SolidColorBrush(Theme.Warning());
            foreach (UIElement child in row.Children)
            {
                if (child is FontIcon icon) icon.Foreground = brush;
                else if (child is TextBlock text) text.Foreground = brush;
            }
        }
    }

    private static string StatusGlyph(ProgramState state) => state switch
    {
        ProgramState.Working => "\uE895",  // Sync
        ProgramState.Blocked => "\uE72E",  // Lock
        ProgramState.Error => "\uE783",    // Error
        ProgramState.Done => "\uE73E",     // CheckMark
        _ => "\uE946",                     // Info
    };

    // ---------------- lifecycle ----------------

    /// <summary>
    /// Starts the shell only once the canvas has a real size. The pseudoconsole is then
    /// created at the final grid size instead of the 80x24 seed, so the shell never
    /// initializes its console at the wrong width.
    /// </summary>
    private void TryStart()
    {
        if (_ready || !_loaded) return;
        if (_canvas.ActualWidth < 2 || _canvas.ActualHeight < 2) return;
        Start();
    }

    public void Start()
    {
        // A closed pane has _ready cleared, so without the _closed half of this test a late
        // Loaded callback would wire a session that Close() is about to dispose.
        if (_closed || _ready) return;

        WireSession();
        BeginSession();

        // Policies have to be in place before the shell can print an OSC 52 sequence.
        ApplyClipboardSettings();

        // A restored pane already holds the saved output; the divider goes below it and the
        // new shell inherits that cursor (TerminalSession.Start), so its prompt lands under
        // the history with nothing replayed from this side.
        if (_session.Restored)
            _session.PrepareRestored(_cols, _rows, PhysicalCellMetrics(), _restoreBanner ?? string.Empty);

        _session.Start(_config.Command, _config.WorkingDirectory, _cols, _rows, PhysicalCellMetrics(),
            _config.ExtraEnvironment, _config.TermVariable, _config.Input,
            _config.ShellIntegration, _config.ShellFeatures);
        _cwdTimer?.Start();
        UpdateShellIcon();
        UpdateLocation();
        Redraw();

        // Loaded can fire before the canvas is arranged (a cold start, or a window that is
        // still hidden), so the Layout above may have no size to work with and the grid
        // stays at the 80x24 seed. One dispatcher turn later the arrange has finished; lay
        // out once more so the shell always gets the real column count.
        _dispatcher?.TryEnqueue(() => Diag.Guard("pane.layout", () => Layout()));
    }

    /// <summary>
    /// Re-attaches a session that is already running: a tab moved to another window keeps
    /// its shell, scrollback and working directory instead of starting a new process.
    /// </summary>
    internal void AdoptSession(TerminalSession session)
    {
        if (_ready) return;

        // The placeholder session made by the constructor is not needed.
        _session.Dispose();
        _session = session;
        _session.SetScrollbackLimit(_config.ScrollbackLimit);
        _session.SetScrollbackLimitLines(_config.ScrollbackLimitLines);
        _session.SetTitleReport(_config.TitleReport);
        _session.SetEnquiryResponse(_config.EnquiryResponse);
        _session.SetOscColorReportFormat(_config.OscColorReportFormat);
        _session.SetXtChecksumExtension(_config.XtChecksumExtension);
        _session.SetXtChecksumReport(_config.XtChecksumReport);

        WireSession();
        BeginSession();

        ApplyClipboardSettings();
        // Output that arrived while the pane was detached is still in the session's buffer.
        _session.FlushPending();
        _cwdTimer?.Start();
        UpdateShellIcon();
        UpdateLocation();
        ApplyTheme();
        _dispatcher?.TryEnqueue(() => Diag.Guard("pane.layout", () => Layout()));
    }

    /// <summary>
    /// Hands the running session over without stopping the shell. Close() afterwards only
    /// tears down this pane's timers and canvas hooks, so the new owner keeps the process.
    /// </summary>
    internal TerminalSession ReleaseSession()
    {
        TerminalSession session = _session;
        _sessionReleased = true;
        session.Post = null;
        session.OnUpdate = null;
        session.OnOutput = null;
        session.OnBell = null;
        session.OnCommandFinished = null;
        session.OnProgress = null;
        session.OnProgramStatus = null;
        session.OnProgramAttention = null;
        session.OnDesktopNotification = null;
        session.OnResizeWindow = null;
        session.OnExit = null;
        session.OnTitle = null;
        return session;
    }

    /// <summary>This pane's config snapshot, carried along when the pane moves windows.</summary>
    internal Config ConfigSnapshot()
    {
        var copy = new Config();
        copy.CopyFrom(_config);
        return copy;
    }

    /// <summary>The dispatcher and draw plumbing both the fresh and the adopted session need.</summary>
    private void BeginSession()
    {
        _ready = true;
        HookDraw();
        Layout();
    }

    private void WireSession()
    {
        _session.Post = action =>
        {
            if (_dispatcher is null) return;
            _dispatcher.TryEnqueue(() => action());
        };
        _session.OnUpdate = ScheduleRedraw;
        _session.OnOutput = () =>
        {
            // New content is a buffer mutation, so the caret gets a fresh blink cycle.
            _blinkPhaseReset = true;
            if (_config.ScrollToBottomOutput) _session.ScrollToBottom();
            // New output can add or remove matches; let the incremental scan catch up.
            if (_searchActive) _searchTimer?.Start();
        };
        _session.OnTitle = value =>
        {
            if (string.IsNullOrEmpty(value)) return;
            // The console host sometimes reports its own executable path as the title;
            // that is not a useful tab title.
            string lower = value.ToLowerInvariant();
            if (lower.Length > 4 && lower.EndsWith(".exe", StringComparison.Ordinal) &&
                value.IndexOfAny(new[] { '\\', '/' }) >= 0)
            {
                return;
            }
            _baseTitle = value;
            if (_titleOverride is not null) return;
            Title = _bellTitle ? BellTitlePrefix + value : value;
            OnTitle?.Invoke(this);
        };
        _session.OnBell = RingBell;
        _session.OnCommandFinished = (exit, duration) => OnCommandFinished?.Invoke(this, exit, duration);
        _session.OnProgress = OnProgressReported;
        _session.OnDesktopNotification = (title, body) =>
        {
            if (_config.DesktopNotifications) OnDesktopNotification?.Invoke(this, title, body);
        };
        _session.OnResizeWindow = (rows, columns) =>
        {
            // "vt-window-resize-allowed": off by default, like Ghostty. Resizing re-lays out
            // the pane, which resizes the terminal; defer so that work never runs inside the
            // VT write that produced this request.
            if (!_config.VtWindowResizeAllowed) return;
            if (_dispatcher is null) return;
            _dispatcher.TryEnqueue(() => Diag.Guard("pane.resize_window",
                () => OnResizeWindow?.Invoke(this, rows, columns)));
        };
        _session.OnProgramStatus = () =>
        {
            UpdateStatusBadge();
            OnProgramStatusChanged?.Invoke(this);
        };
        _session.OnProgramAttention = status =>
        {
            bool enabled = status.State switch
            {
                ProgramState.Blocked => _config.NotifyOnProgramBlock,
                ProgramState.Done => _config.NotifyOnProgramDone,
                ProgramState.Error => _config.NotifyOnProgramFail,
                _ => false,
            };
            if (enabled) OnProgramAttention?.Invoke(this, status);
        };
        _session.OnExit = () =>
        {
            // A restored pane can still run something that ends right away: a saved command
            // whose script survived the pre-check but fails, or a missing executable in a
            // form the check does not parse. Hold the pane so a possible last tab does not
            // take the window down before the exit can be read.
            if (Restored && _session.Runtime < RestoredExitHold)
            {
                ShowRestoredExitNotice(_session.ExitCode, _session.Runtime);
                HoldingAfterExit = true;
                return;
            }

            // "abnormal-command-exit-runtime": a process that dies within the threshold with a
            // bad exit code keeps its surface and says so, instead of vanishing before the
            // message can be read.
            if (_config.IsAbnormalExit(_session.ExitCode, _session.Runtime))
            {
                ShowExitNotice(_session.ExitCode, _session.Runtime);
                HoldingAfterExit = true;
                return;
            }

            // wait-after-command keeps the surface (and its scrollback) open after the shell exits.
            if (_config.WaitAfterCommand)
            {
                HoldingAfterExit = true;
                return;
            }

            OnExit?.Invoke(this);
        };
    }

    /// <summary>
    /// Prints the abnormal-exit line into the surface. The shell is gone, so the line goes
    /// through the terminal, not the pty; the pane then holds until a key or click arrives.
    /// </summary>
    private void ShowExitNotice(int exitCode, TimeSpan runtime) =>
        WriteExitNotice(Strings.AbnormalExit, exitCode, runtime);

    /// <summary>Prints the line a restored pane shows when its saved command ends at once.</summary>
    private void ShowRestoredExitNotice(int exitCode, TimeSpan runtime) =>
        WriteExitNotice(Strings.RestoredExit, exitCode, runtime);

    private void WriteExitNotice(string template, int exitCode, TimeSpan runtime)
    {
        string duration = runtime.TotalMilliseconds < 1000
            ? $"{runtime.TotalMilliseconds:0} ms"
            : $"{runtime.TotalSeconds:0.0} s";
        string text = string.Format(CultureInfo.InvariantCulture, template, exitCode, duration);
        _session.WriteNotice($"\r\n\u001b[1;31m{text}\u001b[0m\r\n");
    }

    /// <summary>Closes a surface that was held open after its shell exited.</summary>
    public void CloseFromHold()
    {
        if (!HoldingAfterExit) return;
        HoldingAfterExit = false;
        OnExit?.Invoke(this);
    }

    public void Close()
    {
        if (!_ready && _session is null) return;
        // Closing a tab and closing the split inside it can both reach the same pane; the
        // shell behind it must go exactly once.
        if (_closed) return;
        _closed = true;
        _ready = false;
        _layoutSuspended = 0;
        ShowPointer();
        ClearSentKeys();

        // A menu still up would otherwise keep the pane reachable through its item handlers,
        // and those would fire into a session that is about to be disposed.
        HideContextMenu();

        // The canvas pointer handlers come off with the rest of _unsubscribes in Close().
        UnhookDraw();

        // Win2D registers every control with the shared device and only RemoveFromVisualTree
        // drops that registration; without it native code keeps the control, and through it
        // this pane, alive. The element leaves the visual tree right after Close returns, so
        // the call is posted instead of run inside the caller's tree surgery.
        if (_dispatcher is not null)
        {
            CanvasControl canvas = _canvas;
            _dispatcher.TryEnqueue(() => Diag.Guard("pane.canvas", () => canvas.RemoveFromVisualTree()));
        }
        _renderer.NeedsRedraw -= Redraw;
        _renderer.ShadersChanged -= OnShadersChanged;

        if (_hookedRoot is not null)
        {
            _hookedRoot.Changed -= OnXamlRootChanged;
            _hookedRoot = null;
        }

        _cwdTimer?.Stop();
        _cwdTimer = null;
        _searchTimer?.Stop();
        _searchTimer = null;
        _searchActive = false;
        _imageTimer?.Stop();
        _imageTimer = null;
        _shaderTimer?.Stop();
        _shaderTimer = null;
        _renderer.SetSearchSpans(null);
        _renderer.Dispose();
        _blinkTimer?.Stop();
        _blinkTimer = null;
        StopSelectionScroll();
        _selectScrollTimer = null;

        _session.OnUpdate = null;
        _session.OnBell = null;
        _session.OnCommandFinished = null;
        _session.OnProgress = null;
        _session.OnProgramStatus = null;
        _session.OnProgramAttention = null;
        _session.OnDesktopNotification = null;
        _session.OnResizeWindow = null;
        _session.OnExit = null;
        _session.OnTitle = null;

        if (!_sessionReleased)
        {
            _session.Stop();
            _session.Dispose();
        }

        // A coalesced resize still in flight would land on a session that is going away.
        _resizePending = false;
        _resizeTimer?.Stop();
        _resizeTimer = null;

        // Detach last: a control the UI still holds keeps these delegates, and through them
        // `this`, so leaving them subscribed roots the pane after its tab and shell are gone.
        // Running here means a failing unsubscribe can no longer skip the shell teardown
        // above and strand the ConPTY host behind a pane that is already marked closed.
        foreach (Action detach in _unsubscribes) detach();
        _unsubscribes.Clear();
    }

    private void HookDraw()
    {
        if (_drawHooked) return;
        _drawHooked = true;
        _canvas.Draw += OnDraw;
    }

    private void UnhookDraw()
    {
        if (!_drawHooked) return;
        _drawHooked = false;
        _canvas.Draw -= OnDraw;
    }

    private int _drawCount;
    private int _drawBudget;
    private float _lastDrawDpi = -1f;
    private float _lastDrawScale = -1f;
    private System.Numerics.Matrix3x2 _lastDrawTransform;

    /// <summary>Debug aid: the composition opacity of the canvas and the ancestors above it.</summary>
    private string OpacityChain()
    {
        var parts = new List<string>();
        DependencyObject? node = _canvas;
        for (int depth = 0; depth < 5 && node is UIElement element; depth++)
        {
            var visual = Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(element);
            parts.Add($"{element.GetType().Name}:{visual.Opacity:0.##}");
            node = VisualTreeHelper.GetParent(element);
        }
        return string.Join(" < ", parts);
    }

    private void OnDraw(CanvasControl sender, CanvasDrawEventArgs args)
    {
        if (!_ready) return;

        // Debug aid: log the draw's DPI, scale, size and transform whenever one of them changes,
        // plus a short burst after every layout, so an alternating frame can be attributed.
        float dpi = (float)sender.Dpi;
        float scale = (float)RasterizationScale;
        System.Numerics.Matrix3x2 transform = args.DrawingSession.Transform;
        bool moved = Math.Abs(dpi - _lastDrawDpi) > 0.01f || Math.Abs(scale - _lastDrawScale) > 0.001f ||
                     transform != _lastDrawTransform;
        _drawCount++;
        if (moved || _drawBudget > 0)
        {
            if (_drawBudget > 0) _drawBudget--;
            _lastDrawDpi = dpi;
            _lastDrawScale = scale;
            _lastDrawTransform = transform;
            Diag.Debug("canvas.draw",
                $"n={_drawCount} dpi={dpi:0.##} scale={scale:0.###} size={sender.ActualWidth:0.###}x{sender.ActualHeight:0.###} " +
                $"t={transform.M11:0.##},{transform.M12:0.##},{transform.M21:0.##},{transform.M22:0.##},{transform.M31:0.##},{transform.M32:0.##} " +
                $"cursor={_cursorOn}");
        }
        // A throw here escapes into XAML's draw callback, which fail-fasts the process.
        Diag.Guard("pane.draw", () =>
        {
            // Advancing the animation has to happen before the render state is read.
            ScheduleImageFrame(_session.TickKittyAnimation());
            (ushort X, ushort Y)? cursorOverride = null;
            if (_session.Scrollbar(out _, out ulong offset, out _))
            {
                cursorOverride = CursorOverlay.OverrideCell(_keyboardSelecting,
                    _session.HasSelection(), _selectEndX, _selectEndY, (long)offset, _rows);
            }
            _renderer.Render(args.DrawingSession, _session, _cursorOn, true,
                (float)sender.ActualWidth, (float)sender.ActualHeight, sender, cursorOverride);
        });
    }

    /// <summary>Brings the pane back when the next Kitty animation frame is due.</summary>
    private void ScheduleImageFrame(ulong nextMs)
    {
        if (_imageTimer is null) return;
        if (nextMs == 0)
        {
            _imageTimer.Stop();
            return;
        }

        ulong now = (ulong)Environment.TickCount64;
        double delay = nextMs > now ? nextMs - now : 1;
        _imageTimer.Interval = TimeSpan.FromMilliseconds(Math.Clamp(delay, 1, 1000));
        if (!_imageTimer.IsRunning) _imageTimer.Start();
    }

    // ---------------- layout ----------------

    private double RasterizationScale => _canvas.XamlRoot?.RasterizationScale ?? 1.0;

    /// <summary>Configured padding (Ghostty points) converted to the DIPs this layout uses.</summary>
    private double PadLeft => Config.PaddingDips(_config.PaddingLeft, RasterizationScale);
    private double PadTop => Config.PaddingDips(_config.PaddingTop, RasterizationScale);
    private double PadRight => Config.PaddingDips(_config.PaddingRight, RasterizationScale);
    private double PadBottom => Config.PaddingDips(_config.PaddingBottom, RasterizationScale);

    /// <summary>The cell size in physical pixels, the grid the terminal lays its rows on.</summary>
    public CellMetrics CellMetricsPhysical => PhysicalCellMetrics();

    private CellMetrics PhysicalCellMetrics()
    {
        CellMetrics metrics = _renderer.CellMetrics;
        double scale = RasterizationScale;
        return new CellMetrics(
            (uint)Math.Max(1, Math.Ceiling(metrics.Width * scale)),
            (uint)Math.Max(1, Math.Ceiling(metrics.Height * scale)));
    }

    /// <summary>
    /// Freezes the terminal's grid while an animation drives the pane's size. Each resize
    /// reflows the shell, so doing it once per frame during a 180 ms animation would cost
    /// dozens of PTY resizes and repaints; the layout runs once when the animation ends.
    /// </summary>
    public void SuspendLayout() => _layoutSuspended++;

    public void ResumeLayout()
    {
        if (_layoutSuspended == 0) return;
        if (--_layoutSuspended > 0) return;
        Layout();
        Redraw();
    }

    // ---------------- DPI changes ----------------

    /// <summary>
    /// Follows the display scale when the window moves to a monitor with a different DPI.
    /// XAML scales the visual automatically, but the glyphs and the terminal grid have to be
    /// re-measured for the new pixel density, exactly like Windows Terminal and WezTerm do.
    /// </summary>
    private void HookXamlRoot()
    {
        XamlRoot? root = _canvas.XamlRoot;
        if (ReferenceEquals(root, _hookedRoot)) return;

        if (_hookedRoot is not null) _hookedRoot.Changed -= OnXamlRootChanged;
        _hookedRoot = root;
        if (root is null) return;

        _appliedScale = root.RasterizationScale;
        root.Changed += OnXamlRootChanged;
    }

    private void OnXamlRootChanged(XamlRoot sender, XamlRootChangedEventArgs args)
    {
        double scale = sender.RasterizationScale;
        if (Math.Abs(scale - _appliedScale) < 0.001) return;
        _appliedScale = scale;
        Diag.Guard("pane.dpi", ApplyDisplayScale);
    }

    private void ApplyDisplayScale()
    {
        if (!_ready) return;

        // Win2D reads the DPI from the XAML tree itself (CanvasControl.Dpi is read-only),
        // so only the glyphs and the grid need re-measuring here.
        // The pixel-based adjust-* values change the DIP cell size, so the grid may change
        // even though the window did not; force the resize through to the PTY.
        Layout(force: true);
        Redraw();
        Diag.Log("pane.dpi", $"{_appliedScale:0.##}x, {_cols}x{_rows}");
    }

    // ---------------- layout ----------------

    private void Layout(bool force = false)
    {
        if (!_ready || _layoutSuspended > 0) return;

        _renderer.SetRasterizationScale(RasterizationScale);
        _renderer.SetFontSize(_fontSizeDip);
        UpdateSearchBarWidth();

        // Padding moves the margins, but ActualWidth still reflects the old ones until the
        // arrange pass that follows. Derive the new content size from the margin delta
        // instead of waiting for SizeChanged: on startup the shell must be created at the
        // real width, not the 80x24 seed.
        Thickness oldMargin = _canvas.Margin;
        BalancePadding();

        // Win2D keeps a two-buffer swap chain for the canvas. When the control's size lands
        // on a half pixel, the two buffers can be allocated one physical pixel apart, so
        // every redraw presents text half a pixel off from the last one -- a visible shimmer
        // on idle TUIs. Snap the surface to an even number of physical pixels by absorbing
        // the remainder in the right/bottom padding.
        double scale = RasterizationScale;
        double outerWidth = _canvas.ActualWidth + oldMargin.Left + oldMargin.Right;
        double outerHeight = _canvas.ActualHeight + oldMargin.Top + oldMargin.Bottom;
        Thickness margin = _canvas.Margin;
        double snappedWidth = Math.Floor((outerWidth - margin.Left - margin.Right) * scale / 2) * 2 / scale;
        double snappedHeight = Math.Floor((outerHeight - margin.Top - margin.Bottom) * scale / 2) * 2 / scale;
        double right = outerWidth - margin.Left - snappedWidth;
        double bottom = outerHeight - margin.Top - snappedHeight;
        if (snappedWidth >= 2 && snappedHeight >= 2 && right >= 0 && bottom >= 0 &&
            (Math.Abs(right - margin.Right) > 0.001 || Math.Abs(bottom - margin.Bottom) > 0.001))
            SetPaddingMargins(margin.Left, margin.Top, right, bottom);

        double width = _canvas.ActualWidth + oldMargin.Left + oldMargin.Right
                       - _canvas.Margin.Left - _canvas.Margin.Right;
        double height = _canvas.ActualHeight + oldMargin.Top + oldMargin.Bottom
                        - _canvas.Margin.Top - _canvas.Margin.Bottom;
        if (width < 2 || height < 2) return;

        CellMetrics metrics = _renderer.CellMetrics;
        if (metrics.Width == 0 || metrics.Height == 0) return;

        // The renderer draws columns at the font's exact advance, while CellMetrics.Width
        // is rounded up. Using the rounded width here would fit fewer columns and leave a
        // multi-cell blank band on the right.
        double cellWidth = _renderer.CellAdvanceX > 0 ? _renderer.CellAdvanceX : metrics.Width;
        ushort cols = (ushort)Math.Max(2, (int)(width / cellWidth));
        ushort rows = (ushort)Math.Max(2, (int)(height / metrics.Height));
        LaidOut = true;
        // Capture the frames right after a layout in the draw log.
        _drawBudget = 40;
        _renderer.PrepareShaderTarget((float)width, (float)height);
        if (!force && cols == _cols && rows == _rows) return;

        Diag.Debug("pane.layout",
            $"canvas={width:0.#}x{height:0.#} cell={metrics.Width}x{metrics.Height} " +
            $"scale={RasterizationScale:0.##} grid={cols}x{rows} cur={_cols}x{_rows}");

        ScheduleResize(cols, rows);
    }

    /// <summary>
    /// Applies a new grid size at most once per <see cref="ResizeCoalesceMs"/>, the latest size
    /// winning. Ghostty coalesces the same way on its IO thread (25 ms, termio/Thread.zig): a
    /// divider drag changes the cell count about sixty times a second, and each change
    /// reallocates the terminal grid, resizes the PTY and rebuilds every visible line, which is
    /// what makes the drag cost a couple of milliseconds per pointer move. Only the size the
    /// drag ends on matters, so the timer applies that one.
    /// </summary>
    private void ScheduleResize(ushort cols, ushort rows)
    {
        // The first size is the one the shell has to start at; nothing to coalesce yet.
        // A restored pane writes its snapshot and starts ConPTY at whatever _cols/_rows
        // hold, so deferring this size leaves both at the 80x24 seed and the resize that
        // later reflows them moves the shell's prompt out from under the restored text.
        if (!_sized || _dispatcher is null)
        {
            ApplyResize(cols, rows);
            return;
        }

        _resizeCols = cols;
        _resizeRows = rows;
        if (_resizePending) return;
        _resizePending = true;

        if (_resizeTimer is null)
        {
            _resizeTimer = _dispatcher.CreateTimer();
            _resizeTimer.Interval = TimeSpan.FromMilliseconds(ResizeCoalesceMs);
            _resizeTimer.IsRepeating = false;
            _resizeTimer.Tick += (_, _) => Diag.Guard("pane.resize", FlushResize);
        }
        _resizeTimer.Start();
    }

    /// <summary>Applies the size the last layout pass asked for, unless it is already current.</summary>
    private void FlushResize()
    {
        _resizePending = false;
        _resizeTimer?.Stop();
        if (_resizeCols == _cols && _resizeRows == _rows) return;
        ApplyResize(_resizeCols, _resizeRows);
    }

    /// <summary>Hands a size to the terminal and the PTY, and repaints at it.</summary>
    private void ApplyResize(ushort cols, ushort rows)
    {
        if (cols < 2 || rows < 2) return;
        _sized = true;
        _cols = cols;
        _rows = rows;
        _session.Resize(cols, rows, PhysicalCellMetrics());
        Redraw();
    }

    /// <summary>
    /// The find bar is right-aligned and must not run past the pane's left edge in a narrow
    /// window or split. Its width follows the surface; the text box takes the leftover.
    /// </summary>
    private void UpdateSearchBarWidth()
    {
        if (_searchBar is null) return;

        double available = _canvas.ActualWidth + _canvas.Margin.Left + _canvas.Margin.Right;
        if (available <= 0) return;

        double rightMargin = available < 280 ? 8 : 40;
        double width = Math.Min(260, Math.Max(200, available - rightMargin - 8));
        // Width starts as NaN for an auto-sized element; NaN comparisons are always false,
        // so test explicitly or the bar stays auto-sized and grows/shrinks while typing.
        if (double.IsNaN(_searchBar.Width) || Math.Abs(_searchBar.Width - width) > 0.5)
            _searchBar.Width = width;
        _searchBar.Margin = new Thickness(0, 8, rightMargin, 0);

        // Very narrow splits keep the input and the navigation buttons; the counter is
        // the first thing to go so the bar never overflows.
        if (_searchCount is not null && _searchBox is not null)
        {
            bool showCount = width >= 230;
            _searchCount.Visibility = showCount ? Visibility.Visible : Visibility.Collapsed;
            UpdateSearchFieldPadding();
        }
    }

    /// <summary>
    /// "window-padding-balance": splits the pixels left over after the last whole cell
    /// between the two sides instead of leaving them all on the right/bottom. The outer
    /// size is reconstructed from the canvas plus its current margins, so the result is
    /// stable across the SizeChanged pass it triggers.
    /// </summary>
    private bool BalancePadding()
    {
        double baseLeft = PadLeft;
        double baseTop = PadTop;
        double baseRight = PadRight;
        double baseBottom = PadBottom;

        if (!_config.PaddingBalance)
            return SetPaddingMargins(baseLeft, baseTop, baseRight, baseBottom);

        CellMetrics metrics = _renderer.CellMetrics;
        if (metrics.Width == 0 || metrics.Height == 0) return false;

        double outerWidth = _canvas.ActualWidth + _canvas.Margin.Left + _canvas.Margin.Right;
        double outerHeight = _canvas.ActualHeight + _canvas.Margin.Top + _canvas.Margin.Bottom;

        // Match the column math in Layout: the drawn grid uses the exact advance.
        double cellWidth = _renderer.CellAdvanceX > 0 ? _renderer.CellAdvanceX : metrics.Width;
        double cols = Math.Max(2,
            Math.Floor(Math.Max(0, outerWidth - baseLeft - baseRight) / cellWidth));
        double rows = Math.Max(2,
            Math.Floor(Math.Max(0, outerHeight - baseTop - baseBottom) / metrics.Height));
        double extraWidth = Math.Max(0, outerWidth - baseLeft - baseRight - cols * cellWidth);
        double extraHeight = Math.Max(0, outerHeight - baseTop - baseBottom - rows * metrics.Height);

        double left = baseLeft + Math.Floor(extraWidth / 2);
        double right = baseRight + (extraWidth - Math.Floor(extraWidth / 2));
        double top = baseTop + Math.Floor(extraHeight / 2);
        double bottom = baseBottom + (extraHeight - Math.Floor(extraHeight / 2));
        return SetPaddingMargins(left, top, right, bottom);
    }

    private bool SetPaddingMargins(double left, double top, double right, double bottom)
    {
        Thickness margin = _canvas.Margin;
        if (Math.Abs(margin.Left - left) < 0.01 && Math.Abs(margin.Top - top) < 0.01 &&
            Math.Abs(margin.Right - right) < 0.01 && Math.Abs(margin.Bottom - bottom) < 0.01)
        {
            return false;
        }

        _canvas.Margin = new Thickness(left, top, right, bottom);
        _scrollBar.Margin = new Thickness(0, top, 0, bottom);
        return true;
    }

    private void ScheduleRedraw()
    {
        if (_redrawPending) return;
        _redrawPending = true;
        if (_dispatcher is null)
        {
            _redrawPending = false;
            Redraw();
            return;
        }
        _dispatcher.TryEnqueue(() =>
        {
            _redrawPending = false;
            Redraw();
        });
    }

    private double _slotX = double.NaN, _slotY = double.NaN, _slotW = double.NaN, _slotH = double.NaN;
    private float _slotOpacity = float.NaN;

    public void Redraw()
    {
        if (!_ready) return;
        // Windows Terminal turns the cursor on and restarts the blink interval whenever the
        // buffer or cursor changed, so fast typing or printing reads as a steady block rather
        // than a flicker (Renderer::_SetCursorOptions). Session output always lands here.
        if (_blinkPhaseReset) ResetBlinkPhase();
        // Output, scrolling and resizes all end here, so this is where the thumb follows the
        // viewport.
        UpdateScrollbar();
        // A background image that finished decoding (or a config that dropped one) flips
        // between here, because the canvas clear has to follow it.
        SyncBackdrop();
        _canvas.Invalidate();

        // Debug aid: a canvas parked on a half pixel is composited at a rounding boundary, so
        // the whole grid can land a pixel apart from one frame to the next. Log the slot only
        // when it moves.
        var slot = Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(_canvas);
        if (double.IsNaN(_slotX) || Math.Abs(slot.Offset.X - _slotX) > 0.0005 || Math.Abs(slot.Offset.Y - _slotY) > 0.0005 ||
            Math.Abs(_canvas.ActualWidth - _slotW) > 0.0005 || Math.Abs(_canvas.ActualHeight - _slotH) > 0.0005 ||
            Math.Abs(slot.Opacity - _slotOpacity) > 0.002f)
        {
            _slotX = slot.Offset.X;
            _slotY = slot.Offset.Y;
            _slotW = _canvas.ActualWidth;
            _slotH = _canvas.ActualHeight;
            _slotOpacity = slot.Opacity;
            Diag.Debug("canvas.slot",
                $"offset={slot.Offset.X:0.###},{slot.Offset.Y:0.###} size={_canvas.ActualWidth:0.###}x{_canvas.ActualHeight:0.###} " +
                $"opacity={slot.Opacity:0.###} elementOpacity={_canvas.Opacity:0.###} margin={_canvas.Margin.Left:0.###},{_canvas.Margin.Top:0.###} " +
                $"chain={OpacityChain()}");
        }
    }

    /// <summary>
    /// Keeps the header actions clear of something the window draws over the pane's top-right
    /// corner. The side layouts lift the island under the caption buttons, so the pane that
    /// owns that corner asks for the width they need.
    /// </summary>
    public void SetActionsInset(double inset)
    {
        if (_actions is null || Math.Abs(inset - _actionsInset) < 0.01) return;
        _actionsInset = inset;
        _actions.Margin = new Thickness(0, 0, 6 + inset, 0);
    }

    /// <summary>
    /// Same idea on the left: the side layouts can float the rail's own buttons over the
    /// pane's top-left corner, and the path must not run underneath them.
    /// </summary>
    public void SetInfoInset(double inset)
    {
        if (_info is null || Math.Abs(inset - _infoInset) < 0.01) return;
        _infoInset = inset;
        _info.Margin = new Thickness(10 + inset, 0, 0, 0);
    }

    // ---------------- focus ----------------

    public bool Focused => _focused;

    /// <summary>
    /// The owning window gained or lost the foreground. Only the foreground window blinks:
    /// a background window keeps the caret solid instead of repainting twice a second while
    /// the user works elsewhere.
    /// </summary>
    public void SetWindowActive(bool active)
    {
        if (_windowActive == active) return;
        _windowActive = active;
        UpdateBlinkAnimation();
        if (_focused) Redraw();
    }

    public void SetFocused(bool focused)
    {
        if (_focused == focused) return;
        _focused = focused;
        Diag.Debug("pane.focus", $"focused={focused}");
        _renderer.SetFocused(focused);
        UpdateShaderAnimation();
        if (focused)
        {
            ClearBellState();
            // The user is looking at the surface: a finished or failed program report has
            // served its purpose.
            _session?.AcknowledgeProgramStatus();
        }

        // Only the focused pane blinks. The unfocused caret stays solid, so the inactive
        // pane does not animate while the user works elsewhere.
        UpdateBlinkAnimation();
        Redraw();
        ApplyFocusState();
    }

    /// <summary>Clears "bell-features = title / border" alerts once the pane is used again.</summary>
    private void ClearBellState()
    {
        if (_bellTitle)
        {
            _bellTitle = false;
            Title = _baseTitle;
            OnTitle?.Invoke(this);
        }
        if (_bellBorder)
        {
            _bellBorder = false;
            UpdateFrameBorder();
        }
    }

    /// <summary>
    /// Focus treatment from the design: the unfocused terminal drops to a dim veil, its
    /// header path and icon dim, and its action buttons disappear.
    /// </summary>
    private void ApplyFocusState()
    {
        _dim.Opacity = _focused ? 0.0 : 1.0;
        _pathText.Foreground = new SolidColorBrush(_focused ? Theme.TextStrong() : Theme.TextFaint());
        _shellIcon.Opacity = _focused ? 1.0 : 0.6;

        if (_actions is not null)
        {
            // Hovering an unfocused pane also reveals its header actions.
            bool show = _focused || _hovered;
            _actions.Opacity = show ? 1.0 : 0.0;
            _actions.IsHitTestVisible = show;
        }
    }

    public void SetZoomed(bool zoomed)
    {
        if (_zoomIcon is null) return;
        _zoomIcon.Data = ZoomGeometry(zoomed, 12.0);
    }

    /// <summary>Zoom and close are disabled while the tab has a single pane.</summary>
    public void SetSinglePane(bool single)
    {
        foreach (ChromeButton? button in new[] { _zoomButton, _closeButton })
        {
            if (button is null) continue;
            button.Opacity = single ? 0.28 : 1.0;
            button.IsHitTestVisible = !single;
        }
    }

    // ---------------- font zoom ----------------

    /// <summary>One point per step, clamped to a range that still fits a pane.</summary>
    public void AdjustFontSize(float delta)
    {
        float next = Math.Clamp(_fontSizeDip + delta, 6f, 40f);
        if (next == _fontSizeDip) return;
        _fontSizeDip = next;
        Layout();
        Redraw();
    }

    /// <summary>Re-applies the configured font family and size after a config reload.</summary>
    public void ApplyFont()
    {
        _fontSizeDip = _config.FontSizeDip;
        _renderer.SetRasterizationScale(RasterizationScale);
        _renderer.ApplyConfig(_config);
        UpdateShaderAnimation();
        Layout();
        Redraw();
    }

    /// <summary>
    /// Runs the caret timer only when the cursor really blinks. "cursor-style-blink = false"
    /// (the default) keeps the caret solid, and a timer that kept flipping it would repaint
    /// the whole surface twice a second for nothing — 2.6% of a core on a large window,
    /// against 0.3% while minimised.
    /// </summary>
    private void UpdateBlinkAnimation()
    {
        if (_blinkTimer is null) return;
        _cursorOn = true;
        if (_focused && _windowActive && _config.CursorBlink != false) _blinkTimer.Start();
        else _blinkTimer.Stop();
    }

    /// <summary>
    /// Restarts the blink cycle with the caret visible, so it stays on for a whole interval
    /// after a change instead of possibly vanishing the moment it moves. Runs on the
    /// dispatcher, the thread the blink timer ticks on, so a restart cannot race a tick.
    /// </summary>
    private void ResetBlinkPhase()
    {
        _blinkPhaseReset = false;
        _cursorOn = true;
        if (_blinkTimer is null || !_blinkTimer.IsRunning) return;
        _blinkTimer.Stop();
        _blinkTimer.Start();
    }

    /// <summary>
    /// A background shader build finished: the animation cadence depends on whether any
    /// effect compiled, and the new chain needs one repaint.
    /// </summary>
    private void OnShadersChanged()
    {
        UpdateShaderAnimation();
        Redraw();
    }

    /// <summary>
    /// Starts or stops the custom-shader animation cadence. Ghostty only animates a focused
    /// surface unless "custom-shader-animation = always" asks for every pane.
    /// </summary>
    private void UpdateShaderAnimation()
    {
        if (_shaderTimer is null) return;
        bool always = _config.CustomShaderAnimation == "always";
        bool animate = _renderer.HasCustomShaders && _config.CustomShaderAnimation != "false" &&
            (always || _focused);
        if (animate)
        {
            if (!_shaderTimer.IsRunning) _shaderTimer.Start();
        }
        else
        {
            _shaderTimer.Stop();
        }
    }

    /// <summary>
    /// Re-applies the scroll settings after a config reload: the scrollback budget goes to the
    /// terminal, the visibility policy is read by UpdateScrollbar.
    /// </summary>
    public void ApplyScrollSettings()
    {
        _session.SetScrollbackLimit(_config.ScrollbackLimit);
        _session.SetScrollbackLimitLines(_config.ScrollbackLimitLines);
        UpdateScrollbar();
    }

    /// <summary>Re-applies "image-storage-limit" after a config reload.</summary>
    public void ApplyImageSettings() =>
        _session.SetKittyImageStorageLimit(_config.ImageStorageLimit);

    /// <summary>Re-applies the program-query options after a config reload.</summary>
    public void ApplyProgramQueries()
    {
        _session.SetTitleReport(_config.TitleReport);
        _session.SetEnquiryResponse(_config.EnquiryResponse);
        _session.SetOscColorReportFormat(_config.OscColorReportFormat);
        _session.SetXtChecksumExtension(_config.XtChecksumExtension);
        _session.SetXtChecksumReport(_config.XtChecksumReport);
    }

    /// <summary>Re-applies "clipboard-read/write" and the per-write byte limit.</summary>
    public void ApplyClipboardSettings() =>
        _session.ApplyClipboardSettings(
            _config.ClipboardRead, _config.ClipboardWrite, _config.ClipboardWriteLimitBytes);

    /// <summary>
    /// Compact mode drops the pane's own island chrome: no rounded corners and no outline,
    /// because the split dividers are the only lines left between panes.
    /// </summary>
    public void SetCompact(bool compact)
    {
        _frame.CornerRadius = new CornerRadius(compact ? 0 : Theme.RadiusSurface);
        _frame.BorderThickness = new Thickness(compact ? 0 : 1);
    }

    /// <summary>Reset returns to the configured size.</summary>
    public void ResetFontSize()
    {
        float configured = _config.FontSizeDip;
        if (configured == _fontSizeDip) return;
        _fontSizeDip = configured;
        Layout();
        Redraw();
    }

    private Color DimFillColor()
    {
        Color color = Theme.TermSurfaceBg();
        if (_config.HasUnfocusedSplitFill)
        {
            color = Color.FromArgb(255, _config.UnfocusedSplitFill.R, _config.UnfocusedSplitFill.G,
                _config.UnfocusedSplitFill.B);
        }
        color.A = (byte)((1.0f - _config.UnfocusedSplitOpacity) * 255.0f + 0.5f);
        return color;
    }

    /// <summary>The pane's current (possibly zoomed) font size in points.</summary>
    public float CurrentFontSizePoints => _fontSizeDip * 72f / 96f;

    /// <summary>"background-opacity" as a 0..1 alpha for the pane surface.</summary>
    private float SurfaceOpacity => Math.Clamp(_config.BackgroundOpacity, 0f, 1f);

    /// <summary>
    /// The terminal surface: the terminal background at "background-opacity" alpha, painted
    /// over the window backdrop. The desktop-see-through effect comes from that backdrop,
    /// because WinUI 3's AcrylicBrush is in-app acrylic only (it blurs XAML content inside the
    /// app window and cannot sample the desktop behind it, nor the window's system backdrop).
    /// At 1 the pane is opaque. The frame paints it, which also covers the header and the
    /// padding around the canvas.
    /// </summary>
    private Color SurfaceColor()
    {
        Color color = Theme.TermSurfaceBg();
        color.A = (byte)Math.Round(255 * SurfaceOpacity);
        return color;
    }

    /// <summary>
    /// Applies the surface colour, updating the existing brush in place so an opacity drag or
    /// a theme preview does not allocate a new brush on every tick.
    /// </summary>
    private void ApplySurfaceColor()
    {
        if (_frame.Background is SolidColorBrush brush) brush.Color = SurfaceColor();
        else _frame.Background = new SolidColorBrush(SurfaceColor());
    }

    /// <summary>
    /// The canvas clears itself to this before Draw. A translucent pane must start fully
    /// transparent so the frame's surface is not painted twice.
    /// </summary>
    private Color CanvasClearColor() =>
        SurfaceOpacity < 0.999f || _renderer.HasBackgroundImage
            ? Color.FromArgb(0, 0, 0, 0)
            : Theme.TermSurfaceBg();

    /// <summary>
    /// Keeps the background-image layer and the canvas clear in step: the picture is painted
    /// across the whole frame, so the grid canvas has to stay transparent while the layer is
    /// up, or its own opaque clear would cover the image it is supposed to sit on.
    /// </summary>
    private void SyncBackdrop()
    {
        int generation = _renderer.BackgroundGeneration;
        if (generation == _backdropGeneration) return;
        _backdropGeneration = generation;

        bool show = _renderer.HasBackgroundImage;
        if (show && _backdrop is null)
        {
            var layer = new CanvasControl
            {
                UseSharedDevice = true,
                // The layer only carries pixels: the header drags, the canvas selects.
                IsHitTestVisible = false,
            };
            layer.Draw += OnBackdropDraw;
            _unsubscribes.Add(() => layer.Draw -= OnBackdropDraw);
            // Row 0 is the header band, row 1 the surface: the picture spans both.
            Grid.SetRowSpan(layer, 2);
            _frameRoot.Children.Insert(0, layer);
            _backdrop = layer;
        }

        if (_backdrop is null) return;
        _backdrop.Visibility = show ? Visibility.Visible : Visibility.Collapsed;
        _canvas.ClearColor = CanvasClearColor();
        if (show) _backdrop.Invalidate();
    }

    private void OnBackdropDraw(CanvasControl sender, CanvasDrawEventArgs args)
    {
        // A throw here escapes into XAML's draw callback, which fail-fasts the process.
        Diag.Guard("pane.background", () => _renderer.DrawBackgroundImage(args.DrawingSession,
            (float)sender.ActualWidth, (float)sender.ActualHeight));
    }

    // ---------------- theme ----------------

    /// <summary>
    /// Re-applies the global theme to this pane (frame, header, actions, tool tips) and
    /// pushes the new terminal palette into its session.
    /// </summary>
    public void ApplyTheme()
    {
        ApplySurfaceColor();
        UpdateFrameBorder();
        _progressBar.Foreground = new SolidColorBrush(Theme.Accent());
        UpdateProgressBar();
        UpdateStatusBadge();
        UpdateReadOnlyBadge();
        _dim.Background = new SolidColorBrush(DimFillColor());
        _canvas.ClearColor = CanvasClearColor();
        if (_linkPreview is not null)
        {
            _linkPreview.Background = new SolidColorBrush(Theme.PaletteBg());
            _linkPreview.BorderBrush = new SolidColorBrush(Theme.Stroke());
        }
        if (_linkPreviewText is not null)
            _linkPreviewText.Foreground = new SolidColorBrush(Theme.TextStrong());
        foreach (Border underline in _linkUnderlines)
            underline.Background = new SolidColorBrush(Theme.TextStrong());
        if (_searchBar is not null)
        {
            _searchBar.Background = new SolidColorBrush(Theme.PaletteTint());
            _searchBar.BorderBrush = new SolidColorBrush(Theme.Stroke());
        }
        if (_searchField is not null)
            _searchField.Background = new SolidColorBrush(Theme.ChipHover());
        if (_searchBox is not null)
        {
            _searchBox.Foreground = new SolidColorBrush(Theme.TextStrong());
            _searchBox.PlaceholderForeground = new SolidColorBrush(Theme.TextFaint());
        }
        if (_searchCount is not null)
            _searchCount.Foreground = new SolidColorBrush(Theme.TextFaint());

        // The header actions and the find bar's glyph buttons own brushes created when they
        // were built; recolour them here or they keep the previous theme's colour and vanish
        // on a theme switch.
        foreach (ActionVisual action in _actionVisuals)
            action.Button.ApplyTheme();
        foreach (ChromeButton button in _searchButtons)
            button.ApplyTheme();

        ApplyFocusState();

        _session.ApplyTheme(Theme.Terminal);
        // The shell icon is theme-independent, so a theme change leaves it untouched.
        Redraw();
    }

    /// <summary>
    /// Resolves the shell's icon. A pane in a background tab has no process yet, so the
    /// configured command answers instead; the icon does not have to wait for the shell to
    /// start (a restored window would otherwise show a placeholder until each tab is opened).
    /// </summary>
    private void UpdateShellIcon()
    {
        string executable = _session.ShellExecutable();
        if (executable.Length == 0) executable = TerminalSession.PreferredShellPath(_config.Command);
        if (executable == _shellIconPath) return;

        _shellIconPath = executable;
        _ = LoadShellIconAsync(executable);
    }

    private async Task LoadShellIconAsync(string executable)
    {
        ImageSource? source = await ShellIcon.GetAsync(executable);
        // Drop a late result: the pane is gone, the shell changed, or extraction failed.
        if (_closed || _sessionReleased || source is null || _shellIconPath != executable) return;

        _shellIconSource = source;
        _shellIcon.Source = source;
        _shellIcon.Visibility = Visibility.Visible;

        // A cached icon resolves synchronously, so by the time it is ready the pane's tab does
        // not exist yet and nobody is listening. Announcing on the next dispatcher turn gives
        // the chip that is built right after this constructor the chance to hear it.
        if (_dispatcher is null || !_dispatcher.TryEnqueue(() => OnShellIcon?.Invoke(this)))
            OnShellIcon?.Invoke(this);
    }

    // ---------------- session inheritance ----------------

    /// <summary>Keep configured arguments intact; only auto-detected sessions fall back.</summary>
    public string ShellCommand()
    {
        if (!string.IsNullOrEmpty(_config.Command)) return _config.Command;
        return _session.ShellExecutable();
    }

    /// <summary>
    /// The command exactly as configured (possibly empty, meaning "use the default shell").
    /// The resolved executable must not be persisted: pinning an absolute packaged path would
    /// change how the shell is launched and which icon it resolves to.
    /// </summary>
    internal string ConfiguredCommand() => _config.Command;

    public string WorkingDirectory() =>
        _session.CurrentDirectory(out string directory) ? directory : _workingDirectory;

    /// <summary>
    /// The pane's snapshot file for "window-save-state", or null when it cannot be encoded.
    /// A pane whose content and grid did not change since the previous save reuses that file:
    /// a structural change saves every pane, and re-encoding an idle background tab would
    /// cost a native encode and a multi-megabyte write for nothing.
    /// </summary>
    internal string? SnapshotForSave()
    {
        // A pane in a background tab has not started yet: keep the file it was restored from
        // so its session is not lost on the next launch.
        if (!Started) return RestoredSnapshotName;

        long revision = _session.Revision;
        if (_snapshotCache.Matches(revision, _cols, _rows) &&
            WindowStateStore.SnapshotExists(_snapshotCache.Name))
        {
            return _snapshotCache.Name;
        }

        string? name = WindowStateStore.WriteSnapshot(path => _session.WriteSnapshotTo(path));
        if (name is not null)
        {
            _snapshotCache.Record(name, revision, _cols, _rows);
            return name;
        }

        // The write failed: fall back to the previous file only while it still exists.
        return WindowStateStore.SnapshotExists(_snapshotCache.Name) ? _snapshotCache.Name : null;
    }

    private readonly SnapshotCache _snapshotCache = new();

    /// <summary>True once the shell has started and the pane owns a live terminal.</summary>
    internal bool Started => _ready;

    private void UpdateLocation()
    {
        if (!_session.CurrentDirectory(out string directory)) return;
        if (directory == _workingDirectory) return;

        _workingDirectory = directory;
        _pathText.Text = directory;
    }

    /// <summary>
    /// Shows the IME composition at the cursor until it is committed (or cleared by passing
    /// an empty string).
    /// </summary>
    public void SetImeComposition(string text)
    {
        if (!_renderer.SetImeComposition(text)) return;
        _canvas.Invalidate();
    }

    /// <summary>Cursor origin in DIPs, relative to the pane's visual root.</summary>
    public bool CursorOrigin(out double x, out double y)
    {
        x = 0;
        y = 0;
        if (!_renderer.CursorCell(out ushort cellX, out ushort cellY)) return false;

        CellMetrics metrics = _renderer.CellMetrics;
        if (metrics.Width == 0 || metrics.Height == 0) return false;

        // Cell space starts after the frame outline and the pane head band, then the
        // configured term padding; the host is the frame's root, so those offsets count.
        // Both are measured here instead of hard-coding the old 1 + 34 + 2 stack, which
        // baked the default padding into the constant and double-counted it.
        double inset = _frame.BorderThickness.Top;
        // A hidden header contributes no band to the cell space.
        double head = _headerBar is { Visibility: Visibility.Visible } bar ? bar.Height : 0.0;
        x = cellX * (double)_renderer.CellAdvanceX + inset + PadLeft;
        y = cellY * (double)metrics.Height + inset + head + PadTop;
        return true;
    }

    // ---------------- scrollbar ----------------

    /// <summary>
    /// Feeds the terminal's scroll state into the bar. The control already sizes the thumb
    /// from ViewportSize, so the terminal's rows map one to one: the value range is the rows
    /// the viewport can still move through, and the page step is one viewport.
    /// </summary>
    private void UpdateScrollbar()
    {
        ulong total = 0, offset = 0, len = 0;
        bool show = false;

        if (_ready && _session.Scrollbar(out total, out offset, out len) && len > 0)
        {
            // "never" hides the bar outright; the default shows it exactly while the
            // scrollback does not fit the viewport.
            if (_config.Scrollbar != "never" && total > len)
            {
                ulong last = total - len;
                _updatingScrollbar = true;
                try
                {
                    _scrollBar.Minimum = 0;
                    _scrollBar.Maximum = last;
                    _scrollBar.ViewportSize = len;
                    _scrollBar.SmallChange = 1;
                    _scrollBar.LargeChange = len;
                    _scrollBar.Value = Math.Min(offset, last);
                }
                finally
                {
                    _updatingScrollbar = false;
                }
                show = true;
            }
        }

        _scrollBar.Visibility = show ? Visibility.Visible : Visibility.Collapsed;
    }

    // ---------------- pane header icons ----------------

    private static SolidColorBrush TransparentBrush() => new(Color.FromArgb(0, 0, 0, 0));

    private static Path StyledIcon(Brush stroke, double size)
    {
        return new Path
        {
            Width = size,
            Height = size,
            Stroke = stroke,
            StrokeThickness = size * 1.5 / 16.0,
            StrokeLineJoin = PenLineJoin.Round,
            StrokeStartLineCap = PenLineCap.Round,
            StrokeEndLineCap = PenLineCap.Round,
            IsHitTestVisible = false,
        };
    }

    private static Point IconPoint(float x, float y, double scale) =>
        new(x * scale, y * scale);

    private static PathGeometry PolylineGeometry(IReadOnlyList<float[,]> figures, double size)
    {
        double scale = size / 16.0;
        var geometry = new PathGeometry();
        foreach (float[,] polyline in figures)
        {
            var figure = new PathFigure
            {
                IsClosed = false,
                StartPoint = IconPoint(polyline[0, 0], polyline[0, 1], scale),
            };
            for (int i = 1; i < polyline.GetLength(0); i++)
                figure.Segments.Add(new LineSegment { Point = IconPoint(polyline[i, 0], polyline[i, 1], scale) });
            geometry.Figures.Add(figure);
        }
        return geometry;
    }

    private static PathGeometry SplitGeometry(bool vertical, double size)
    {
        double scale = size / 16.0;
        var geometry = new PathGeometry();
        var rect = new PathFigure { IsClosed = true, StartPoint = IconPoint(4, 3, scale) };
        void Line(float x, float y) => rect.Segments.Add(new LineSegment { Point = IconPoint(x, y, scale) });
        void Arc(float x, float y)
        {
            rect.Segments.Add(new ArcSegment
            {
                Size = new Size(2 * scale, 2 * scale),
                Point = IconPoint(x, y, scale),
                SweepDirection = SweepDirection.Clockwise,
                IsLargeArc = false,
            });
        }
        Line(12, 3);
        Arc(14, 5);
        Line(14, 11);
        Arc(12, 13);
        Line(4, 13);
        Arc(2, 11);
        Line(2, 5);
        Arc(4, 3);
        geometry.Figures.Add(rect);

        var divider = new PathFigure();
        if (vertical)
        {
            divider.StartPoint = IconPoint(8, 3, scale);
            divider.Segments.Add(new LineSegment { Point = IconPoint(8, 13, scale) });
        }
        else
        {
            divider.StartPoint = IconPoint(2, 8, scale);
            divider.Segments.Add(new LineSegment { Point = IconPoint(14, 8, scale) });
        }
        geometry.Figures.Add(divider);
        return geometry;
    }

    private static PathGeometry ZoomGeometry(bool zoomed, double size)
    {
        float[][,] figures = zoomed
            ? new[]
            {
                // Same bounds and 4.5-unit arrowheads as the expanded state; only the head
                // moves to the inner end so the arrows point at the centre.
                new float[,] { { 14.0f, 2.5f }, { 9.5f, 7.0f } },
                new float[,] { { 13.5f, 7.0f }, { 9.0f, 7.0f }, { 9.0f, 2.5f } },
                new float[,] { { 2.0f, 13.5f }, { 6.5f, 9.0f } },
                new float[,] { { 2.5f, 9.0f }, { 7.0f, 9.0f }, { 7.0f, 13.5f } },
            }
            : new[]
            {
                new float[,] { { 9.5f, 2.5f }, { 14.0f, 2.5f }, { 14.0f, 7.0f } },
                new float[,] { { 13.5f, 2.5f }, { 9.0f, 7.0f } },
                new float[,] { { 6.5f, 13.5f }, { 2.0f, 13.5f }, { 2.0f, 9.0f } },
                new float[,] { { 2.5f, 13.5f }, { 7.0f, 9.0f } },
            };
        return PolylineGeometry(figures, size);
    }

    private static PathGeometry CloseGeometry(double size) =>
        PolylineGeometry(new[]
        {
            new float[,] { { 4.0f, 4.0f }, { 12.0f, 12.0f } },
            new float[,] { { 12.0f, 4.0f }, { 4.0f, 12.0f } },
        }, size);

    private static Path SplitIcon(bool vertical, Brush stroke, double size)
    {
        Path path = StyledIcon(stroke, size);
        path.Data = SplitGeometry(vertical, size);
        return path;
    }

    private static Path CloseIcon(Brush stroke, double size)
    {
        Path path = StyledIcon(stroke, size);
        // The X is two short diagonals, so the shared 1.5/16 stroke reads thinner than the
        // structural split/zoom glyphs. Give it a little more weight and flat tips so it
        // stays crisp at the small preview size.
        path.StrokeThickness = size * 2.0 / 16.0;
        path.StrokeStartLineCap = PenLineCap.Flat;
        path.StrokeEndLineCap = PenLineCap.Flat;
        path.Data = CloseGeometry(size);
        return path;
    }
}
