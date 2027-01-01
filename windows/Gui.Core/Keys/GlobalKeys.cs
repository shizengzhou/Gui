using System;
using System.Collections.Generic;

namespace Gui.Term;

/// <summary>
/// Process-wide registration of the "global:" chords: they have to fire while another
/// application has the focus, so the set is registered once with the OS and rebuilt only
/// when the config's global lines actually change.
/// </summary>
internal sealed class GlobalKeys
{
    private readonly IGlobalHotkeyRegistry _registry;
    private readonly Action<string> _fire;
    private readonly List<IDisposable> _hotkeys = new();
    private List<(string Chord, string Action)> _registered = new();

    public GlobalKeys(IGlobalHotkeyRegistry registry, Action<string> fire)
    {
        _registry = registry;
        _fire = fire;
    }

    /// <summary>
    /// Registers every global chord of <paramref name="config"/>. Called on startup and
    /// whenever a window re-reads the config; an unchanged set is left alone, so opening a
    /// second window does not drop and retake the hotkeys.
    /// </summary>
    public void Apply(Config config)
    {
        var wanted = new List<(string Chord, string Action)>();
        foreach ((string chord, string action) in new Keybinds(config).Global())
            wanted.Add((chord, action));

        if (Same(wanted)) return;

        foreach (IDisposable hotkey in _hotkeys) hotkey.Dispose();
        _hotkeys.Clear();

        foreach ((string chord, string action) in wanted)
        {
            string actionId = action;
            IDisposable? hotkey = _registry.Register(chord, () => _fire(actionId), out string error);
            if (hotkey is null)
            {
                // Another application owns the chord; the binding still works inside the app.
                Diag.Warn("hotkey", $"{chord}: {error}");
                continue;
            }

            _hotkeys.Add(hotkey);
            Diag.Log("hotkey", $"{chord} -> {action}");
        }

        _registered = wanted;
        if (wanted.Count == 0) Diag.Log("hotkey", "no global chord is registered");
    }

    private bool Same(List<(string Chord, string Action)> wanted)
    {
        if (wanted.Count != _registered.Count) return false;
        for (int i = 0; i < wanted.Count; i++)
            if (wanted[i] != _registered[i]) return false;
        return true;
    }
}
