using Microsoft.UI.Xaml.Controls;

namespace Gui.Term;

public sealed partial class Workspace
{
    /// <summary>
    /// Finds the row a search result points at, after its page has been built. The search
    /// index in <see cref="SettingsViewModel"/> and the page builders walk the rows in the
    /// same order, so the Nth row with a page and title is the one the entry described.
    /// </summary>
    private Border? FindSettingsRow(string page, string title, int occurrence)
    {
        foreach ((string rowPage, string rowTitle, _, Border row) in _settingsRows)
        {
            if (rowPage != page || rowTitle != title) continue;
            if (occurrence-- == 0) return row;
        }
        return null;
    }
}
