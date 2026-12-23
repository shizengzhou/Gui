using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>Launch flags read by the app entry point: command, directory, config inputs, overrides.</summary>
public class LaunchArgumentsTests
{
    [Fact]
    public void CommandAndDirectoryParseInBothForms()
    {
        LaunchArguments separate = LaunchArguments.Parse(new[] { "--command", "pwsh -NoLogo", "--working-directory=C:\\work" });
        Assert.Equal("pwsh -NoLogo", separate.Command);
        Assert.Equal(@"C:\work", separate.Directory);

        LaunchArguments joined = LaunchArguments.Parse(new[] { "-e", "cmd", "--command=calc" });
        Assert.Equal("calc", joined.Command);
    }

    [Fact]
    public void ConfigInputsAndSessionSaveFlagParse()
    {
        LaunchArguments parsed = LaunchArguments.Parse(new[]
        {
            "--config-file=C:\\a.conf",
            "--config-file=D:\\b.conf",
            "--config-default-files=false",
            "--no-session-save",
        });

        Assert.Equal(new[] { @"C:\a.conf", @"D:\b.conf" }, parsed.ConfigFiles);
        Assert.False(parsed.DefaultFiles);
        Assert.True(parsed.NoSessionSave);
    }

    [Fact]
    public void OnlyKnownConfigKeysBecomeOverrides()
    {
        LaunchArguments parsed = LaunchArguments.Parse(new[]
        {
            "--font-size=16",
            "--not-a-real-key=1",
            "--background=282c34",
            "ignored",
        });

        Assert.Equal(new[] { "font-size=16", "background=282c34" }, parsed.Overrides);
    }
}
