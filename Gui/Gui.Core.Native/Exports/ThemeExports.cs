using System.Runtime.InteropServices;
using Gui.Term;

namespace Gui.Core.Native;

[StructLayout(LayoutKind.Sequential)]
internal struct GuiRgb
{
    public byte R;
    public byte G;
    public byte B;

    public static GuiRgb From(Rgb color) => new() { R = color.R, G = color.G, B = color.B };
    public Rgb ToCore() => new(R, G, B);
}

[StructLayout(LayoutKind.Sequential)]
internal struct GuiRgba
{
    public byte A;
    public byte R;
    public byte G;
    public byte B;

    public static GuiRgba From(Rgba color) => new() { A = color.A, R = color.R, G = color.G, B = color.B };
}

[StructLayout(LayoutKind.Sequential)]
internal struct GuiThemeState
{
    public byte Light;
    public byte WindowLight;
    public byte Custom;
    public byte Design;
    public GuiRgb Background;
    public GuiRgb Foreground;
    public GuiRgb AccentNormal;
    public GuiRgb AccentBright;
}

internal static unsafe class ThemeExports
{
    private const int TokenWindowMica = 0;
    private const int TokenScrim = 1;
    private const int TokenContentBg = 2;
    private const int TokenTermSurfaceRgb = 3;
    private const int TokenTermSurfaceBg = 4;
    private const int TokenStroke = 5;
    private const int TokenStrokeStrong = 6;
    private const int TokenPaneStroke = 7;
    private const int TokenPaneStrokeHover = 8;
    private const int TokenPanelStroke = 9;
    private const int TokenTextStrongFor = 10;
    private const int TokenTextBodyFor = 11;
    private const int TokenTextFaintFor = 12;
    private const int TokenChipHoverFor = 13;
    private const int TokenTextStrong = 14;
    private const int TokenTextBody = 15;
    private const int TokenTextFaint = 16;
    private const int TokenChipHover = 17;
    private const int TokenChromeTextStrong = 18;
    private const int TokenChromeTextBody = 19;
    private const int TokenChromeChipHover = 20;
    private const int TokenChromeCloseButtonHover = 21;
    private const int TokenChromeStroke = 22;
    private const int TokenChromeIconStrong = 23;
    private const int TokenChromeIconBody = 24;
    private const int TokenChromeIconFaint = 25;
    private const int TokenPaneIconStrong = 26;
    private const int TokenPaneIconFaint = 27;
    private const int TokenChromeHeaderFill = 28;
    private const int TokenAccentRgb = 29;
    private const int TokenAccent = 30;
    private const int TokenAccentSoft = 31;
    private const int TokenAccentStroke = 32;
    private const int TokenWarning = 33;
    private const int TokenProgramStatusColor = 34;
    private const int TokenSettingsCardFill = 35;
    private const int TokenSettingsFieldFill = 36;
    private const int TokenSettingsFieldHover = 37;
    private const int TokenSettingsRailFieldFill = 38;
    private const int TokenSettingsRailFieldHover = 39;
    private const int TokenCardHover = 40;
    private const int TokenPaletteBg = 41;
    private const int TokenCloseButtonHover = 42;
    private const int TokenCloseHover = 43;
    private const int TokenDanger = 44;
    private const int TokenCaptionHover = 45;
    private const int TokenPaletteTint = 46;
    private const int TokenTone = 47;

    private static readonly object Gate = new();
    private static readonly TerminalTheme Scratch = new();

    private static void Apply(GuiThemeState state)
    {
        ThemeTokens.Light = state.Light != 0;
        ThemeTokens.WindowLight = state.WindowLight != 0;
        Scratch.Custom = state.Custom != 0;
        Scratch.Design = state.Design != 0;
        Scratch.Background = state.Background.ToCore();
        Scratch.Foreground = state.Foreground.ToCore();
        Scratch.Palette[4] = state.AccentNormal.ToCore();
        Scratch.Palette[12] = state.AccentBright.ToCore();
        ThemeTokens.Terminal = Scratch;
    }

    private static Rgba EvalRgba(int token, GuiThemeState state, int argInt, double argDouble)
    {
        lock (Gate)
        {
            Apply(state);
            return token switch
            {
                TokenWindowMica => ThemeTokens.WindowMica(),
                TokenScrim => ThemeTokens.Scrim(),
                TokenContentBg => ThemeTokens.ContentBg(),
                TokenTermSurfaceBg => ThemeTokens.TermSurfaceBg(),
                TokenStroke => ThemeTokens.Stroke(),
                TokenStrokeStrong => ThemeTokens.StrokeStrong(),
                TokenPaneStroke => ThemeTokens.PaneStroke(),
                TokenPaneStrokeHover => ThemeTokens.PaneStrokeHover(),
                TokenPanelStroke => ThemeTokens.PanelStroke(),
                TokenTextStrongFor => ThemeTokens.TextStrongFor(argInt != 0),
                TokenTextBodyFor => ThemeTokens.TextBodyFor(argInt != 0),
                TokenTextFaintFor => ThemeTokens.TextFaintFor(argInt != 0),
                TokenChipHoverFor => ThemeTokens.ChipHoverFor(argInt != 0),
                TokenTextStrong => ThemeTokens.TextStrong(),
                TokenTextBody => ThemeTokens.TextBody(),
                TokenTextFaint => ThemeTokens.TextFaint(),
                TokenChipHover => ThemeTokens.ChipHover(),
                TokenChromeTextStrong => ThemeTokens.ChromeTextStrong(),
                TokenChromeTextBody => ThemeTokens.ChromeTextBody(),
                TokenChromeChipHover => ThemeTokens.ChromeChipHover(),
                TokenChromeCloseButtonHover => ThemeTokens.ChromeCloseButtonHover(),
                TokenChromeStroke => ThemeTokens.ChromeStroke(),
                TokenChromeIconStrong => ThemeTokens.ChromeIconStrong(),
                TokenChromeIconBody => ThemeTokens.ChromeIconBody(),
                TokenChromeIconFaint => ThemeTokens.ChromeIconFaint(),
                TokenPaneIconStrong => ThemeTokens.PaneIconStrong(),
                TokenPaneIconFaint => ThemeTokens.PaneIconFaint(),
                TokenChromeHeaderFill => ThemeTokens.ChromeHeaderFill(),
                TokenAccent => ThemeTokens.Accent(),
                TokenAccentSoft => ThemeTokens.AccentSoft(),
                TokenAccentStroke => ThemeTokens.AccentStroke(),
                TokenWarning => ThemeTokens.Warning(),
                TokenProgramStatusColor => ThemeTokens.ProgramStatusColor((ProgramState)argInt),
                TokenSettingsCardFill => ThemeTokens.SettingsCardFill(),
                TokenSettingsFieldFill => ThemeTokens.SettingsFieldFill(),
                TokenSettingsFieldHover => ThemeTokens.SettingsFieldHover(),
                TokenSettingsRailFieldFill => ThemeTokens.SettingsRailFieldFill(),
                TokenSettingsRailFieldHover => ThemeTokens.SettingsRailFieldHover(),
                TokenCardHover => ThemeTokens.CardHover(),
                TokenPaletteBg => ThemeTokens.PaletteBg(),
                TokenCloseButtonHover => ThemeTokens.CloseButtonHover(),
                TokenCloseHover => ThemeTokens.CloseHover(),
                TokenDanger => ThemeTokens.Danger(),
                TokenCaptionHover => ThemeTokens.CaptionHover(),
                TokenPaletteTint => ThemeTokens.PaletteTint(),
                _ => default,
            };
        }
    }

    private static Rgb EvalRgb(int token, GuiThemeState state, double argDouble)
    {
        lock (Gate)
        {
            Apply(state);
            return token switch
            {
                TokenTermSurfaceRgb => ThemeTokens.TermSurfaceRgb(),
                TokenAccentRgb => ThemeTokens.AccentRgb(),
                TokenTone => ThemeTokens.Tone(argDouble),
                _ => default,
            };
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_theme_token_rgba")]
    public static GuiRgba TokenRgba(int token, GuiThemeState* state, int argInt, double argDouble)
    {
        if (state == null) return default;
        return GuiRgba.From(EvalRgba(token, *state, argInt, argDouble));
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_theme_token_rgb")]
    public static GuiRgb TokenRgb(int token, GuiThemeState* state, int argInt, double argDouble)
    {
        if (state == null) return default;
        return GuiRgb.From(EvalRgb(token, *state, argDouble));
    }

    [UnmanagedCallersOnly(EntryPoint = "gui_theme_perceived_luminance")]
    public static double PerceivedLuminance(GuiRgb color) =>
        ThemeTokens.PerceivedLuminance(color.ToCore());

    [UnmanagedCallersOnly(EntryPoint = "gui_theme_mix")]
    public static GuiRgb Mix(GuiRgb from, GuiRgb to, double amount) =>
        GuiRgb.From(ThemeTokens.MixRgb(from.ToCore(), to.ToCore(), amount));

    [UnmanagedCallersOnly(EntryPoint = "gui_theme_tint")]
    public static GuiRgba Tint(byte alpha, GuiRgb color) =>
        GuiRgba.From(ThemeTokens.Tint(alpha, color.ToCore()));

    [UnmanagedCallersOnly(EntryPoint = "gui_theme_over")]
    public static GuiRgba Over(GuiRgba top, GuiRgba bottom) =>
        GuiRgba.From(ThemeTokens.Over(new Rgba(top.A, top.R, top.G, top.B), new Rgba(bottom.A, bottom.R, bottom.G, bottom.B)));

    [UnmanagedCallersOnly(EntryPoint = "gui_contrast_luminance")]
    public static double ContrastLuminance(GuiRgb color) =>
        Contrast.Luminance(color.ToCore());

    [UnmanagedCallersOnly(EntryPoint = "gui_contrast_ratio")]
    public static double ContrastRatio(GuiRgb first, GuiRgb second) =>
        Contrast.Ratio(first.ToCore(), second.ToCore());

    [UnmanagedCallersOnly(EntryPoint = "gui_contrast_raise")]
    public static GuiRgb ContrastRaise(GuiRgb foreground, GuiRgb background, double minimum) =>
        GuiRgb.From(Contrast.Raise(foreground.ToCore(), background.ToCore(), (float)minimum));

    [UnmanagedCallersOnly(EntryPoint = "gui_color_parse")]
    public static int ColorParse(byte* text, nuint len, GuiRgb* outColor)
    {
        if (outColor == null) return CoreBuffer.StatusInvalidArg;
        string value = CoreBuffer.ReadUtf8(text, len);
        if (!Config.TryParseColor(value, out Rgb color)) return CoreBuffer.StatusEmpty;
        *outColor = GuiRgb.From(color);
        return CoreBuffer.StatusOk;
    }
}
