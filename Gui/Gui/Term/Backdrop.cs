using System;
using Microsoft.UI.Composition;
using Microsoft.UI.Composition.SystemBackdrops;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Media;
using Windows.UI;

namespace Gui.Term;

/// <summary>Which DWM material a translucent window puts behind its content.</summary>
internal enum BackdropKind
{
    Acrylic,
    Mica,
    MicaAlt,
}

/// <summary>
/// The window-layer backdrop ("window-backdrop"): the DWM material behind the chrome (title
/// bar, tab strip and the gaps around the panes), attached only while
/// "window-background-opacity" is below 1. Every material is tinted with the window colour and
/// "window-background-opacity" is its TintOpacity, so the value controls how much of the window
/// colour covers the material (0 keeps the material's own look); the terminal panes paint
/// their own surface at "background-opacity", so this layer never carries the terminal colour.
/// Workspace resolves the material against what this build of Windows supports.
/// </summary>
internal sealed partial class TerminalBackdrop : SystemBackdrop
{
    private const float MaterialLuminosityOpacity = 0.85f;

    private Color _tint;
    private float _opacity;
    private readonly BackdropKind _kind;
    private DesktopAcrylicController? _acrylic;
    private MicaController? _mica;
    private ICompositionSupportsSystemBackdrop? _target;
    private XamlRoot? _xamlRoot;

    public TerminalBackdrop(Color tint, float opacity, BackdropKind kind)
    {
        _tint = tint;
        _opacity = Math.Clamp(opacity, 0f, 1f);
        _kind = kind;
    }

    protected override void OnTargetConnected(ICompositionSupportsSystemBackdrop target, XamlRoot xamlRoot)
    {
        base.OnTargetConnected(target, xamlRoot);

        // A theme change can reach this as a reconnect, and the controllers of the previous
        // connection then belong to a target that is gone.
        _acrylic?.Dispose();
        _acrylic = null;
        _mica?.Dispose();
        _mica = null;
        _target = target;
        _xamlRoot = xamlRoot;
        Diag.Debug("backdrop", $"connected {_kind} window layer");

        try
        {
            if (_kind == BackdropKind.Acrylic)
            {
                var controller = new DesktopAcrylicController();
                try
                {
                    Connect(controller, target, xamlRoot);
                    _acrylic = controller;
                }
                catch
                {
                    controller.Dispose();
                    throw;
                }
            }
            else
            {
                var controller = new MicaController
                {
                    Kind = _kind == BackdropKind.MicaAlt ? MicaKind.BaseAlt : MicaKind.Base,
                };
                try
                {
                    Connect(controller, target, xamlRoot);
                    _mica = controller;
                }
                catch
                {
                    controller.Dispose();
                    throw;
                }
            }
        }
        catch (Exception error)
        {
            // An exception here escapes into XAML's own callback, where it becomes a fail-fast
            // with no managed stack, so the window simply stays opaque instead.
            Diag.LogException("backdrop.material", error);
            Diag.Warn("backdrop", $"the window stays opaque: the {_kind} backdrop could not be applied");
        }
    }

    protected override void OnTargetDisconnected(ICompositionSupportsSystemBackdrop target)
    {
        _target = null;
        _xamlRoot = null;
        Diag.Debug("backdrop", "disconnected");

        if (_acrylic is not null)
        {
            _acrylic.RemoveSystemBackdropTarget(target);
            _acrylic.Dispose();
            _acrylic = null;
        }

        if (_mica is not null)
        {
            _mica.RemoveSystemBackdropTarget(target);
            _mica.Dispose();
            _mica = null;
        }

        base.OnTargetDisconnected(target);
    }

    /// <summary>
    /// Retints a live backdrop instead of replacing it. Replacing the instance is what made a
    /// theme change crash: XAML delivers its pending "default configuration changed" call to
    /// the instance it knows, and that one has already been detached by then.
    /// </summary>
    public void Retint(Color tint, float opacity)
    {
        _tint = tint;
        _opacity = Math.Clamp(opacity, 0f, 1f);

        if (_acrylic is not null) ApplyTint(_acrylic);
        if (_mica is not null) ApplyTint(_mica);
    }

    /// <summary>
    /// The default configuration (theme, host backdrop policy) changed. It is re-applied with the
    /// target this backdrop was connected to: the one XAML hands to this call can already be
    /// detached, and the base implementation turns that into a fail-fast.
    /// </summary>
    protected override void OnDefaultSystemBackdropConfigurationChanged(
        ICompositionSupportsSystemBackdrop target, XamlRoot xamlRoot)
    {
        if (_target is null || _xamlRoot is null) return;

        try
        {
            SystemBackdropConfiguration configuration =
                GetDefaultSystemBackdropConfiguration(_target, _xamlRoot);
            _acrylic?.SetSystemBackdropConfiguration(configuration);
            _mica?.SetSystemBackdropConfiguration(configuration);
            if (_acrylic is not null) ApplyTint(_acrylic);
            if (_mica is not null) ApplyTint(_mica);
        }
        catch (Exception error)
        {
            Diag.LogException("backdrop.config", error);
        }
    }

    private void Connect(DesktopAcrylicController controller, ICompositionSupportsSystemBackdrop target, XamlRoot xamlRoot)
    {
        controller.AddSystemBackdropTarget(target);
        controller.SetSystemBackdropConfiguration(GetDefaultSystemBackdropConfiguration(target, xamlRoot));
        ApplyTint(controller);
    }

    private void Connect(MicaController controller, ICompositionSupportsSystemBackdrop target, XamlRoot xamlRoot)
    {
        controller.AddSystemBackdropTarget(target);
        controller.SetSystemBackdropConfiguration(GetDefaultSystemBackdropConfiguration(target, xamlRoot));
        ApplyTint(controller);
    }

    // Customize after the configuration is applied: the controller otherwise restores the
    // default light/dark values when the configuration theme is set. "window-background-opacity"
    // is the TintOpacity of the window colour over the material's own luminosity layer.
    private void ApplyTint(DesktopAcrylicController controller)
    {
        controller.TintColor = _tint;
        controller.TintOpacity = _opacity;
        controller.LuminosityOpacity = MaterialLuminosityOpacity;
        controller.FallbackColor = _tint;
    }

    // The same recipe for Mica and Mica Alt: TintOpacity 0 keeps the material's own appearance
    // (and lets Mica Alt's stronger desktop-colour tinting read as designed), and FallbackColor
    // still uses the window colour so the inactive window stays neutral.
    private void ApplyTint(MicaController controller)
    {
        controller.TintColor = _tint;
        controller.TintOpacity = _opacity;
        controller.LuminosityOpacity = MaterialLuminosityOpacity;
        controller.FallbackColor = _tint;
    }
}
