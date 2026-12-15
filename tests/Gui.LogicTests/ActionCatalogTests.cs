using System;
using System.Collections.Generic;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The action table is the one definition of what a "keybind" line can name: the palette
/// builds its rows from it, the shortcut page groups it, and the dispatcher keys its
/// handlers by it. These tests pin the invariants that keep those three in step.
/// </summary>
public class ActionCatalogTests
{
    private static readonly ActionLabelContext Horizontal = new(VerticalTabs: false);
    private static readonly ActionLabelContext Vertical = new(VerticalTabs: true);

    [Fact]
    public void EveryActionHasAUniqueIdAndALabelInBothLayouts()
    {
        var ids = new HashSet<string>(StringComparer.Ordinal);
        foreach (ActionInfo info in ActionCatalog.All)
        {
            Assert.False(string.IsNullOrWhiteSpace(info.Id));
            Assert.True(ids.Add(info.Id), $"duplicate action id '{info.Id}'");
            Assert.False(string.IsNullOrWhiteSpace(info.Label(Horizontal)), info.Id);
            Assert.False(string.IsNullOrWhiteSpace(info.Label(Vertical)), info.Id);
        }
    }

    [Fact]
    public void EveryBuiltInBindingNamesACatalogAction()
    {
        // A default chord without an entry would dispatch to a palette row that no longer
        // exists, which used to be possible when the two lists were separate.
        foreach (string id in Keybinds.DefaultActionIds)
            Assert.NotNull(ActionCatalog.Find(id));
    }

    [Fact]
    public void AdjustSelectionActionsRequireAnExistingSelection()
    {
        // Ghostty's adjust_selection declines without a terminal selection so the chord goes
        // to the running program; the catalog must advertise the same precondition.
        foreach (string direction in new[] { "left", "right", "up", "down" })
        {
            ActionInfo? info = ActionCatalog.Find("adjust_selection:" + direction);
            Assert.NotNull(info);
            Assert.Equal(ActionPrecondition.Selection, info!.Precondition);
        }
    }

    [Fact]
    public void FindIsOrdinalAndMissesUnknownActions()
    {
        Assert.NotNull(ActionCatalog.Find("new_tab"));
        Assert.Null(ActionCatalog.Find("New_Tab"));
        Assert.Null(ActionCatalog.Find("no_such_action"));
    }

    [Fact]
    public void SurfaceScopeFollowsThePaneFacingActions()
    {
        // "all:" runs these once per pane.
        Assert.True(ActionCatalog.IsSurface("close_surface"));
        Assert.True(ActionCatalog.IsSurface("copy_to_clipboard:plain"));
        Assert.True(ActionCatalog.IsSurface("adjust_selection:left"));
        Assert.True(ActionCatalog.IsSurface("text:ls\n"));

        // Window and tab actions run once.
        Assert.False(ActionCatalog.IsSurface("new_tab"));
        Assert.False(ActionCatalog.IsSurface("close_tab:this"));
        Assert.False(ActionCatalog.IsSurface("quit"));
        Assert.False(ActionCatalog.IsSurface("no_such_action"));
    }

    [Fact]
    public void EveryGroupedActionAppearsInADeclaredGroup()
    {
        var declared = new HashSet<ActionGroup>();
        foreach ((ActionGroup group, string title) in ActionCatalog.Groups)
        {
            Assert.False(string.IsNullOrWhiteSpace(title));
            declared.Add(group);
        }

        foreach (ActionInfo info in ActionCatalog.All)
            if (info.Group is ActionGroup group)
                Assert.Contains(group, declared);
    }

    [Fact]
    public void EveryDeclaredGroupHasAtLeastOneAction()
    {
        foreach ((ActionGroup group, _) in ActionCatalog.Groups)
        {
            bool found = false;
            foreach (ActionInfo info in ActionCatalog.All)
            {
                if (info.Group != group) continue;
                found = true;
                break;
            }
            Assert.True(found, group.ToString());
        }
    }
}
