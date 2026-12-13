using System;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>Design token helpers: colour mixing and luminance.</summary>
public class ThemeTests
{
    [Fact]
    public void RgbaKeepsTheChannelOrder()
    {
        Windows.UI.Color color = Theme.Rgba(0x80, 0x11, 0x22, 0x33);

        Assert.Equal(0x80, color.A);
        Assert.Equal(0x11, color.R);
        Assert.Equal(0x22, color.G);
        Assert.Equal(0x33, color.B);
    }

    [Fact]
    public void MixRgbInterpolatesBetweenTwoColors()
    {
        Rgb black = new(0, 0, 0);
        Rgb white = new(255, 255, 255);

        Assert.Equal(new Rgb(0, 0, 0), Theme.MixRgb(black, white, 0.0));
        Assert.Equal(new Rgb(255, 255, 255), Theme.MixRgb(black, white, 1.0));

        Rgb half = Theme.MixRgb(black, white, 0.5);
        Assert.Equal(128, half.R);
        Assert.Equal(128, half.G);
        Assert.Equal(128, half.B);
    }

    [Fact]
    public void PerceivedLuminanceOrdersBlackBelowWhite()
    {
        double black = Theme.PerceivedLuminance(new Rgb(0, 0, 0));
        double white = Theme.PerceivedLuminance(new Rgb(255, 255, 255));
        double grey = Theme.PerceivedLuminance(new Rgb(128, 128, 128));

        Assert.True(black < grey);
        Assert.True(grey < white);
        Assert.Equal(1.0, white, 3);
        Assert.Equal(0.0, black, 3);
    }

    [Fact]
    public void TintKeepsTheColorAndSetsTheAlpha()
    {
        Windows.UI.Color color = Theme.Tint(0x40, new Rgb(0x10, 0x20, 0x30));

        Assert.Equal(0x40, color.A);
        Assert.Equal(0x10, color.R);
        Assert.Equal(0x20, color.G);
        Assert.Equal(0x30, color.B);
    }

    [Fact]
    public void OverCompositesATranslucentColourOnAnOpaqueOne()
    {
        Windows.UI.Color opaque = Theme.Over(Theme.Rgba(255, 255, 255, 255), Theme.Rgba(255, 0, 0, 0));
        Assert.Equal(255, opaque.R);

        Windows.UI.Color clear = Theme.Over(Theme.Rgba(0, 255, 255, 255), Theme.Rgba(255, 10, 20, 30));
        Assert.Equal(10, clear.R);
        Assert.Equal(20, clear.G);
        Assert.Equal(30, clear.B);

        Windows.UI.Color half = Theme.Over(Theme.Rgba(128, 255, 255, 255), Theme.Rgba(255, 0, 0, 0));
        Assert.InRange(half.R, 127, 128);
        Assert.Equal(255, half.A);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void ACustomThemeIslandIsTheCompositedWindowBackdrop(bool light)
    {
        TerminalTheme saved = Theme.Terminal;
        bool savedLight = Theme.Light;
        bool savedWindowLight = Theme.WindowLight;
        try
        {
            // The design's --window-bg is the mica with the scrim on top, so the island and
            // the chrome are one surface; a custom theme has to derive the same composite or
            // the island shows up as a card of its own shade.
            Theme.Light = light;
            Theme.WindowLight = light;
            Theme.Terminal = new TerminalTheme { Custom = true, Background = new Rgb(0, 0, 0) };

            Assert.Equal(Theme.Over(Theme.Scrim(), Theme.WindowMica()), Theme.ContentBg());
            Assert.NotEqual(Theme.TermSurfaceBg(), Theme.ContentBg());
        }
        finally
        {
            Theme.Terminal = saved;
            Theme.Light = savedLight;
            Theme.WindowLight = savedWindowLight;
        }
    }

    private static void WithTheme(bool light, bool windowLight, TerminalTheme terminal, Action assertions)
    {
        TerminalTheme savedTerminal = Theme.Terminal;
        bool savedLight = Theme.Light;
        bool savedWindowLight = Theme.WindowLight;
        try
        {
            Theme.Light = light;
            Theme.WindowLight = windowLight;
            Theme.Terminal = terminal;
            assertions();
        }
        finally
        {
            Theme.Terminal = savedTerminal;
            Theme.Light = savedLight;
            Theme.WindowLight = savedWindowLight;
        }
    }

    private static Rgb RgbOf(Windows.UI.Color color) => new(color.R, color.G, color.B);

    private static void AssertArgb(Windows.UI.Color color, byte a, byte r, byte g, byte b)
    {
        Assert.Equal(a, color.A);
        Assert.Equal(r, color.R);
        Assert.Equal(g, color.G);
        Assert.Equal(b, color.B);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void TheSurfaceRampKeepsMovingAwayFromItsBase(bool light)
    {
        WithTheme(light, light, TerminalTheme.CreateDesign(light), () =>
        {
            // AGENTS.md: a nested surface is the one under it plus a wash in the same
            // direction, never a surface picked from the other palette. The settings content
            // column is the terminal surface and the cards sit on top of it.
            double content = Theme.PerceivedLuminance(RgbOf(Theme.TermSurfaceBg()));
            double card = Theme.PerceivedLuminance(RgbOf(Theme.SettingsCardFill()));
            double field = Theme.PerceivedLuminance(RgbOf(Theme.SettingsFieldFill()));
            double hover = Theme.PerceivedLuminance(RgbOf(Theme.SettingsFieldHover()));

            if (light)
            {
                Assert.True(card < content, $"card {card} vs content {content}");
                Assert.True(field < card, $"field {field} vs card {card}");
                Assert.True(hover < field, $"hover {hover} vs field {field}");
            }
            else
            {
                Assert.True(card > content, $"card {card} vs content {content}");
                Assert.True(field > card, $"field {field} vs card {card}");
                Assert.True(hover > field, $"hover {hover} vs field {field}");
            }

            // The rail is the window surface, and its field takes its step from the rail.
            double railBase = Theme.PerceivedLuminance(RgbOf(Theme.ContentBg()));
            double rail = Theme.PerceivedLuminance(RgbOf(Theme.SettingsRailFieldFill()));
            double railHover = Theme.PerceivedLuminance(RgbOf(Theme.SettingsRailFieldHover()));
            if (light) Assert.True(rail < railBase, $"rail {rail} vs base {railBase}");
            else Assert.True(rail > railBase, $"rail {rail} vs base {railBase}");
            if (light) Assert.True(railHover < rail);
            else Assert.True(railHover > rail);
        });
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void DesignOutlinesUseTheDocumentedTranslucentTints(bool light)
    {
        WithTheme(light, light, TerminalTheme.CreateDesign(light), () =>
        {
            // AGENTS.md: 1px outlines are a translucent foreground tint — 9% black on light,
            // 10% white on dark — so they composite on whatever surface encloses them.
            if (!light)
            {
                AssertArgb(Theme.PanelStroke(), 0x1A, 255, 255, 255);
                AssertArgb(Theme.Stroke(), 0x1A, 255, 255, 255);
                AssertArgb(Theme.StrokeStrong(), 0x2C, 255, 255, 255);
                AssertArgb(Theme.PaneStroke(), 0x12, 255, 255, 255);
                AssertArgb(Theme.PaneStrokeHover(), 0x2C, 255, 255, 255);
            }
            else
            {
                AssertArgb(Theme.PanelStroke(), 0x17, 0, 0, 0);
                AssertArgb(Theme.Stroke(), 0x17, 0, 0, 0);
                AssertArgb(Theme.StrokeStrong(), 0x29, 0, 0, 0);
                AssertArgb(Theme.PaneStroke(), 0x17, 0, 0, 0);
                AssertArgb(Theme.PaneStrokeHover(), 0x29, 0, 0, 0);
            }
        });
    }

    [Fact]
    public void ACustomThemeTintsTheOutlinesAndTextWithItsForeground()
    {
        var terminal = new TerminalTheme
        {
            Custom = true,
            Background = new Rgb(200, 200, 200),
            Foreground = new Rgb(0x10, 0x20, 0x30),
        };

        WithTheme(light: true, windowLight: true, terminal, () =>
        {
            AssertArgb(Theme.PanelStroke(), 0x17, 0x10, 0x20, 0x30);
            AssertArgb(Theme.Stroke(), 0x17, 0x10, 0x20, 0x30);
            AssertArgb(Theme.TextStrongFor(true), 255, 0x10, 0x20, 0x30);
            AssertArgb(Theme.TextBodyFor(true), 0xA8, 0x10, 0x20, 0x30);
            AssertArgb(Theme.TextFaintFor(true), 0x94, 0x10, 0x20, 0x30);
        });
    }

    [Fact]
    public void TheHeaderStripStaysTransparentUntilTheWindowThemeDiffers()
    {
        WithTheme(light: true, windowLight: true, TerminalTheme.CreateDesign(true), () =>
        {
            AssertArgb(Theme.ChromeHeaderFill(), 0, 0, 0, 0);
            Assert.False(Theme.WindowChromeDiffers);
        });

        WithTheme(light: false, windowLight: true, TerminalTheme.CreateDesign(false), () =>
        {
            AssertArgb(Theme.ChromeHeaderFill(), 255, 245, 247, 252);
            Assert.True(Theme.WindowChromeDiffers);
        });

        WithTheme(light: true, windowLight: false, TerminalTheme.CreateDesign(true), () =>
        {
            AssertArgb(Theme.ChromeHeaderFill(), 255, 37, 41, 52);
            Assert.True(Theme.WindowChromeDiffers);
        });
    }

    [Fact]
    public void AccentPicksWhicheverBlueHasMoreContrastAgainstTheBackground()
    {
        var terminal = new TerminalTheme
        {
            Custom = true,
            Background = new Rgb(0, 0, 0),
        };
        terminal.Palette[4] = new Rgb(200, 0, 0);
        terminal.Palette[12] = new Rgb(255, 0, 0);
        WithTheme(false, false, terminal, () =>
            Assert.Equal(new Rgb(255, 0, 0), Theme.AccentRgb()));

        terminal = new TerminalTheme
        {
            Custom = true,
            Background = new Rgb(255, 255, 255),
        };
        terminal.Palette[4] = new Rgb(10, 10, 10);
        terminal.Palette[12] = new Rgb(200, 200, 200);
        WithTheme(false, false, terminal, () =>
            Assert.Equal(new Rgb(10, 10, 10), Theme.AccentRgb()));

        // A tie keeps the normal slot.
        terminal.Palette[4] = new Rgb(128, 128, 128);
        terminal.Palette[12] = new Rgb(128, 128, 128);
        WithTheme(false, false, terminal, () =>
            Assert.Equal(new Rgb(128, 128, 128), Theme.AccentRgb()));
    }

    [Theory]
    [InlineData(ProgramState.Blocked, 0xC2, 0x7C, 0x0E)]
    [InlineData(ProgramState.Error, 0xC4, 0x2B, 0x1C)]
    [InlineData(ProgramState.Done, 0x0F, 0x7B, 0x0F)]
    public void ProgramStatusUsesTheWindowsSemanticColors(ProgramState state, byte r, byte g, byte b)
    {
        WithTheme(false, false, TerminalTheme.CreateDesign(false), () =>
            AssertArgb(Theme.ProgramStatusColor(state), 255, r, g, b));
    }

    [Fact]
    public void WorkingFollowsTheAccentAndIdleFollowsTheFaintText()
    {
        var terminal = new TerminalTheme
        {
            Custom = true,
            Background = new Rgb(0, 0, 0),
        };
        terminal.Palette[4] = new Rgb(96, 205, 255);
        terminal.Palette[12] = new Rgb(0, 0, 0);

        WithTheme(false, false, terminal, () =>
        {
            Assert.Equal(Theme.Accent(), Theme.ProgramStatusColor(ProgramState.Working));
            Assert.Equal(Theme.TextFaint(), Theme.ProgramStatusColor(ProgramState.Idle));
        });
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void ACustomThemeKeepsIconGlyphsOnTheDesignNeutrals(bool light)
    {
        // A bundled theme must not tint icon buttons through its foreground.
        var terminal = new TerminalTheme
        {
            Custom = true,
            Background = light ? new Rgb(255, 255, 255) : new Rgb(0, 0, 0),
            Foreground = new Rgb(255, 0, 0),
        };

        WithTheme(light, light, terminal, () =>
        {
            if (light)
            {
                AssertArgb(Theme.ChromeIconStrong(), 255, 27, 28, 32);
                AssertArgb(Theme.ChromeIconBody(), 0xA8, 0, 0, 0);
                AssertArgb(Theme.ChromeIconFaint(), 0x94, 0, 0, 0);
                AssertArgb(Theme.PaneIconStrong(), 255, 27, 28, 32);
                AssertArgb(Theme.PaneIconFaint(), 0x94, 0, 0, 0);
            }
            else
            {
                AssertArgb(Theme.ChromeIconStrong(), 255, 245, 245, 247);
                AssertArgb(Theme.ChromeIconBody(), 0xAD, 255, 255, 255);
                AssertArgb(Theme.ChromeIconFaint(), 0x80, 255, 255, 255);
                AssertArgb(Theme.PaneIconStrong(), 255, 245, 245, 247);
                AssertArgb(Theme.PaneIconFaint(), 0x80, 255, 255, 255);
            }
        });
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void TheTerminalSurfaceFallsBackToTheDesignOnlyForThePlaceholderTheme(bool light)
    {
        WithTheme(light, light, new TerminalTheme(), () =>
            Assert.Equal(light ? new Rgb(255, 255, 255) : new Rgb(7, 9, 14), Theme.TermSurfaceRgb()));

        TerminalTheme design = TerminalTheme.CreateDesign(light);
        WithTheme(light, light, design, () =>
            Assert.Equal(design.Background, Theme.TermSurfaceRgb()));

        var custom = new TerminalTheme { Custom = true, Background = new Rgb(3, 4, 5) };
        WithTheme(light, light, custom, () =>
            Assert.Equal(new Rgb(3, 4, 5), Theme.TermSurfaceRgb()));
    }

    [Fact]
    public void DesignSemanticColorsMatchTheWindowsOnes()
    {
        // WinUI's close-button red, its critical red, and the amber warning tint.
        AssertArgb(Theme.CloseHover(), 255, 0xE8, 0x11, 0x23);
        AssertArgb(Theme.Danger(), 255, 0xC4, 0x2B, 0x1C);
        AssertArgb(Theme.Warning(), 255, 0x9D, 0x5D, 0x00);
    }

    [Fact]
    public void DesignLightTokensMatchTheDesign()
    {
        WithTheme(light: true, windowLight: true, TerminalTheme.CreateDesign(true), () =>
        {
            AssertArgb(Theme.WindowMica(), 255, 241, 244, 250);
            AssertArgb(Theme.Scrim(), 0x8C, 249, 250, 253);
            AssertArgb(Theme.ContentBg(), 255, 245, 247, 252);
            AssertArgb(Theme.PaletteBg(), 247, 252, 252, 254);
            AssertArgb(Theme.PaletteTint(), 255, 252, 252, 254);
            Assert.Equal(0.97, Theme.PaletteTintOpacity(), 3);

            AssertArgb(Theme.Accent(), 255, 0, 95, 184);
            AssertArgb(Theme.AccentSoft(), 0x1A, 0, 95, 184);
            AssertArgb(Theme.AccentStroke(), 0x3D, 0, 95, 184);

            AssertArgb(Theme.TextStrong(), 255, 27, 28, 32);
            AssertArgb(Theme.TextBody(), 0xA8, 0, 0, 0);
            AssertArgb(Theme.TextFaint(), 0x94, 0, 0, 0);
            AssertArgb(Theme.ChipHover(), 0x14, 0, 0, 0);
            AssertArgb(Theme.ChromeTextStrong(), 255, 27, 28, 32);
            AssertArgb(Theme.ChromeTextBody(), 0xA8, 0, 0, 0);
            AssertArgb(Theme.ChromeChipHover(), 0x14, 0, 0, 0);
            AssertArgb(Theme.ChromeCloseButtonHover(), 0x1A, 0, 0, 0);
            AssertArgb(Theme.ChromeStroke(), 0x17, 0, 0, 0);

            AssertArgb(Theme.CloseButtonHover(), 0x1A, 0, 0, 0);
            AssertArgb(Theme.CaptionHover(), 0x1A, 0, 0, 0);

            // The card hover is the chip tint composited on the card surface.
            Assert.Equal(Theme.Over(Theme.ChipHover(), Theme.SettingsCardFill()), Theme.CardHover());
        });
    }

    [Fact]
    public void DesignDarkTokensMatchTheDesign()
    {
        WithTheme(light: false, windowLight: false, TerminalTheme.CreateDesign(false), () =>
        {
            AssertArgb(Theme.WindowMica(), 255, 45, 50, 67);
            AssertArgb(Theme.Scrim(), 0x4D, 20, 23, 31);
            AssertArgb(Theme.ContentBg(), 255, 37, 42, 56);
            AssertArgb(Theme.PaletteBg(), 245, 32, 33, 38);
            AssertArgb(Theme.PaletteTint(), 255, 32, 33, 38);
            Assert.Equal(0.96, Theme.PaletteTintOpacity(), 3);

            AssertArgb(Theme.Accent(), 255, 96, 205, 255);
            AssertArgb(Theme.AccentSoft(), 0x21, 96, 205, 255);
            AssertArgb(Theme.AccentStroke(), 0x4D, 96, 205, 255);

            AssertArgb(Theme.TextStrong(), 255, 245, 245, 247);
            AssertArgb(Theme.TextBody(), 0xAD, 255, 255, 255);
            AssertArgb(Theme.TextFaint(), 0x80, 255, 255, 255);
            AssertArgb(Theme.ChipHover(), 0x1A, 255, 255, 255);
            AssertArgb(Theme.ChromeTextStrong(), 255, 245, 245, 247);
            AssertArgb(Theme.ChromeTextBody(), 0xAD, 255, 255, 255);
            AssertArgb(Theme.ChromeChipHover(), 0x1A, 255, 255, 255);
            AssertArgb(Theme.ChromeCloseButtonHover(), 0x24, 255, 255, 255);
            AssertArgb(Theme.ChromeStroke(), 0x1A, 255, 255, 255);

            AssertArgb(Theme.CloseButtonHover(), 0x24, 255, 255, 255);
            AssertArgb(Theme.CaptionHover(), 0x17, 255, 255, 255);
        });
    }
}
