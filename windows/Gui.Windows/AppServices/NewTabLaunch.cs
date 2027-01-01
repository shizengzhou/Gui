namespace Gui.Term;

/// <summary>
/// What a new tab starts: "new-tab-profile" supplies the shell, and the caller's own
/// arguments (the CLI's "+new-tab", a launch command) win over it.
/// </summary>
internal static class NewTabLaunch
{
    /// <summary>
    /// Layers the profile and then the caller's overrides onto <paramref name="config"/>.
    /// A blank value keeps the layer below it, so only what the caller actually asked for
    /// is pinned.
    /// </summary>
    public static void Apply(Config config, TerminalProfile? profile, string? profileDirectory,
        string? workingDirectory, string? command)
    {
        if (profile is not null)
        {
            if (!string.IsNullOrWhiteSpace(profile.Command)) config.Command = profile.Command;
            if (!string.IsNullOrWhiteSpace(profileDirectory)) config.WorkingDirectory = profileDirectory;
        }

        if (!string.IsNullOrWhiteSpace(workingDirectory)) config.WorkingDirectory = workingDirectory;
        if (!string.IsNullOrWhiteSpace(command)) config.Command = command;
    }

    /// <summary>
    /// The tab title: the caller's own, the profile's name, or — when a command replaced the
    /// profile's own — the display name of that command.
    /// </summary>
    public static string Title(string? title, TerminalProfile? profile, string? command,
        string shellDisplayName)
    {
        if (!string.IsNullOrWhiteSpace(title)) return title;
        return profile is not null && string.IsNullOrWhiteSpace(command)
            ? profile.Name
            : shellDisplayName;
    }
}
