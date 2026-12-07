using System;
using System.Collections.Generic;
using Microsoft.UI.Xaml.Controls;

namespace Gui.Term;

public sealed partial class Workspace
{
    /// <summary>
    /// One row the settings search can offer. The page and title are all a result needs: the
    /// row itself is looked up after its page has been built, so searching never has to build
    /// a page. <see cref="Occurrence"/> tells rows that share a title apart (the custom shader
    /// chain repeats one label once per entry).
    /// </summary>
    private readonly record struct SettingsSearchEntry(
        string Page, string Title, string? Description, int Occurrence);

    /// <summary>
    /// Builds the search index from the live configuration. It mirrors the rows each page
    /// builder creates, in the order they appear, so a result can be matched back to its row
    /// by page, title and occurrence; nothing here constructs a control or touches a page.
    /// The strings are read now, which keeps the index in the active language.
    /// </summary>
    private List<SettingsSearchEntry> SettingsSearchIndex()
    {
        var entries = new List<SettingsSearchEntry>(96);
        var seen = new Dictionary<(string Page, string Title), int>();

        void Add(string page, string title, string? description = null)
        {
            (string Page, string Title) key = (page, title);
            seen.TryGetValue(key, out int occurrence);
            seen[key] = occurrence + 1;
            entries.Add(new SettingsSearchEntry(page, title, description, occurrence));
        }

        // general
        Add("general", Strings.SettingsWindowSaveState);
        Add("general", Strings.SettingsProgramResume);
        Add("general", Strings.SettingsProgramResumeCommands);
        Add("general", Strings.SettingsConfirmClose);
        Add("general", Strings.SettingsAutoUpdate);

        // appearance
        Add("appearance", Strings.SettingsLanguage);
        Add("appearance", Strings.SettingsWindowAppearance);
        Add("appearance", Strings.SettingsTabPosition);
        Add("appearance", Strings.SettingsPaneHeader);
        Add("appearance", Strings.SettingsCompact, Strings.SettingsCompactDescription);
        Add("appearance", Strings.SettingsLightTheme);
        Add("appearance", Strings.SettingsDarkTheme);
        Add("appearance", Strings.SettingsBackgroundOpacity);
        Add("appearance", Strings.SettingsBackgroundBlur);
        Add("appearance", Strings.SettingsBackgroundImage);
        Add("appearance", Strings.SettingsBackgroundImageOpacity);
        Add("appearance", Strings.SettingsBackgroundImagePosition);
        Add("appearance", Strings.SettingsBackgroundImageFit);
        Add("appearance", Strings.SettingsBackgroundImageRepeat);

        // terminal
        if (_config.Profiles.Count > 0) Add("terminal", Strings.SettingsNewTabProfile);
        Add("terminal", Strings.SettingsNewTabPosition);
        Add("terminal", Strings.SettingsTabInheritWorkingDirectory);
        Add("terminal", Strings.SettingsSplitInheritWorkingDirectory);
        Add("terminal", Strings.SettingsFontFamily);
        Add("terminal", Strings.SettingsFontSize);
        Add("terminal", Strings.SettingsFontFeatures);
        Add("terminal", Strings.SettingsCursorShape);
        Add("terminal", Strings.SettingsCursorBlink);
        Add("terminal", Strings.SettingsCopyOnSelect);
        Add("terminal", Strings.SettingsRightClickAction);
        Add("terminal", Strings.SettingsScrollbar);
        for (int i = 0; i < _config.CustomShaders.Count; i++) Add("terminal", Strings.SettingsCustomShader);
        Add("terminal", Strings.SettingsAddShader);
        Add("terminal", Strings.SettingsShaderAnimation);

        // profiles
        foreach (TerminalProfile profile in _config.Profiles)
            Add("profiles", profile.Name, ProfileSummary(profile));

        // notifications
        Add("notifications", Strings.SettingsNotifyOnFinish, Strings.SettingsNotifyOnFinishDescription);
        Add("notifications", Strings.SettingsNotifyAfter);
        Add("notifications", Strings.SettingsNotifyBell);
        Add("notifications", Strings.SettingsNotifyToast);
        Add("notifications", Strings.SettingsNotifyProgramBlock, Strings.SettingsNotifyProgramDescription);
        Add("notifications", Strings.SettingsNotifyProgramDone);
        Add("notifications", Strings.SettingsNotifyProgramFail);
        Add("notifications", Strings.SettingsDesktopNotificationsAllow,
            Strings.SettingsDesktopNotificationsDescription);
        Add("notifications", Strings.SettingsBellAudioPath);
        Add("notifications", Strings.SettingsBellVolume);
        Add("notifications", Strings.SettingsBellSystem);
        Add("notifications", Strings.SettingsBellAudio);
        Add("notifications", Strings.SettingsBellAttention);
        Add("notifications", Strings.SettingsBellTitle);
        Add("notifications", Strings.SettingsBellBorder);

        // keys: the same groups the page draws, then the safety net for a bound action the
        // groups above do not list.
        Dictionary<string, string> labels = KeybindActionLabels();
        var listed = new HashSet<string>(StringComparer.Ordinal);
        foreach ((string _, string[] actions) in KeybindGroupDefinitions())
        {
            foreach (string action in actions)
            {
                listed.Add(action);
                Add("keys", KeybindLabel(labels, action));
            }
        }
        foreach (KeyValuePair<string, string> entry in labels)
        {
            if (listed.Contains(entry.Key) || _keybinds.Chords(entry.Key).Count == 0) continue;
            Add("keys", KeybindLabel(labels, entry.Key));
        }

        // about
        Add("about", Strings.AboutRepository);
        Add("about", Strings.AboutLicense);

        return entries;
    }

    /// <summary>Whether an index entry answers the query, the way the old row scan did.</summary>
    private static bool SettingsSearchMatches(SettingsSearchEntry entry, string needle) =>
        entry.Title.Contains(needle, StringComparison.OrdinalIgnoreCase) ||
        (entry.Description?.Contains(needle, StringComparison.OrdinalIgnoreCase) ?? false);

    /// <summary>
    /// Finds the row a result points at, after its page has been built. The index and the page
    /// builders walk the rows in the same order, so the Nth row with a page and title is the
    /// one the entry described.
    /// </summary>
    private Border? FindSettingsRow(string page, string title, int occurrence)
    {
        foreach (var (rowPage, rowTitle, _, row) in _settingsRows)
        {
            if (rowPage != page || rowTitle != title) continue;
            if (occurrence-- == 0) return row;
        }
        return null;
    }
}
