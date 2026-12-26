using System;
using Windows.UI.ViewManagement;

namespace Gui.Term;

/// <summary>Reads and watches Windows' app light/dark appearance setting.</summary>
internal sealed class WindowsSystemAppearance : ISystemAppearance
{
    private UISettings? _uiSettings;

    public bool UsesLightTheme => WindowsSystemTheme.UsesLightTheme();

    public event Action? Changed;

    public void StartListening()
    {
        if (_uiSettings is not null) return;
        try
        {
            _uiSettings = new UISettings();
            _uiSettings.ColorValuesChanged += (_, _) => Changed?.Invoke();
            Diag.Log("theme", "listening for system appearance changes");
        }
        catch (Exception error)
        {
            Diag.Warn("theme", $"system appearance listener unavailable: {error.Message}");
        }
    }
}
