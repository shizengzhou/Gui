using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The "profile" entries: the built-in list, one file per profile under the profiles folder,
/// the ids the config stores, and the older single-line form a config may still carry.
/// </summary>
public class TerminalProfilesTests
{
    private static string TempDirectory()
    {
        string path = Path.Combine(Path.GetTempPath(), "gui-profiles-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(path);
        return path;
    }

    [Fact]
    public void DefaultsAreOfferedWhenTheConfigHasNoProfile()
    {
        var values = new Dictionary<string, List<string>>();
        List<TerminalProfile> profiles = TerminalProfiles.Load(values, TempDirectory());

        Assert.Equal(7, profiles.Count);
        Assert.Equal("Command Prompt", profiles[0].Name);
        Assert.Equal("cmd.exe", profiles[0].Command);
        Assert.False(profiles[0].Administrator);
        Assert.Equal("Windows PowerShell", profiles[1].Name);
        Assert.Equal("powershell.exe", profiles[1].Command);
        Assert.Equal(TerminalProfiles.WindowsPowerShellId, profiles[1].Id);
        Assert.Equal(7, profiles.Select(profile => profile.Id).Distinct().Count());
        Assert.Equal("PowerShell", profiles[2].Name);
        Assert.Equal("pwsh.exe", profiles[2].Command);
        Assert.False(profiles[2].Administrator);
        Assert.Equal("WSL", profiles[3].Name);
        Assert.Equal("wsl.exe", profiles[3].Command);
        Assert.False(profiles[3].Administrator);
        Assert.True(profiles[4].Administrator);
        Assert.Equal("cmd.exe", profiles[4].Command);
        Assert.True(profiles[5].Administrator);
        Assert.Equal("powershell.exe", profiles[5].Command);
        Assert.True(profiles[6].Administrator);
        Assert.Equal("pwsh.exe", profiles[6].Command);
    }

    [Fact]
    public void ProfilesRoundTripThroughTheirFiles()
    {
        string directory = TempDirectory();
        try
        {
            var expected = new List<TerminalProfile>
            {
                new("Command Prompt", "cmd.exe", string.Empty, false),
                new("Admin shell", "pwsh.exe", "C:\\src", true),
            };

            List<TerminalProfile> saved = TerminalProfiles.Save(expected, directory);

            Assert.All(saved, profile => Assert.NotEmpty(profile.Id));
            Assert.All(saved, profile => Assert.True(File.Exists(Path.Combine(directory, profile.Id))));

            var values = new Dictionary<string, List<string>>
            {
                [TerminalProfiles.Key] = TerminalProfiles.Lines(saved),
            };
            List<TerminalProfile> loaded = TerminalProfiles.Load(values, directory);

            Assert.Equal(saved, loaded);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public void AnExplicitlyClearedListStaysEmpty()
    {
        string directory = TempDirectory();
        try
        {
            Assert.Equal(new[] { TerminalProfiles.NoneMarker },
                TerminalProfiles.Lines(new List<TerminalProfile>()));

            var values = new Dictionary<string, List<string>>
            {
                [TerminalProfiles.Key] = new() { TerminalProfiles.NoneMarker },
            };

            Assert.Empty(TerminalProfiles.Load(values, directory));
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public void AMalformedLineFallsBackToTheDefaults()
    {
        string directory = TempDirectory();
        try
        {
            var values = new Dictionary<string, List<string>>
            {
                [TerminalProfiles.Key] = new() { "command=cmd.exe" },
            };

            Assert.Equal(7, TerminalProfiles.Load(values, directory).Count);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public void SavingDropsFilesTheListNoLongerReferences()
    {
        string directory = TempDirectory();
        try
        {
            var first = new List<TerminalProfile>
            {
                new("One", "cmd.exe", string.Empty, false),
                new("Two", "cmd.exe", string.Empty, false),
            };
            List<TerminalProfile> saved = TerminalProfiles.Save(first, directory);
            string dropped = saved[1].Id;

            TerminalProfiles.Save(new List<TerminalProfile> { saved[0] }, directory);

            Assert.True(File.Exists(Path.Combine(directory, saved[0].Id)));
            Assert.False(File.Exists(Path.Combine(directory, dropped)));
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }
}
