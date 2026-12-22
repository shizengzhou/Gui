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
        Rgba color = ThemeTokens.Rgba(0x80, 0x11, 0x22, 0x33);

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

        Assert.Equal(new Rgb(0, 0, 0), ThemeTokens.MixRgb(black, white, 0.0));
        Assert.Equal(new Rgb(255, 255, 255), ThemeTokens.MixRgb(black, white, 1.0));

        Rgb half = ThemeTokens.MixRgb(black, white, 0.5);
        Assert.Equal(128, half.R);
        Assert.Equal(128, half.G);
        Assert.Equal(128, half.B);
    }

    [Fact]
    public void PerceivedLuminanceOrdersBlackBelowWhite()
    {
        double black = ThemeTokens.PerceivedLuminance(new Rgb(0, 0, 0));
        double white = ThemeTokens.PerceivedLuminance(new Rgb(255, 255, 255));
        double grey = ThemeTokens.PerceivedLuminance(new Rgb(128, 128, 128));

        Assert.True(black < grey);
        Assert.True(grey < white);
        Assert.Equal(1.0, white, 3);
        Assert.Equal(0.0, black, 3);
    }

    [Fact]
    public void TintKeepsTheColorAndSetsTheAlpha()
    {
        Rgba color = ThemeTokens.Tint(0x40, new Rgb(0x10, 0x20, 0x30));

        Assert.Equal(0x40, color.A);
        Assert.Equal(0x10, color.R);
        Assert.Equal(0x20, color.G);
        Assert.Equal(0x30, color.B);
    }

    [Fact]
    public void OverCompositesATranslucentColourOnAnOpaqueOne()
    {
        Rgba opaque = ThemeTokens.Over(ThemeTokens.Rgba(255, 255, 255, 255), ThemeTokens.Rgba(255, 0, 0, 0));
        Assert.Equal(255, opaque.R);

        Rgba clear = ThemeTokens.Over(ThemeTokens.Rgba(0, 255, 255, 255), ThemeTokens.Rgba(255, 10, 20, 30));
        Assert.Equal(10, clear.R);
        Assert.Equal(20, clear.G);
        Assert.Equal(30, clear.B);

        Rgba half = ThemeTokens.Over(ThemeTokens.Rgba(128, 255, 255, 255), ThemeTokens.Rgba(255, 0, 0, 0));
        Assert.InRange(half.R, 127, 128);
        Assert.Equal(255, half.A);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void ACustomThemeIslandIsTheCompositedWindowBackdrop(bool light)
    {
        TerminalTheme saved = ThemeTokens.Terminal;
        bool savedLight = ThemeTokens.Light;
        bool savedWindowLight = ThemeTokens.WindowLight;
        try
        {
            // The design's --window-bg is the mica with the scrim on top, so the island and
            // the chrome are one surface; a custom theme has to derive the same composite or
            // the island shows up as a card of its own shade.
            ThemeTokens.Light = light;
            ThemeTokens.WindowLight = light;
            ThemeTokens.Terminal = new TerminalTheme { Custom = true, Background = new Rgb(0, 0, 0) };

            Assert.Equal(ThemeTokens.Over(ThemeTokens.Scrim(), ThemeTokens.WindowMica()), ThemeTokens.ContentBg());
            Assert.NotEqual(ThemeTokens.TermSurfaceBg(), ThemeTokens.ContentBg());
        }
        finally
        {
            ThemeTokens.Terminal = saved;
            ThemeTokens.Light = savedLight;
            ThemeTokens.WindowLight = savedWindowLight;
        }
    }

    private static void WithTheme(bool light, bool windowLight, TerminalTheme terminal, Action assertions)
    {
        TerminalTheme savedTerminal = ThemeTokens.Terminal;
        bool savedLight = ThemeTokens.Light;
        bool savedWindowLight = ThemeTokens.WindowLight;
        try
        {
            ThemeTokens.Light = light;
            ThemeTokens.WindowLight = windowLight;
            ThemeTokens.Terminal = terminal;
            assertions();
        }
        finally
        {
            ThemeTokens.Terminal = savedTerminal;
            ThemeTokens.Light = savedLight;
            ThemeTokens.WindowLight = savedWindowLight;
        }
    }

    private static Rgb RgbOf(Rgba color) => new(color.R, color.G, color.B);

    private static void AssertArgb(Rgba color, byte a, byte r, byte g, byte b)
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
            double content = ThemeTokens.PerceivedLuminance(RgbOf(ThemeTokens.TermSurfaceBg()));
            double card = ThemeTokens.PerceivedLuminance(RgbOf(ThemeTokens.SettingsCardFill()));
            double field = ThemeTokens.PerceivedLuminance(RgbOf(ThemeTokens.SettingsFieldFill()));
            double hover = ThemeTokens.PerceivedLuminance(RgbOf(ThemeTokens.SettingsFieldHover()));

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
            double railBase = ThemeTokens.PerceivedLuminance(RgbOf(ThemeTokens.ContentBg()));
            double rail = ThemeTokens.PerceivedLuminance(RgbOf(ThemeTokens.SettingsRailFieldFill()));
            double railHover = ThemeTokens.PerceivedLuminance(RgbOf(ThemeTokens.SettingsRailFieldHover()));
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
                AssertArgb(ThemeTokens.PanelStroke(), 0x1A, 255, 255, 255);
                AssertArgb(ThemeTokens.Stroke(), 0x1A, 255, 255, 255);
                AssertArgb(ThemeTokens.StrokeStrong(), 0x2C, 255, 255, 255);
                AssertArgb(ThemeTokens.PaneStroke(), 0x12, 255, 255, 255);
                AssertArgb(ThemeTokens.PaneStrokeHover(), 0x2C, 255, 255, 255);
            }
            else
            {
                AssertArgb(ThemeTokens.PanelStroke(), 0x17, 0, 0, 0);
                AssertArgb(ThemeTokens.Stroke(), 0x17, 0, 0, 0);
                AssertArgb(ThemeTokens.StrokeStrong(), 0x29, 0, 0, 0);
                AssertArgb(ThemeTokens.PaneStroke(), 0x17, 0, 0, 0);
                AssertArgb(ThemeTokens.PaneStrokeHover(), 0x29, 0, 0, 0);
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
            AssertArgb(ThemeTokens.PanelStroke(), 0x17, 0x10, 0x20, 0x30);
            AssertArgb(ThemeTokens.Stroke(), 0x17, 0x10, 0x20, 0x30);
            AssertArgb(ThemeTokens.TextStrongFor(true), 255, 0x10, 0x20, 0x30);
            AssertArgb(ThemeTokens.TextBodyFor(true), 0xA8, 0x10, 0x20, 0x30);
            AssertArgb(ThemeTokens.TextFaintFor(true), 0x94, 0x10, 0x20, 0x30);
        });
    }

    [Fact]
    public void TheHeaderStripStaysTransparentUntilTheWindowThemeDiffers()
    {
        WithTheme(light: true, windowLight: true, TerminalTheme.CreateDesign(true), () =>
        {
            AssertArgb(ThemeTokens.ChromeHeaderFill(), 0, 0, 0, 0);
            Assert.False(ThemeTokens.WindowChromeDiffers);
        });

        WithTheme(light: false, windowLight: true, TerminalTheme.CreateDesign(false), () =>
        {
            AssertArgb(ThemeTokens.ChromeHeaderFill(), 255, 245, 247, 252);
            Assert.True(ThemeTokens.WindowChromeDiffers);
        });

        WithTheme(light: true, windowLight: false, TerminalTheme.CreateDesign(true), () =>
        {
            AssertArgb(ThemeTokens.ChromeHeaderFill(), 255, 37, 41, 52);
            Assert.True(ThemeTokens.WindowChromeDiffers);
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
            Assert.Equal(new Rgb(255, 0, 0), ThemeTokens.AccentRgb()));

        terminal = new TerminalTheme
        {
            Custom = true,
            Background = new Rgb(255, 255, 255),
        };
        terminal.Palette[4] = new Rgb(10, 10, 10);
        terminal.Palette[12] = new Rgb(200, 200, 200);
        WithTheme(false, false, terminal, () =>
            Assert.Equal(new Rgb(10, 10, 10), ThemeTokens.AccentRgb()));

        // A tie keeps the normal slot.
        terminal.Palette[4] = new Rgb(128, 128, 128);
        terminal.Palette[12] = new Rgb(128, 128, 128);
        WithTheme(false, false, terminal, () =>
            Assert.Equal(new Rgb(128, 128, 128), ThemeTokens.AccentRgb()));
    }

    [Theory]
    [InlineData(ProgramState.Blocked, 0xC2, 0x7C, 0x0E)]
    [InlineData(ProgramState.Error, 0xC4, 0x2B, 0x1C)]
    [InlineData(ProgramState.Done, 0x0F, 0x7B, 0x0F)]
    public void ProgramStatusUsesTheWindowsSemanticColors(ProgramState state, byte r, byte g, byte b)
    {
        WithTheme(false, false, TerminalTheme.CreateDesign(false), () =>
            AssertArgb(ThemeTokens.ProgramStatusColor(state), 255, r, g, b));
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
            Assert.Equal(ThemeTokens.Accent(), ThemeTokens.ProgramStatusColor(ProgramState.Working));
            Assert.Equal(ThemeTokens.TextFaint(), ThemeTokens.ProgramStatusColor(ProgramState.Idle));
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
                AssertArgb(ThemeTokens.ChromeIconStrong(), 255, 27, 28, 32);
                AssertArgb(ThemeTokens.ChromeIconBody(), 0xA8, 0, 0, 0);
                AssertArgb(ThemeTokens.ChromeIconFaint(), 0x94, 0, 0, 0);
                AssertArgb(ThemeTokens.PaneIconStrong(), 255, 27, 28, 32);
                AssertArgb(ThemeTokens.PaneIconFaint(), 0x94, 0, 0, 0);
            }
            else
            {
                AssertArgb(ThemeTokens.ChromeIconStrong(), 255, 245, 245, 247);
                AssertArgb(ThemeTokens.ChromeIconBody(), 0xAD, 255, 255, 255);
                AssertArgb(ThemeTokens.ChromeIconFaint(), 0x80, 255, 255, 255);
                AssertArgb(ThemeTokens.PaneIconStrong(), 255, 245, 245, 247);
                AssertArgb(ThemeTokens.PaneIconFaint(), 0x80, 255, 255, 255);
            }
        });
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void TheTerminalSurfaceFallsBackToTheDesignOnlyForThePlaceholderTheme(bool light)
    {
        WithTheme(light, light, new TerminalTheme(), () =>
            Assert.Equal(light ? new Rgb(255, 255, 255) : new Rgb(7, 9, 14), ThemeTokens.TermSurfaceRgb()));

        TerminalTheme design = TerminalTheme.CreateDesign(light);
        WithTheme(light, light, design, () =>
            Assert.Equal(design.Background, ThemeTokens.TermSurfaceRgb()));

        var custom = new TerminalTheme { Custom = true, Background = new Rgb(3, 4, 5) };
        WithTheme(light, light, custom, () =>
            Assert.Equal(new Rgb(3, 4, 5), ThemeTokens.TermSurfaceRgb()));
    }

    [Fact]
    public void DesignSemanticColorsMatchTheWindowsOnes()
    {
        // WinUI's close-button red, its critical red, and the amber warning tint.
        AssertArgb(ThemeTokens.CloseHover(), 255, 0xE8, 0x11, 0x23);
        AssertArgb(ThemeTokens.Danger(), 255, 0xC4, 0x2B, 0x1C);
        AssertArgb(ThemeTokens.Warning(), 255, 0x9D, 0x5D, 0x00);
    }

    [Fact]
    public void DesignLightTokensMatchTheDesign()
    {
        WithTheme(light: true, windowLight: true, TerminalTheme.CreateDesign(true), () =>
        {
            AssertArgb(ThemeTokens.WindowMica(), 255, 241, 244, 250);
            AssertArgb(ThemeTokens.Scrim(), 0x8C, 249, 250, 253);
            AssertArgb(ThemeTokens.ContentBg(), 255, 245, 247, 252);
            AssertArgb(ThemeTokens.PaletteBg(), 247, 252, 252, 254);
            AssertArgb(ThemeTokens.PaletteTint(), 255, 252, 252, 254);
            Assert.Equal(0.5, ThemeTokens.PaletteTintOpacity(), 3);

            AssertArgb(ThemeTokens.Accent(), 255, 0, 95, 184);
            AssertArgb(ThemeTokens.AccentSoft(), 0x1A, 0, 95, 184);
            AssertArgb(ThemeTokens.AccentStroke(), 0x3D, 0, 95, 184);

            AssertArgb(ThemeTokens.TextStrong(), 255, 27, 28, 32);
            AssertArgb(ThemeTokens.TextBody(), 0xA8, 0, 0, 0);
            AssertArgb(ThemeTokens.TextFaint(), 0x94, 0, 0, 0);
            AssertArgb(ThemeTokens.ChipHover(), 0x14, 0, 0, 0);
            AssertArgb(ThemeTokens.ChromeTextStrong(), 255, 27, 28, 32);
            AssertArgb(ThemeTokens.ChromeTextBody(), 0xA8, 0, 0, 0);
            AssertArgb(ThemeTokens.ChromeChipHover(), 0x14, 0, 0, 0);
            AssertArgb(ThemeTokens.ChromeCloseButtonHover(), 0x1A, 0, 0, 0);
            AssertArgb(ThemeTokens.ChromeStroke(), 0x17, 0, 0, 0);

            AssertArgb(ThemeTokens.CloseButtonHover(), 0x1A, 0, 0, 0);
            AssertArgb(ThemeTokens.CaptionHover(), 0x1A, 0, 0, 0);

            // The card hover is the chip tint composited on the card surface.
            Assert.Equal(ThemeTokens.Over(ThemeTokens.ChipHover(), ThemeTokens.SettingsCardFill()), ThemeTokens.CardHover());
        });
    }

    [Fact]
    public void DesignDarkTokensMatchTheDesign()
    {
        WithTheme(light: false, windowLight: false, TerminalTheme.CreateDesign(false), () =>
        {
            AssertArgb(ThemeTokens.WindowMica(), 255, 45, 50, 67);
            AssertArgb(ThemeTokens.Scrim(), 0x4D, 20, 23, 31);
            AssertArgb(ThemeTokens.ContentBg(), 255, 37, 42, 56);
            AssertArgb(ThemeTokens.PaletteBg(), 245, 32, 33, 38);
            AssertArgb(ThemeTokens.PaletteTint(), 255, 32, 33, 38);
            Assert.Equal(0.5, ThemeTokens.PaletteTintOpacity(), 3);

            AssertArgb(ThemeTokens.Accent(), 255, 96, 205, 255);
            AssertArgb(ThemeTokens.AccentSoft(), 0x21, 96, 205, 255);
            AssertArgb(ThemeTokens.AccentStroke(), 0x4D, 96, 205, 255);

            AssertArgb(ThemeTokens.TextStrong(), 255, 245, 245, 247);
            AssertArgb(ThemeTokens.TextBody(), 0xAD, 255, 255, 255);
            AssertArgb(ThemeTokens.TextFaint(), 0x80, 255, 255, 255);
            AssertArgb(ThemeTokens.ChipHover(), 0x1A, 255, 255, 255);
            AssertArgb(ThemeTokens.ChromeTextStrong(), 255, 245, 245, 247);
            AssertArgb(ThemeTokens.ChromeTextBody(), 0xAD, 255, 255, 255);
            AssertArgb(ThemeTokens.ChromeChipHover(), 0x1A, 255, 255, 255);
            AssertArgb(ThemeTokens.ChromeCloseButtonHover(), 0x24, 255, 255, 255);
            AssertArgb(ThemeTokens.ChromeStroke(), 0x1A, 255, 255, 255);

            AssertArgb(ThemeTokens.CloseButtonHover(), 0x24, 255, 255, 255);
            AssertArgb(ThemeTokens.CaptionHover(), 0x17, 255, 255, 255);
        });
    }
}
