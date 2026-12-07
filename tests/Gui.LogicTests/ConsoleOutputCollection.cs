using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The CLI Run tests redirect <see cref="System.Console"/> to capture their output, and the
/// console is process-global: two classes capturing in parallel would restore each other's
/// writers and one would read an empty string. Every class that calls Console.SetOut/SetError
/// joins this collection so xunit runs them one at a time.
/// </summary>
[CollectionDefinition(Name)]
public sealed class ConsoleOutputCollection
{
    public const string Name = "console-output";
}
