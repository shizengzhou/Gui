using System.Text;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// ConPTY has no pixel geometry, so Gui answers xterm's window-size queries itself.
/// </summary>
public class WindowSizeQueriesTests
{
    private const string Esc = "\x1b";

    [Fact]
    public void AnswersCellSizeInPixels()
    {
        (byte[] filtered, var replies) = WindowSizeQueries.Extract(
            Encoding.UTF8.GetBytes(Esc + "[16t"), 120, 40, 12, 24);

        Assert.Empty(filtered);
        Assert.Equal(new[] { Esc + "[6;24;12t" }, replies);
    }

    [Fact]
    public void AnswersTextAreaInCharacters()
    {
        (_, var replies) = WindowSizeQueries.Extract(
            Encoding.UTF8.GetBytes(Esc + "[18t"), 120, 40, 12, 24);

        Assert.Equal(new[] { Esc + "[8;40;120t" }, replies);
    }

    [Fact]
    public void AnswersTextAreaInPixelsAndScreenSize()
    {
        (_, var replies) = WindowSizeQueries.Extract(
            Encoding.UTF8.GetBytes(Esc + "[14t" + Esc + "[19t"), 120, 40, 12, 24);

        Assert.Equal(new[]
        {
            Esc + "[4;960;1440t",
            Esc + "[9;40;120t",
        }, replies);
    }

    [Fact]
    public void RemovesQueriesKeepsOtherOutput()
    {
        byte[] input = Encoding.UTF8.GetBytes("before" + Esc + "[16t" + "after" + Esc + "[8t");
        (byte[] filtered, var replies) = WindowSizeQueries.Extract(input, 120, 40, 12, 24);

        Assert.Equal("beforeafter" + Esc + "[8t", Encoding.UTF8.GetString(filtered));
        Assert.Single(replies);
    }
}
