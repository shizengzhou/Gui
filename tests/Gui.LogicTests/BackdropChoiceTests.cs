using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// "window-backdrop" resolves against the materials this Windows build reports. The UI passes
/// the capability probes in; the choice and its warning are pure logic.
/// </summary>
public class BackdropChoiceTests
{
    [Fact]
    public void Windows11KeepsTheRequestedMaterialWhenAvailable()
    {
        Assert.Equal((BackdropKind.Mica, null), BackdropChoice.Resolve("mica", true, true, true));
        Assert.Equal((BackdropKind.MicaAlt, null), BackdropChoice.Resolve("micaalt", true, true, true));
        Assert.Equal((BackdropKind.Acrylic, null), BackdropChoice.Resolve("acrylic", true, true, true));
    }

    [Fact]
    public void Windows11FallsBackToAcrylicWhenMicaIsUnavailable()
    {
        (BackdropKind? kind, string? warning) = BackdropChoice.Resolve("mica", true, false, true);

        Assert.Equal(BackdropKind.Acrylic, kind);
        Assert.Contains("not available", warning);
    }

    [Fact]
    public void Windows10OnlySupportsAcrylic()
    {
        Assert.Equal((BackdropKind.Acrylic, null), BackdropChoice.Resolve("acrylic", false, false, true));

        (BackdropKind? kind, string? warning) = BackdropChoice.Resolve("mica", false, false, true);
        Assert.Equal(BackdropKind.Acrylic, kind);
        Assert.Contains("Windows 10", warning);

        Assert.Equal((null, null), BackdropChoice.Resolve("acrylic", false, false, false));
    }
}
