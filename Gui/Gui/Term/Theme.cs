using Windows.UI;

namespace Gui.Term;

/// <summary>
/// WinUI colour facade over the platform-neutral design tokens in Gui.Core. The token values
/// and their compositing live in <see cref="ThemeTokens"/>; this only converts the core
/// <see cref="Rgba"/> results to Windows.UI.Color for the current UI.
/// </summary>
public static class Theme
{
    public const double RadiusPill = ThemeTokens.RadiusPill;
    public const double RadiusChip = ThemeTokens.RadiusChip;
    public const double RadiusControl = ThemeTokens.RadiusControl;
    public const double RadiusCard = ThemeTokens.RadiusCard;
    public const double RadiusSurface = ThemeTokens.RadiusSurface;

    public const double FontCaption = ThemeTokens.FontCaption;
    public const double FontSmall = ThemeTokens.FontSmall;
    public const double FontBody = ThemeTokens.FontBody;
    public const double FontTitle = ThemeTokens.FontTitle;

    public static bool Light
    {
        get => ThemeTokens.Light;
        set => ThemeTokens.Light = value;
    }

    public static bool WindowLight
    {
        get => ThemeTokens.WindowLight;
        set => ThemeTokens.WindowLight = value;
    }

    public static TerminalTheme Terminal
    {
        get => ThemeTokens.Terminal;
        set => ThemeTokens.Terminal = value;
    }

    public static bool WindowChromeDiffers => ThemeTokens.WindowChromeDiffers;
    public static bool CustomTheme => ThemeTokens.CustomTheme;

    public static Color Rgba(byte a, byte r, byte g, byte b) => Ui(ThemeTokens.Rgba(a, r, g, b));
    public static double PerceivedLuminance(Rgb color) => ThemeTokens.PerceivedLuminance(color);
    public static Rgb MixRgb(Rgb from, Rgb to, double amount) => ThemeTokens.MixRgb(from, to, amount);
    public static Rgb Tone(double amount) => ThemeTokens.Tone(amount);
    public static Color Tint(byte alpha, Rgb color) => Ui(ThemeTokens.Tint(alpha, color));
    public static Color Over(Color top, Color bottom) =>
        Ui(ThemeTokens.Over(Core(top), Core(bottom)));
    public static Color WindowMica() => Ui(ThemeTokens.WindowMica());
    public static Color Scrim() => Ui(ThemeTokens.Scrim());
    public static Color ContentBg() => Ui(ThemeTokens.ContentBg());
    public static Rgb TermSurfaceRgb() => ThemeTokens.TermSurfaceRgb();
    public static Color TermSurfaceBg() => Ui(ThemeTokens.TermSurfaceBg());
    public static Color Stroke() => Ui(ThemeTokens.Stroke());
    public static Color StrokeStrong() => Ui(ThemeTokens.StrokeStrong());
    public static Color PaneStroke() => Ui(ThemeTokens.PaneStroke());
    public static Color PaneStrokeHover() => Ui(ThemeTokens.PaneStrokeHover());
    public static Color PanelStroke() => Ui(ThemeTokens.PanelStroke());
    public static Color TextStrongFor(bool lightTheme) => Ui(ThemeTokens.TextStrongFor(lightTheme));
    public static Color TextBodyFor(bool lightTheme) => Ui(ThemeTokens.TextBodyFor(lightTheme));
    public static Color TextFaintFor(bool lightTheme) => Ui(ThemeTokens.TextFaintFor(lightTheme));
    public static Color ChipHoverFor(bool lightTheme) => Ui(ThemeTokens.ChipHoverFor(lightTheme));
    public static Color TextStrong() => Ui(ThemeTokens.TextStrong());
    public static Color TextBody() => Ui(ThemeTokens.TextBody());
    public static Color TextFaint() => Ui(ThemeTokens.TextFaint());
    public static Color ChromeTextStrong() => Ui(ThemeTokens.ChromeTextStrong());
    public static Color ChromeTextBody() => Ui(ThemeTokens.ChromeTextBody());
    public static Color ChromeChipHover() => Ui(ThemeTokens.ChromeChipHover());
    public static Color ChromeCloseButtonHover() => Ui(ThemeTokens.ChromeCloseButtonHover());
    public static Color ChromeStroke() => Ui(ThemeTokens.ChromeStroke());
    public static Color ChromeIconStrong() => Ui(ThemeTokens.ChromeIconStrong());
    public static Color ChromeIconBody() => Ui(ThemeTokens.ChromeIconBody());
    public static Color ChromeIconFaint() => Ui(ThemeTokens.ChromeIconFaint());
    public static Color PaneIconStrong() => Ui(ThemeTokens.PaneIconStrong());
    public static Color PaneIconFaint() => Ui(ThemeTokens.PaneIconFaint());
    public static Color ChromeHeaderFill() => Ui(ThemeTokens.ChromeHeaderFill());
    public static Rgb AccentRgb() => ThemeTokens.AccentRgb();
    public static Color Accent() => Ui(ThemeTokens.Accent());
    public static Color AccentSoft() => Ui(ThemeTokens.AccentSoft());
    public static Color AccentStroke() => Ui(ThemeTokens.AccentStroke());
    public static Color Warning() => Ui(ThemeTokens.Warning());
    public static Color ProgramStatusColor(ProgramState state) => Ui(ThemeTokens.ProgramStatusColor(state));
    public static Color ChipHover() => Ui(ThemeTokens.ChipHover());
    public static Color SettingsCardFill() => Ui(ThemeTokens.SettingsCardFill());
    public static Color SettingsFieldFill() => Ui(ThemeTokens.SettingsFieldFill());
    public static Color SettingsFieldHover() => Ui(ThemeTokens.SettingsFieldHover());
    public static Color SettingsRailFieldFill() => Ui(ThemeTokens.SettingsRailFieldFill());
    public static Color SettingsRailFieldHover() => Ui(ThemeTokens.SettingsRailFieldHover());
    public static Color CardHover() => Ui(ThemeTokens.CardHover());
    public static Color CloseButtonHover() => Ui(ThemeTokens.CloseButtonHover());
    public static Color CloseHover() => Ui(ThemeTokens.CloseHover());
    public static Color Danger() => Ui(ThemeTokens.Danger());
    public static Color CaptionHover() => Ui(ThemeTokens.CaptionHover());
    public static Color PaletteBg() => Ui(ThemeTokens.PaletteBg());
    public static Color PaletteTint() => Ui(ThemeTokens.PaletteTint());
    public static double PaletteTintOpacity() => ThemeTokens.PaletteTintOpacity();

    private static Color Ui(Rgba color) => Color.FromArgb(color.A, color.R, color.G, color.B);
    private static Rgba Core(Color color) => new(color.A, color.R, color.G, color.B);
}
