using System.Collections.Generic;

namespace Gui.Term;

/// <summary>Creates ConPTY-backed shell processes for terminal sessions.</summary>
internal sealed class WindowsPtyFactory : IPtyFactory
{
    public IPtyProcess Start(string commandLine, short cols, short rows, string? workingDirectory,
        IReadOnlyList<(string Name, string Value)>? environment, string term, bool inheritCursor) =>
        ConPty.Start(commandLine, cols, rows, workingDirectory, environment, term, inheritCursor);
}
