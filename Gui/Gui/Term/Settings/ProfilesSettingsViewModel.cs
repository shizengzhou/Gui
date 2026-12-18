using System.Collections.Generic;
using System.Windows.Input;

namespace Gui.Term;

/// <summary>One configured profile row: identity, summary and its edit command.</summary>
internal sealed partial class ProfileItemViewModel
{
    public ProfileItemViewModel(ProfilesSettingsViewModel owner, int index, TerminalProfile profile)
    {
        Index = index;
        Profile = profile;
        Name = profile.Name;
        Summary = ProfilesSettingsViewModel.ProfileSummary(profile);
        Administrator = profile.Administrator;
        EditCommand = new AsyncRelayCommand(() => owner.EditAsync(this));
    }

    public int Index { get; }
    public TerminalProfile Profile { get; }
    public string Name { get; }
    public string Summary { get; }
    public bool Administrator { get; }
    public ICommand EditCommand { get; }
}

/// <summary>The Profiles page: the list of launch profiles and the add/edit/delete actions.</summary>
internal sealed partial class ProfilesSettingsViewModel : SettingsPageViewModel
{
    private readonly IReadOnlyList<ProfileItemViewModel> _profiles;

    public ProfilesSettingsViewModel(SettingsViewModel owner) : base(owner)
    {
        var items = new List<ProfileItemViewModel>(Cfg.Profiles.Count);
        for (int i = 0; i < Cfg.Profiles.Count; i++)
            items.Add(new ProfileItemViewModel(this, i, Cfg.Profiles[i]));
        _profiles = items;

        AddCommand = new AsyncRelayCommand(AddAsync);
    }

    public IReadOnlyList<ProfileItemViewModel> Profiles => _profiles;
    public ICommand AddCommand { get; }

    /// <summary>The line under a profile's name: its command and starting directory.</summary>
    internal static string ProfileSummary(TerminalProfile profile)
    {
        string summary = profile.Command;
        if (profile.WorkingDirectory.Length > 0) summary += "  ·  " + profile.WorkingDirectory;
        return summary;
    }

    /// <summary>The add action; the dialog appends a new profile when accepted.</summary>
    private async System.Threading.Tasks.Task AddAsync() => await EditAsync(null);

    /// <summary>The add/edit dialog path for one row (null adds a new profile).</summary>
    internal async System.Threading.Tasks.Task EditAsync(ProfileItemViewModel? item)
    {
        int index = item?.Index ?? -1;
        TerminalProfile? existing = item?.Profile;
        TerminalProfile? updated = await Host.ShowProfileDialogAsync(existing);
        if (updated is null) return;

        var profiles = new List<TerminalProfile>(Cfg.Profiles);
        if (index >= 0 && index < profiles.Count) profiles[index] = updated;
        else profiles.Add(updated);
        Save(profiles);
    }

    internal void Delete(int index)
    {
        var profiles = new List<TerminalProfile>(Cfg.Profiles);
        if (index < 0 || index >= profiles.Count) return;
        profiles.RemoveAt(index);
        Save(profiles);
    }

    /// <summary>Writes the profiles and their ids, then refreshes the page and the peer windows.</summary>
    private void Save(List<TerminalProfile> profiles)
    {
        string directory = Cfg.ProfilesDirectory;
        if (directory.Length == 0) directory = TerminalProfiles.DirectoryFor(Config.ConfigFile());

        List<TerminalProfile> saved = TerminalProfiles.Save(profiles, directory);
        Cfg.Profiles = saved;
        // One "profile = <id>" line per file; the cleared marker keeps the built-ins from
        // coming back when the list is empty.
        Config.SaveList(ConfigFile, TerminalProfiles.Key, TerminalProfiles.Lines(saved));
        Host.Rebuild();
        Host.ReloadOtherWindows();
    }
}