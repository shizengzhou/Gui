using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows.Input;

namespace Gui.Term;

/// <summary>One category in the settings rail.</summary>
internal sealed record SettingsNavItem(string Page, string Label, char Glyph);

/// <summary>One row the settings search can offer. The row itself is located by the view.</summary>
internal readonly record struct SettingsSearchHit(
    string Page, string Title, string? Description, int Occurrence)
{
    /// <summary>
    /// The text a query is matched against: the row's label and description in the current
    /// language (plus English in a Chinese UI) and its config key names. Empty for entries
    /// that did not come from the search index.
    /// </summary>
    internal string[] Terms { get; init; } = Array.Empty<string>();
}

/// <summary>The hits of one nav category, in search-index order.</summary>
internal sealed record SettingsSearchGroup(
    string Page, string Label, IReadOnlyList<SettingsSearchHit> Hits);

/// <summary>Shared plumbing for the per-page view-models.</summary>
internal abstract partial class SettingsPageViewModel : ObservableObject
{
    protected SettingsPageViewModel(SettingsViewModel owner)
    {
        Owner = owner;
        Cfg = owner.SharedConfig;
        Host = owner.Host;
        ConfigFile = owner.ConfigFile;
    }

    protected SettingsViewModel Owner { get; }
    internal Config Cfg { get; }
    internal ISettingsHost Host { get; }
    internal string ConfigFile { get; }

    /// <summary>
    /// The value written in the config file for a key, without any resolved default: an unset
    /// key reads as an empty string so the field shows its placeholder.
    /// </summary>
    protected static string StoredValue(Config config, string key) =>
        config.Values.TryGetValue(key, out List<string>? values) && values.Count > 0
            ? values[^1]
            : string.Empty;
}

/// <summary>
/// The settings window's view-model: navigation, cross-page search and the per-page
/// view-models. It owns the settings state and persistence; the workspace supplies the live
/// config and applies UI-side effects through <see cref="ISettingsHost"/>.
/// </summary>
internal sealed partial class SettingsViewModel : ObservableObject
{
    private static readonly char[] PageGlyphs =
    {
        '\uE713', '\uE790', '\uE756', '\uEF58', '\uE7ED', '\uE765', '\uE946',
    };

    private readonly ISettingsHost _host;
    private readonly Config _config;
    private readonly string _configFile;
    private readonly IReadOnlyList<SettingsNavItem> _navItems;
    private readonly ICommand _openConfigCommand;

    private string _selectedPage = "general";
    private string _searchQuery = string.Empty;
    private IReadOnlyList<SettingsSearchGroup> _searchGroups = Array.Empty<SettingsSearchGroup>();
    private SettingsSearchHit? _firstHit;

    private GeneralSettingsViewModel? _general;
    private AppearanceSettingsViewModel? _appearance;
    private TerminalSettingsViewModel? _terminal;
    private ProfilesSettingsViewModel? _profiles;
    private NotificationsSettingsViewModel? _notifications;
    private KeysViewModel? _keys;
    private AboutSettingsViewModel? _about;

    public SettingsViewModel(ISettingsHost host, string initialPage = "general")
    {
        _host = host;
        _config = host.Config;
        _configFile = host.ConfigFile;

        // The order of the rail is also the order of the search results.
        (string Page, string Label)[] pages =
        {
            ("general", Strings.SettingsNavGeneral),
            ("appearance", Strings.SettingsNavAppearance),
            ("terminal", Strings.SettingsNavTerminal),
            ("profiles", Strings.SettingsNavProfiles),
            ("notifications", Strings.SettingsNavNotifications),
            ("keys", Strings.SettingsNavKeys),
            ("about", Strings.SettingsNavAbout),
        };
        _navItems = pages
            .Select((page, index) => new SettingsNavItem(page.Page, page.Label, PageGlyphs[index]))
            .ToArray();
        if (_navItems.Any(item => string.Equals(item.Page, initialPage, StringComparison.Ordinal)))
            _selectedPage = initialPage;
        _openConfigCommand = new RelayCommand(() => _host.OpenConfig());
    }

    internal Config SharedConfig => _config;
    internal ISettingsHost Host => _host;
    internal string ConfigFile => _configFile;

    public IReadOnlyList<SettingsNavItem> NavItems => _navItems;
    public ICommand OpenConfigCommand => _openConfigCommand;

    public string SelectedPage => _selectedPage;

    public string SearchQuery
    {
        get => _searchQuery;
        set
        {
            string text = value ?? string.Empty;
            if (string.Equals(_searchQuery, text, StringComparison.Ordinal)) return;
            _searchQuery = text;
            RebuildSearch();
            OnPropertyChanged();
            OnPropertyChanged(nameof(IsSearching));
            OnPropertyChanged(nameof(SearchGroups));
            OnPropertyChanged(nameof(FirstHit));
        }
    }

    public bool IsSearching => _searchQuery.Trim().Length > 0;

    public IReadOnlyList<SettingsSearchGroup> SearchGroups => _searchGroups;

    public SettingsSearchHit? FirstHit => _firstHit;

    public GeneralSettingsViewModel General => _general ??= new GeneralSettingsViewModel(this);
    public AppearanceSettingsViewModel Appearance => _appearance ??= new AppearanceSettingsViewModel(this);
    public TerminalSettingsViewModel Terminal => _terminal ??= new TerminalSettingsViewModel(this);
    public ProfilesSettingsViewModel Profiles => _profiles ??= new ProfilesSettingsViewModel(this);
    public NotificationsSettingsViewModel Notifications =>
        _notifications ??= new NotificationsSettingsViewModel(this);
    public KeysViewModel Keys => _keys ??= new KeysViewModel(this);
    public AboutSettingsViewModel About => _about ??= new AboutSettingsViewModel(this);

    /// <summary>
    /// A peer window committed a theme change. The host already copied the new theme fields
    /// into the live config; refresh the Appearance bindings in place instead of rebuilding
    /// the whole page.
    /// </summary>
    internal void RefreshThemeFromPeer() => _appearance?.RefreshTheme();

    /// <summary>Opens a category, leaving any active search behind (the old nav-click behaviour).</summary>
    public void SelectPage(string page)
    {
        bool cleared = false;
        if (_searchQuery.Length > 0)
        {
            _searchQuery = string.Empty;
            RebuildSearch();
            cleared = true;
        }
        if (cleared)
        {
            OnPropertyChanged(nameof(SearchQuery));
            OnPropertyChanged(nameof(IsSearching));
            OnPropertyChanged(nameof(SearchGroups));
            OnPropertyChanged(nameof(FirstHit));
        }
        if (string.Equals(_selectedPage, page, StringComparison.Ordinal)) return;
        _selectedPage = page;
        OnPropertyChanged(nameof(SelectedPage));
    }

    /// <summary>Clears the search box, which puts the current page back.</summary>
    public void ClearSearch()
    {
        if (_searchQuery.Length == 0) return;
        _searchQuery = string.Empty;
        RebuildSearch();
        OnPropertyChanged(nameof(SearchQuery));
        OnPropertyChanged(nameof(IsSearching));
        OnPropertyChanged(nameof(SearchGroups));
        OnPropertyChanged(nameof(FirstHit));
    }

    /// <summary>Opens the page a search hit belongs to; the view scrolls and flashes the row.</summary>
    public void RevealHit(SettingsSearchHit hit) => SelectPage(hit.Page);

    public void RevealPath(string path) => _host.RevealPath(path);

    // ---------------- search ----------------

    private void RebuildSearch()
    {
        string needle = _searchQuery.Trim();
        if (needle.Length == 0)
        {
            _searchGroups = Array.Empty<SettingsSearchGroup>();
            _firstHit = null;
            return;
        }

        List<SettingsSearchHit> index = BuildSearchIndex();
        var groups = new List<SettingsSearchGroup>();
        SettingsSearchHit? first = null;
        foreach (SettingsNavItem item in _navItems)
        {
            var hits = new List<SettingsSearchHit>();
            foreach (SettingsSearchHit candidate in index)
            {
                if (!string.Equals(candidate.Page, item.Page, StringComparison.Ordinal)) continue;
                if (!Matches(candidate, needle)) continue;
                hits.Add(candidate);
                first ??= candidate;
            }
            if (hits.Count > 0) groups.Add(new SettingsSearchGroup(item.Page, item.Label, hits));
        }
        _searchGroups = groups;
        _firstHit = first;
    }

    /// <summary>
    /// Every whitespace-separated token of the query has to appear in one of the entry's
    /// indexed fields: the row's title/description, its config key names, and (in a Chinese
    /// UI) the English text as well. This keeps the old substring behaviour while letting a
    /// key like "font-size" or "window opacity" reach its row.
    /// </summary>
    private static bool Matches(SettingsSearchHit entry, string needle)
    {
        string[] terms = entry.Terms;
        if (terms.Length == 0) return false;
        foreach (string token in needle.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries))
        {
            bool found = false;
            foreach (string term in terms)
            {
                if (term.Length == 0) continue;
                if (term.Contains(token, StringComparison.OrdinalIgnoreCase))
                {
                    found = true;
                    break;
                }
            }
            if (!found) return false;
        }
        return true;
    }

    /// <summary>
    /// The search index, mirroring the rows each page builds in order so a hit can be matched
    /// back to its row by page, title and occurrence. Every entry carries both languages of
    /// its label/description and the config key names it edits, so a query works in either
    /// language and by key name. No control is constructed here.
    /// </summary>
    private List<SettingsSearchHit> BuildSearchIndex()
    {
        var entries = new List<SettingsSearchHit>(96);
        var seen = new Dictionary<(string Page, string Title), int>();

        static void AddTerm(List<string> terms, string? text)
        {
            if (string.IsNullOrWhiteSpace(text)) return;
            foreach (string existing in terms)
            {
                if (string.Equals(existing, text, StringComparison.Ordinal)) return;
            }
            terms.Add(text);
        }

        void Add(string page, Func<string> title, Func<string>? description = null,
            string keys = "")
        {
            string localizedTitle = title();
            string? localizedDescription = description?.Invoke();
            (string Page, string Title) key = (page, localizedTitle);
            seen.TryGetValue(key, out int occurrence);
            seen[key] = occurrence + 1;

            var terms = new List<string>(8);
            AddTerm(terms, localizedTitle);
            AddTerm(terms, localizedDescription);
            // A Chinese UI also indexes the English text, so typing "font-size" or "opacity"
            // still finds the row. An English UI searches English only.
            if (Strings.Current == Language.Chinese)
            {
                AddTerm(terms, Strings.InEnglish(title));
                if (description is not null) AddTerm(terms, Strings.InEnglish(description));
            }
            AddTerm(terms, keys);

            entries.Add(new SettingsSearchHit(page, localizedTitle, localizedDescription, occurrence)
            {
                Terms = terms.ToArray(),
            });
        }

        // general
        Add("general", () => Strings.SettingsWindowSaveState, keys: "window-save-state");
        Add("general", () => Strings.SettingsConfirmClose, keys: "confirm-close-surface");
        Add("general", () => Strings.SettingsAutoUpdate, keys: "auto-update");

        // appearance
        Add("appearance", () => Strings.SettingsLanguage, keys: "language");
        Add("appearance", () => Strings.SettingsWindowAppearance, keys: "window-theme");
        Add("appearance", () => Strings.SettingsTabPosition, keys: "tab-position");
        Add("appearance", () => Strings.SettingsPaneHeader, keys: "pane-header");
        Add("appearance", () => Strings.SettingsCompact, () => Strings.SettingsCompactDescription,
            "compact");
        Add("appearance", () => Strings.SettingsLightTheme, keys: "theme");
        Add("appearance", () => Strings.SettingsDarkTheme, keys: "theme");
        Add("appearance", () => Strings.SettingsWindowBackgroundOpacity,
            () => Strings.SettingsWindowBackgroundOpacityDescription, "window-background-opacity");
        Add("appearance", () => Strings.SettingsWindowBackdrop,
            () => Strings.SettingsWindowBackdropDescription, "window-backdrop");
        Add("appearance", () => Strings.SettingsBackgroundOpacity, keys: "background-opacity");
        Add("appearance", () => Strings.SettingsBackgroundImage, keys: "background-image");
        Add("appearance", () => Strings.SettingsBackgroundImageOpacity,
            keys: "background-image-opacity");
        Add("appearance", () => Strings.SettingsBackgroundImagePosition,
            keys: "background-image-position");
        Add("appearance", () => Strings.SettingsBackgroundImageFit, keys: "background-image-fit");
        Add("appearance", () => Strings.SettingsBackgroundImageRepeat,
            keys: "background-image-repeat");

        // terminal
        if (_config.Profiles.Count > 0)
            Add("terminal", () => Strings.SettingsNewTabProfile, keys: "new-tab-profile");
        Add("terminal", () => Strings.SettingsNewTabPosition, keys: "window-new-tab-position");
        Add("terminal", () => Strings.SettingsTabInheritWorkingDirectory,
            keys: "tab-inherit-working-directory");
        Add("terminal", () => Strings.SettingsSplitInheritWorkingDirectory,
            keys: "split-inherit-working-directory");
        Add("terminal", () => Strings.SettingsFontFamily, keys: "font-family");
        Add("terminal", () => Strings.SettingsFontSize, keys: "font-size");
        Add("terminal", () => Strings.SettingsFontFeatures, keys: "font-feature");
        Add("terminal", () => Strings.SettingsCursorShape, keys: "cursor-style");
        Add("terminal", () => Strings.SettingsCursorBlink, keys: "cursor-style-blink");
        Add("terminal", () => Strings.SettingsCopyOnSelect, keys: "copy-on-select");
        Add("terminal", () => Strings.SettingsRightClickAction, keys: "right-click-action");
        Add("terminal", () => Strings.SettingsScrollbar, keys: "scrollbar");
        for (int i = 0; i < _config.CustomShaders.Count; i++)
            Add("terminal", () => Strings.SettingsCustomShader, keys: "custom-shader");
        Add("terminal", () => Strings.SettingsAddShader, keys: "custom-shader");
        Add("terminal", () => Strings.SettingsShaderAnimation,
            keys: "custom-shader-animation");

        // profiles
        foreach (TerminalProfile profile in _config.Profiles)
        {
            TerminalProfile captured = profile;
            Add("profiles", () => captured.Name,
                () => ProfilesSettingsViewModel.ProfileSummary(captured),
                "profile name command working-directory administrator");
        }

        // notifications
        Add("notifications", () => Strings.SettingsNotifyOnFinish,
            () => Strings.SettingsNotifyOnFinishDescription, "notify-on-command-finish");
        Add("notifications", () => Strings.SettingsNotifyAfter,
            keys: "notify-on-command-finish-after");
        Add("notifications", () => Strings.SettingsNotifyBell,
            keys: "notify-on-command-finish-action");
        Add("notifications", () => Strings.SettingsNotifyToast,
            keys: "notify-on-command-finish-action");
        Add("notifications", () => Strings.SettingsNotifyProgramBlock,
            () => Strings.SettingsNotifyProgramDescription, "notify-on-program-status");
        Add("notifications", () => Strings.SettingsNotifyProgramDone,
            keys: "notify-on-program-status");
        Add("notifications", () => Strings.SettingsNotifyProgramFail,
            keys: "notify-on-program-status");
        Add("notifications", () => Strings.SettingsDesktopNotificationsAllow,
            () => Strings.SettingsDesktopNotificationsDescription, "desktop-notifications");
        Add("notifications", () => Strings.SettingsBellAudioPath, keys: "bell-audio-path");
        Add("notifications", () => Strings.SettingsBellVolume, keys: "bell-audio-volume");
        Add("notifications", () => Strings.SettingsBellSystem, keys: "bell-features");
        Add("notifications", () => Strings.SettingsBellAudio, keys: "bell-features");
        Add("notifications", () => Strings.SettingsBellAttention, keys: "bell-features");
        Add("notifications", () => Strings.SettingsBellTitle, keys: "bell-features");
        Add("notifications", () => Strings.SettingsBellBorder, keys: "bell-features");

        // keys: the same rows the page builds (catalog groups, then the safety net for a
        // bound action the groups do not list).
        foreach (KeybindRowViewModel row in Keys.AllRows)
        {
            string keyTerms = "keybind " + row.Action;
            if (Strings.Current == Language.Chinese)
                keyTerms += " " + Keys.EnglishLabelFor(row.Action);
            Add("keys", () => row.Label, keys: keyTerms);
        }

        // about
        Add("about", () => Strings.AboutRepository);
        Add("about", () => Strings.AboutLicense);

        return entries;
    }
}