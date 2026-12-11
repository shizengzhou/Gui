using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Windows.System;

namespace Gui.Term;

public sealed partial class Workspace
{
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

        // Every action this build can run, grouped by the catalog so a new action lands on
        // the page without a second list to keep in step.
        foreach ((ActionGroup group, string title) in ActionCatalog.Groups)
        {
            var rows = new List<(FrameworkElement Row, Func<string> Text)>();
            var elements = new List<FrameworkElement>();
            foreach (ActionInfo info in ActionCatalog.All)
            {
                if (info.Group != group) continue;
                listed.Add(info.Id);
                FrameworkElement row = KeybindRow(KeybindLabel(labels, info.Id), info.Id);
                elements.Add(row);
                // The chords are read when the query runs, so editing a shortcut is matched
                // by its new keys without rebuilding the page.
                rows.Add((row, () => KeybindSearchText(labels, info.Id)));
            }
            FrameworkElement view = SettingsGroup(title, SettingsCard(elements.ToArray()));
            list.Children.Add(view);
            groups.Add((view, rows));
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
    /// <summary>The text a shortcut row is matched against: label, action id and current chords.</summary>
    private string KeybindSearchText(Dictionary<string, string> labels, string action) =>
        KeybindLabel(labels, action) + " " + action + " " + string.Join(' ', _keybinds.Chords(action));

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
        // The dialog's buttons live in a popup, outside the settings layer, so the page's
        // key handling would otherwise mark Enter/Cancel handled before the dialog sees it.
        _textPromptOpen = true;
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
        finally
        {
            _textPromptOpen = false;
            RefreshSettingsPageIfStale();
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
        BroadcastSettingsChange();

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
}
