using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace Gui.Term;

/// <summary>
/// The dialog that reports the config lines a load could not use. The diagnostics already go
/// to the log; this is what makes them visible to someone who never reads
/// %TEMP%\gui-startup.log.
/// </summary>
public sealed partial class Workspace
{
    /// <summary>How many lines the dialog lists before it counts the rest.</summary>
    private const int ConfigProblemsListed = 8;

    private IReadOnlyList<ConfigDiagnostic>? _configProblems;

    /// <summary>The problem list this window has already reported.</summary>
    private string? _reportedConfigProblems;

    private bool _configDialogOpen;

    /// <summary>
    /// Hands the window the warnings of a config load. The dialog needs the root's XamlRoot,
    /// which only exists once the content is in the visual tree, so a load that happens earlier
    /// (the startup one) is retried for a few seconds; and the same set is reported once, so
    /// nothing repeats the notice on its own.
    /// </summary>
    /// <param name="again">
    /// Report even a set this window already listed. A reload the user asked for sets it, so the
    /// notice comes back on every reload until the file is fixed.
    /// </param>
    internal void ReportConfigProblems(IEnumerable<ConfigDiagnostic> diagnostics, bool again = false)
    {
        // The drop-down is not a workspace: a modal over it would be nothing but a trap.
        if (_quickTerminal) return;

        ConfigDiagnostic[] warnings = diagnostics
            .Where(diagnostic => diagnostic.Severity == ConfigSeverity.Warning)
            .ToArray();

        // A file that was fixed reports again when it breaks later.
        _configProblems = warnings.Length == 0 ? null : warnings;
        if (warnings.Length == 0 || again) _reportedConfigProblems = null;

        if (warnings.Length > 0)
            Diag.Log("config", $"reporting {warnings.Length} problem(s) to the user");

        _ = ShowConfigProblemsWhenReadyAsync();
    }

    private async Task ShowConfigProblemsWhenReadyAsync()
    {
        // 200 x 50 ms: the startup load runs before the window has a XamlRoot, and a dialog
        // without one throws instead of waiting.
        for (int attempt = 0; attempt < 200; attempt++)
        {
            if (_configDialogOpen) return;
            if (_configProblems is not { Count: > 0 } problems) return;

            if (_root.XamlRoot is { } root)
            {
                string signature = string.Join("\n", problems.Select(Describe));
                if (signature == _reportedConfigProblems) return;

                _reportedConfigProblems = signature;
                Diag.Debug("config", $"showing {problems.Count} problem(s)");
                await ShowConfigProblemsAsync(root, problems);
                return;
            }

            await Task.Delay(50);
        }
    }

    private async Task ShowConfigProblemsAsync(XamlRoot root, IReadOnlyList<ConfigDiagnostic> problems)
    {
        _configDialogOpen = true;
        try
        {
            var body = new StackPanel { Spacing = 8 };
            body.Children.Add(new TextBlock
            {
                Text = Strings.ConfigProblemsIntro,
                TextWrapping = TextWrapping.Wrap,
            });

            var list = new TextBlock
            {
                TextWrapping = TextWrapping.Wrap,
                IsTextSelectionEnabled = true,
                MaxWidth = 520,
            };
            var lines = problems.Take(ConfigProblemsListed).Select(Describe).ToList();
            if (problems.Count > ConfigProblemsListed)
                lines.Add(Strings.ConfigProblemMore(problems.Count - ConfigProblemsListed));
            list.Text = string.Join("\n", lines);
            body.Children.Add(list);

            string file = Config.ConfigFile();
            bool canOpen = file.Length > 0 && File.Exists(file);

            var dialog = new ContentDialog
            {
                XamlRoot = root,
                RequestedTheme = Theme.Light ? ElementTheme.Light : ElementTheme.Dark,
                Title = Strings.ConfigProblemsTitle,
                Content = body,
                PrimaryButtonText = canOpen ? Strings.OpenConfig : string.Empty,
                CloseButtonText = Strings.ConfigProblemIgnore,
                // A notification: Enter dismisses it instead of launching an editor.
                DefaultButton = ContentDialogButton.Close,
            };

            if (await dialog.ShowAsync() == ContentDialogResult.Primary && canOpen)
                OpenConfig();
        }
        catch (Exception error)
        {
            // A dialog that cannot be shown must not take the window with it: the log already
            // carries the same problems.
            Diag.LogException("Workspace.configProblems", error);
        }
        finally
        {
            _configDialogOpen = false;
        }
    }

    /// <summary>One line of the dialog: where the line is, the key, and why it was rejected.</summary>
    private static string Describe(ConfigDiagnostic problem)
    {
        string where = problem.Line > 0
            ? Strings.ConfigProblemLine(problem.Line) + " · " + problem.Key
            : problem.Key;
        return where + " — " + problem.Message;
    }

    /// <summary>
    /// Re-reads the file after a settings edit and reports its warnings here, so a value saved
    /// from the settings page is reported in this window instead of a terminal behind it.
    /// </summary>
    internal void CheckSettingsConfigProblems()
    {
        if (!_settingsOnly) return;
        ReportConfigProblems(Config.Load().Diagnostics);
    }
}
