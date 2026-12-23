using System;
using System.IO;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>Relative link resolution against the terminal's working directory.</summary>
public class LinkPathTests
{
    [Fact]
    public void ExistingRelativePathResolvesAgainstTheWorkingDirectory()
    {
        string directory = Path.Combine(Path.GetTempPath(), "gui-linkpath-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try
        {
            string file = Path.Combine(directory, "artifact.png");
            File.WriteAllText(file, "x");

            Assert.Equal(file, LinkPath.ResolveForOpening("artifact.png", directory));
            Assert.Equal(file, LinkPath.ResolveForOpening("./artifact.png", directory));
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public void MissingRelativePathAndRootedPathsStayAsMatched()
    {
        Assert.Equal("missing.png", LinkPath.ResolveForOpening("missing.png", Path.GetTempPath()));

        string rooted = Path.Combine(Path.GetTempPath(), "unrelated.png");
        Assert.Equal(rooted, LinkPath.ResolveForOpening(rooted, Path.GetTempPath()));

        Assert.Equal("rel.png", LinkPath.ResolveForOpening("rel.png", string.Empty));
    }
}
