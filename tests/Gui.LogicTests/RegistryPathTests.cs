using System;
using System.Collections.Generic;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// A pane opened after an installer writes PATH must see the new entry even though the
/// app itself inherited an older environment at launch.
/// </summary>
public class RegistryPathTests
{
    [Fact]
    public void MergeAddsRegistryEntriesMissingFromInheritedPath()
    {
        string inherited = @"C:\Windows;C:\tools\old";
        var registry = new[] { @"C:\Windows", @"C:\tools\old", @"C:\Program Files\starship\bin" };

        string path = RegistryPath.Merge(inherited, registry);

        Assert.Equal(inherited + @";C:\Program Files\starship\bin", path);
    }

    [Fact]
    public void MergeDeduplicatesIgnoringCaseAndWhitespace()
    {
        string path = RegistryPath.Merge(
            @"C:\Windows; C:\Tools ",
            new[] { @"c:\windows", @"C:\tools;", @"C:\New" });

        Assert.Equal(@"C:\Windows;C:\Tools;C:\New", path);
    }

    [Fact]
    public void MergeHandlesAbsentInheritedPath()
    {
        Assert.Equal(@"C:\New", RegistryPath.Merge(null, new[] { @"C:\New" }));
    }

    [Fact]
    public void ExpandUsesKnownVariablesAndLeavesUnknownOnes()
    {
        var variables = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            ["ProgramFiles"] = @"C:\Program Files",
        };

        Assert.Equal(@"C:\Program Files\starship\bin;%MISSING%\x",
            RegistryPath.Expand(@"%ProgramFiles%\starship\bin;%MISSING%\x", variables));
    }
}
