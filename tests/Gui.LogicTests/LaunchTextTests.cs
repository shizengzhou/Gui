using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>Pure launch-command helpers: argument quoting, directory expansion and shell names.</summary>
public class LaunchTextTests
{
    [Fact]
    public void QuoteArgumentLeavesPlainValuesAndQuotesUnsafeOnes()
    {
        Assert.Equal("plain", LaunchText.QuoteArgument("plain"));
        Assert.Equal("\"C:\\Program Files\\Gui\"", LaunchText.QuoteArgument(@"C:\Program Files\Gui"));
        Assert.Equal("\"a \\\"quote\\\"\"", LaunchText.QuoteArgument("a \"quote\""));
        Assert.Equal("\"C:\\a b\\\\\"", LaunchText.QuoteArgument(@"C:\a b\"));
    }

    [Fact]
    public void ExpandDirectoryHandlesHomeAndEnvironmentVariables()
    {
        Assert.Null(LaunchText.ExpandDirectory("  "));
        Assert.Equal(System.Environment.GetFolderPath(System.Environment.SpecialFolder.UserProfile),
            LaunchText.ExpandDirectory("~"));

        string? variable = LaunchText.ExpandDirectory("%GUI_LAUNCH_TEST_DIR%/sub");
        Assert.Equal(System.Environment.ExpandEnvironmentVariables("%GUI_LAUNCH_TEST_DIR%/sub"), variable);
    }

    [Fact]
    public void ShellDisplayNameNamesKnownShells()
    {
        Assert.Equal("PowerShell", LaunchText.ShellDisplayName(@"C:\Program Files\PowerShell\7\pwsh.exe", "cmd.exe"));
        Assert.Equal("Windows PowerShell", LaunchText.ShellDisplayName("powershell.exe -NoLogo", "cmd.exe"));
        Assert.Equal("Command Prompt", LaunchText.ShellDisplayName("cmd", "cmd.exe"));
        Assert.Equal("MyShell", LaunchText.ShellDisplayName("MyShell --flag", "cmd.exe"));
    }
}
