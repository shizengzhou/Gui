using System;
using System.Reflection;
using System.Windows.Input;

namespace Gui.Term;

/// <summary>The About page: build identity and the repository link.</summary>
internal sealed partial class AboutSettingsViewModel : SettingsPageViewModel
{
    /// <summary>The public repository, shown (and copyable) in the About card.</summary>
    public const string RepositoryUrl = "https://github.com/shizengzhou/Gui";

    public AboutSettingsViewModel(SettingsViewModel owner) : base(owner)
    {
        CopyRepositoryCommand = new RelayCommand(() => Host.CopyText(RepositoryUrl));
    }

    public string Version { get; } = AppVersion();
    public string Copyright => Strings.AboutCopyright(DateTime.Now.Year);
    public string Repository => RepositoryUrl;
    public ICommand CopyRepositoryCommand { get; }

    /// <summary>The version stamped into the build, pre-release suffix included.</summary>
    private static string AppVersion()
    {
        string? version = typeof(AboutSettingsViewModel).Assembly
            .GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion;
        if (string.IsNullOrEmpty(version))
            return typeof(AboutSettingsViewModel).Assembly.GetName().Version?.ToString(3) ?? "dev";
        int plus = version.IndexOf('+');
        return plus < 0 ? version : version[..plus];
    }
}