using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>Theme name comparison treats "light"/"dark" as the full built-in names.</summary>
public class ThemeNamesTests
{
    [Fact]
    public void LegacySpellingsMatchTheirFullNames()
    {
        Assert.True(ThemeNames.Equal("light", Config.LightThemeName));
        Assert.True(ThemeNames.Equal("dark", Config.DarkThemeName));
        Assert.True(ThemeNames.Equal("LIGHT", " Gui Light "));
    }

    [Fact]
    public void DifferentThemesDoNotMatch()
    {
        Assert.False(ThemeNames.Equal("light", "dark"));
        Assert.False(ThemeNames.Equal("Catppuccin Mocha", "Catppuccin Latte"));
    }
}
