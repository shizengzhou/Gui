using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The URL/path matcher decides which cells become links. A Windows drive path must keep
/// its drive letter and both separators, or the opener receives "/Users/..." instead of
/// "C:/Users/..." and cannot open the file.
/// </summary>
public class LinkMatcherTests
{
    [Fact]
    public void DrivePathWithForwardSlashesKeepsTheDriveLetter()
    {
        const string path = "C:/Users/shizeng/dev/image-v/windows/artifacts/copy-path-icon-compare.png";

        LinkMatch? match = LinkMatcher.At(path, 0, 1);

        Assert.NotNull(match);
        Assert.Equal(path, match.Value.Text);
        Assert.False(match.Value.IsUrl);
        Assert.Equal(0, match.Value.Start);
        Assert.Equal(path.Length, match.Value.End);
    }

    [Fact]
    public void DrivePathWithBackslashesKeepsTheDriveLetter()
    {
        const string path = @"C:\Users\shizeng\dev\image-v\windows\artifacts\copy-path-icon-compare.png";

        LinkMatch? match = LinkMatcher.At(path, 0, 1);

        Assert.NotNull(match);
        Assert.Equal(path, match.Value.Text);
        Assert.False(match.Value.IsUrl);
    }

    [Fact]
    public void DrivePathWrappedAcrossRowsMatchesFromItsStart()
    {
        const string first = "C:/Users/shizeng/dev/image-v/windows/artifacts/copy-path-icon-comp";
        const string second = "are.png";
        string joined = first + second;

        LinkMatch? match = LinkMatcher.At(joined, 0, 1);

        Assert.NotNull(match);
        Assert.Equal(joined, match.Value.Text);
    }

    [Fact]
    public void UrlStillMatches()
    {
        const string url = "https://example.com/a/b?x=1";

        LinkMatch? match = LinkMatcher.At(url, 0, 1);

        Assert.NotNull(match);
        Assert.Equal(url, match.Value.Text);
        Assert.True(match.Value.IsUrl);
    }

    [Fact]
    public void RelativePathStillMatches()
    {
        const string path = "src/components/App.tsx";

        LinkMatch? match = LinkMatcher.At(path, 0, 1);

        Assert.NotNull(match);
        Assert.Equal(path, match.Value.Text);
        Assert.False(match.Value.IsUrl);
    }
}
