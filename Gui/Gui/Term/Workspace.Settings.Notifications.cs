using System;
using System.Threading.Tasks;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace Gui.Term;

public sealed partial class Workspace
{
    // ---------------- notifications ----------------

    private FrameworkElement BuildNotificationsSettingsPage()
    {
        var page = SettingsPageStack();
        NotificationsSettingsViewModel vm = _settings!.Notifications;

        FrameworkElement when = SettingsSelect(vm.NotifyModeLabels, vm.NotifyModeIndex);
        TextBox after = SettingsText(vm.NotifyAfter, "5s", 100);

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyCommand, SettingsCard(
            SettingsRow(Strings.SettingsNotifyOnFinish, Strings.SettingsNotifyOnFinishDescription, when),
            SettingsRow(Strings.SettingsNotifyAfter, null, after))));

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyAction, SettingsCard(
            SettingsRow(Strings.SettingsNotifyBell, null, SettingsSwitch(vm.NotifyBell)),
            SettingsRow(Strings.SettingsNotifyToast, null, SettingsSwitch(vm.NotifyToast)))));

        page.Children.Add(SettingsGroup(Strings.SettingsNotifyProgram, SettingsCard(
            SettingsRow(Strings.SettingsNotifyProgramBlock, Strings.SettingsNotifyProgramDescription,
                SettingsSwitch(vm.ProgramBlock)),
            SettingsRow(Strings.SettingsNotifyProgramDone, null, SettingsSwitch(vm.ProgramDone)),
            SettingsRow(Strings.SettingsNotifyProgramFail, null, SettingsSwitch(vm.ProgramFail)))));

        page.Children.Add(SettingsGroup(Strings.SettingsDesktopNotifications, SettingsCard(
            SettingsRow(Strings.SettingsDesktopNotificationsAllow,
                Strings.SettingsDesktopNotificationsDescription,
                SettingsSwitch(vm.DesktopNotifications)))));

        // The path and volume are only meaningful with "bell-features = audio", so the whole
        // group follows that switch.
        FrameworkElement bellAudioGroup = SettingsGroup(Strings.SettingsBellAudioGroup, SettingsCard(
            SettingsRow(Strings.SettingsBellAudioPath, null,
                SettingsPathChoice(vm.BellAudioPath, vm.BrowseBellAudioCommand,
                    _settings.RevealPath)),
            SettingsRow(Strings.SettingsBellVolume, null,
                SettingsUnit(SettingsNumber(vm.BellVolumePercent, 0, 100), "%"))));
        BindVisibility(bellAudioGroup, vm.BellAudio);

        page.Children.Add(SettingsGroup(Strings.SettingsBell, SettingsCard(
            SettingsRow(Strings.SettingsBellSystem, null, SettingsSwitch(vm.BellSystem)),
            SettingsRow(Strings.SettingsBellAudio, null, SettingsSwitch(vm.BellAudio)),
            SettingsRow(Strings.SettingsBellAttention, null, SettingsSwitch(vm.BellAttention)),
            SettingsRow(Strings.SettingsBellTitle, null, SettingsSwitch(vm.BellTitle)),
            SettingsRow(Strings.SettingsBellBorder, null, SettingsSwitch(vm.BellBorder)))));

        page.Children.Add(bellAudioGroup);

        return page;
    }

    private async Task<string?> PickBellAudioAsync()
    {
        try
        {
            var picker = new Windows.Storage.Pickers.FileOpenPicker
            {
                SuggestedStartLocation = Windows.Storage.Pickers.PickerLocationId.MusicLibrary,
            };
            picker.FileTypeFilter.Add(".wav");
            picker.FileTypeFilter.Add(".mp3");
            picker.FileTypeFilter.Add(".m4a");
            picker.FileTypeFilter.Add(".ogg");
            picker.FileTypeFilter.Add(".flac");
            if (_hwnd != IntPtr.Zero) WinRT.Interop.InitializeWithWindow.Initialize(picker, _hwnd);

            Windows.Storage.StorageFile? file = await picker.PickSingleFileAsync();
            return file?.Path;
        }
        catch (Exception error)
        {
            Diag.LogException("Workspace.PickBellAudio", error);
            return null;
        }
    }
}
