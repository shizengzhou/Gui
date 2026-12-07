using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Pipes;
using System.Text;
using System.Threading.Tasks;
using Gui.Cli;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Covers "+new-tab": the IPC wire format both ends share, the pipe name, and the argument
/// parsing that turns a command line into an IpcProtocol.Request.
/// </summary>
[Collection(ConsoleOutputCollection.Name)]
public class CliNewTabTests
{
    [Fact]
    public void ProtocolRoundTripsARequest()
    {
        var request = new IpcProtocol.Request
        {
            Action = "new-tab",
            WorkingDirectory = @"C:\dev\motr",
            Command = "pwsh -NoLogo",
            Title = "build",
        };

        IpcProtocol.Request? parsed = IpcProtocol.ParseRequest(IpcProtocol.Serialize(request));

        Assert.NotNull(parsed);
        Assert.Equal("new-tab", parsed!.Action);
        Assert.Equal(@"C:\dev\motr", parsed.WorkingDirectory);
        Assert.Equal("pwsh -NoLogo", parsed.Command);
        Assert.Equal("build", parsed.Title);
    }

    [Fact]
    public void ProtocolRoundTripsTheSessionAFocusRequestNames()
    {
        Guid session = Guid.Parse("0198f3a0-6b2e-7c1d-9a4f-2b8c5d6e7f80");
        var request = new IpcProtocol.Request { Action = "focus", Session = session };

        IpcProtocol.Request? parsed = IpcProtocol.ParseRequest(IpcProtocol.Serialize(request));

        Assert.NotNull(parsed);
        Assert.Equal("focus", parsed!.Action);
        Assert.Equal(session, parsed.Session);
    }

    [Fact]
    public void ProtocolReadsAFocusRequestWithoutASessionAsEmpty()
    {
        IpcProtocol.Request? parsed = IpcProtocol.ParseRequest("""{"action":"focus"}""");

        Assert.NotNull(parsed);
        Assert.Equal(Guid.Empty, parsed!.Session);
    }

    [Fact]
    public void ProtocolOmitsAbsentFieldsAndReadsThemBackAsNull()
    {
        string json = IpcProtocol.Serialize(new IpcProtocol.Request { Action = "new-tab" });

        Assert.DoesNotContain("workingDirectory", json);
        IpcProtocol.Request? parsed = IpcProtocol.ParseRequest(json);
        Assert.NotNull(parsed);
        Assert.Null(parsed!.WorkingDirectory);
        Assert.Null(parsed.Command);
    }

    [Fact]
    public void ProtocolRejectsMalformedJson()
    {
        Assert.Null(IpcProtocol.ParseRequest("{not json"));
        Assert.Null(IpcProtocol.ParseResponse("[]"));
    }

    [Fact]
    public void ResponseRoundTrips()
    {
        IpcProtocol.Response? ok = IpcProtocol.ParseResponse(
            IpcProtocol.Serialize(new IpcProtocol.Response { Ok = true }));
        Assert.NotNull(ok);
        Assert.True(ok!.Ok);
        Assert.Null(ok.Error);

        IpcProtocol.Response? failed = IpcProtocol.ParseResponse(
            IpcProtocol.Serialize(new IpcProtocol.Response { Ok = false, Error = "no window is open" }));
        Assert.Equal("no window is open", failed!.Error);
    }

    [Fact]
    public void PipeNameCarriesClassUserAndSession()
    {
        string name = IpcProtocol.PipeName();

        Assert.StartsWith("gui-terminal-" + IpcProtocol.DefaultClass + "-", name);
        Assert.Contains(Environment.UserName.ToLowerInvariant(), name);
        Assert.NotEqual(name, IpcProtocol.PipeName("Other"));
    }

    [Fact]
    public void PipeNameFoldsCharactersAPipeCannotCarry()
    {
        string name = IpcProtocol.PipeName(@"my\class name");

        Assert.DoesNotContain(@"\", name);
        Assert.DoesNotContain(" ", name);
    }

    private static NewTab.Options Parse(params string[] args) =>
        NewTab.Parse(new List<string>(args), @"C:\work");

    [Fact]
    public void DefaultsTheDirectoryToWhereTheCommandRan()
    {
        NewTab.Options options = Parse();

        Assert.Null(options.Error);
        Assert.Equal(@"C:\work", options.WorkingDirectory);
        Assert.Null(options.Command);
    }

    [Fact]
    public void DashETakesEveryFollowingArgument()
    {
        NewTab.Options options = Parse("--title=build", "-e", "pwsh", "-NoLogo", "-Command", "echo hi");

        Assert.Null(options.Error);
        Assert.Equal("build", options.Title);
        Assert.Equal("pwsh -NoLogo -Command \"echo hi\"", options.Command);
    }

    [Fact]
    public void DashEKeepsAWholeQuotedCommandLineUnquoted()
    {
        // A shell hands "-e 'pwsh -Command dir'" over as one argument; quoting it again would
        // make CreateProcess look for an executable named after the whole line.
        NewTab.Options options = Parse("-e", "pwsh -Command dir");

        Assert.Null(options.Error);
        Assert.Equal("pwsh -Command dir", options.Command);
    }

    [Fact]
    public void WorkingDirectoryResolvesAgainstTheCurrentDirectory()
    {
        NewTab.Options options = Parse("--working-directory=sub/dir");

        Assert.Null(options.Error);
        Assert.Equal(Path.GetFullPath(Path.Combine(@"C:\work", "sub/dir")), options.WorkingDirectory);
    }

    [Fact]
    public void InheritKeepsTheConfiguredDirectory()
    {
        NewTab.Options options = Parse("--working-directory=inherit");

        Assert.Null(options.Error);
        Assert.Null(options.WorkingDirectory);
    }

    [Fact]
    public void HomeExpandsToTheUserProfile()
    {
        NewTab.Options options = Parse("--working-directory=home");

        Assert.Null(options.Error);
        Assert.Equal(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), options.WorkingDirectory);
    }

    [Fact]
    public void SurfaceIdOnlyAcceptsTheFocusedSurface()
    {
        Assert.Null(Parse("--surface-id=0").Error);
        Assert.NotNull(Parse("--surface-id=7").Error);
    }

    [Fact]
    public void UnknownOptionIsAnError()
    {
        NewTab.Options options = Parse("--bogus=1");

        Assert.NotNull(options.Error);
        Assert.Contains("--bogus", options.Error!);
    }

    [Fact]
    public void MissingValueIsAnError()
    {
        Assert.NotNull(Parse("--working-directory").Error);
        Assert.NotNull(Parse("--command").Error);
    }

    [Fact]
    public void HelpWins()
    {
        Assert.True(Parse("--help", "--bogus").Help);
    }

    [Fact]
    public void DoubleDashStartsTheCommandAndMissingValuesAreErrors()
    {
        NewTab.Options options = Parse(@"--working-directory=C:\w", "--", "cmd.exe", "/c", "dir");
        Assert.Null(options.Error);
        Assert.Equal("cmd.exe /c dir", options.Command);

        Assert.Contains("-e needs a command", Parse("-e").Error);
        Assert.NotNull(Parse("--class").Error);
    }

    [Fact]
    public void LaunchArgumentsCarryTheCommandAndTheDirectory()
    {
        NewTab.Options options = Parse(@"--working-directory=C:\src", "-e", "cmd.exe", "/c", "dir");

        Assert.Equal(@"-e ""cmd.exe /c dir"" --working-directory=""C:\src""",
            NewTab.LaunchArguments(options));
    }

    [Fact]
    public void LaunchArgumentsEscapeQuotesAndEmptyWhenThereIsNothing()
    {
        var options = new NewTab.Options { Command = "say \"hi\"", WorkingDirectory = @"C:\a b" };
        Assert.Equal(@"-e ""say \""hi\"""" --working-directory=""C:\a b""",
            NewTab.LaunchArguments(options));

        Assert.Equal(string.Empty, NewTab.LaunchArguments(new NewTab.Options()));
    }

    [Fact]
    public void ResolveDirectoryExpandsTildeHomeAndRelativePaths()
    {
        string cwd = Path.GetTempPath();
        string profile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);

        Assert.Equal(Path.GetFullPath(Path.Combine(cwd, "sub")), NewTab.ResolveDirectory("sub", cwd));
        Assert.Equal(profile, NewTab.ResolveDirectory("home", cwd));
        Assert.Equal(profile, NewTab.ResolveDirectory("~", cwd));
        Assert.Equal(Path.Combine(profile, "sub"), NewTab.ResolveDirectory("~/sub", cwd));

        Assert.Null(NewTab.ResolveDirectory("   ", cwd));
        Assert.Null(NewTab.ResolveDirectory("\0bad", cwd));
    }

    private static (int Code, string Out, string Err) RunCaptured(params string[] args)
    {
        TextWriter oldOut = Console.Out;
        TextWriter oldErr = Console.Error;
        var stdout = new StringWriter();
        var stderr = new StringWriter();
        try
        {
            Console.SetOut(stdout);
            Console.SetError(stderr);
            int code = NewTab.Run(args);
            return (code, stdout.ToString(), stderr.ToString());
        }
        finally
        {
            Console.SetOut(oldOut);
            Console.SetError(oldErr);
        }
    }

    [Fact]
    public void RunPrintsTheHelp()
    {
        (int code, string stdout, string _) = RunCaptured("--help");

        Assert.Equal(0, code);
        Assert.Contains("Usage: gui +new-tab", stdout);
    }

    [Fact]
    public void RunRejectsAnUnknownOptionBeforeTalkingToTheApp()
    {
        (int code, string _, string stderr) = RunCaptured("--bogus=1");

        Assert.Equal(2, code);
        Assert.Contains("--bogus", stderr);
    }

    [Fact]
    public async Task RunSendsTheRequestToTheListeningApp()
    {
        string appClass = "cli-test-" + Guid.NewGuid().ToString("N");
        using var server = new NamedPipeServerStream(IpcProtocol.PipeName(appClass),
            PipeDirection.InOut, 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);
        Task serve = Task.Run(async () =>
        {
            await server.WaitForConnectionAsync();
            using (var reader = new StreamReader(server, Encoding.UTF8, false, 1024, leaveOpen: true))
                await reader.ReadLineAsync();
            byte[] reply = Encoding.UTF8.GetBytes(
                IpcProtocol.Serialize(new IpcProtocol.Response { Ok = true }) + "\n");
            await server.WriteAsync(reply, 0, reply.Length);
            await server.FlushAsync();
        });

        (int code, string _, string stderr) = RunCaptured("--class", appClass, "-e", "cmd.exe");

        Assert.Equal(0, code);
        Assert.Equal(string.Empty, stderr);
        await serve.WaitAsync(TimeSpan.FromSeconds(10));
    }

    [Fact]
    public async Task RunReportsWhyTheAppRejectedTheRequest()
    {
        string appClass = "cli-test-" + Guid.NewGuid().ToString("N");
        using var server = new NamedPipeServerStream(IpcProtocol.PipeName(appClass),
            PipeDirection.InOut, 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);
        Task serve = Task.Run(async () =>
        {
            await server.WaitForConnectionAsync();
            using (var reader = new StreamReader(server, Encoding.UTF8, false, 1024, leaveOpen: true))
                await reader.ReadLineAsync();
            byte[] reply = Encoding.UTF8.GetBytes(IpcProtocol.Serialize(
                new IpcProtocol.Response { Ok = false, Error = "that class is busy" }) + "\n");
            await server.WriteAsync(reply, 0, reply.Length);
            await server.FlushAsync();
        });

        (int code, string _, string stderr) = RunCaptured("--class", appClass);

        Assert.Equal(1, code);
        Assert.Contains("that class is busy", stderr);
        await serve.WaitAsync(TimeSpan.FromSeconds(10));
    }

    [Fact]
    public async Task RunFallsBackToStartingTheAppWhenNothingAnswers()
    {
        string appClass = "cli-test-" + Guid.NewGuid().ToString("N");
        Task serve = Task.Run(async () =>
        {
            using var server = new NamedPipeServerStream(IpcProtocol.PipeName(appClass),
                PipeDirection.InOut, 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);
            await server.WaitForConnectionAsync();
            // Closing without a reply makes the fallback start run; the test tree has no
            // Gui.exe one level up, so the launch itself declines.
        });

        (int code, string _, string stderr) = RunCaptured("--class", appClass);

        Assert.Equal(1, code);
        Assert.Contains("no running instance", stderr);
        await serve.WaitAsync(TimeSpan.FromSeconds(10));
    }
}
