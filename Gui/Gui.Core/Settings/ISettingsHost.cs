using System.Collections.Generic;
using System.Threading.Tasks;

namespace Gui.Term;

/// <summary>
/// The view-model's window into the workspace: the live configuration and the UI-side
/// effects a settings change triggers (pane refresh, broadcast, deferred rebuild, pickers and
/// dialogs). The view-model owns the settings state and persistence; the workspace owns these
/// effects. Putting them behind an interface also lets a test drive the view-models without
/// WinUI.
/// </summary>
internal interface ISettingsHost
{
    Config Config { get; }

    /// <summary>The config file SaveValue/SaveList write to.</summary>
    string ConfigFile { get; }

    /// <summary>The platform's default "font-family" when the config leaves it unset.</summary>
    string DefaultFontFamily { get; }

    /// <summary>The monospace families the platform offers for the terminal.</summary>
    IReadOnlyList<FontFamilyChoice> MonospaceFontFamilies();

    /// <summary>How action labels are rendered for the current tab placement.</summary>
    ActionLabelContext LabelContext { get; }

    /// <summary>The window's current tab rail placement: "top", "left" or "right".</summary>
    string CurrentTabPosition { get; }

    void Broadcast();
    void RefreshPaneFonts();
    void RefreshPaneVisuals();
    void SyncPaneConfig();
    void ApplyScrollSettings();
    void ApplyBackgroundOpacity();
    void ApplyThemeChoice(string name, bool light);
    void ApplyWindowThemeChoice(string mode);
    void ApplyTabPlacementChoice(string value);
    void ApplyPaneHeaderChoice(string value);
    void ApplyCompactChoice(bool compact);
    void ReloadConfig();
    void RefreshKeybinds();
    void Rebuild();
    void ReloadOtherWindows();
    void OpenConfig();
    void RevealPath(string path);
    void CopyText(string text);

    Task<string?> PickBackgroundImageAsync();
    Task<string?> PickBellAudioAsync();
    Task<string?> PickShaderAsync();
    Task<TerminalProfile?> ShowProfileDialogAsync(TerminalProfile? existing);
    Task<bool> AskKeybindConflictAsync(string chord, string owner);
}
