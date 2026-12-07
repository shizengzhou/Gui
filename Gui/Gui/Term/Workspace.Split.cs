using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Documents;
using Microsoft.UI.Xaml.Hosting;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Animation;
using Windows.Foundation;
using Windows.UI.Text;

namespace Gui.Term;

public sealed partial class Workspace
{
    /// <summary>Which side of the focused pane the new split lands on.</summary>
    private enum SplitDirection
    {
        Right,
        Down,
        Left,
        Up,
    }

    private void SplitFocusedTail(TerminalPane created, bool vertical)
    {
        FocusPane(_tabs[_active], created);
        AnimatePaneEntrance(created, vertical);
    }

    /// <summary>Every divider in the active tab returns to the middle ("equalize_splits").</summary>
    private void EqualizeSplits()
    {
        if (_tabs.Count == 0) return;
        Tab tab = _tabs[_active];
        if (tab.Root is null || tab.Root.Pane is not null) return;

        ResetSplitRatios(tab.Root);
        Relayout(tab);
    }

    private static void ResetSplitRatios(SplitNode? node)
    {
        if (node is null || node.Pane is not null) return;
        node.Ratio = 0.5;
        ResetSplitRatios(node.First);
        ResetSplitRatios(node.Second);
    }

    /// <summary>The 5% step one "resize_split" command applies.</summary>
    private const double SplitResizeStep = 0.05;

    /// <summary>
    /// Moves the divider that separates the focused pane along one axis ("resize_split").
    /// <paramref name="dx"/> is -1 / +1 for left / right and <paramref name="dy"/> for
    /// up / down.
    /// </summary>
    private void ResizeSplit(int dx, int dy)
    {
        if (_tabs.Count == 0) return;
        Tab tab = _tabs[_active];
        if (tab.Zoomed || tab.Root is null || tab.Focused is null) return;

        bool sideBySide = dx != 0;
        int direction = sideBySide ? dx : dy;
        if (direction == 0) return;
        if (!FindDivider(tab.Root, tab.Focused, sideBySide, out SplitNode? divider, out bool focusedIsFirst) ||
            divider is null)
        {
            return;
        }

        // Moving the divider towards the focused side makes that pane bigger.
        bool growFirst = focusedIsFirst == (direction > 0);
        divider.Ratio = Math.Clamp(
            divider.Ratio + (growFirst ? SplitResizeStep : -SplitResizeStep), 0.05, 0.95);
        Relayout(tab);
    }

    /// <summary>
    /// Finds the nearest ancestor split that divides the focused pane along the requested
    /// axis. Side-by-side splits carry Vertical = false and divide along X.
    /// </summary>
    private static bool FindDivider(SplitNode? node, TerminalPane pane, bool sideBySide,
        out SplitNode? divider, out bool focusedIsFirst)
    {
        divider = null;
        focusedIsFirst = false;
        if (node is null || node.Pane is not null) return false;

        if (node.Vertical != sideBySide && node.First is not null && node.Second is not null)
        {
            if (ContainsPane(node.First, pane))
            {
                divider = node;
                focusedIsFirst = true;
                return true;
            }
            if (ContainsPane(node.Second, pane))
            {
                divider = node;
                focusedIsFirst = false;
                return true;
            }
        }

        return FindDivider(node.First, pane, sideBySide, out divider, out focusedIsFirst) ||
               FindDivider(node.Second, pane, sideBySide, out divider, out focusedIsFirst);
    }

    /// <summary>
    /// Cycles the focused pane in layout order ("Focus Split: Previous / Next").
    /// </summary>
    private void CyclePane(int delta)
    {
        if (_tabs.Count == 0) return;
        Tab tab = _tabs[_active];
        if (tab.Zoomed || tab.Root is null || tab.Focused is null) return;

        var panes = new List<TerminalPane>();
        VisitPanes(tab.Root, panes.Add);
        if (panes.Count < 2) return;

        int index = panes.IndexOf(tab.Focused);
        if (index < 0) return;
        FocusPane(tab, panes[((index + delta) % panes.Count + panes.Count) % panes.Count]);
    }

    /// <summary>
    /// Moves the focus to the nearest pane in the requested direction ("Focus Split: Left"
    /// and friends). <paramref name="dx"/> is -1 / +1 for left / right and
    /// <paramref name="dy"/> for up / down.
    /// </summary>
    private void FocusPaneTowards(int dx, int dy)
    {
        if (_tabs.Count == 0) return;
        Tab tab = _tabs[_active];
        if (tab.Zoomed || tab.Root is null || tab.Focused is null) return;

        Rect origin = PaneBounds(tab.Focused);
        double ox = origin.X + origin.Width / 2.0;
        double oy = origin.Y + origin.Height / 2.0;

        TerminalPane? best = null;
        double bestDistance = double.MaxValue;
        VisitPanes(tab.Root, candidate =>
        {
            if (ReferenceEquals(candidate, tab.Focused)) return;

            Rect bounds = PaneBounds(candidate);
            double cx = bounds.X + bounds.Width / 2.0;
            double cy = bounds.Y + bounds.Height / 2.0;

            // The pane has to sit on the requested side; distance then prefers the nearest
            // neighbour and penalises panes that are far off the axis.
            double along = dx != 0 ? (cx - ox) * dx : (cy - oy) * dy;
            if (along <= 0.5) return;
            double across = dx != 0 ? Math.Abs(cy - oy) : Math.Abs(cx - ox);
            double distance = along + across;
            if (distance >= bestDistance) return;
            bestDistance = distance;
            best = candidate;
        });

        if (best is not null) FocusPane(tab, best);
    }

    private void CloseFocusedPane()
    {
        TerminalPane? pane = ActivePane();
        if (pane is null) return;

        Tab? tab = TabForPane(pane);
        if (tab is not null) ClosePane(tab, pane);
    }

    /// <summary>
    /// Closes one pane in whichever tab holds it: "all:" bindings point ActivePane() outside
    /// the active tab, so the close has to be pane-targeted rather than tab-targeted.
    /// </summary>
    private void ClosePane(Tab tab, TerminalPane pane)
    {
        if (tab.Root is null || PaneIsClosing(pane)) return;

        // A single-pane tab closes like a tab, as in Windows Terminal.
        if (tab.Root.Pane is not null)
        {
            int index = IndexOf(tab);
            if (index >= 0) CloseTab(index);
            return;
        }

        if (NeedsCloseConfirm(pane.CommandRunning))
        {
            _ = ConfirmAndClosePaneAsync(tab, pane);
            return;
        }
        RemovePane(tab, pane);
    }

    private Tab? TabForPane(TerminalPane pane)
    {
        foreach (Tab tab in _tabs)
            if (TabContainsPane(tab, pane)) return tab;
        return null;
    }

    private async Task ConfirmAndClosePaneAsync(Tab tab, TerminalPane pane)
    {
        if (!await ConfirmCloseTerminalAsync()) return;

        // The tab or the pane may have gone away while the dialog was open.
        if (!_tabs.Contains(tab) || !TabContainsPane(tab, pane)) return;
        RemovePane(tab, pane);
    }

    private void RemovePane(Tab tab, TerminalPane pane)
    {
        if (tab.Root is null || PaneIsClosing(pane)) return;

        // The tab collapsed to a single pane meanwhile: close it like a tab. The user has
        // already answered the prompt for this close, so it is not asked again.
        if (tab.Root.Pane is not null)
        {
            int index = IndexOf(tab);
            if (index >= 0) CloseTab(index, false);
            return;
        }

        bool vertical = false, closingFirst = false;
        if (tab.Zoomed || !SplitAxisForPane(tab.Root, pane, ref vertical, ref closingFirst))
        {
            FinishPaneRemoval(pane);
            return;
        }

        _closingPanes.Add(pane);
        AnimatePaneExit(pane, vertical, closingFirst);
    }

    /// <summary>
    /// The surviving side of the split grows to the full parent extent while the closing
    /// pane keeps its size and slides out past the boundary; the parent clip hides it.
    ///
    /// The timing lives in a Storyboard, the way Windows Terminal animates a split close:
    /// the closing track becomes Auto and the pane's wrapper is what the animation shrinks,
    /// so the surviving star track grows as it does. The content inside keeps its original
    /// size (and moves out at the same rate), which keeps its shell from reflowing. There is
    /// no per-frame timer here; a ticking closure over the pane's visual is what used to pin
    /// the whole XAML tree, and its shared GPU surface, after the pane was closed.
    /// </summary>
    private void AnimatePaneExit(TerminalPane pane, bool vertical, bool closingIsFirst)
    {
        FrameworkElement element = pane.Visual;
        if (VisualTreeHelper.GetParent(element) is not Grid parent || parent.Children.Count < 2 || _dispatcher is null)
        {
            FinishPaneRemoval(pane);
            return;
        }

        double closingExtent = vertical ? element.ActualHeight : element.ActualWidth;
        if (closingExtent <= 0.0)
        {
            FinishPaneRemoval(pane);
            return;
        }

        // Freeze every terminal in this tab: the split grid resizes the surviving pane on
        // every frame, and each resize would otherwise reflow a live shell. The panes get
        // one layout pass when the animation settles.
        Tab? owner = null;
        foreach (Tab candidate in _tabs)
        {
            if (!TabContainsPane(candidate, pane)) continue;
            owner = candidate;
            break;
        }
        owner?.SuspendPaneLayout();

        // Clip the split at its own bounds so the pushed pane vanishes exactly at the edge
        // instead of painting over the neighbours.
        parent.Clip = new RectangleGeometry
        {
            Rect = new Rect(0, 0, parent.ActualWidth, parent.ActualHeight),
        };

        // Collapse the 6 DIP gutter once instead of interpolating it on every frame: each
        // spacing change re-measures the whole split grid.
        parent.ColumnSpacing = 0;
        parent.RowSpacing = 0;

        int row = Grid.GetRow(element);
        int column = Grid.GetColumn(element);

        // The pane's wrapper is already the grid child, so it can be resized in place: its
        // track becomes Auto and the survivor's star track eats the freed space as the
        // wrapper shrinks. The content keeps the size it had, pinned to the outer edge, and
        // slides out with the collapsing boundary — nothing is re-parented mid-animation,
        // which would reload the Win2D canvas and blank the pane.
        FrameworkElement content = pane.PaneContent;
        if (vertical)
        {
            element.Height = closingExtent;
            element.VerticalAlignment = closingIsFirst ? VerticalAlignment.Top : VerticalAlignment.Bottom;
            content.Height = closingExtent;
            content.VerticalAlignment = element.VerticalAlignment;
            parent.RowDefinitions[row].Height = GridLength.Auto;
            // The gap track would otherwise stay as a 6 DIP strip at the edge while the
            // survivor grows; the grid is thrown away once the animation settles.
            if (parent.RowDefinitions.Count > 2)
                parent.RowDefinitions[1].Height = new GridLength(0);
        }
        else
        {
            element.Width = closingExtent;
            element.HorizontalAlignment = closingIsFirst ? HorizontalAlignment.Left : HorizontalAlignment.Right;
            content.Width = closingExtent;
            content.HorizontalAlignment = element.HorizontalAlignment;
            parent.ColumnDefinitions[column].Width = GridLength.Auto;
            if (parent.ColumnDefinitions.Count > 2)
                parent.ColumnDefinitions[1].Width = new GridLength(0);
        }

        var shift = new CompositeTransform();
        content.RenderTransform = shift;
        double sign = closingIsFirst ? -1.0 : 1.0;

        var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
        var duration = new Duration(TimeSpan.FromMilliseconds(110));

        var shrink = new DoubleAnimation
        {
            From = closingExtent,
            To = 0.0,
            Duration = duration,
            EasingFunction = ease,
            // Width and Height are layout properties, so XAML only animates them when the
            // dependent animation is asked for explicitly.
            EnableDependentAnimation = true,
        };
        Storyboard.SetTarget(shrink, element);
        Storyboard.SetTargetProperty(shrink, vertical ? "Height" : "Width");

        var slide = new DoubleAnimation
        {
            From = 0.0,
            To = sign * closingExtent,
            Duration = duration,
            EasingFunction = ease,
            EnableDependentAnimation = true,
        };
        Storyboard.SetTarget(slide, shift);
        Storyboard.SetTargetProperty(slide, vertical ? "TranslateY" : "TranslateX");

        var board = new Storyboard { Duration = duration };
        board.Children.Add(shrink);
        board.Children.Add(slide);

        EventHandler<object> completed = (_, _) =>
        {
            // The tree surgery is posted instead of run here: it releases this storyboard
            // and the pane's split grid while the Completed handler is still on the stack.
            _dispatcher.TryEnqueue(() =>
            {
                if (!PaneIsClosing(pane)) return;
                FinishPaneRemoval(pane);
                // The rebuild has just placed the survivors in new cells. Run the XAML
                // layout pass before the terminals reflow once: resuming first measured
                // the old tree (and left survivors laid out against their previous cell).
                _surfaceHost.UpdateLayout();
                owner?.ResumePaneLayout();
            });
        };
        board.Completed += completed;

        _exitAnimations.Add(new ExitAnimation
        {
            Pane = pane,
            Board = board,
            Completed = completed,
            ClipOwner = parent,
        });
        board.Begin();
    }

    private void RetireExit(TerminalPane pane)
    {
        for (int i = _exitAnimations.Count - 1; i >= 0; i--)
        {
            if (!ReferenceEquals(_exitAnimations[i].Pane, pane)) continue;
            StopExitAnimation(_exitAnimations[i]);
            _exitAnimations.RemoveAt(i);
        }
    }

    /// <summary>
    /// Stops the close animation and detaches its completion handler. The handler captures
    /// the closing pane, so a storyboard the animation system still holds would keep that
    /// pane (and its whole XAML tree) alive after the animation was abandoned.
    /// </summary>
    private static void StopExitAnimation(ExitAnimation entry)
    {
        if (entry.ClipOwner is { } clipOwner) clipOwner.Clip = null;
        entry.ClipOwner = null;
        if (entry.Board is not { } board) return;
        entry.Board = null;
        if (entry.Completed is { } completed) board.Completed -= completed;
        board.Stop();
    }

    private void FinishPaneRemoval(TerminalPane pane)
    {
        RetireExit(pane);
        _closingPanes.Remove(pane);
        ForgetPane(pane);

        for (int index = 0; index < _tabs.Count; index++)
        {
            Tab tab = _tabs[index];
            if (!TabContainsPane(tab, pane)) continue;

            // The pane is leaving the tab whichever way the tree ends up, so its shell stops
            // here; a pane that is dropped without this keeps its ConPTY host for good.
            pane.Close();

            if (tab.Root is null || tab.Root.Pane is not null)
            {
                // The close was already approved (or the shell exited on its own).
                CloseTab(index, false);
                return;
            }

            bool found = false;
            TerminalPane? next = null;
            tab.Root = RemoveLeaf(tab.Root, pane, ref found, ref next);
            if (!found || tab.Root is null) return;
            tab.Zoomed = false;

            Relayout(tab);
            next ??= FirstPane(tab.Root);
            if (next is not null) FocusPane(tab, next);
            return;
        }
    }

    /// <summary>
    /// Finds the split that directly owns the pane so the exit animation grows the
    /// surviving side and pushes the pane out along the same axis.
    /// </summary>
    private static bool SplitAxisForPane(SplitNode? node, TerminalPane pane, ref bool vertical, ref bool closingFirst)
    {
        if (node is null || node.Pane is not null) return false;

        if (node.First is { Pane: not null } && ReferenceEquals(node.First.Pane, pane))
        {
            vertical = node.Vertical;
            closingFirst = true;
            return true;
        }
        if (node.Second is { Pane: not null } && ReferenceEquals(node.Second.Pane, pane))
        {
            vertical = node.Vertical;
            closingFirst = false;
            return true;
        }
        return SplitAxisForPane(node.First, pane, ref vertical, ref closingFirst) ||
               SplitAxisForPane(node.Second, pane, ref vertical, ref closingFirst);
    }

    private bool PaneIsClosing(TerminalPane pane) => _closingPanes.Contains(pane);

    /// <summary>
    /// The layout reflows instantly; the new pane fades and slides in from the split
    /// direction so the resize reads as motion.
    /// </summary>
    /// <summary>
    /// The split opens like Windows Terminal's: the surviving side starts at full size and
    /// the new pane's track grows from zero over 200 ms, while the pane inside keeps its
    /// final size, pinned to the boundary, so its shell never reflows during the slide.
    /// The pane used to snap to its slot with a 100 ms fade, which read as instant.
    /// </summary>
    private void AnimatePaneEntrance(TerminalPane pane, bool vertical)
    {
        SettleEntrance();

        FrameworkElement element = pane.Visual;
        Tab? owner = null;
        foreach (Tab candidate in _tabs)
        {
            if (!TabContainsPane(candidate, pane)) continue;
            owner = candidate;
            break;
        }
        bool isFirst = false;
        SplitNode? node = null;
        if (owner?.Root is null || !PaneIsFirstLeaf(owner.Root, pane, ref vertical, ref isFirst, out node) ||
            VisualTreeHelper.GetParent(element) is not Grid parent || _dispatcher is null)
        {
            FadePaneIn(element);
            return;
        }

        // The rebuild has been placed but not laid out, so the final extent is only known
        // after a synchronous pass.
        _surfaceHost.UpdateLayout();
        double extent = vertical ? element.ActualHeight : element.ActualWidth;
        if (extent <= 1.0)
        {
            FadePaneIn(element);
            return;
        }

        owner.SuspendPaneLayout();

        // Clip the split at its own bounds: the pane's content overflows its shrinking host
        // on the outer side until the boundary reaches the final position.
        parent.Clip = new RectangleGeometry
        {
            Rect = new Rect(0, 0, parent.ActualWidth, parent.ActualHeight),
        };

        FrameworkElement content = pane.PaneContent;
        int track = vertical ? Grid.GetRow(element) : Grid.GetColumn(element);
        if (vertical)
        {
            element.Height = 0.0;
            element.VerticalAlignment = isFirst ? VerticalAlignment.Top : VerticalAlignment.Bottom;
            content.Height = extent;
            // Inner edge: the pane's edge on the boundary side follows the growing track.
            content.VerticalAlignment = isFirst ? VerticalAlignment.Bottom : VerticalAlignment.Top;
            parent.RowDefinitions[track].Height = GridLength.Auto;
        }
        else
        {
            element.Width = 0.0;
            element.HorizontalAlignment = isFirst ? HorizontalAlignment.Left : HorizontalAlignment.Right;
            content.Width = extent;
            content.HorizontalAlignment = isFirst ? HorizontalAlignment.Right : HorizontalAlignment.Left;
            parent.ColumnDefinitions[track].Width = GridLength.Auto;
        }

        var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
        var duration = new Duration(TimeSpan.FromMilliseconds(200));
        var grow = new DoubleAnimation
        {
            From = 0.0,
            To = extent,
            Duration = duration,
            EasingFunction = ease,
            // Width and Height are layout properties, so XAML only animates them when the
            // dependent animation is asked for explicitly.
            EnableDependentAnimation = true,
        };
        Storyboard.SetTarget(grow, element);
        Storyboard.SetTargetProperty(grow, vertical ? "Height" : "Width");

        var board = new Storyboard { Duration = duration };
        board.Children.Add(grow);

        EventHandler<object> completed = (_, _) =>
            _dispatcher.TryEnqueue(SettleEntrance);
        board.Completed += completed;

        _entrance = new EntranceAnimation
        {
            Tab = owner,
            Node = node!,
            Element = element,
            Content = content,
            Board = board,
            Completed = completed,
            Vertical = vertical,
            IsFirst = isFirst,
            Track = track,
            ClipOwner = parent,
        };
        board.Begin();

        FadePaneIn(element);
    }

    /// <summary>The new pane's content fades in under the window while the track grows.</summary>
    private static void FadePaneIn(FrameworkElement element)
    {
        try
        {
            var compositor = CompositionTarget.GetCompositorForCurrentThread();
            var visual = ElementCompositionPreview.GetElementVisual(element);

            var ease = compositor.CreateCubicBezierEasingFunction(
                new System.Numerics.Vector2(0.1f, 0.9f), new System.Numerics.Vector2(0.2f, 1.0f));

            var fade = compositor.CreateScalarKeyFrameAnimation();
            fade.InsertKeyFrame(0.0f, 0.0f);
            fade.InsertKeyFrame(1.0f, 1.0f, ease);
            fade.Duration = TimeSpan.FromMilliseconds(180);
            visual.StartAnimation("Opacity", fade);
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.AnimatePaneEntrance", error);
        }
    }

    /// <summary>
    /// Finds the split that directly owns <paramref name="pane"/> and which side it is on,
    /// so the entrance animation knows the axis and the edge to grow from.
    /// </summary>
    private static bool PaneIsFirstLeaf(SplitNode node, TerminalPane pane, ref bool vertical,
        ref bool isFirst, out SplitNode? owner)
    {
        owner = null;
        if (node.Pane is not null) return false;
        if (node.First is { Pane: not null } first && ReferenceEquals(first.Pane, pane))
        {
            vertical = node.Vertical;
            isFirst = true;
            owner = node;
            return true;
        }
        if (node.Second is { Pane: not null } second && ReferenceEquals(second.Pane, pane))
        {
            vertical = node.Vertical;
            isFirst = false;
            owner = node;
            return true;
        }
        return PaneIsFirstLeaf(node.First!, pane, ref vertical, ref isFirst, out owner) ||
               PaneIsFirstLeaf(node.Second!, pane, ref vertical, ref isFirst, out owner);
    }

    /// <summary>
    /// Ends the entrance animation early: stops it, releases the pinning and puts the
    /// split's track back to its star weight, so a rebuild that follows starts from the
    /// normal three-track layout again.
    /// </summary>
    private void SettleEntrance()
    {
        EntranceAnimation? entrance = _entrance;
        if (entrance is null) return;
        _entrance = null;
        StopEntrance(entrance);

        FrameworkElement element = entrance.Element;
        element.ClearValue(FrameworkElement.WidthProperty);
        element.ClearValue(FrameworkElement.HeightProperty);
        entrance.Content.ClearValue(FrameworkElement.WidthProperty);
        entrance.Content.ClearValue(FrameworkElement.HeightProperty);

        if (entrance.ClipOwner is { } clipOwner) clipOwner.Clip = null;
        double weight = entrance.IsFirst ? entrance.Node.Ratio : 1.0 - entrance.Node.Ratio;
        if (VisualTreeHelper.GetParent(element) is not Grid parent) return;
        if (entrance.Vertical)
        {
            element.VerticalAlignment = VerticalAlignment.Stretch;
            entrance.Content.VerticalAlignment = VerticalAlignment.Stretch;
            parent.RowDefinitions[entrance.Track].Height = new GridLength(weight, GridUnitType.Star);
        }
        else
        {
            element.HorizontalAlignment = HorizontalAlignment.Stretch;
            entrance.Content.HorizontalAlignment = HorizontalAlignment.Stretch;
            parent.ColumnDefinitions[entrance.Track].Width = new GridLength(weight, GridUnitType.Star);
        }

        entrance.Tab.ResumePaneLayout();
    }

    private static void StopEntrance(EntranceAnimation entrance)
    {
        if (entrance.Board is not { } board) return;
        entrance.Board = null;
        if (entrance.Completed is { } completed) board.Completed -= completed;
        board.Stop();
    }

    /// <summary>One split opening: the track grows from zero while the pane is held at its
    /// final size, then the track goes back to its ratio.</summary>
    private sealed class EntranceAnimation
    {
        public Tab Tab = null!;
        public SplitNode Node = null!;
        public FrameworkElement Element = null!;
        public FrameworkElement Content = null!;
        public Storyboard? Board;
        public EventHandler<object>? Completed;
        public bool Vertical;
        public bool IsFirst;
        public int Track;
        // Cleared when the entrance settles: the nested grid survives and later grows, and a
        // stale clip would keep the survivors hidden past its old bounds.
        public Grid? ClipOwner;
    }

/// <summary>
    /// The zoom transition runs the focused pane between the two rectangles a layout rebuild
    /// would otherwise snap between: it is scaled from where it was to where it lands, so the
    /// change reads as motion. Only a zoom-out brings siblings back, and they fade in under the
    /// shrinking pane.
    /// </summary>
    private sealed class ZoomTransition
    {
        public Tab Tab = null!;
        public FrameworkElement Element = null!;
        // Stopped and detached when the transition settles: a storyboard the animation
        // system still holds keeps its Completed handler, and that handler captures the
        // pane's visual and its siblings.
        public Storyboard? Board;
        public EventHandler<object>? Completed;
        public readonly List<FrameworkElement> Siblings = new();
    }

    private Rect PaneBounds(TerminalPane pane)
    {
        FrameworkElement element = pane.Visual;
        if (element.ActualWidth <= 0.0 || element.ActualHeight <= 0.0) return default;
        Point origin = element.TransformToVisual(_surfaceHost).TransformPoint(new Point(0, 0));
        return new Rect(origin.X, origin.Y, element.ActualWidth, element.ActualHeight);
    }

    private void AnimateZoomTransition(Tab tab, TerminalPane pane, Rect before)
    {
        if (_dispatcher is null || before.Width <= 1.0 || before.Height <= 1.0) return;

        // The rebuild has not been laid out yet, so the destination is only known after a
        // synchronous pass.
        _surfaceHost.UpdateLayout();
        Rect after = PaneBounds(pane);
        if (after.Width <= 1.0 || after.Height <= 1.0) return;
        if (Math.Abs(after.Width - before.Width) < 0.5 && Math.Abs(after.Height - before.Height) < 0.5)
            return;

        // Freeze the grids: a scaled visual does not reflow the shell, and the one layout pass
        // at the end settles the new size.
        tab.SuspendPaneLayout();

        FrameworkElement element = pane.Visual;
        element.RenderTransformOrigin = new Point(0, 0);
        var transform = new CompositeTransform();
        element.RenderTransform = transform;
        // A zoom-out shrinks the pane back into its cell; it has to paint over the sibling it
        // crosses on the way in.
        Canvas.SetZIndex(element, 1);

        var transition = new ZoomTransition { Tab = tab, Element = element };
        if (!tab.Zoomed)
        {
            ForEachPane(tab, other =>
            {
                if (ReferenceEquals(other, pane)) return;
                other.Visual.Opacity = 0.0;
                transition.Siblings.Add(other.Visual);
            });
        }

        // Scale and translation are both linear in the eased progress the old frame loop
        // computed, so one start/end pair per property reproduces it exactly — and these are
        // independent animations, run by the compositor rather than on the UI thread.
        double scaleX = before.Width / after.Width;
        double scaleY = before.Height / after.Height;
        var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
        var duration = new Duration(TimeSpan.FromMilliseconds(180));
        var board = new Storyboard { Duration = duration };
        AddZoomAnimation(board, transform, "ScaleX", scaleX, 1.0, duration, ease);
        AddZoomAnimation(board, transform, "ScaleY", scaleY, 1.0, duration, ease);
        AddZoomAnimation(board, transform, "TranslateX", before.X - after.X * scaleX, 0.0, duration, ease);
        AddZoomAnimation(board, transform, "TranslateY", before.Y - after.Y * scaleY, 0.0, duration, ease);
        foreach (FrameworkElement sibling in transition.Siblings)
            AddZoomAnimation(board, sibling, "Opacity", 0.0, 1.0, duration, ease);

        EventHandler<object> completed = (_, _) =>
            // Posted like the close animation's teardown: it releases the storyboard while
            // its Completed handler is still on the stack.
            _dispatcher.TryEnqueue(() => SettleZoomTransition());
        board.Completed += completed;
        transition.Board = board;
        transition.Completed = completed;
        _zoomTransition = transition;
        board.Begin();
    }

    /// <summary>Adds one key value pair to a zoom storyboard.</summary>
    private static void AddZoomAnimation(Storyboard board, DependencyObject target, string property,
        double from, double to, Duration duration, EasingFunctionBase ease)
    {
        var animation = new DoubleAnimation
        {
            From = from,
            To = to,
            Duration = duration,
            EasingFunction = ease,
            EnableDependentAnimation = true,
        };
        Storyboard.SetTarget(animation, target);
        Storyboard.SetTargetProperty(animation, property);
        board.Children.Add(animation);
    }

    /// <summary>Puts the pane back into its final geometry and releases the frozen grids.</summary>
    private void SettleZoomTransition()
    {
        ZoomTransition? transition = _zoomTransition;
        if (transition is null) return;
        _zoomTransition = null;

        StopZoomAnimation(transition);
        transition.Element.RenderTransform = null;
        transition.Element.RenderTransformOrigin = new Point(0.5, 0.5);
        Canvas.SetZIndex(transition.Element, 0);
        foreach (FrameworkElement sibling in transition.Siblings) sibling.Opacity = 1.0;
        transition.Tab.ResumePaneLayout();
    }

    /// <summary>
    /// Stops the zoom storyboard and detaches its completion handler. The handler captures
    /// the pane's visual and its siblings, so a storyboard the animation system still holds
    /// would keep that whole XAML tree alive after the transition was abandoned.
    /// </summary>
    private static void StopZoomAnimation(ZoomTransition transition)
    {
        if (transition.Board is not { } board) return;
        transition.Board = null;
        if (transition.Completed is { } completed) board.Completed -= completed;
        board.Stop();
    }

    private void CloseTab(int index, bool confirm = true)
    {
        if (index < 0 || index >= _tabs.Count) return;

        Tab closing = _tabs[index];
        // The last tab takes the window with it; its close handler does the asking.
        if (confirm && _tabs.Count > 1 && NeedsCloseConfirm(TabHasRunningCommand(closing)))
        {
            _ = ConfirmAndCloseTabAsync(closing);
            return;
        }

        CloseTabNow(index);
    }

    private async Task ConfirmAndCloseTabAsync(Tab tab)
    {
        if (!await ConfirmCloseTerminalAsync()) return;

        // The tab may have gone away while the dialog was open.
        int index = IndexOf(tab);
        if (index >= 0) CloseTabNow(index);
    }

    private static bool TabHasRunningCommand(Tab tab)
    {
        bool running = false;
        ForEachPane(tab, pane =>
        {
            if (pane.CommandRunning) running = true;
        });
        return running;
    }

    private void CloseTabNow(int index)
    {
        if (index < 0 || index >= _tabs.Count) return;
        SettleZoomTransition();

        // A rename that is still open on this chip goes away with it; otherwise a closed
        // editor would keep the keyboard away from the terminal.
        if (_tabs[index].Renaming) EndRename(_tabs[index], false);

        if (_tabs.Count == 1)
        {
            // The last tab takes the window with it, like Ghostty. Leaving the tab in place
            // keeps the normal window-close path in charge, so "confirm-close-surface" can
            // still ask before a running command is stopped.
            _dispatcher?.TryEnqueue(() => _window?.Close());
            return;
        }

        // The tab is about to destroy its panes: drop any close animation that still
        // refers to one of them.
        Tab closing = _tabs[index];
        ForEachPane(closing, pane =>
        {
            RetireExit(pane);
            _closingPanes.Remove(pane);
            ForgetPane(pane);
            // The tab is leaving the tree, so its shells have to stop here: nothing else
            // reaches them, and a ConPTY that stays alive keeps its console host too.
            pane.Close();
        });
        StopChipSpring(closing);

        int previous = _active;
        bool settingsActive = _settingsActive;
        _chipHost.Children.RemoveAt(index);
        _tabs.RemoveAt(index);

        // Closing a tab behind the active one must leave the selection alone: taking the
        // closed index would jump the selection forward (close the tab next to the active
        // one and the tab after it took over).
        Activate(TabSelection.AfterClose(previous, index, _tabs.Count));

        // The settings page sits in front of the tabs, so a close underneath it does not
        // switch it away.
        if (settingsActive) ActivateSettingsTab();
        App.MarkSessionDirty();
    }

    // ---------------- headers ----------------

    /// <summary>
    /// Re-paints every chip. Coalesced and posted: the chip visuals are mutated from
    /// pointer handlers (hover, click) and from the tab strip's own scrolling, and changing
    /// text/font/automation properties while WinUI is still dispatching that input
    /// fail-fasts the process (0xC000027B).
    /// </summary>
    private void UpdateHeaders()
    {
        if (_headersQueued) return;
        _headersQueued = true;

        if (_dispatcher is null)
        {
            _headersQueued = false;
            ApplyHeaders();
            return;
        }
        _dispatcher.TryEnqueue(() =>
        {
            _headersQueued = false;
            Diag.Guard("ws.headers", ApplyHeaders);
        });
    }

    /// <summary>
    /// Hands the caption buttons' width to the pane that owns the island's top-right corner:
    /// the side layouts lift the island under them, so only that pane has to move its actions
    /// out of the way.
    /// </summary>
    private void ApplyPaneInsets(Tab tab)
    {
        if (_placement == TabPlacement.Top)
        {
            ForEachPane(tab, pane =>
            {
                pane.SetActionsInset(0.0);
                pane.SetInfoInset(0.0);
            });
            return;
        }

        // The chrome floats over the island in the side layouts, so the two corner panes have
        // to keep clear of whatever sits on top of them: the caption buttons on the right,
        // and the rail's own buttons when the rail is collapsed — on the left when it lives on
        // the left, on the right when it lives on the right.
        // Zooming paints the focused pane alone, so it is the one sitting in the corners the
        // floating chrome covers, whatever the split tree says.
        TerminalPane? left = tab.Zoomed ? tab.Focused : TopLeftPane(tab.Root);
        TerminalPane? right = tab.Zoomed ? tab.Focused : TopRightPane(tab.Root);

        // The inset follows the slide instead of switching when it lands, so the shell icon
        // and the action buttons travel with the rail rather than jumping at the end.
        double collapse = _sidebarCollapseFraction;

        // The caption buttons only hover over the pane while the island runs to the window's
        // right edge: always with a left rail, and with a right rail only once it is collapsed
        // (an open right rail takes that corner for itself).
        bool islandUnderCaptions = _placement != TabPlacement.Top;

        // The rail toggle floats over the pane's corner when the rail is collapsed. Its
        // button is 30 DIP wide; only that width plus a small gap is needed, since the pane
        // header adds its own 10 DIP of padding on top of this inset.
        double railButtons = (_placement == TabPlacement.Right ? 38.0 : 32.0) * collapse;

        ForEachPane(tab, pane =>
        {
            bool isRight = ReferenceEquals(pane, right);
            bool isLeft = ReferenceEquals(pane, left);
            // 138 = the three 46px caption buttons plus the 6px gap the header keeps to the
            // pane's right edge; the pane header's own 6px trailing margin then leaves the
            // same 6px between the action buttons and the first caption button.
            double captions = _placement == TabPlacement.Right ? 138.0 * collapse : 138.0;
            double actions = isRight && islandUnderCaptions ? captions : 0.0;
            if (isRight && _placement == TabPlacement.Right) actions += railButtons;
            pane.SetActionsInset(actions);
            pane.SetInfoInset(isLeft && _placement == TabPlacement.Left ? railButtons : 0.0);
        });
    }

    /// <summary>Walks to the leaf that ends up in the top-left corner of the split tree.</summary>
    private static TerminalPane? TopLeftPane(SplitNode? node)
    {
        while (node is not null && node.Pane is null) node = node.First;
        return node?.Pane;
    }

    /// <summary>Walks to the leaf that ends up in the top-right corner of the split tree.</summary>
    private static TerminalPane? TopRightPane(SplitNode? node)
    {
        while (node is not null && node.Pane is null)
            node = node.Vertical ? node.First : node.Second;
        return node?.Pane;
    }

    /// <summary>
    /// Active chips are semibold, and bold text is wider than regular text: without this the
    /// chip grows when it is activated and shoves every neighbour along. Reserving the
    /// heavier width keeps every chip the size it has while active.
    /// </summary>
    private static void PinChipTitleWidth(Tab tab)
    {
        FontWeight weight = tab.ChipText.FontWeight;
        // MinWidth takes part in Measure, so measuring with the previous pin still applied
        // would return at least that width and the chip could only ever grow: any long title
        // (a path, a build step) would widen it permanently. Measure the bare text instead.
        tab.ChipText.MinWidth = 0;
        tab.ChipText.FontWeight = FontWeights.SemiBold;
        tab.ChipText.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        double width = tab.ChipText.DesiredSize.Width;
        tab.ChipText.FontWeight = weight;

        // The chip is capped at 220 DIP; a longer title trims there instead of widening it.
        tab.ChipText.MinWidth = Math.Min(width, 200.0);
    }

    /// <summary>
    /// Tooltip mirrors Windows Terminal's _UpdateToolTip: "&lt;shell name&gt;: &lt;title&gt;"
    /// unless the two are equal, then the switch-to-tab chord on an italic line. The chord is
    /// read from the live bindings, so the tip also follows a rebound goto_tab:1..8.
    /// </summary>
    private void UpdateChipTip(Tab tab)
    {
        int index = _tabs.IndexOf(tab);
        string shortcut = index is >= 0 and < 8
            ? _keybinds.Label("goto_tab:" + (index + 1), "alt+" + (index + 1))
            : string.Empty;
        string profile = tab.Focused is not null ? ShellDisplayName(tab.Focused.ShellCommand()) : string.Empty;
        string heading = profile.Length == 0 || tab.Title == profile ? tab.Title : profile + ": " + tab.Title;
        string content = shortcut.Length == 0 ? heading : heading + "\n" + shortcut;
        if (content == tab.ChipTipContent) return;

        tab.ChipTipContent = content;
        tab.ChipTipText.Inlines.Clear();
        tab.ChipTipText.Inlines.Add(new Run { Text = heading });
        if (shortcut.Length > 0)
        {
            tab.ChipTipText.Inlines.Add(new LineBreak());
            tab.ChipTipText.Inlines.Add(new Run { Text = shortcut, FontStyle = FontStyle.Italic });
        }
    }

    private void ApplyHeaders()
    {
        for (int index = 0; index < _tabs.Count; index++)
        {
            Tab tab = _tabs[index];
            bool active = index == _active;

            if (tab.ChipText.Text != tab.Title)
            {
                tab.ChipText.Text = tab.Title;
                // The chip is drawn on a Border, so its title has to be given to the shell
                // that can take focus for it.
                AutomationProperties.SetName(tab.ChipFocus, tab.Title);
                PinChipTitleWidth(tab);
            }
            // Active chips merge into the content island (app theme); inactive ones sit on
            // the title strip and follow the window theme.
            tab.ChipText.Foreground = active ? TextStrongBrush()
                : tab.Hovered ? ChromeTextStrongBrush() : ChromeTextBodyBrush();
            tab.ChipText.FontWeight = active ? FontWeights.SemiBold : FontWeights.Normal;

            // The chip icon follows the tab's pane, like its header. A tab that was never
            // activated (opened by the CLI, or restored at startup) has no focused pane yet,
            // so it falls back to the one that will be shown when the tab is opened.
            TerminalPane? shown = tab.Focused ?? FirstPane(tab.Root);
            ImageSource? iconSource = shown?.ShellIconSource;
            if (!ReferenceEquals(iconSource, tab.ChipIconSource))
            {
                tab.ChipIconSource = iconSource;
                if (iconSource is null)
                {
                    // Nothing to show yet: leave the slot empty rather than a fallback glyph.
                    tab.ChipIcon.Visibility = Visibility.Collapsed;
                }
                else
                {
                    tab.ChipIcon.Source = iconSource;
                    tab.ChipIcon.Visibility = Visibility.Visible;
                }
            }

            // The chip reports what that pane's program says it is doing (OSC 7501).
            if (shown?.ProgramStatus is { State: not ProgramState.Idle } reported)
            {
                tab.ChipStatusDot.Visibility = Visibility.Visible;
                tab.ChipStatusDot.Fill = new SolidColorBrush(Theme.ProgramStatusColor(reported.State));
            }
            else
            {
                tab.ChipStatusDot.Visibility = Visibility.Collapsed;
            }

            UpdateChipTip(tab);

            tab.Chip.Background = active ? TermBgBrush()
                : tab.Hovered ? ChromeChipHoverBrush() : ClearBrush();

            // The × sits on the chip's own fill, so its grey has to follow that fill: the
            // terminal surface while the tab is active, the window strip otherwise. Reading
            // it from the window alone left a dark × on a dark chip as soon as the window
            // and the terminal theme disagreed.
            tab.ChipClose.SetColors(
                active ? Theme.PaneIconFaint : Theme.ChromeIconFaint,
                active ? Theme.PaneIconStrong : Theme.ChromeIconBody,
                // A neutral hover, like the chip's own: red belongs to the window's close
                // caption, not to closing a tab.
                hoverFill: active ? Theme.CloseButtonHover : Theme.ChromeCloseButtonHover);

            // Keep the button in the layout so hovering never changes the tab width; only
            // its opacity and hit testing follow the hover state.
            bool showClose = tab.Hovered || active;
            tab.ChipClose.Visibility = Visibility.Visible;
            tab.ChipClose.Opacity = showClose ? 1.0 : 0.0;
            tab.ChipClose.IsHitTestVisible = showClose;
            // Hiding the button under the pointer raises no PointerExited, so it would keep
            // its hover chip and paint it again the next time a hover reveals it. Return it
            // to rest while it is out of reach (the find bar does the same when it hides).
            if (!showClose) tab.ChipClose.ResetHover();

            bool previousHovered = index > 0 && _tabs[index - 1].Hovered;
            bool showDivider = TabSeparators.Show(index, _active, tab.Hovered, previousHovered,
                _placement == TabPlacement.Top);
            tab.ChipDivider.Opacity = showDivider ? 1.0 : 0.0;

            ApplyPaneInsets(tab);

            // Roving tab stop: only the active chip is reachable with Tab.
            tab.ChipFocus.IsTabStop = active;
            Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(tab.ChipFocus, Strings.TabName(tab.Title));
            Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(tab.ChipClose, Strings.CloseTab);
        }

        if (_ensureActiveVisible && EnsureActiveVisible()) _ensureActiveVisible = false;
        UpdateStatus();
    }

    private void UpdateStatus()
    {
        if (_window is null) return;

        // A title set through "Change Window Title" wins; "title" pins it from config;
        // otherwise it follows the focused surface.
        string title = _windowTitleOverride ?? _config.WindowTitle;
        if (title.Length == 0)
        {
            title = "Terminal";
            if (_settingsActive)
            {
                title = Strings.SettingsTitle;
            }
            else if (_tabs.Count > 0)
            {
                Tab tab = _tabs[_active];
                if (tab.Focused is not null && tab.Focused.Title.Length > 0) title = tab.Focused.Title;
                else if (tab.Title.Length > 0) title = tab.Title;
            }
        }

        // Keep the taskbar / alt-tab entry in sync with the active tab.
        try
        {
            _window.AppWindow.Title = title;
        }
        catch
        {
            // The window may already be closing.
        }
    }
}
