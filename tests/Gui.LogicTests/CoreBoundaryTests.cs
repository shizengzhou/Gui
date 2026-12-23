using System;
using System.Linq;
using System.Reflection;
using System.Runtime.Versioning;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Gui.Core is the platform-neutral layer another UI can reuse. If the app's WinUI or
/// Windows SDK assemblies leak into its references, the boundary has been crossed.
/// </summary>
public class CoreBoundaryTests
{
    [Fact]
    public void CoreCarriesPureLogicWithoutUiReferences()
    {
        Assembly core = typeof(LinkMatcher).Assembly;

        Assert.Equal("Gui.Core", core.GetName().Name);
        Assert.Equal("Gui.Core", typeof(Config).Assembly.GetName().Name);
        Assert.Equal("Gui.Core", typeof(ThemeTokens).Assembly.GetName().Name);
        Assert.Equal("Gui.Core", typeof(TerminalSession).Assembly.GetName().Name);

        string[] uiReferences = core.GetReferencedAssemblies()
            .Select(reference => reference.Name ?? string.Empty)
            .Where(name => name.StartsWith("Microsoft.UI", StringComparison.Ordinal) ||
                           name.StartsWith("Microsoft.WindowsAppSDK", StringComparison.Ordinal) ||
                           name.StartsWith("Microsoft.Graphics", StringComparison.Ordinal) ||
                           name.StartsWith("Microsoft.Win32", StringComparison.Ordinal) ||
                           name.StartsWith("WinRT", StringComparison.Ordinal) ||
                           name.StartsWith("System.Runtime.WindowsRuntime", StringComparison.Ordinal))
            .ToArray();

        Assert.Empty(uiReferences);
    }

    [Fact]
    public void CoreTargetsPlainNet10()
    {
        Assembly core = typeof(LinkMatcher).Assembly;

        TargetFrameworkAttribute? framework = core.GetCustomAttribute<TargetFrameworkAttribute>();

        Assert.NotNull(framework);
        Assert.Equal(".NETCoreApp,Version=v10.0", framework.FrameworkName);
        Assert.Null(core.GetCustomAttribute<TargetPlatformAttribute>());
    }

    [Fact]
    public void WindowsPlatformCarriesNoUiReferences()
    {
        Assembly platform = typeof(ConPty).Assembly;

        Assert.Equal("Gui.Platform.Windows", platform.GetName().Name);
        Assert.Equal("Gui.Platform.Windows", typeof(WindowsTerminalPlatform).Assembly.GetName().Name);

        string[] uiReferences = platform.GetReferencedAssemblies()
            .Select(reference => reference.Name ?? string.Empty)
            .Where(name => name.StartsWith("Microsoft.UI", StringComparison.Ordinal) ||
                           name.StartsWith("Microsoft.WindowsAppSDK", StringComparison.Ordinal) ||
                           name.StartsWith("Microsoft.Graphics", StringComparison.Ordinal))
            .ToArray();

        Assert.Empty(uiReferences);
    }
}
