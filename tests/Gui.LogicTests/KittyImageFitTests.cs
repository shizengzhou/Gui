using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// A chafa PNG is already sized in pixels; the cell rectangle must not magnify it. The
/// source is converted to DIPs at the display scale first so scaling is applied once.
/// </summary>
public class KittyImageFitTests
{
    [Fact]
    public void NeverMagnifiesBeyondDecodedPixels()
    {
        ImageFitRect rect = KittyImageFit.FitAtScale(0f, 0f, 1236f, 888f, 1030f, 740f, 1.25f);

        Assert.Equal(824f, rect.Width);
        Assert.Equal(592f, rect.Height);
        Assert.Equal(0f, rect.X);
        Assert.Equal(0f, rect.Y);
    }

    [Fact]
    public void ShrinksToFitAndKeepsAspectRatio()
    {
        ImageFitRect rect = KittyImageFit.Fit(10f, 20f, 800f, 600f, 1000f, 720f);

        Assert.Equal(800f, rect.Width);
        Assert.Equal(576f, rect.Height);
        Assert.Equal(10f, rect.X);
        Assert.Equal(20f, rect.Y);
    }

    [Fact]
    public void KeepsImageAtStartOfOversizedCellRectangle()
    {
        // chafa assumes 10x20 cells; Gui's cells are larger, so the rectangle is twice
        // the decoded image. Centering would leave a blank gap after the command.
        ImageFitRect rect = KittyImageFit.Fit(10f, 30f, 1340f, 950f, 670f, 480f);

        Assert.Equal(10f, rect.X);
        Assert.Equal(30f, rect.Y);
        Assert.Equal(670f, rect.Width);
        Assert.Equal(480f, rect.Height);
    }

    [Fact]
    public void ExactFitKeepsTheRectangle()
    {
        ImageFitRect rect = KittyImageFit.Fit(5f, 7f, 100f, 50f, 100f, 50f);

        Assert.Equal(new ImageFitRect(5f, 7f, 100f, 50f), rect);
    }

    [Theory]
    [InlineData(0f, 10f, 10f, 10f)]
    [InlineData(10f, 0f, 10f, 10f)]
    [InlineData(10f, 10f, 0f, 10f)]
    [InlineData(10f, 10f, 10f, 0f)]
    public void EmptyBoxOrSourceProducesEmptyRect(float boxW, float boxH, float srcW, float srcH)
    {
        Assert.Equal(default, KittyImageFit.Fit(0f, 0f, boxW, boxH, srcW, srcH));
    }
}
