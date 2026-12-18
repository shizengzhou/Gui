using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows.Input;

namespace Gui.Term;

/// <summary>One row of the custom-shader chain: its path, with browse and remove commands.</summary>
internal sealed partial class ShaderRowViewModel
{
    private readonly TerminalSettingsViewModel _owner;
    private readonly int _index;
    private string _path;

    public ShaderRowViewModel(TerminalSettingsViewModel owner, int index, string path)
    {
        _owner = owner;
        _index = index;
        _path = path;
        Path = new Setting<string>(() => _path, value =>
        {
            _path = value;
            _owner.ApplyShaderAt(_index, value);
        });
        BrowseCommand = new AsyncRelayCommand(async () =>
        {
            string? picked = await _owner.Host.PickShaderAsync();
            if (picked is null) return;
            Path.Value = picked;
        });
    }

    public Setting<string> Path { get; }
    public ICommand BrowseCommand { get; }
}

/// <summary>The Terminal page: startup, font, cursor, selection, scrolling and shaders.</summary>
internal sealed partial class TerminalSettingsViewModel : SettingsPageViewModel
{
    private string _fontFeatures;
    private readonly IReadOnlyList<string> _newTabProfileNames;
    private readonly IReadOnlyList<ShaderRowViewModel> _shaders;

    public TerminalSettingsViewModel(SettingsViewModel owner) : base(owner)
    {
        // Show what the config file holds, not the resolved value: an absent "font-feature"
        // would otherwise be filled with the parsed defaults the user never set.
        _fontFeatures = StoredValue(Config.Load(), "font-feature");

        if (Cfg.Profiles.Count > 0)
        {
            _newTabProfileNames = Cfg.Profiles.Select(profile => profile.Name).ToArray();
        }
        else
        {
            _newTabProfileNames = Array.Empty<string>();
        }

        NewTabProfileIndex = new Setting<int>(
            () =>
            {
                IReadOnlyList<TerminalProfile> profiles = Cfg.Profiles;
                if (profiles.Count == 0) return 0;
                string? selectedId = DefaultNewTabProfile()?.Id;
                for (int i = 0; i < profiles.Count; i++)
                {
                    if (string.Equals(profiles[i].Id, selectedId, StringComparison.OrdinalIgnoreCase))
                        return i;
                }
                return 0;
            },
            index =>
            {
                IReadOnlyList<TerminalProfile> profiles = Cfg.Profiles;
                if (profiles.Count == 0) return;
                TerminalProfile profile = profiles[Math.Clamp(index, 0, profiles.Count - 1)];
                Cfg.NewTabProfile = profile.Id;
                Config.SaveValue(ConfigFile, "new-tab-profile", profile.Id);
                Host.Broadcast();
            });

        NewTabPositionIndex = new Setting<int>(
            () => Cfg.NewTabPosition == "end" ? 1 : 0,
            index =>
            {
                string position = index == 1 ? "end" : "current";
                Cfg.NewTabPosition = position;
                Config.SaveValue(ConfigFile, "window-new-tab-position", position);
                Host.Broadcast();
            });

        TabInheritWorkingDirectory = new Setting<bool>(
            () => Cfg.TabInheritWorkingDirectory,
            inherit =>
            {
                Cfg.TabInheritWorkingDirectory = inherit;
                Config.SaveValue(ConfigFile, "tab-inherit-working-directory",
                    inherit ? "true" : "false");
                Host.Broadcast();
            });

        SplitInheritWorkingDirectory = new Setting<bool>(
            () => Cfg.SplitInheritWorkingDirectory,
            inherit =>
            {
                Cfg.SplitInheritWorkingDirectory = inherit;
                Config.SaveValue(ConfigFile, "split-inherit-working-directory",
                    inherit ? "true" : "false");
                Host.Broadcast();
            });

        FontFamily = new Setting<string>(
            () => Cfg.FontFamily.Length > 0 ? Cfg.FontFamily : FontCache.DefaultFamily,
            family =>
            {
                string name = family.Length > 0 ? family : FontCache.DefaultFamily;
                Cfg.FontFamily = name;
                Cfg.FontFamilies.Clear();
                Cfg.FontFamilies.Add(name);
                Config.SaveValue(ConfigFile, "font-family", name);
                Host.RefreshPaneFonts();
            });

        FontSize = new Setting<double>(
            () => Cfg.FontSize,
            size =>
            {
                Cfg.FontSize = (float)size;
                Config.SaveValue(ConfigFile, "font-size",
                    size.ToString(CultureInfo.InvariantCulture));
                Host.RefreshPaneFonts();
            });

        FontFeatures = new Setting<string>(
            () => _fontFeatures,
            value =>
            {
                _fontFeatures = value;
                Cfg.FontFeatures = Config.ParseFontFeatures(new[] { value });
                Config.SaveValue(ConfigFile, "font-feature", value);
                Host.RefreshPaneFonts();
            });

        CursorStyleIndex = new Setting<int>(
            () => Cfg.CursorStyle switch
            {
                "block_hollow" => 1,
                "bar" => 2,
                "underline" => 3,
                _ => 0,
            },
            index =>
            {
                string style = index switch
                {
                    1 => "block_hollow",
                    2 => "bar",
                    3 => "underline",
                    _ => "block",
                };
                Cfg.CursorStyle = style;
                Config.SaveValue(ConfigFile, "cursor-style", style);
                Host.RefreshPaneFonts();
            });

        CursorBlink = new Setting<bool>(
            () => Cfg.CursorBlink != false,
            blink =>
            {
                Cfg.CursorBlink = blink;
                Config.SaveValue(ConfigFile, "cursor-style-blink", blink ? "true" : "false");
                Host.RefreshPaneFonts();
            });

        CopyOnSelect = new Setting<bool>(
            () => Cfg.CopyOnSelect,
            copy =>
            {
                Cfg.CopyOnSelect = copy;
                Config.SaveValue(ConfigFile, "copy-on-select", copy ? "true" : "false");
                // Split panes and inherited tabs hold a snapshot of the config; the selection
                // code reads it at copy time, so it just has to be pushed across.
                Host.SyncPaneConfig();
                Host.Broadcast();
            });

        RightClickActionIndex = new Setting<int>(
            () => Cfg.RightClickAction switch
            {
                "paste" => 1,
                "copy" => 2,
                "copy-or-paste" => 3,
                "ignore" => 4,
                _ => 0,
            },
            index =>
            {
                string action = index switch
                {
                    1 => "paste",
                    2 => "copy",
                    3 => "copy-or-paste",
                    4 => "ignore",
                    _ => "context-menu",
                };
                Cfg.RightClickAction = action;
                Config.SaveValue(ConfigFile, "right-click-action", action);
                // Panes read the action from their own config snapshot on right-click.
                Host.SyncPaneConfig();
                Host.Broadcast();
            });

        ScrollbarIndex = new Setting<int>(
            () => Cfg.Scrollbar == "never" ? 1 : 0,
            index =>
            {
                string value = index == 1 ? "never" : "system";
                Cfg.Scrollbar = value;
                Config.SaveValue(ConfigFile, "scrollbar", value);
                Host.ApplyScrollSettings();
                Host.Broadcast();
            });

        _shaders = Cfg.CustomShaders
            .Select((path, index) => new ShaderRowViewModel(this, index, path))
            .ToArray();
        AddShaderCommand = new AsyncRelayCommand(async () =>
        {
            string? picked = await Host.PickShaderAsync();
            if (!string.IsNullOrEmpty(picked)) ApplyShaderAt(-1, picked!);
        });

        ShaderAnimation = new Setting<bool>(
            () => Cfg.CustomShaderAnimation != "false",
            animate =>
            {
                Cfg.CustomShaderAnimation = animate ? "true" : "false";
                Config.SaveValue(ConfigFile, "custom-shader-animation", Cfg.CustomShaderAnimation);
                Host.RefreshPaneVisuals();
            });
    }

    internal IReadOnlyList<FontCache.FontFamilyChoice> FontFamilies =>
        FontCache.MonospaceFamilies(FontCache.DefaultFamily);

    public IReadOnlyList<string> NewTabProfileNames => _newTabProfileNames;
    public bool HasNewTabProfile => _newTabProfileNames.Count > 0;
    public IReadOnlyList<string> NewTabPositionLabels { get; } = new[]
    {
        Strings.SettingsNewTabPositionCurrent, Strings.SettingsNewTabPositionEnd,
    };
    public IReadOnlyList<string> CursorShapeLabels { get; } = new[]
    {
        Strings.SettingsCursorBlock, Strings.SettingsCursorBlockHollow,
        Strings.SettingsCursorBar, Strings.SettingsCursorUnderline,
    };
    public IReadOnlyList<string> RightClickLabels { get; } = new[]
    {
        Strings.SettingsRightClickContextMenu, Strings.SettingsRightClickPaste,
        Strings.SettingsRightClickCopy, Strings.SettingsRightClickCopyOrPaste,
        Strings.SettingsRightClickIgnore,
    };
    public IReadOnlyList<string> ScrollbarLabels { get; } = new[]
    {
        Strings.SettingsScrollbarSystem, Strings.SettingsScrollbarNever,
    };

    public Setting<int> NewTabProfileIndex { get; }
    public Setting<int> NewTabPositionIndex { get; }
    public Setting<bool> TabInheritWorkingDirectory { get; }
    public Setting<bool> SplitInheritWorkingDirectory { get; }
    public Setting<string> FontFamily { get; }
    public Setting<double> FontSize { get; }
    public Setting<string> FontFeatures { get; }
    public Setting<int> CursorStyleIndex { get; }
    public Setting<bool> CursorBlink { get; }
    public Setting<bool> CopyOnSelect { get; }
    public Setting<int> RightClickActionIndex { get; }
    public Setting<int> ScrollbarIndex { get; }
    public IReadOnlyList<ShaderRowViewModel> Shaders => _shaders;
    public ICommand AddShaderCommand { get; }
    public Setting<bool> ShaderAnimation { get; }

    /// <summary>
    /// One edit to the shader chain: replace the entry at <paramref name="index"/> (or drop it
    /// when the path is empty), or append when the index is negative.
    /// </summary>
    internal void ApplyShaderAt(int index, string picked)
    {
        var paths = new List<string>(Cfg.CustomShaders);
        if (index >= 0 && index < paths.Count)
        {
            if (picked.Length == 0) paths.RemoveAt(index);
            else paths[index] = picked;
        }
        else if (picked.Length > 0)
        {
            paths.Add(picked);
        }

        Config.SaveList(ConfigFile, "custom-shader", paths);
        Cfg.ReplaceValues("custom-shader", paths);
        // Re-resolve the way a reload would, so a dropped entry or a file that has since gone
        // missing leaves the chain before the panes pick it up.
        Cfg.CustomShaders = Config.Load().CustomShaders;
        Host.RefreshPaneVisuals();
        // Adding or removing an entry changes the rows themselves.
        Host.Rebuild();
    }

    /// <summary>
    /// The profile "new-tab-profile" names by id, or Windows PowerShell when the key is absent
    /// or names a profile that no longer exists. Null when neither exists.
    /// </summary>
    private TerminalProfile? DefaultNewTabProfile()
    {
        IReadOnlyList<TerminalProfile> profiles = Cfg.Profiles;
        string id = Cfg.NewTabProfile.Length > 0
            ? Cfg.NewTabProfile
            : TerminalProfiles.WindowsPowerShellId;

        TerminalProfile? windowsPowerShell = null;
        foreach (TerminalProfile profile in profiles)
        {
            if (string.Equals(profile.Id, id, StringComparison.OrdinalIgnoreCase)) return profile;
            if (string.Equals(profile.Id, TerminalProfiles.WindowsPowerShellId,
                    StringComparison.OrdinalIgnoreCase))
                windowsPowerShell = profile;
        }
        return windowsPowerShell;
    }
}