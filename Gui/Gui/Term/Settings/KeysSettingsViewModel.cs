using System;
using System.Collections.Generic;
using System.Threading.Tasks;

namespace Gui.Term;

/// <summary>One shortcut action row: what it does and the chords currently bound to it.</summary>
internal sealed partial class KeybindRowViewModel
{
    private readonly KeysViewModel _owner;

    public KeybindRowViewModel(KeysViewModel owner, string action, string label)
    {
        _owner = owner;
        Action = action;
        Label = label;
    }

    public string Action { get; }
    public string Label { get; }

    /// <summary>
    /// Label, action id and current chords; in a Chinese UI the English label is included too
    /// so either language finds the row. The keys-page filter matches against it.
    /// </summary>
    public string SearchText =>
        Label + (Strings.Current == Language.Chinese ? " " + _owner.EnglishLabelFor(Action) : "") +
        " " + Action + " " + string.Join(' ', _owner.ChordTexts(Action));
}

/// <summary>One group of shortcut rows (an ActionCatalog group, or the bound-extra group).</summary>
internal sealed partial class KeybindGroupViewModel
{
    public KeybindGroupViewModel(string title, IReadOnlyList<KeybindRowViewModel> rows)
    {
        Title = title;
        Rows = rows;
    }

    public string Title { get; }
    public IReadOnlyList<KeybindRowViewModel> Rows { get; }
}

/// <summary>
/// The Keys page: the action rows grouped by the catalog and the keybind edit operations. The
/// view owns the ephemeral capture widget (swapping a cap for a read-only field); persistence
/// and conflict lookup live here.
/// </summary>
internal sealed partial class KeysViewModel : SettingsPageViewModel
{
    private readonly Dictionary<string, string> _labels;
    private readonly Dictionary<string, string> _englishLabels;
    private readonly IReadOnlyList<KeybindGroupViewModel> _groups;
    private readonly IReadOnlyList<KeybindRowViewModel> _rows;
    private Keybinds _keybinds;

    public KeysViewModel(SettingsViewModel owner) : base(owner)
    {
        _keybinds = new Keybinds(Cfg);

        var labels = new Dictionary<string, string>(StringComparer.Ordinal);
        var englishLabels = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (ActionInfo info in ActionCatalog.All)
        {
            labels[info.Id] = info.Label(Host.LabelContext);
            if (Strings.Current == Language.Chinese)
                englishLabels[info.Id] = Strings.InEnglish(() => info.Label(Host.LabelContext));
        }
        _labels = labels;
        _englishLabels = englishLabels;

        var groups = new List<KeybindGroupViewModel>();
        var rows = new List<KeybindRowViewModel>();
        var listed = new HashSet<string>(StringComparer.Ordinal);

        // Every action this build can run, grouped by the catalog so a new action lands on
        // the page without a second list to keep in step.
        foreach ((ActionGroup group, string title) in ActionCatalog.Groups)
        {
            var groupRows = new List<KeybindRowViewModel>();
            foreach (ActionInfo info in ActionCatalog.All)
            {
                if (info.Group != group) continue;
                listed.Add(info.Id);
                KeybindRowViewModel row =
                    new(this, info.Id, KeybindLabel(labels, info.Id));
                groupRows.Add(row);
                rows.Add(row);
            }
            groups.Add(new KeybindGroupViewModel(title, groupRows));
        }

        // Safety net: a bindable action the groups above forgot still shows up instead of
        // disappearing from the page. Only bound ones are added.
        var extraActions = new List<string>();
        foreach (KeyValuePair<string, string> entry in labels)
        {
            if (listed.Contains(entry.Key) || _keybinds.Chords(entry.Key).Count == 0) continue;
            extraActions.Add(entry.Key);
        }
        if (extraActions.Count > 0)
        {
            var extraRows = new List<KeybindRowViewModel>();
            foreach (string action in extraActions)
            {
                KeybindRowViewModel row = new(this, action, KeybindLabel(labels, action));
                extraRows.Add(row);
                rows.Add(row);
            }
            groups.Add(new KeybindGroupViewModel(Strings.SettingsKeysGroupOther, extraRows));
        }

        _groups = groups;
        _rows = rows;
    }

    public IReadOnlyList<KeybindGroupViewModel> Groups => _groups;
    public IReadOnlyList<KeybindRowViewModel> AllRows => _rows;

    internal IReadOnlyList<string> ChordTexts(string action) => _keybinds.Chords(action);

    internal IReadOnlyList<string> CanonicalChords(string action) =>
        _keybinds.CanonicalChords(action);

    internal string? ActionForChord(string chord) => _keybinds.ActionForChord(chord);

    internal string LabelFor(string action) => KeybindLabel(_labels, action);

    internal string EnglishLabelFor(string action) => KeybindLabel(_englishLabels, action);

    internal Task<bool> AskOverwriteAsync(string chord, string owner) =>
        Host.AskKeybindConflictAsync(chord, owner);

    /// <summary>
    /// Replaces (or clears, when <paramref name="chord"/> is null) one chord of an action;
    /// the action's other chords stay bound. <paramref name="owner"/> is the action the chord
    /// is taken away from when the user chose to overwrite.
    /// </summary>
    internal void ApplyBinding(string action, string? oldChord, string? chord, string? owner = null)
    {
        var lines = new List<string>();
        if (Cfg.Values.TryGetValue("keybind", out List<string>? current)) lines.AddRange(current);
        lines = owner is not null && chord is not null
            ? KeybindEdit.StealBinding(lines, owner, action, oldChord, chord)
            : KeybindEdit.SetBinding(lines, action, oldChord, chord);

        Config.SaveList(ConfigFile, "keybind", lines);
        Cfg.ReplaceValues("keybind", lines);
        _keybinds = new Keybinds(Cfg);
        Host.RefreshKeybinds();
        Host.Broadcast();
    }

    private static string KeybindLabel(Dictionary<string, string> labels, string action) =>
        labels.TryGetValue(action, out string? label) ? label : action;
}