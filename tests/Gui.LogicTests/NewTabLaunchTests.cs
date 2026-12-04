using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// "new-tab-profile" is the base every new tab starts from, and the arguments the caller
/// passes ("gui +new-tab", a launch command) win over it.
/// </summary>
public class NewTabLaunchTests
{
    private static Config WindowConfig()
    {
        var config = new Config();
        config.Command = "powershell.exe";
        config.WorkingDirectory = "C:\\Users\\me";
        return config;
    }

    private static TerminalProfile Profile() =>
        new("PowerShell", "pwsh.exe", "C:\\Projects", false);

    [Fact]
    public void TheProfileReplacesTheWindowCommandAndDirectory()
    {
        Config config = WindowConfig();

        NewTabLaunch.Apply(config, Profile(), "C:\\Projects", null, null);

        Assert.Equal("pwsh.exe", config.Command);
        Assert.Equal("C:\\Projects", config.WorkingDirectory);
    }

    [Fact]
    public void CallerArgumentsWinOverTheProfile()
    {
        Config config = WindowConfig();

        NewTabLaunch.Apply(config, Profile(), "C:\\Projects", "D:\\Work", "cmd.exe /k");

        Assert.Equal("cmd.exe /k", config.Command);
        Assert.Equal("D:\\Work", config.WorkingDirectory);
    }

    [Fact]
    public void BlankArgumentsKeepTheProfile()
    {
        Config config = WindowConfig();

        NewTabLaunch.Apply(config, Profile(), "C:\\Projects", " ", string.Empty);

        Assert.Equal("pwsh.exe", config.Command);
        Assert.Equal("C:\\Projects", config.WorkingDirectory);
    }

    [Fact]
    public void WithoutAProfileTheWindowConfigStandsAndTheArgumentsStillWin()
    {
        Config config = WindowConfig();

        NewTabLaunch.Apply(config, null, null, null, null);
        Assert.Equal("powershell.exe", config.Command);
        Assert.Equal("C:\\Users\\me", config.WorkingDirectory);

        NewTabLaunch.Apply(config, null, null, "D:\\Work", "cmd.exe");
        Assert.Equal("cmd.exe", config.Command);
        Assert.Equal("D:\\Work", config.WorkingDirectory);
    }

    [Fact]
    public void TitlePrefersTheCallerThenTheProfileThenTheShell()
    {
        TerminalProfile profile = Profile();

        Assert.Equal("Build", NewTabLaunch.Title("Build", profile, null, "pwsh"));
        Assert.Equal("PowerShell", NewTabLaunch.Title(null, profile, null, "pwsh"));
        // A command that replaces the profile's own names the tab after itself.
        Assert.Equal("cmd", NewTabLaunch.Title(null, profile, "cmd.exe", "cmd"));
        Assert.Equal("powershell", NewTabLaunch.Title(null, null, null, "powershell"));
    }
}
