using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;

namespace Gui.Term;

/// <summary>
/// The macOS front end's Ghostty-shaped configuration. The parsing rules live here so the
/// Swift app can decode the result instead of maintaining a second parser; Windows keeps using
/// <see cref="Config"/>.
/// </summary>
public sealed class MacConfig
{
    // General
    public string Command = string.Empty;
    public string WorkingDirectory = string.Empty;
    public string WindowTitle = string.Empty;
    public string WindowSaveState = "always";
    public bool WindowStepResize;
    public string ConfirmCloseSurface = "true";
    public string AutoUpdate = "check";

    // Appearance
    public string Language = "auto";
    public string WindowThemeMode = "system";
    public string TabPlacement = "top";
    public string PaneHeader = "show";
    public bool Compact;
    public string TabBarVisibility = "always";
    public double SidebarWidthLeft = 240;
    public double SidebarWidthRight = 240;
    public string ThemeLightName = "Gui Light";
    public string ThemeDarkName = "Gui Dark";
    public double WindowBackgroundOpacity = 1.0;
    public double BackgroundOpacity = 1.0;
    public MacBackgroundBlur BackgroundBlur = new();
    public string BackgroundImage = string.Empty;
    public double BackgroundImageOpacity = 1.0;
    public string BackgroundImageFit = "contain";
    public string BackgroundImagePosition = "center";
    public bool BackgroundImageRepeat;
    public double UnfocusedSplitOpacity = 0.7;

    // Terminal
    public string FontFamily = string.Empty;
    public List<string> FontFallbackFamilies = new();
    public string FontFamilyBold = string.Empty;
    public string FontFamilyItalic = string.Empty;
    public string FontFamilyBoldItalic = string.Empty;
    public string FontStyle = "default";
    public string FontStyleBold = "default";
    public string FontStyleItalic = "default";
    public string FontStyleBoldItalic = "default";
    public MacFontSyntheticStyle FontSyntheticStyle = new();
    public bool FontShapingBreakCursor = true;
    public List<string> FontFeatures = new();
    public List<MacFontVariation> FontVariations = new();
    public List<MacFontVariation> FontVariationsBold = new();
    public List<MacFontVariation> FontVariationsItalic = new();
    public List<MacFontVariation> FontVariationsBoldItalic = new();
    public bool FontThicken;
    public int FontThickenStrength = 255;
    public List<MacFontCodepointEntry> FontCodepointMap = new();
    public double FontSize = 13.0;
    public MacMetricAdjust AdjustCellWidth = new();
    public MacMetricAdjust AdjustCellHeight = new();
    public MacMetricAdjust AdjustFontBaseline = new();
    public MacMetricAdjust AdjustUnderlinePosition = new();
    public MacMetricAdjust AdjustUnderlineThickness = new();
    public MacMetricAdjust AdjustStrikethroughPosition = new();
    public MacMetricAdjust AdjustStrikethroughThickness = new();
    public MacMetricAdjust AdjustOverlinePosition = new();
    public MacMetricAdjust AdjustOverlineThickness = new();
    public MacMetricAdjust AdjustCursorThickness = new();
    public MacMetricAdjust AdjustCursorHeight = new();
    public MacMetricAdjust AdjustIconHeight = new();
    public MacMetricAdjust AdjustBoxThickness = new();
    public Rgb? BoldColor;
    public Rgb? BackgroundOverride;
    public Rgb? ForegroundOverride;
    public Rgb? CursorColorOverride;
    public double CursorOpacity = 1.0;
    public Rgb? CursorTextColor;
    public Rgb? SelectionForegroundOverride;
    public Rgb? SelectionBackgroundOverride;
    public MacColorChoice SearchForeground = new() { Kind = "color", Color = new Rgb(0, 0, 0) };
    public MacColorChoice SearchBackground = new() { Kind = "color", Color = new Rgb(0xFF, 0xE0, 0x82) };
    public MacColorChoice SearchSelectedForeground = new() { Kind = "color", Color = new Rgb(0, 0, 0) };
    public MacColorChoice SearchSelectedBackground = new() { Kind = "color", Color = new Rgb(0xF2, 0xA5, 0x7E) };
    public bool BackgroundOpacityCells;
    public List<MacPaletteOverride> PaletteOverrides = new();
    public bool PaletteGenerate;
    public bool PaletteHarmonious;
    public string CursorStyle = string.Empty;
    public bool CursorBlink;
    public bool CursorClickToMove = true;
    public string AlphaBlending = "native";
    public string WindowColorspace = "srgb";
    public List<string> CustomShaders = new();
    public string CustomShaderAnimation = "true";
    public double FaintOpacity = 0.5;
    public double MinimumContrast = 1.0;
    public ulong ScrollbackLimit = 50_000_000;
    public ulong? ScrollbackLimitLines;
    public bool ScrollbackCompression = true;
    public uint ImageStorageLimit = 320_000_000;
    public string GraphemeWidthMethod = "unicode";
    public string ClipboardRead = "ask";
    public string ClipboardWrite = "allow";
    public ulong ClipboardWriteLimitBytes = 64 * 1024 * 1024;
    public List<MacClipboardMapEntry> ClipboardCodepointMap = new();
    public string Term = "xterm-256color";
    public string EnquiryResponse = string.Empty;
    public Dictionary<string, string> Env = new();
    public List<MacInputSource> Input = new();
    public List<uint> SelectionWordChars = new()
    {
        0x0000, 0x0020, 0x0009, 0x0027, 0x0022, 0x2502, 0x0060, 0x007C,
        0x003A, 0x003B, 0x002C, 0x0028, 0x0029, 0x005B, 0x005D, 0x007B,
        0x007D, 0x003C, 0x003E, 0x0024,
    };
    public string ShellIntegration = "detect";
    public bool ShellIntegrationCursor;
    public bool ShellIntegrationCursorSteady;
    public bool ShellIntegrationTitle = true;
    public bool ShellIntegrationSudo;
    public bool ShellIntegrationSshEnv;
    public bool ShellIntegrationSshTerminfo;
    public bool ShellIntegrationPath = true;
    public int PaddingLeft = 10;
    public int PaddingRight = 10;
    public int PaddingTop = 6;
    public int PaddingBottom = 6;
    public string WindowPaddingBalance = "false";
    public string WindowPaddingColor = "background";
    public string NewTabPosition = "current";
    public bool TabInheritWorkingDirectory = true;
    public bool SplitInheritWorkingDirectory = true;
    public bool WindowInheritWorkingDirectory = true;
    public string CopyOnSelect = "primary";
    public bool ClipboardTrimTrailingSpaces = true;
    public bool PasteProtection = true;
    public bool PasteBracketedSafe = true;
    public bool SelectionClearOnTyping = true;
    public bool SelectionClearOnCopy;
    public string RightClickAction = "context-menu";
    public string MiddleClickAction = "primary-paste";
    public bool MouseReporting = true;
    public string MouseShiftCapture = "false";
    public MacMouseScrollMultiplier MouseScrollMultiplier = new();
    public bool MouseHideWhileTyping;
    public MacScrollToBottom ScrollToBottom = new();
    public bool LinkUrl = true;
    public bool LinkOsc8 = true;
    public string LinkPreviews = "true";
    public string DragHandle = "auto";
    public bool FocusFollowsMouse;
    public uint ClickRepeatInterval;
    public MacSplitPreserveZoom SplitPreserveZoom = new();
    public Rgb? UnfocusedSplitFill;
    public Rgb? SplitDividerColor;
    public string Scrollbar = "system";
    public bool WindowVsync = true;
    public string WindowDecoration = "auto";
    public uint WindowWidth;
    public uint WindowHeight;
    public short? WindowPositionX;
    public short? WindowPositionY;
    public bool Maximize;
    public string Fullscreen = "false";
    public string? WindowTitleFontFamily;
    public string WindowSubtitle = "false";
    public bool WindowInheritFontSize = true;
    public MacCommandSpec? InitialCommand;
    public bool TitleReport;
    public bool VtWindowResizeAllowed;
    public bool WaitAfterCommand;
    public int AbnormalCommandExitRuntime = 250;

    // Notifications & bell
    public bool DesktopNotifications = true;
    public bool NotifyOnProgramBlock = true;
    public bool NotifyOnProgramDone;
    public bool NotifyOnProgramFail = true;
    public bool BellAudio;
    public bool BellTitle = true;
    public bool BellBorder;
    public bool BellAttention = true;
    public bool BellSystem;
    public string? BellAudioPath;
    public double BellAudioVolume = 0.5;
    public string NotifyOnCommandFinish = "never";
    public MacNotifyAction NotifyOnCommandFinishAction = new();
    public ulong NotifyOnCommandFinishAfter = 5_000_000_000;
    public bool ProgressStyle = true;

    // Quick terminal
    public string QuickTerminalPosition = "top";
    public string QuickTerminalSize = "45%";
    public bool QuickTerminalAutohide = true;

    // Keybinds & shortcuts
    public string MacosShortcuts = "ask";

    // Raw lines preserved for round-tripping
    public Dictionary<string, string> RawValues = new();

    private static readonly string[] DefaultThemeDirectories = Array.Empty<string>();

    private sealed class Pending
    {
        public string Path = string.Empty;
        public bool Optional;
        public string BaseDirectory = string.Empty;
        public string? File;
        public int Line;
    }

    private sealed class IncludeState
    {
        public readonly List<Pending> Queue = new();
        public readonly HashSet<string> Loaded = new(StringComparer.Ordinal);
        public int IncludeCount;
        public const int MaxIncludes = 128;
    }

    private static string DefaultConfigDirectory()
    {
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        return Path.Combine(home, ".config", "gui");
    }

    public static MacParseResult ParseText(string text, string? baseDirectory, string? file,
        IReadOnlyList<string>? themeDirectories = null, MacConfig? baseConfig = null)
    {
        MacConfig config = baseConfig ?? new MacConfig();
        var result = new MacParseResult { Config = config };
        var state = new IncludeState();
        string directory = baseDirectory ?? DefaultConfigDirectory();
        config.ParseFileContents(text, file, directory, result, state, themeDirectories);
        config.ProcessIncludes(result, state, themeDirectories);
        return result;
    }

    public static MacParseResult LoadFile(string path, IReadOnlyList<string>? themeDirectories = null)
    {
        var config = new MacConfig();
        var result = new MacParseResult { Config = config };
        var state = new IncludeState();

        if (Directory.Exists(path))
        {
            result.Diagnostics.Add(new MacConfigDiagnostic
            {
                Severity = "error",
                File = path,
                Message = "configuration file is not a regular file",
            });
        }
        else if (File.Exists(path))
        {
            byte[] data;
            try
            {
                data = File.ReadAllBytes(path);
            }
            catch (Exception error)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = path,
                    Message = "error reading configuration file: " + error.Message,
                });
                data = null!;
            }
            if (data != null)
            {
                string? text = DecodeUtf8(data);
                if (text == null)
                {
                    result.Diagnostics.Add(new MacConfigDiagnostic
                    {
                        Severity = "error",
                        File = path,
                        Message = "configuration file is not valid UTF-8",
                    });
                }
                else
                {
                    string canonical = CanonicalPath(path);
                    state.Loaded.Add(canonical);
                    string directory = Path.GetDirectoryName(path) ?? string.Empty;
                    config.ParseFileContents(text, path, directory, result, state, themeDirectories);
                    config.ProcessIncludes(result, state, themeDirectories);
                }
            }
        }
        return result;
    }

    private static string? DecodeUtf8(byte[] data)
    {
        try
        {
            return new UTF8Encoding(false, true).GetString(data);
        }
        catch (DecoderFallbackException)
        {
            return null;
        }
    }

    private static string CanonicalPath(string path)
    {
        try
        {
            string full = Path.GetFullPath(path);
            FileSystemInfo info = new FileInfo(full);
            if (info.Exists && info.LinkTarget != null)
            {
                FileSystemInfo? target = info.ResolveLinkTarget(true);
                if (target != null) full = Path.GetFullPath(target.FullName);
            }
            return full;
        }
        catch
        {
            return path;
        }
    }

    private void ParseFileContents(string text, string? file, string baseDirectory,
        MacParseResult result, IncludeState state, IReadOnlyList<string>? themeDirectories)
    {
        string content = text;
        if (content.StartsWith("\uFEFF", StringComparison.Ordinal)) content = content[1..];
        content = content.Replace("\r\n", "\n", StringComparison.Ordinal)
                         .Replace('\r', '\n');
        string[] lines = content.Split('\n');

        for (int offset = 0; offset < lines.Length; offset++)
        {
            int lineNumber = offset + 1;
            string trimmed = lines[offset].Trim(' ', '\t');
            if (trimmed.Length == 0 || trimmed[0] == '#') continue;

            int eq = trimmed.IndexOf('=');
            if (eq < 0)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = file,
                    Line = lineNumber,
                    Message = "invalid configuration line: expected \"key = value\"",
                });
                continue;
            }

            string rawKey = trimmed[..eq].Trim(' ', '\t');
            string key = rawKey.ToLowerInvariant();
            string value = trimmed[(eq + 1)..].Trim(' ', '\t');
            if (key.Length == 0)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = file,
                    Line = lineNumber,
                    Message = "missing configuration key before \"=\"",
                });
                continue;
            }

            RawValues[key] = value;

            if (key == "config-file")
            {
                ApplyConfigFileEntry(value, baseDirectory, file, lineNumber, state);
                continue;
            }

            if (key == "link")
            {
                result.LinkEntries.Add(new MacRawEntry { Value = value, File = file, Line = lineNumber });
                continue;
            }

            if (key == "keybind")
            {
                result.KeybindEntries.Add(new MacRawEntry { Value = value, File = file, Line = lineNumber });
                continue;
            }

            if (key == "key-remap")
            {
                result.KeyRemapEntries.Add(new MacRawEntry { Value = value, File = file, Line = lineNumber });
                continue;
            }

            if (key == "macos-shortcuts")
            {
                string trimmedValue = MacConfigValues.StripOuterQuotes(value).Trim().ToLowerInvariant();
                if (trimmedValue.Length == 0) MacosShortcuts = "ask";
                else if (trimmedValue is "allow" or "deny" or "ask") MacosShortcuts = trimmedValue;
                else
                {
                    result.Diagnostics.Add(new MacConfigDiagnostic
                    {
                        Severity = "error",
                        File = file,
                        Line = lineNumber,
                        Key = key,
                        Message = $"invalid value \"{value}\" for \"macos-shortcuts\": expected allow, deny, or ask",
                    });
                }
                continue;
            }

            if (!SupportedKeys.Contains(key))
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "warning",
                    File = file,
                    Line = lineNumber,
                    Key = key,
                    Message = GhosttyKnownKeys.Contains(key)
                        ? $"unsupported configuration key \"{key}\": recognized by Ghostty but not implemented by Gui"
                        : $"unknown configuration key \"{key}\"",
                });
                continue;
            }

            string? problem = ApplyKeyValue(key, value, baseDirectory, themeDirectories);
            if (problem != null)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = file,
                    Line = lineNumber,
                    Key = key,
                    Message = problem,
                });
            }
        }
    }

    private static (string Path, bool Optional)? ParsePathValue(string raw)
    {
        if (raw.Length == 0) return null;
        string value = raw;
        bool optional = false;
        if (value.StartsWith("?", StringComparison.Ordinal))
        {
            optional = true;
            value = value[1..];
        }
        if (value.Length >= 2 && value.StartsWith("\"", StringComparison.Ordinal) &&
            value.EndsWith("\"", StringComparison.Ordinal))
        {
            value = value[1..^1];
        }
        return (value, optional);
    }

    private static string ExpandTilde(string path)
    {
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        if (path == "~") return home;
        if (path.StartsWith("~/", StringComparison.Ordinal)) return home + path[1..];
        return path;
    }

    private static void ApplyConfigFileEntry(string value, string baseDirectory, string? file, int line,
        IncludeState state)
    {
        if (value.Length == 0)
        {
            state.Queue.Clear();
            return;
        }
        (string Path, bool Optional)? parsed = ParsePathValue(value);
        if (parsed == null) return;
        string resolved = parsed.Value.Path;
        if (resolved.StartsWith("~/", StringComparison.Ordinal) || resolved == "~")
        {
            resolved = ExpandTilde(resolved);
        }
        else if (!resolved.StartsWith("/", StringComparison.Ordinal))
        {
            resolved = Path.GetFullPath(Path.Combine(baseDirectory, resolved));
        }
        state.Queue.Add(new Pending
        {
            Path = resolved,
            Optional = parsed.Value.Optional,
            BaseDirectory = baseDirectory,
            File = file,
            Line = line,
        });
    }

    private void ProcessIncludes(MacParseResult result, IncludeState state,
        IReadOnlyList<string>? themeDirectories)
    {
        int index = 0;
        while (index < state.Queue.Count)
        {
            Pending pending = state.Queue[index];
            index++;

            if (pending.Path.Length == 0) continue;
            string canonical = CanonicalPath(pending.Path);
            if (state.Loaded.Contains(canonical))
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = pending.File,
                    Line = pending.Line,
                    Key = "config-file",
                    Message = $"config-file \"{pending.Path}\": cycle detected",
                });
                continue;
            }
            if (state.IncludeCount >= IncludeState.MaxIncludes)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = pending.File,
                    Line = pending.Line,
                    Key = "config-file",
                    Message = $"config-file limit reached ({IncludeState.MaxIncludes}); not reading \"{pending.Path}\"",
                });
                break;
            }

            bool exists = File.Exists(pending.Path);
            bool directory = Directory.Exists(pending.Path);
            if (!exists && !directory)
            {
                if (pending.Optional) continue;
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = pending.File,
                    Line = pending.Line,
                    Key = "config-file",
                    Message = $"error opening config-file \"{pending.Path}\": No such file or directory",
                });
                continue;
            }
            if (directory)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = pending.File,
                    Line = pending.Line,
                    Key = "config-file",
                    Message = $"config-file \"{pending.Path}\": not reading because it is not a regular file",
                });
                continue;
            }

            state.IncludeCount++;
            state.Loaded.Add(canonical);

            byte[] data;
            try
            {
                data = File.ReadAllBytes(pending.Path);
            }
            catch (Exception error)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = pending.File,
                    Line = pending.Line,
                    Key = "config-file",
                    Message = $"error opening config-file \"{pending.Path}\": {error.Message}",
                });
                continue;
            }

            string? text = DecodeUtf8(data);
            if (text == null)
            {
                result.Diagnostics.Add(new MacConfigDiagnostic
                {
                    Severity = "error",
                    File = pending.File,
                    Line = pending.Line,
                    Key = "config-file",
                    Message = $"config-file \"{pending.Path}\": file is not valid UTF-8",
                });
                continue;
            }

            string directoryPath = Path.GetDirectoryName(pending.Path) ?? string.Empty;
            ParseFileContents(text, pending.Path, directoryPath, result, state, themeDirectories);
        }
    }

    private string? ApplyKeyValue(string key, string value, string baseDirectory,
        IReadOnlyList<string>? themeDirectories)
    {
        var problems = new List<string>();
        void Fail(string? detail = null) =>
            problems.Add(detail ?? $"invalid value \"{value}\" for \"{key}\"");
        void InvalidBool()
        {
            if (MacConfigValues.NormalizedBool(value) == null) Fail();
        }

        switch (key)
        {
            case "command":
                Command = value;
                break;
            case "working-directory":
                WorkingDirectory = value;
                break;
            case "title":
                WindowTitle = MacConfigValues.StripOuterQuotes(value);
                break;
            case "window-save-state":
            {
                string lower = value.ToLowerInvariant();
                if (lower is "default" or "never" or "always") WindowSaveState = lower;
                else Fail();
                break;
            }
            case "confirm-close-surface":
            {
                string lower = value.ToLowerInvariant();
                if (lower is "true" or "always" or "false") ConfirmCloseSurface = lower;
                else Fail();
                break;
            }
            case "auto-update":
            {
                string lower = value.ToLowerInvariant();
                if (lower is "off" or "check" or "download") AutoUpdate = lower;
                else Fail();
                break;
            }
            case "language":
            {
                string lower = value.ToLowerInvariant();
                if (lower.StartsWith("zh", StringComparison.Ordinal)) Language = "zh-CN";
                else if (lower.StartsWith("en", StringComparison.Ordinal)) Language = "en";
                else Language = "auto";
                break;
            }
            case "window-theme":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "system" or "light" or "dark") WindowThemeMode = lower;
                else { Fail(); WindowThemeMode = "system"; }
                break;
            }
            case "tab-position":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "top" or "left" or "right") TabPlacement = lower;
                else { Fail(); TabPlacement = "top"; }
                break;
            }
            case "pane-header":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "show" or "hidden") PaneHeader = lower;
                else { Fail(); PaneHeader = "show"; }
                break;
            }
            case "compact":
                InvalidBool();
                Compact = MacConfigValues.ParseBool(value, false);
                break;
            case "window-show-tab-bar":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "auto" or "always" or "never") TabBarVisibility = lower;
                else { Fail(); TabBarVisibility = "auto"; }
                break;
            }
            case "sidebar-width-left":
                if (MacConfigValues.TryDouble(value, out double leftWidth))
                    SidebarWidthLeft = Math.Min(480, Math.Max(160, leftWidth));
                else Fail();
                break;
            case "sidebar-width-right":
                if (MacConfigValues.TryDouble(value, out double rightWidth))
                    SidebarWidthRight = Math.Min(480, Math.Max(160, rightWidth));
                else Fail();
                break;
            case "theme":
            {
                string? problem = ParseThemeOption(value, themeDirectories);
                if (problem != null) Fail(problem);
                break;
            }
            case "window-background-opacity":
                if (MacConfigValues.TryDouble(value, out double windowOpacity))
                    WindowBackgroundOpacity = Math.Min(1.0, Math.Max(0.0, windowOpacity));
                else Fail();
                break;
            case "background-opacity":
                if (MacConfigValues.TryDouble(value, out double bgOpacity))
                    BackgroundOpacity = Math.Min(1.0, Math.Max(0.1, bgOpacity));
                else Fail();
                break;
            case "background-image":
                BackgroundImage = MacConfigValues.StripOuterQuotes(value);
                break;
            case "background-image-opacity":
                if (MacConfigValues.TryDouble(value, out double imageOpacity))
                    BackgroundImageOpacity = Math.Min(1.0, Math.Max(0.0, imageOpacity));
                else Fail();
                break;
            case "background-image-fit":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "contain" or "cover" or "stretch" or "none" or "fill")
                    BackgroundImageFit = lower;
                else { Fail(); BackgroundImageFit = "contain"; }
                break;
            }
            case "background-image-position":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "top-left" or "top-center" or "top-right" or
                    "center-left" or "center" or "center-right" or
                    "bottom-left" or "bottom-center" or "bottom-right")
                    BackgroundImagePosition = lower;
                else { Fail(); BackgroundImagePosition = "center"; }
                break;
            }
            case "background-image-repeat":
                InvalidBool();
                BackgroundImageRepeat = MacConfigValues.ParseBool(value, false);
                break;
            case "unfocused-split-opacity":
                if (MacConfigValues.TryDouble(value, out double splitOpacity))
                    UnfocusedSplitOpacity = Math.Min(1.0, Math.Max(0.15, splitOpacity));
                else Fail();
                break;
            case "unfocused-split-fill":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) UnfocusedSplitFill = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) UnfocusedSplitFill = color;
                else Fail();
                break;
            }
            case "split-divider-color":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) SplitDividerColor = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) SplitDividerColor = color;
                else Fail();
                break;
            }
            case "split-preserve-zoom":
                if (MacConfigValues.TryParseSplitPreserveZoom(MacConfigValues.StripOuterQuotes(value),
                        out MacSplitPreserveZoom zoom))
                    SplitPreserveZoom = zoom;
                else Fail();
                break;
            case "font-family":
            {
                string family = value.Trim();
                if (family.Length >= 2 && family.StartsWith("\"", StringComparison.Ordinal) &&
                    family.EndsWith("\"", StringComparison.Ordinal))
                    family = family[1..^1];
                if (family.Length == 0)
                {
                    FontFamily = string.Empty;
                    FontFallbackFamilies.Clear();
                }
                else if (FontFamily.Length == 0)
                {
                    FontFamily = family;
                }
                else if (family != FontFamily && !FontFallbackFamilies.Contains(family))
                {
                    FontFallbackFamilies.Add(family);
                }
                break;
            }
            case "font-family-bold":
                FontFamilyBold = value;
                break;
            case "font-family-italic":
                FontFamilyItalic = value;
                break;
            case "font-family-bold-italic":
                FontFamilyBoldItalic = value;
                break;
            case "font-style":
                FontStyle = MacConfigValues.ParseFontStyle(value);
                break;
            case "font-style-bold":
                FontStyleBold = MacConfigValues.ParseFontStyle(value);
                break;
            case "font-style-italic":
                FontStyleItalic = MacConfigValues.ParseFontStyle(value);
                break;
            case "font-style-bold-italic":
                FontStyleBoldItalic = MacConfigValues.ParseFontStyle(value);
                break;
            case "font-synthetic-style":
                FontSyntheticStyle = MacConfigValues.ParseFontSyntheticStyle(value);
                break;
            case "font-shaping-break":
                foreach (string raw in value.ToLowerInvariant().Split(','))
                {
                    string token = raw.Trim();
                    switch (token)
                    {
                        case "cursor" or "true": FontShapingBreakCursor = true; break;
                        case "no-cursor" or "false": FontShapingBreakCursor = false; break;
                        default: Fail(); break;
                    }
                }
                break;
            case "font-feature":
            {
                string stripped = MacConfigValues.StripOuterQuotes(value);
                if (stripped.Length == 0) FontFeatures.Clear();
                else
                {
                    foreach (string part in stripped.Split(','))
                    {
                        string feature = part.Trim();
                        if (feature.Length > 0) FontFeatures.Add(feature);
                    }
                }
                break;
            }
            case "font-variation":
                if (MacConfigValues.ParseFontVariation(value) is MacFontVariation v1) FontVariations.Add(v1);
                else Fail();
                break;
            case "font-variation-bold":
                if (MacConfigValues.ParseFontVariation(value) is MacFontVariation v2) FontVariationsBold.Add(v2);
                else Fail();
                break;
            case "font-variation-italic":
                if (MacConfigValues.ParseFontVariation(value) is MacFontVariation v3) FontVariationsItalic.Add(v3);
                else Fail();
                break;
            case "font-variation-bold-italic":
                if (MacConfigValues.ParseFontVariation(value) is MacFontVariation v4) FontVariationsBoldItalic.Add(v4);
                else Fail();
                break;
            case "font-thicken":
                InvalidBool();
                FontThicken = MacConfigValues.ParseBool(value, false);
                break;
            case "font-thicken-strength":
                if (int.TryParse(value, NumberStyles.Integer, CultureInfo.InvariantCulture, out int strength) &&
                    strength >= 0 && strength <= 255)
                    FontThickenStrength = strength;
                else Fail();
                break;
            case "font-codepoint-map":
            {
                string stripped = MacConfigValues.StripOuterQuotes(value);
                if (stripped.Length == 0) FontCodepointMap.Clear();
                else if (MacConfigValues.TryParseFontCodepointMap(stripped, out List<MacFontCodepointEntry> entries))
                    FontCodepointMap.AddRange(entries);
                else Fail();
                break;
            }
            case "font-size":
                if (MacConfigValues.TryDouble(value, out double fontSize) && !double.IsNaN(fontSize) &&
                    !double.IsInfinity(fontSize))
                    FontSize = Math.Min(72.0, Math.Max(6.0, fontSize));
                else Fail();
                break;
            case "adjust-cell-width":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a1) AdjustCellWidth = a1; else Fail();
                break;
            case "adjust-cell-height":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a2) AdjustCellHeight = a2; else Fail();
                break;
            case "adjust-font-baseline":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a3) AdjustFontBaseline = a3; else Fail();
                break;
            case "adjust-underline-position":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a4) AdjustUnderlinePosition = a4; else Fail();
                break;
            case "adjust-underline-thickness":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a5) AdjustUnderlineThickness = a5; else Fail();
                break;
            case "adjust-strikethrough-position":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a6) AdjustStrikethroughPosition = a6; else Fail();
                break;
            case "adjust-strikethrough-thickness":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a7) AdjustStrikethroughThickness = a7; else Fail();
                break;
            case "adjust-overline-position":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a8) AdjustOverlinePosition = a8; else Fail();
                break;
            case "adjust-overline-thickness":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a9) AdjustOverlineThickness = a9; else Fail();
                break;
            case "adjust-cursor-thickness":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a10) AdjustCursorThickness = a10; else Fail();
                break;
            case "adjust-cursor-height":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a11) AdjustCursorHeight = a11; else Fail();
                break;
            case "adjust-icon-height":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a12) AdjustIconHeight = a12; else Fail();
                break;
            case "adjust-box-thickness":
                if (MacConfigValues.ParseMetricAdjust(value) is MacMetricAdjust a13) AdjustBoxThickness = a13; else Fail();
                break;
            case "bold-color":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) BoldColor = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) BoldColor = color;
                else Fail();
                break;
            }
            case "background":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) BackgroundOverride = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) BackgroundOverride = color;
                else Fail();
                break;
            }
            case "foreground":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) ForegroundOverride = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) ForegroundOverride = color;
                else Fail();
                break;
            }
            case "cursor-color":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) CursorColorOverride = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) CursorColorOverride = color;
                else Fail();
                break;
            }
            case "cursor-opacity":
                if (MacConfigValues.TryDouble(value, out double cursorOpacity))
                    CursorOpacity = Math.Min(1.0, Math.Max(0.0, cursorOpacity));
                else Fail();
                break;
            case "cursor-text":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) CursorTextColor = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) CursorTextColor = color;
                else Fail();
                break;
            }
            case "selection-foreground":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) SelectionForegroundOverride = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) SelectionForegroundOverride = color;
                else Fail();
                break;
            }
            case "selection-background":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) SelectionBackgroundOverride = null;
                else if (Config.TryParseColor(trimmed, out Rgb color)) SelectionBackgroundOverride = color;
                else Fail();
                break;
            }
            case "search-foreground":
                if (MacConfigValues.ParseColorChoice(value) is MacColorChoice sf) SearchForeground = sf; else Fail();
                break;
            case "search-background":
                if (MacConfigValues.ParseColorChoice(value) is MacColorChoice sb) SearchBackground = sb; else Fail();
                break;
            case "search-selected-foreground":
                if (MacConfigValues.ParseColorChoice(value) is MacColorChoice ssf) SearchSelectedForeground = ssf; else Fail();
                break;
            case "search-selected-background":
                if (MacConfigValues.ParseColorChoice(value) is MacColorChoice ssb) SearchSelectedBackground = ssb; else Fail();
                break;
            case "background-opacity-cells":
                InvalidBool();
                BackgroundOpacityCells = MacConfigValues.ParseBool(value, false);
                break;
            case "background-blur":
                if (MacConfigValues.ParseBackgroundBlur(value) is MacBackgroundBlur blur) BackgroundBlur = blur; else Fail();
                break;
            case "palette":
                if (TryParsePaletteEntry(value, out int paletteIndex, out Rgb paletteColor))
                {
                    PaletteOverrides.RemoveAll(e => e.Index == paletteIndex);
                    PaletteOverrides.Add(new MacPaletteOverride { Index = paletteIndex, Color = paletteColor });
                }
                else Fail();
                break;
            case "palette-generate":
                InvalidBool();
                PaletteGenerate = MacConfigValues.ParseBool(value, false);
                break;
            case "palette-harmonious":
                InvalidBool();
                PaletteHarmonious = MacConfigValues.ParseBool(value, false);
                break;
            case "cursor-style":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "" or "block" or "bar" or "underline" or "block_hollow") CursorStyle = lower;
                else { Fail(); CursorStyle = string.Empty; }
                break;
            }
            case "cursor-style-blink":
                InvalidBool();
                CursorBlink = MacConfigValues.ParseBool(value, false);
                break;
            case "cursor-click-to-move":
                if (MacConfigValues.StrictBool(value) is bool clickMove) CursorClickToMove = clickMove;
                else Fail();
                break;
            case "alpha-blending":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "native" or "linear" or "linear-corrected") AlphaBlending = lower;
                else Fail();
                break;
            }
            case "window-colorspace":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "srgb" or "display-p3") WindowColorspace = lower;
                else Fail();
                break;
            }
            case "custom-shader":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) CustomShaders.Clear();
                else
                {
                    string? shaderPath = ParseCustomShaderPath(trimmed, baseDirectory);
                    if (shaderPath == null) Fail();
                    else if (shaderPath.Length == 0) CustomShaders.Clear();
                    else CustomShaders.Add(shaderPath);
                }
                break;
            }
            case "custom-shader-animation":
            {
                string lower = value.Trim().ToLowerInvariant();
                switch (lower)
                {
                    case "false" or "off" or "never": CustomShaderAnimation = "false"; break;
                    case "true" or "on" or "always":
                        CustomShaderAnimation = lower == "always" ? "always" : "true";
                        break;
                    default: Fail(); break;
                }
                break;
            }
            case "faint-opacity":
                if (MacConfigValues.TryDouble(value, out double faint))
                    FaintOpacity = Math.Min(1.0, Math.Max(0.1, faint));
                else Fail();
                break;
            case "minimum-contrast":
                if (MacConfigValues.TryDouble(value, out double contrast))
                    MinimumContrast = Math.Min(21.0, Math.Max(1.0, contrast));
                else Fail();
                break;
            case "scrollback-limit":
            case "scrollback-limit-bytes":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed.Length == 0) ScrollbackLimit = 50_000_000;
                else if (trimmed == "unlimited") ScrollbackLimit = ulong.MaxValue;
                else if (ulong.TryParse(trimmed, NumberStyles.None, CultureInfo.InvariantCulture, out ulong limit))
                    ScrollbackLimit = limit;
                else Fail();
                break;
            }
            case "scrollback-limit-lines":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed.Length == 0 || trimmed == "unlimited") ScrollbackLimitLines = null;
                else if (ulong.TryParse(trimmed, NumberStyles.None, CultureInfo.InvariantCulture, out ulong lines))
                    ScrollbackLimitLines = lines;
                else Fail();
                break;
            }
            case "scrollback-compression":
                if (MacConfigValues.StrictBool(value) is bool compression) ScrollbackCompression = compression;
                else Fail();
                break;
            case "image-storage-limit":
            {
                string trimmed = value.Trim();
                if (trimmed.Length > 0 && IsAllAsciiDigits(trimmed) &&
                    ulong.TryParse(trimmed, NumberStyles.None, CultureInfo.InvariantCulture, out ulong limit) &&
                    limit <= uint.MaxValue)
                    ImageStorageLimit = (uint)limit;
                else if (trimmed.Length > 0) Fail();
                break;
            }
            case "grapheme-width-method":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "legacy" or "unicode") GraphemeWidthMethod = lower;
                else Fail();
                break;
            }
            case "clipboard-read":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed is "ask" or "allow" or "deny") ClipboardRead = trimmed;
                else if (trimmed.Length == 0) ClipboardRead = "ask";
                else Fail();
                break;
            }
            case "clipboard-write":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed is "ask" or "allow" or "deny") ClipboardWrite = trimmed;
                else if (trimmed.Length == 0) ClipboardWrite = "allow";
                else Fail($"invalid value \"{value}\" for \"clipboard-write\": expected ask, allow, or deny");
                break;
            }
            case "clipboard-write-limit-bytes":
            {
                string trimmed = value.Trim();
                string lower = trimmed.ToLowerInvariant();
                if (trimmed.Length == 0) ClipboardWriteLimitBytes = 64 * 1024 * 1024;
                else if (lower == "unlimited") ClipboardWriteLimitBytes = ulong.MaxValue;
                else if (IsAllAsciiDigits(trimmed) &&
                         ulong.TryParse(trimmed, NumberStyles.None, CultureInfo.InvariantCulture, out ulong bytes))
                    ClipboardWriteLimitBytes = bytes;
                else
                    Fail($"invalid value \"{value}\" for \"clipboard-write-limit-bytes\": expected a non-negative integer or \"unlimited\"");
                break;
            }
            case "clipboard-codepoint-map":
            {
                string raw = MacConfigValues.StripOuterQuotes(value);
                if (raw.Length == 0) ClipboardCodepointMap.Clear();
                else if (MacConfigValues.TryParseClipboardCodepointMap(raw, out List<MacClipboardMapEntry> entries))
                    ClipboardCodepointMap.AddRange(entries);
                else Fail($"invalid value \"{value}\" for \"clipboard-codepoint-map\"");
                break;
            }
            case "term":
            {
                string parsed = MacConfigValues.ParseConfigString(value);
                string cleaned = parsed.Trim();
                Term = cleaned.Length == 0 ? "xterm-256color" : cleaned;
                break;
            }
            case "enquiry-response":
                EnquiryResponse = MacConfigValues.ParseConfigString(value);
                break;
            case "env":
                ApplyEnvEntry(MacConfigValues.StripOuterQuotes(value), Fail);
                break;
            case "input":
            {
                string raw = MacConfigValues.StripOuterQuotes(value);
                if (raw.Length == 0) Input.Clear();
                else
                {
                    MacInputSource? source = MacConfigValues.ParseInputSource(raw, out bool invalidEscape);
                    if (source != null) Input.Add(source);
                    else if (invalidEscape) Fail("invalid escape in \"input\" value");
                    else Fail($"invalid value \"{value}\" for \"input\"");
                }
                break;
            }
            case "selection-word-chars":
            {
                string raw = MacConfigValues.StripOuterQuotes(value);
                if (raw.Length == 0)
                {
                    SelectionWordChars = new List<uint>
                    {
                        0x0000, 0x0020, 0x0009, 0x0027, 0x0022, 0x2502, 0x0060, 0x007C,
                        0x003A, 0x003B, 0x002C, 0x0028, 0x0029, 0x005B, 0x005D, 0x007B,
                        0x007D, 0x003C, 0x003E, 0x0024,
                    };
                }
                else if (ConfigString.TryParseCodepoints(raw, out uint[] codepoints, out _))
                {
                    var chars = new List<uint> { 0 };
                    chars.AddRange(codepoints);
                    SelectionWordChars = chars;
                }
                else
                {
                    Fail("invalid escape sequence in \"selection-word-chars\"");
                }
                break;
            }
            case "shell-integration":
                ShellIntegration = MacConfigValues.NormalizeShellMode(value);
                break;
            case "shell-integration-features":
                MacConfigValues.ApplyShellFeatures(value,
                    out bool cursor, out bool cursorSteady, out bool title, out bool sudo,
                    out bool sshEnv, out bool sshTerminfo, out bool path);
                ShellIntegrationCursor = cursor;
                ShellIntegrationCursorSteady = cursorSteady;
                ShellIntegrationTitle = title;
                ShellIntegrationSudo = sudo;
                ShellIntegrationSshEnv = sshEnv;
                ShellIntegrationSshTerminfo = sshTerminfo;
                ShellIntegrationPath = path;
                break;
            case "window-padding-x":
                if (TryParsePadding(value, out int padLeft, out int padRight))
                {
                    PaddingLeft = padLeft;
                    PaddingRight = padRight;
                }
                else Fail();
                break;
            case "window-padding-y":
                if (TryParsePadding(value, out int padTop, out int padBottom))
                {
                    PaddingTop = padTop;
                    PaddingBottom = padBottom;
                }
                else Fail();
                break;
            case "window-padding-balance":
            {
                string lower = value.Trim().ToLowerInvariant();
                switch (lower)
                {
                    case "true" or "1" or "t" or "yes" or "on": WindowPaddingBalance = "true"; break;
                    case "equal": WindowPaddingBalance = "equal"; break;
                    case "false" or "0" or "f" or "no" or "off": WindowPaddingBalance = "false"; break;
                    default: Fail(); WindowPaddingBalance = "false"; break;
                }
                break;
            }
            case "window-padding-color":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "background" or "extend" or "extend-always") WindowPaddingColor = lower;
                else Fail();
                break;
            }
            case "window-new-tab-position":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "end" or "current") NewTabPosition = lower;
                else { Fail(); NewTabPosition = "current"; }
                break;
            }
            case "tab-inherit-working-directory":
                InvalidBool();
                TabInheritWorkingDirectory = MacConfigValues.ParseBool(value, true);
                break;
            case "split-inherit-working-directory":
                InvalidBool();
                SplitInheritWorkingDirectory = MacConfigValues.ParseBool(value, true);
                break;
            case "window-inherit-working-directory":
                InvalidBool();
                WindowInheritWorkingDirectory = MacConfigValues.ParseBool(value, true);
                break;
            case "copy-on-select":
            {
                string lower = value.Trim().ToLowerInvariant();
                string? mode = lower switch
                {
                    "true" or "primary" => "primary",
                    "false" or "none" => "none",
                    "clipboard" => "clipboard",
                    "both" => "both",
                    _ => null,
                };
                if (mode != null) CopyOnSelect = mode;
                else Fail();
                break;
            }
            case "clipboard-trim-trailing-spaces":
                InvalidBool();
                ClipboardTrimTrailingSpaces = MacConfigValues.ParseBool(value, true);
                break;
            case "clipboard-paste-protection":
                InvalidBool();
                PasteProtection = MacConfigValues.ParseBool(value, true);
                break;
            case "clipboard-paste-bracketed-safe":
                InvalidBool();
                PasteBracketedSafe = MacConfigValues.ParseBool(value, true);
                break;
            case "selection-clear-on-typing":
                InvalidBool();
                SelectionClearOnTyping = MacConfigValues.ParseBool(value, true);
                break;
            case "selection-clear-on-copy":
                InvalidBool();
                SelectionClearOnCopy = MacConfigValues.ParseBool(value, false);
                break;
            case "right-click-action":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "context-menu" or "paste" or "copy" or "copy-or-paste" or "ignore")
                    RightClickAction = lower;
                else { Fail(); RightClickAction = "context-menu"; }
                break;
            }
            case "middle-click-action":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "primary-paste" or "clipboard-paste" or "ignore") MiddleClickAction = lower;
                else { Fail(); MiddleClickAction = "primary-paste"; }
                break;
            }
            case "mouse-reporting":
                InvalidBool();
                MouseReporting = MacConfigValues.ParseBool(value, true);
                break;
            case "mouse-shift-capture":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "false" or "true" or "always" or "never") MouseShiftCapture = lower;
                else Fail();
                break;
            }
            case "mouse-scroll-multiplier":
                if (MacConfigValues.TryParseMouseScrollMultiplier(value, out MacMouseScrollMultiplier multiplier))
                    MouseScrollMultiplier = multiplier;
                else Fail();
                break;
            case "mouse-hide-while-typing":
                InvalidBool();
                MouseHideWhileTyping = MacConfigValues.ParseBool(value, false);
                break;
            case "scroll-to-bottom":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed.Length == 0)
                {
                    ScrollToBottom = new MacScrollToBottom();
                }
                else
                {
                    var option = new MacScrollToBottom();
                    if (trimmed is "true" or "yes" or "1" or "on")
                    {
                        option = new MacScrollToBottom { Keystroke = true, Output = true };
                    }
                    else if (trimmed is "false" or "no" or "0" or "off")
                    {
                        option = new MacScrollToBottom { Keystroke = false, Output = false };
                    }
                    else
                    {
                        foreach (string part in trimmed.Split(','))
                        {
                            string token = part.Trim();
                            switch (token)
                            {
                                case "keystroke": option.Keystroke = true; break;
                                case "no-keystroke": option.Keystroke = false; break;
                                case "output": option.Output = true; break;
                                case "no-output": option.Output = false; break;
                                default: Fail(); break;
                            }
                        }
                    }
                    ScrollToBottom = option;
                }
                break;
            }
            case "window-step-resize":
                InvalidBool();
                WindowStepResize = MacConfigValues.ParseBool(value, false);
                break;
            case "link-url":
                InvalidBool();
                LinkUrl = MacConfigValues.ParseBool(value, true);
                break;
            case "link-osc8":
                InvalidBool();
                LinkOsc8 = MacConfigValues.ParseBool(value, true);
                break;
            case "link-previews":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed.Length == 0) LinkPreviews = "true";
                else if (trimmed is "false" or "true" or "osc8") LinkPreviews = trimmed;
                else Fail($"invalid value \"{value}\" for \"link-previews\": expected false, true, or osc8");
                break;
            }
            case "drag-handle":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "auto" or "always" or "never") DragHandle = lower;
                else Fail();
                break;
            }
            case "focus-follows-mouse":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) FocusFollowsMouse = false;
                else if (MacConfigValues.NormalizedBool(trimmed) is bool flag) FocusFollowsMouse = flag;
                else Fail();
                break;
            }
            case "click-repeat-interval":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) ClickRepeatInterval = 0;
                else if (IsAllAsciiDigits(trimmed) &&
                         uint.TryParse(trimmed, NumberStyles.None, CultureInfo.InvariantCulture, out uint interval))
                    ClickRepeatInterval = interval;
                else Fail();
                break;
            }
            case "scrollbar":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed.Length == 0) Scrollbar = "system";
                else if (trimmed is "system" or "never") Scrollbar = trimmed;
                else Fail();
                break;
            }
            case "window-vsync":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) WindowVsync = true;
                else if (MacConfigValues.NormalizedBool(trimmed) is bool flag) WindowVsync = flag;
                else Fail();
                break;
            }
            case "window-decoration":
                if (MacConfigValues.TryParseDecoration(value, out string decoration)) WindowDecoration = decoration;
                else Fail();
                break;
            case "window-width":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) WindowWidth = 0;
                else if (IsAllAsciiDigits(trimmed) &&
                         uint.TryParse(trimmed, NumberStyles.None, CultureInfo.InvariantCulture, out uint width))
                    WindowWidth = width > 0 ? Math.Max(10u, width) : 0;
                else Fail();
                break;
            }
            case "window-height":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) WindowHeight = 0;
                else if (IsAllAsciiDigits(trimmed) &&
                         uint.TryParse(trimmed, NumberStyles.None, CultureInfo.InvariantCulture, out uint height))
                    WindowHeight = height > 0 ? Math.Max(4u, height) : 0;
                else Fail();
                break;
            }
            case "window-position-x":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) WindowPositionX = null;
                else if (short.TryParse(trimmed, NumberStyles.Integer, CultureInfo.InvariantCulture, out short x))
                    WindowPositionX = x;
                else Fail();
                break;
            }
            case "window-position-y":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) WindowPositionY = null;
                else if (short.TryParse(trimmed, NumberStyles.Integer, CultureInfo.InvariantCulture, out short y))
                    WindowPositionY = y;
                else Fail();
                break;
            }
            case "maximize":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) Maximize = false;
                else if (MacConfigValues.NormalizedBool(trimmed) is bool flag) Maximize = flag;
                else Fail();
                break;
            }
            case "fullscreen":
                if (MacConfigValues.TryParseFullscreen(value, out string fullscreen)) Fullscreen = fullscreen;
                else Fail();
                break;
            case "window-title-font-family":
            {
                string trimmed = MacConfigValues.StripOuterQuotes(value);
                WindowTitleFontFamily = trimmed.Length == 0 ? null : trimmed;
                break;
            }
            case "window-subtitle":
                if (MacConfigValues.TryParseWindowSubtitle(value, out string subtitle)) WindowSubtitle = subtitle;
                else Fail();
                break;
            case "window-inherit-font-size":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) WindowInheritFontSize = true;
                else if (MacConfigValues.NormalizedBool(trimmed) is bool flag) WindowInheritFontSize = flag;
                else Fail();
                break;
            }
            case "initial-command":
            {
                string trimmed = MacConfigValues.StripOuterQuotes(value);
                if (trimmed.Length == 0) InitialCommand = null;
                else if (MacConfigValues.ParseCommandSpec(trimmed) is MacCommandSpec spec) InitialCommand = spec;
                else Fail();
                break;
            }
            case "title-report":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) TitleReport = false;
                else if (MacConfigValues.NormalizedBool(trimmed) is bool flag) TitleReport = flag;
                else Fail();
                break;
            }
            case "vt-window-resize-allowed":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) VtWindowResizeAllowed = false;
                else if (MacConfigValues.NormalizedBool(trimmed) is bool flag) VtWindowResizeAllowed = flag;
                else Fail();
                break;
            }
            case "wait-after-command":
                InvalidBool();
                WaitAfterCommand = MacConfigValues.ParseBool(value, false);
                break;
            case "abnormal-command-exit-runtime":
                if (MacConfigValues.TryInt(value, out int runtime))
                    AbnormalCommandExitRuntime = Math.Max(0, Math.Min(600_000, runtime));
                else Fail();
                break;
            case "desktop-notifications":
                InvalidBool();
                DesktopNotifications = MacConfigValues.ParseBool(value, true);
                break;
            case "progress-style":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) ProgressStyle = true;
                else if (MacConfigValues.NormalizedBool(trimmed) is bool flag) ProgressStyle = flag;
                else Fail();
                break;
            }
            case "bell-features":
                if (MacConfigValues.TryParseBellFeatures(MacConfigValues.StripOuterQuotes(value),
                        out bool bellSystemFlag, out bool bellAudioFlag, out bool bellAttentionFlag,
                        out bool bellTitleFlag, out bool bellBorderFlag))
                {
                    BellSystem = bellSystemFlag;
                    BellAudio = bellAudioFlag;
                    BellAttention = bellAttentionFlag;
                    BellTitle = bellTitleFlag;
                    BellBorder = bellBorderFlag;
                }
                else Fail($"invalid value \"{value}\" for \"bell-features\"");
                break;
            case "bell-audio-path":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) BellAudioPath = null;
                else if (ParsePathValue(trimmed) is (string audioPath, bool _))
                {
                    if (audioPath.Length == 0) BellAudioPath = null;
                    else
                    {
                        if (audioPath.StartsWith("~/", StringComparison.Ordinal) || audioPath == "~")
                            audioPath = ExpandTilde(audioPath);
                        else if (!audioPath.StartsWith("/", StringComparison.Ordinal))
                            audioPath = Path.GetFullPath(Path.Combine(baseDirectory, audioPath));
                        BellAudioPath = audioPath;
                    }
                }
                else Fail();
                break;
            }
            case "bell-audio-volume":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) BellAudioVolume = 0.5;
                else if (MacConfigValues.TryDouble(trimmed, out double volume) && !double.IsNaN(volume) &&
                         !double.IsInfinity(volume))
                    BellAudioVolume = Math.Min(1.0, Math.Max(0.0, volume));
                else Fail();
                break;
            }
            case "notify-on-command-finish":
            {
                string trimmed = value.Trim().ToLowerInvariant();
                if (trimmed.Length == 0) NotifyOnCommandFinish = "never";
                else if (trimmed is "never" or "unfocused" or "always") NotifyOnCommandFinish = trimmed;
                else Fail($"invalid value \"{value}\" for \"notify-on-command-finish\": expected never, unfocused, or always");
                break;
            }
            case "notify-on-command-finish-action":
                if (MacConfigValues.TryParseNotifyAction(MacConfigValues.StripOuterQuotes(value),
                        out MacNotifyAction action))
                    NotifyOnCommandFinishAction = action;
                else
                    Fail($"invalid value \"{value}\" for \"notify-on-command-finish-action\": expected bell, notify or no- prefixed tokens");
                break;
            case "notify-on-command-finish-after":
            {
                string trimmed = value.Trim();
                if (trimmed.Length == 0) NotifyOnCommandFinishAfter = 5_000_000_000;
                else if (MacConfigValues.ParseDuration(trimmed) is ulong duration)
                    NotifyOnCommandFinishAfter = duration;
                else
                    Fail($"invalid duration \"{value}\" for \"notify-on-command-finish-after\"");
                break;
            }
            case "quick-terminal-position":
            {
                string lower = value.Trim().ToLowerInvariant();
                if (lower is "top" or "bottom" or "left" or "right" or "center")
                    QuickTerminalPosition = lower;
                else { Fail(); QuickTerminalPosition = "top"; }
                break;
            }
            case "quick-terminal-size":
                QuickTerminalSize = value;
                break;
            case "quick-terminal-autohide":
                InvalidBool();
                QuickTerminalAutohide = MacConfigValues.ParseBool(value, true);
                break;
            default:
                Fail($"unknown configuration key \"{key}\"");
                break;
        }
        return problems.Count == 0 ? null : string.Join("; ", problems);
    }

    private static bool IsAllAsciiDigits(string text)
    {
        if (text.Length == 0) return false;
        foreach (char ch in text)
            if (ch < '0' || ch > '9') return false;
        return true;
    }

    private static bool TryParsePadding(string value, out int first, out int second)
    {
        first = second = 0;
        string[] parts = value.Split(',');
        if (parts.Length == 0 || parts.Length > 2) return false;
        var ints = new int[parts.Length];
        for (int i = 0; i < parts.Length; i++)
        {
            if (!int.TryParse(parts[i].Trim(), NumberStyles.Integer, CultureInfo.InvariantCulture, out ints[i]))
                return false;
        }
        if (ints.Length == 1)
        {
            first = second = Math.Max(0, ints[0]);
        }
        else
        {
            first = Math.Max(0, ints[0]);
            second = Math.Max(0, ints[1]);
        }
        return true;
    }

    private void ApplyEnvEntry(string raw, Action<string?> fail)
    {
        if (raw.Length == 0)
        {
            Env.Clear();
            return;
        }
        int equals = raw.IndexOf('=');
        if (equals < 0)
        {
            fail($"invalid value \"{raw}\" for \"env\": expected KEY=VALUE");
            return;
        }
        string key = raw[..equals].Trim();
        string value = raw[(equals + 1)..].Trim();
        if (key.Length == 0)
        {
            fail($"invalid value \"{raw}\" for \"env\": empty variable name");
            return;
        }
        if (value.Length == 0) Env.Remove(key);
        else Env[key] = value;
    }

    private string? ParseThemeOption(string value, IReadOnlyList<string>? themeDirectories)
    {
        string trimmedValue = MacConfigValues.StripOuterQuotes(value).Trim();
        if (trimmedValue.Length == 0) return null;
        if (trimmedValue.Contains("light:", StringComparison.Ordinal) ||
            trimmedValue.Contains("dark:", StringComparison.Ordinal))
        {
            foreach (string part in trimmedValue.Split(','))
            {
                string trimmed = part.Trim();
                string lower = trimmed.ToLowerInvariant();
                if (lower.StartsWith("light:", StringComparison.Ordinal))
                {
                    string name = trimmed[6..].Trim();
                    string? problem = ValidateAbsoluteThemePath(name);
                    if (problem != null) return problem;
                    ThemeLightName = name;
                }
                else if (lower.StartsWith("dark:", StringComparison.Ordinal))
                {
                    string name = trimmed[5..].Trim();
                    string? problem = ValidateAbsoluteThemePath(name);
                    if (problem != null) return problem;
                    ThemeDarkName = name;
                }
            }
            return null;
        }
        {
            string? problem = ValidateAbsoluteThemePath(trimmedValue);
            if (problem != null) return problem;
            bool isLight = IsLightTheme(trimmedValue, themeDirectories);
            if (isLight) ThemeLightName = trimmedValue;
            else ThemeDarkName = trimmedValue;
            return null;
        }
    }

    private static string? ValidateAbsoluteThemePath(string name)
    {
        if (name.Length == 0) return null;
        if (name.StartsWith("/", StringComparison.Ordinal) || name.StartsWith("~/", StringComparison.Ordinal))
        {
            string expanded = name.StartsWith("~/", StringComparison.Ordinal) ? ExpandTilde(name) : name;
            if (!File.Exists(expanded))
                return $"failed to load theme from the path \"{name}\"";
            if (Directory.Exists(expanded))
                return $"not reading theme from \"{name}\": it is not a regular file";
            return null;
        }
        if (name.Contains('/'))
            return $"theme \"{name}\" cannot include path separators unless it is an absolute path";
        return null;
    }

    private static bool IsLightTheme(string name, IReadOnlyList<string>? themeDirectories)
    {
        string? file = FindThemeFile(name, themeDirectories);
        if (file == null) return false;
        try
        {
            foreach (string raw in File.ReadLines(file))
            {
                string line = raw.Trim();
                if (line.Length == 0 || line[0] == '#') continue;
                int equals = line.IndexOf('=');
                if (equals <= 0) continue;
                if (!line[..equals].Trim().Equals("background", StringComparison.OrdinalIgnoreCase)) continue;
                if (!Config.TryParseColor(line[(equals + 1)..].Trim(), out Rgb background)) return false;
                double luminance = 0.299 * (background.R / 255.0) +
                                   0.587 * (background.G / 255.0) +
                                   0.114 * (background.B / 255.0);
                return luminance > 0.5;
            }
        }
        catch
        {
        }
        return false;
    }

    private static string? FindThemeFile(string name, IReadOnlyList<string>? themeDirectories)
    {
        if (name.Length == 0) return null;
        if (name.StartsWith("/", StringComparison.Ordinal) || name.StartsWith("~/", StringComparison.Ordinal))
        {
            string expanded = name.StartsWith("~/", StringComparison.Ordinal) ? ExpandTilde(name) : name;
            return File.Exists(expanded) ? expanded : null;
        }
        IEnumerable<string> dirs = themeDirectories ?? DefaultThemeDirectories;
        foreach (string dir in dirs)
        {
            foreach (string candidate in new[]
                     {
                         Path.Combine(dir, "light", name),
                         Path.Combine(dir, "dark", name),
                         Path.Combine(dir, name),
                     })
            {
                if (File.Exists(candidate)) return candidate;
            }
        }
        return null;
    }

    private static string? ParseCustomShaderPath(string value, string baseDirectory)
    {
        string body = value;
        bool optional = body.StartsWith("?", StringComparison.Ordinal);
        if (optional) body = body[1..];
        if (body.Length >= 2 && body.StartsWith("\"", StringComparison.Ordinal) &&
            body.EndsWith("\"", StringComparison.Ordinal))
            body = body[1..^1];
        body = body.Trim();
        if (body.Length == 0) return optional ? null : string.Empty;
        if (body.StartsWith("~/", StringComparison.Ordinal))
            body = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile) + body[1..];
        else if (!body.StartsWith("/", StringComparison.Ordinal))
            body = Path.GetFullPath(Path.Combine(baseDirectory, body));
        return body;
    }

    private static bool TryParsePaletteEntry(string value, out int index, out Rgb color)
    {
        index = 0;
        color = default;
        string trimmed = value.Trim();
        int equals = trimmed.IndexOf('=');
        if (equals < 0) return false;
        string left = trimmed[..equals].Trim();
        string right = trimmed[(equals + 1)..].Trim();
        if (!int.TryParse(left, NumberStyles.Integer, CultureInfo.InvariantCulture, out index) ||
            index < 0 || index >= 256) return false;
        return Config.TryParseColor(right, out color);
    }

    private static readonly HashSet<string> SupportedKeys = new(StringComparer.Ordinal)
    {
        "abnormal-command-exit-runtime", "adjust-box-thickness", "adjust-cell-height",
        "adjust-cell-width", "adjust-cursor-height", "adjust-cursor-thickness",
        "adjust-font-baseline", "adjust-icon-height", "adjust-overline-position",
        "adjust-overline-thickness", "adjust-strikethrough-position",
        "adjust-strikethrough-thickness", "adjust-underline-position",
        "adjust-underline-thickness", "alpha-blending", "auto-update", "background",
        "background-blur", "background-image", "background-image-fit",
        "background-image-opacity", "background-image-position", "background-image-repeat",
        "background-opacity", "background-opacity-cells", "bell-audio-path",
        "bell-audio-volume", "bell-features", "bold-color", "click-repeat-interval",
        "clipboard-codepoint-map", "clipboard-paste-bracketed-safe", "clipboard-paste-protection",
        "clipboard-read", "clipboard-trim-trailing-spaces", "clipboard-write",
        "clipboard-write-limit-bytes", "command", "compact", "config-file",
        "confirm-close-surface", "copy-on-select", "cursor-click-to-move", "cursor-color",
        "cursor-opacity", "cursor-style", "cursor-style-blink", "cursor-text", "custom-shader",
        "custom-shader-animation", "desktop-notifications", "drag-handle", "enquiry-response",
        "env", "faint-opacity", "focus-follows-mouse", "font-codepoint-map", "font-family",
        "font-family-bold", "font-family-bold-italic", "font-family-italic", "font-feature",
        "font-shaping-break", "font-size", "font-style", "font-style-bold",
        "font-style-bold-italic", "font-style-italic", "font-synthetic-style", "font-thicken",
        "font-thicken-strength", "font-variation", "font-variation-bold",
        "font-variation-bold-italic", "font-variation-italic", "foreground", "fullscreen",
        "grapheme-width-method", "image-storage-limit", "initial-command", "input",
        "key-remap", "keybind", "macos-shortcuts", "language", "link", "link-osc8",
        "link-previews", "link-url", "maximize", "middle-click-action", "minimum-contrast",
        "mouse-hide-while-typing", "mouse-reporting", "mouse-scroll-multiplier",
        "mouse-shift-capture", "notify-on-command-finish", "notify-on-command-finish-action",
        "notify-on-command-finish-after", "palette", "palette-generate", "palette-harmonious",
        "pane-header", "progress-style", "quick-terminal-autohide", "quick-terminal-position",
        "quick-terminal-size", "right-click-action", "scroll-to-bottom", "scrollback-compression",
        "scrollback-limit", "scrollback-limit-bytes", "scrollback-limit-lines", "scrollbar",
        "search-background", "search-foreground", "search-selected-background",
        "search-selected-foreground", "selection-background", "selection-clear-on-copy",
        "selection-clear-on-typing", "selection-foreground", "selection-word-chars",
        "shell-integration", "shell-integration-features", "sidebar-width-left",
        "sidebar-width-right", "split-divider-color", "split-inherit-working-directory",
        "split-preserve-zoom", "tab-inherit-working-directory", "tab-position", "term", "theme",
        "title", "title-report", "unfocused-split-fill", "unfocused-split-opacity",
        "vt-window-resize-allowed", "wait-after-command", "window-background-opacity",
        "window-colorspace", "window-decoration", "window-height", "window-inherit-font-size",
        "window-inherit-working-directory", "window-new-tab-position", "window-padding-balance",
        "window-padding-color", "window-padding-x", "window-padding-y", "window-position-x",
        "window-position-y", "window-save-state", "window-show-tab-bar", "window-step-resize",
        "window-subtitle", "window-theme", "window-title-font-family", "window-vsync",
        "window-width", "working-directory",
    };

    private static readonly HashSet<string> GhosttyKnownKeys = new(StringComparer.Ordinal)
    {
        "_xdg-terminal-exec", "abnormal-command-exit-runtime", "adjust-box-thickness",
        "adjust-cell-height", "adjust-cell-width", "adjust-cursor-height",
        "adjust-cursor-thickness", "adjust-font-baseline", "adjust-icon-height",
        "adjust-overline-position", "adjust-overline-thickness", "adjust-strikethrough-position",
        "adjust-strikethrough-thickness", "adjust-underline-position",
        "adjust-underline-thickness", "adw-toolbar-style", "alpha-blending",
        "app-notifications", "async-backend", "auto-update", "auto-update-channel", "background",
        "background-blur", "background-blur-radius", "background-image", "background-image-fit",
        "background-image-opacity", "background-image-position", "background-image-repeat",
        "background-opacity", "background-opacity-cells", "bell-audio-path",
        "bell-audio-volume", "bell-features", "bold-color", "bold-is-bright", "class",
        "click-repeat-interval", "clipboard-codepoint-map", "clipboard-paste-bracketed-safe",
        "clipboard-paste-protection", "clipboard-read", "clipboard-trim-trailing-spaces",
        "clipboard-write", "clipboard-write-limit-bytes", "command", "command-palette-entry",
        "config-default-files", "config-file", "confirm-close-surface", "copy-on-select",
        "cursor-click-to-move", "cursor-color", "cursor-invert-fg-bg", "cursor-opacity",
        "cursor-style", "cursor-style-blink", "cursor-text", "custom-shader",
        "custom-shader-animation", "desktop-notifications", "drag-handle", "enquiry-response",
        "env", "faint-opacity", "focus-follows-mouse", "font-codepoint-map", "font-family",
        "font-family-bold", "font-family-bold-italic", "font-family-italic", "font-feature",
        "font-shaping-break", "font-size", "font-style", "font-style-bold",
        "font-style-bold-italic", "font-style-italic", "font-synthetic-style", "font-thicken",
        "font-thicken-strength", "font-variation", "font-variation-bold",
        "font-variation-bold-italic", "font-variation-italic", "foreground",
        "freetype-load-flags", "fullscreen", "grapheme-width-method", "gtk-custom-css",
        "gtk-horizontal-tab-scroll", "gtk-opengl-debug", "gtk-quick-terminal-layer",
        "gtk-quick-terminal-namespace", "gtk-single-instance", "gtk-tabs-inverted",
        "gtk-tabs-location", "gtk-titlebar", "gtk-titlebar-hide-when-maximized",
        "gtk-titlebar-style", "gtk-toolbar-style", "gtk-wide-tabs", "image-storage-limit",
        "initial-command", "initial-window", "input", "key-remap", "keybind", "language",
        "link", "link-osc8", "link-previews", "link-url", "linux-cgroup",
        "linux-cgroup-hard-fail", "linux-cgroup-memory-limit", "linux-cgroup-processes-limit",
        "macos-applescript", "macos-auto-secure-input", "macos-custom-icon",
        "macos-dock-drop-behavior", "macos-hidden", "macos-icon", "macos-icon-frame",
        "macos-icon-ghost-color", "macos-icon-screen-color", "macos-non-native-fullscreen",
        "macos-option-as-alt", "macos-secure-input-indication", "macos-shortcuts",
        "macos-titlebar-proxy-icon", "macos-titlebar-style", "macos-window-buttons",
        "macos-window-shadow", "maximize", "middle-click-action", "minimum-contrast",
        "mouse-hide-while-typing", "mouse-reporting", "mouse-scroll-multiplier",
        "mouse-shift-capture", "notify-on-command-finish", "notify-on-command-finish-action",
        "notify-on-command-finish-after", "osc-color-report-format", "palette",
        "palette-generate", "palette-harmonious", "progress-style",
        "quick-terminal-animation-duration", "quick-terminal-autohide",
        "quick-terminal-keyboard-interactivity", "quick-terminal-position",
        "quick-terminal-screen", "quick-terminal-size", "quick-terminal-space-behavior",
        "quit-after-last-window-closed", "quit-after-last-window-closed-delay",
        "resize-overlay", "resize-overlay-duration", "resize-overlay-position",
        "right-click-action", "scroll-to-bottom", "scrollback-compression", "scrollback-limit",
        "scrollback-limit-bytes", "scrollback-limit-lines", "scrollbar", "search-background",
        "search-foreground", "search-selected-background", "search-selected-foreground",
        "selection-background", "selection-clear-on-copy", "selection-clear-on-typing",
        "selection-foreground", "selection-invert-fg-bg", "selection-word-chars",
        "shell-integration", "shell-integration-features", "split-divider-color",
        "split-inherit-working-directory", "split-preserve-zoom",
        "tab-inherit-working-directory", "term", "theme", "title", "title-report",
        "undo-timeout", "unfocused-split-fill", "unfocused-split-opacity", "vt-kam-allowed",
        "vt-window-resize-allowed", "vt-xt-checksum-extension", "vt-xt-checksum-report",
        "wait-after-command", "window-colorspace", "window-decoration", "window-height",
        "window-inherit-font-size", "window-inherit-working-directory",
        "window-new-tab-position", "window-padding-balance", "window-padding-color",
        "window-padding-x", "window-padding-y", "window-position-x", "window-position-y",
        "window-save-state", "window-show-tab-bar", "window-step-resize", "window-subtitle",
        "window-theme", "window-title-font-family", "window-titlebar-background",
        "window-titlebar-foreground", "window-vsync", "window-width", "working-directory",
        "x11-instance-name",
    };
}
