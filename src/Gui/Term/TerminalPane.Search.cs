using DispatcherQueue = Microsoft.UI.Dispatching.DispatcherQueue;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;
using Windows.System;
using Gui.Term.Native;

namespace Gui.Term;

public sealed partial class TerminalPane
{
    // ---------------- search ----------------

    public bool SearchActive => _searchActive;

    /// <summary>True while the find bar itself owns keyboard focus.</summary>
    public bool SearchHasFocus => _searchBox is { FocusState: not FocusState.Unfocused };

    /// <summary>Opens the find bar over this pane and gives it keyboard focus.</summary>
    public void ShowSearch()
    {
        if (_searchBar is null || _searchBox is null) return;

        _searchActive = true;
        _searchComposing = false;
        _searchBar.IsHitTestVisible = true;
        // HideSearch recolours the buttons for the hidden frame it leaves behind; put the
        // hover colours back before the bar can be seen again.
        foreach (ChromeButton button in _searchButtons) button.ApplyTheme();
        _searchBar.Visibility = Visibility.Visible;
        _searchBox.Focus(FocusState.Programmatic);
        _searchBox.SelectAll();
        // Focus and SelectAll can race the template; repeat once the dispatcher is idle so
        // typing or pasting replaces the previous query instead of appending to it.
        TextBox box = _searchBox;
        box.DispatcherQueue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Low, () =>
        {
            if (_searchActive) box.SelectAll();
        });
        if (_searchBox.Text.Length > 0) RestartSearch();
        UpdateSearchFieldPadding();
    }

    public void HideSearch()
    {
        if (!_searchActive) return;

        _searchActive = false;
        _searchSelectPending = false;
        _searchTimer?.Stop();
        _searchQuery = string.Empty;
        bool anyHovered = false;
        foreach (ChromeButton button in _searchButtons) anyHovered |= button.ResetHover();
        // A hovered button's last rendered frame would carry the hover chip, and a hidden
        // host presents that retained frame for the first moments of its next show. Keep the
        // bar on screen for one more rendered frame so the resting face actually lands, then
        // collapse; without hover there is nothing stale to keep out.
        if (_searchBar is not null && !_searchCollapsePending)
        {
            _searchBar.IsHitTestVisible = false;
            if (anyHovered)
            {
                _searchCollapsePending = true;
                _searchCollapseSkips = 1;
                CompositionTarget.Rendering += CollapseSearchBarSoon;
            }
            else
            {
                _searchBar.Visibility = Visibility.Collapsed;
            }
        }
        if (_searchCount is not null) _searchCount.Text = string.Empty;
        UpdateSearchFieldPadding();

        _session.SearchSetNeedle(null);
        _renderer.SetSearchSpans(null);
        Redraw();
        OnSearchFocusReleased?.Invoke(this);
    }

    /// <summary>The first render after a hide still holds the click's frame; collapse after it.</summary>
    private void CollapseSearchBarSoon(object? sender, object e)
    {
        if (_searchCollapseSkips-- > 0) return;
        CompositionTarget.Rendering -= CollapseSearchBarSoon;
        _searchCollapsePending = false;
        if (_searchActive || _searchBar is null) return;
        _searchBar.Visibility = Visibility.Collapsed;
    }

    private void OnSearchKeyDown(object sender, KeyRoutedEventArgs args)
    {
        if (args.Key == VirtualKey.Escape)
        {
            args.Handled = true;
            // Ghostty keeps the find bar when there is a query and only returns focus to
            // the terminal; an empty query closes it.
            if (_searchBox is { Text.Length: > 0 }) ReleaseSearchFocus();
            else HideSearch();
            return;
        }
        if (args.Key == VirtualKey.Enter)
        {
            args.Handled = true;
            NavigateSearch(!WindowsModifierKeys.IsDown(VirtualKey.Shift));
        }
    }

    /// <summary>
    /// Opens the find bar with the current selection as the query ("search_selection").
    /// A search needle is one line, so a multi-line selection searches its first line.
    /// </summary>
    public void SearchSelection()
    {
        string text = System.Text.Encoding.UTF8.GetString(_session.CopySelection()).Trim();
        if (text.Length == 0) return;

        int lineBreak = text.IndexOfAny(new[] { '\r', '\n' });
        if (lineBreak >= 0) text = text[..lineBreak];

        ShowSearch();
        if (_searchBox is null) return;
        _searchBox.Text = text;
        _searchBox.SelectAll();
    }

    /// <summary>Moves to the next or previous match while the find bar is open.</summary>
    public void SearchNext()
    {
        if (_searchActive) NavigateSearch(true);
    }

    public void SearchPrevious()
    {
        if (_searchActive) NavigateSearch(false);
    }

    /// <summary>Gives the keyboard back to the terminal without dismissing the find bar.</summary>
    private void ReleaseSearchFocus() => OnSearchFocusReleased?.Invoke(this);

    /// <summary>Restarts the scan for the new needle and drops the old selection.</summary>
    private void RestartSearch()
    {
        _searchSelectPending = true;
        _session.SearchSetNeedle(_searchQuery);
        if (_searchCount is not null) _searchCount.Text = _searchQuery.Length == 0 ? string.Empty : "\u2026";
        _renderer.SetSearchSpans(null);
        Redraw();
        _searchTimer?.Start();
        StepSearch();
    }

    /// <summary>Advances the incremental scan; the timer keeps calling it until complete.</summary>
    private void StepSearch()
    {
        if (!_searchActive) return;

        bool complete = _session.SearchStep();

        // The first complete scan picks the newest match, like Ghostty's find bar.
        if (complete && _searchSelectPending)
        {
            _searchSelectPending = false;
            _session.SearchStats(out ulong total, out _);
            if (total > 0 && _session.SearchSelect(true))
            {
                _session.UpdateRenderState();
                UpdateScrollbar();
            }
        }

        UpdateSearchResults(complete);
        Redraw();
        if (!complete) _searchTimer?.Start();
    }

    private void NavigateSearch(bool next)
    {
        if (!_searchActive) return;
        if (!_session.SearchSelect(next))
        {
            UpdateSearchResults(true);
            return;
        }

        _session.UpdateRenderState();
        UpdateScrollbar();
        UpdateSearchResults(true);
        Redraw();
    }

    /// <summary>Pushes the viewport highlights and the "k / n" counter into the UI.</summary>
    private void UpdateSearchResults(bool complete)
    {
        _session.SearchStats(out ulong total, out ulong? selected);
        _renderer.SetSearchSpans(_session.SearchSpans());

        if (_searchCount is null) return;
        if (_searchQuery.Length == 0)
        {
            _searchCount.Text = string.Empty;
        }
        else if (total == 0)
        {
            _searchCount.Text = complete ? "-/0" : "\u2026";
        }
        else if (selected is null)
        {
            _searchCount.Text = complete ? $"-/{total}" : $"{total}+";
        }
        else
        {
            _searchCount.Text = complete ? $"{selected.Value + 1}/{total}" : $"{total}+";
        }
        UpdateSearchFieldPadding();
    }

    /// <summary>
    /// Reserves space inside the field only while the counter actually has text, so an empty
    /// query does not leave a blank strip after the caret.
    /// </summary>
    private void UpdateSearchFieldPadding()
    {
        if (_searchBox is null) return;

        double right = 10;
        if (_searchBox.Text.Length > 0)
        {
            right = 6;
            if (_searchCount is { Visibility: Visibility.Visible } &&
                !string.IsNullOrEmpty(_searchCount.Text))
            {
                // Reserve exactly as much as this counter needs, so a short "1/6" or "-/0"
                // does not leave a wide blank strip between the text and the counter.
                _searchCount.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
                right += _searchCount.DesiredSize.Width + 6;
            }
        }
        _searchBox.Padding = new Thickness(8, 5, right, 5);
    }

    /// <summary>
    /// The counter occupies the field's trailing edge, so the TextBox template's built-in
    /// clear button is removed from the visual tree's layout entirely. The template's
    /// "ButtonVisible" state re-shows it on text changes, hence the repeated call.
    /// </summary>
    private void HideSearchClearButton()
    {
        if (_searchBox is null) return;
        if (FindDescendant(_searchBox, "DeleteButton") is not Button deleteButton) return;

        deleteButton.Visibility = Visibility.Collapsed;
        deleteButton.Width = 0;
        deleteButton.MinWidth = 0;
        deleteButton.Padding = new Thickness(0);
        deleteButton.Margin = new Thickness(0);
        deleteButton.Opacity = 0;
        deleteButton.IsHitTestVisible = false;
    }

    private void HideSearchClearButtonSoon()
    {
        DispatcherQueue? queue = _searchBox?.DispatcherQueue;
        if (queue is null)
        {
            HideSearchClearButton();
            return;
        }
        queue.TryEnqueue(HideSearchClearButton);
    }

    private static FrameworkElement? FindDescendant(DependencyObject root, string name)
    {
        int count = VisualTreeHelper.GetChildrenCount(root);
        for (int i = 0; i < count; i++)
        {
            DependencyObject child = VisualTreeHelper.GetChild(root, i);
            if (child is FrameworkElement element && element.Name == name) return element;
            FrameworkElement? found = FindDescendant(child, name);
            if (found is not null) return found;
        }
        return null;
    }

    /// <summary>Re-applies the localized tooltips after a config reload changed the language.</summary>
    public void ApplyLanguage()
    {
        foreach (ActionVisual action in _actionVisuals)
        {
            string title = action.Tip();
            action.TipTitle.Text = title;
            action.Button.SetAccessibleName(title);
        }
    }

    private void OnFramePointerEntered(object sender, PointerRoutedEventArgs e) => SetHover(true);
    private void OnFramePointerMoved(object sender, PointerRoutedEventArgs e) => SetHover(true);

    private void OnFramePointerExited(object sender, PointerRoutedEventArgs e)
    {
        if (!_hovered) return;
        // A native caption drag bar over the pane header is not part of the XAML island:
        // hopping onto it raises PointerExited even though the real cursor is still inside
        // the pane, so keep the hover when the cursor says it never left.
        if (PointerInRoot?.Invoke() is { } point && FrameBoundsInRoot() is { Width: > 0 } bounds &&
            bounds.Contains(point))
        {
            return;
        }
        SetHover(false);
    }

    // PointerEntered does not always reach the frame when the pointer first lands on the
    // canvas child, so movement counts as hover too.
    private void SetHover(bool value)
    {
        if (_hovered == value) return;
        _hovered = value;
        UpdateFrameBorder();
        ApplyFocusState();

        if (value && _config.FocusFollowsMouse) OnFocus?.Invoke(this);
    }

    /// <summary>
    /// Reconciles the frame hover with the real cursor. XAML gets no pointer moves while the
    /// cursor is over a native drag bar, so the workspace calls this as the bar takes and
    /// gives up the pointer.
    /// </summary>
    internal void SyncHover(Point? rootPoint)
    {
        Rect bounds = FrameBoundsInRoot();
        SetHover(rootPoint is { } point && bounds.Width > 0 && bounds.Height > 0 &&
                 bounds.Contains(point));
    }

    private Rect FrameBoundsInRoot()
    {
        if (!(_frame.ActualWidth > 0) || !(_frame.ActualHeight > 0)) return Rect.Empty;
        try
        {
            return _frame.TransformToVisual(null)
                .TransformBounds(new Rect(0, 0, _frame.ActualWidth, _frame.ActualHeight));
        }
        catch
        {
            // Out of the visual tree while the chrome rebuilds; no bounds to test against.
            return Rect.Empty;
        }
    }

    /// <summary>
    /// The frame outline follows hover, except while a bell "border" alert is pending: that
    /// stays visible until the pane is focused or interacted with.
    /// </summary>
    private void UpdateFrameBorder()
    {
        _frame.BorderBrush = new SolidColorBrush(
            _bellBorder ? Theme.Accent()
            : _hovered ? Theme.PaneStrokeHover()
            : Theme.PaneStroke());
    }

    /// <summary>
    /// The terminal bell and "notify-on-command-finish-action = bell" share this path, so
    /// both follow "bell-features".
    /// </summary>
    public void RingBell()
    {
        if (_config.BellSystem) Win32.MessageBeep(0xFFFFFFFF);
        if (_config.BellAudio) PlayBellAudio();

        // The window decides whether it is actually in the background; a focused pane
        // can still be behind another application.
        if (_config.BellAttention) OnBellAttention?.Invoke(this);
        if (_focused) return;

        if (_config.BellBorder && !_bellBorder)
        {
            _bellBorder = true;
            ApplyFocusState();
        }
        if (_config.BellTitle && !_bellTitle && _baseTitle.Length > 0)
        {
            _bellTitle = true;
            Title = BellTitlePrefix + _baseTitle;
            OnTitle?.Invoke(this);
        }
    }

    /// <summary>True while the injected shell integration reports a running command.</summary>
    public bool CommandRunning => _session.CommandRunning;

    /// <summary>
    /// OSC 9;4 report from the program: draw it as a bar along the top of the surface.
    /// "progress-style = false" only hides the bar; the state is kept so re-enabling the
    /// option shows the current progress again.
    /// </summary>
    private void OnProgressReported(int state, int value)
    {
        _progressState = state;
        _progressValue = value;
        UpdateProgressBar();
    }

    private void UpdateProgressBar()
    {
        // SyncConfig/ApplyTheme may run before the constructor reached the bar.
        if (_progressBar is null) return;

        bool show = _config.ProgressStyle && _progressState != 0;
        _progressBar.Visibility = show ? Visibility.Visible : Visibility.Collapsed;
        if (!show) return;

        // State 2 and 4 have their own colours in the control's template; state 3 pulses.
        _progressBar.IsIndeterminate = _progressState == 3;
        _progressBar.ShowError = _progressState == 2;
        _progressBar.ShowPaused = _progressState == 4;
        _progressBar.Value = _progressValue;
    }
}
