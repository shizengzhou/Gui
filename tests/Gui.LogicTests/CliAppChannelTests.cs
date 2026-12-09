using System;
using System.IO;
using System.IO.Pipes;
using System.Text;
using System.Threading.Tasks;
using Gui.Cli;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The CLI's half of the control channel: one UTF-8 JSON line each way over a named pipe.
/// These tests talk to a real <see cref="NamedPipeServerStream"/> in-process, so the framing
/// and the request/response shape are exercised without a running Gui.
/// </summary>
public class CliAppChannelTests
{
    private static string NewPipeName() => "gui-cli-test-" + Guid.NewGuid().ToString("N");

    private static NamedPipeServerStream Listen(string name) =>
        new(name, PipeDirection.InOut, 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);

    private static async Task<string?> ReadLineAsync(Stream stream)
    {
        using var reader = new StreamReader(stream, Encoding.UTF8, false, 1024, leaveOpen: true);
        return await reader.ReadLineAsync();
    }

    private static async Task WriteLineAsync(Stream stream, string line)
    {
        byte[] payload = Encoding.UTF8.GetBytes(line + "\n");
        await stream.WriteAsync(payload);
        await stream.FlushAsync();
    }

    [Fact]
    public async Task SendRoundTripsOneRequestAndTheAnswer()
    {
        string name = NewPipeName();
        IpcProtocol.Request? received = null;
        using NamedPipeServerStream server = Listen(name);
        Task serve = Task.Run(async () =>
        {
            await server.WaitForConnectionAsync();
            string? line = await ReadLineAsync(server);
            received = line is null ? null : IpcProtocol.ParseRequest(line);
            await WriteLineAsync(server, IpcProtocol.Serialize(new IpcProtocol.Response { Ok = true }));
        });

        var request = new IpcProtocol.Request
        {
            Action = "new-tab",
            WorkingDirectory = @"C:\src",
            Command = "pwsh -NoLogo",
            Title = "build",
        };
        IpcProtocol.Response? response = AppChannel.Send(name, request);

        Assert.NotNull(response);
        Assert.True(response!.Ok);
        await serve.WaitAsync(TimeSpan.FromSeconds(10));
        Assert.NotNull(received);
        Assert.Equal("new-tab", received!.Action);
        Assert.Equal(@"C:\src", received.WorkingDirectory);
        Assert.Equal("pwsh -NoLogo", received.Command);
        Assert.Equal("build", received.Title);
    }

    [Fact]
    public async Task SendCarriesTheAppsRejectionBack()
    {
        string name = NewPipeName();
        using NamedPipeServerStream server = Listen(name);
        Task serve = Task.Run(async () =>
        {
            await server.WaitForConnectionAsync();
            await ReadLineAsync(server);
            await WriteLineAsync(server,
                IpcProtocol.Serialize(new IpcProtocol.Response { Ok = false, Error = "no such class" }));
        });

        IpcProtocol.Response? response = AppChannel.Send(name,
            new IpcProtocol.Request { Action = "new-tab" });

        Assert.NotNull(response);
        Assert.False(response!.Ok);
        Assert.Equal("no such class", response.Error);
        await serve.WaitAsync(TimeSpan.FromSeconds(10));
    }

    [Fact]
    public async Task SendReturnsNullWhenTheServerClosesWithoutAnswering()
    {
        string name = NewPipeName();
        var listening = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        Task serve = Task.Run(async () =>
        {
            using NamedPipeServerStream server = Listen(name);
            listening.SetResult();
            await server.WaitForConnectionAsync();
            // Leaving the using block closes the instance before any reply is written.
        });

        // Send gives up after two seconds, so the pipe has to exist before it runs: a server
        // that starts late turns the null into "nothing was listening" and then waits forever.
        await listening.Task;
        Assert.Null(AppChannel.Send(name, new IpcProtocol.Request { Action = "new-tab" }));
        await serve.WaitAsync(TimeSpan.FromSeconds(10));
    }

    [Fact]
    public void SendReturnsNullWhenNothingListens()
    {
        // The client waits two seconds for the pipe before giving up.
        Assert.Null(AppChannel.Send(NewPipeName(), new IpcProtocol.Request { Action = "new-tab" }));
    }

    [Fact]
    public void IsRunningSeesAListenerAndIgnoresAnUnknownName()
    {
        string name = NewPipeName();
        using (NamedPipeServerStream server = Listen(name))
        {
            Assert.True(AppChannel.IsRunning(name));
        }

        Assert.False(AppChannel.IsRunning(NewPipeName()));
    }
}
