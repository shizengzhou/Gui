namespace Gui.Term;

/// <summary>The General page: the window's save-state, close confirmation and update check.</summary>
internal sealed partial class GeneralSettingsViewModel : SettingsPageViewModel
{
    public GeneralSettingsViewModel(SettingsViewModel owner) : base(owner)
    {
        WindowSaveState = new Setting<bool>(
            () => Cfg.WindowSaveState != "never",
            save =>
            {
                Cfg.WindowSaveState = save ? "always" : "never";
                Config.SaveValue(ConfigFile, "window-save-state", Cfg.WindowSaveState);
                Host.Broadcast();
            });

        ConfirmCloseIndex = new Setting<int>(
            () => Cfg.ConfirmCloseSurface switch
            {
                "always" => 1,
                "false" => 2,
                _ => 0,
            },
            index =>
            {
                string value = index switch
                {
                    1 => "always",
                    2 => "false",
                    _ => "true",
                };
                Cfg.ConfirmCloseSurface = value;
                Config.SaveValue(ConfigFile, "confirm-close-surface", value);
                Host.Broadcast();
            });

        AutoUpdate = new Setting<bool>(
            () => Cfg.AutoUpdate != "off",
            check =>
            {
                Cfg.AutoUpdate = check ? "check" : "off";
                Config.SaveValue(ConfigFile, "auto-update", Cfg.AutoUpdate);
                Host.Broadcast();
            });
    }

    public Setting<bool> WindowSaveState { get; }
    public Setting<int> ConfirmCloseIndex { get; }
    public Setting<bool> AutoUpdate { get; }

    public string[] ConfirmCloseLabels => new[]
    {
        Strings.SettingsConfirmCloseRunning,
        Strings.SettingsConfirmCloseAlways,
        Strings.SettingsConfirmCloseNever,
    };
}