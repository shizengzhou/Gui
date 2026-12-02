use windows_bindgen::builder;

const NUGET: &str = "C:/Users/szz/.nuget/packages";
const WASDK: &str = "C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.winui/2.6.5/metadata";

fn main() {
    let root = std::env::var("SPIKE_ROOT").unwrap_or_else(|_| ".".into());

    builder()
        .input(format!("{WASDK}/Microsoft.UI.Xaml.winmd"))
        .input(format!("{WASDK}/Microsoft.UI.Text.winmd"))
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.UI.winmd")
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.Foundation.winmd")
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.Graphics.winmd")
        .input_default()
        .filters([
            "Microsoft.UI.Xaml.Controls.TextBox",
            "Microsoft.UI.Xaml.Controls.TextCompositionStartedEventArgs",
            "Microsoft.UI.Xaml.Controls.TextCompositionChangedEventArgs",
            "Microsoft.UI.Xaml.Controls.TextCompositionEndedEventArgs",
        ])
        .output(format!("{root}/ref/ime.rs"))
        .write();

    builder()
        .input(format!("{WASDK}/Microsoft.UI.Xaml.winmd"))
        .input(format!("{WASDK}/Microsoft.UI.Text.winmd"))
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.UI.winmd")
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.Foundation.winmd")
        .input_default()
        .filters([
            "Microsoft.UI.Xaml.Controls.TextCompositionStartedEventArgs",
            "Microsoft.UI.Xaml.Controls.TextCompositionChangedEventArgs",
            "Microsoft.UI.Xaml.Controls.TextCompositionEndedEventArgs",
        ])
        .output(format!("{root}/ref/ime_args.rs"))
        .write();


    builder()
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.UI.winmd")
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.Foundation.winmd")
        .input_default()
        .filters([
            "Microsoft.UI.Windowing.AppWindow",
            "Microsoft.UI.Windowing.OverlappedPresenter",
            "Microsoft.UI.Windowing.AppWindowPresenterKind",
            "Microsoft.UI.Windowing.OverlappedPresenterState",
            "Microsoft.UI.WindowId",
        ])
        .output(format!("{root}/ref/appwindow.rs"))
        .write();

    builder()
        .input(format!(
            "{NUGET}/microsoft.graphics.win2d/1.4.0/lib/uap10.0/Microsoft.Graphics.Canvas.winmd"
        ))
        .input(format!("{WASDK}/Microsoft.UI.Xaml.winmd"))
        .input(format!("{WASDK}/Microsoft.UI.Text.winmd"))
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.UI.winmd")
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.Foundation.winmd")
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.interactiveexperiences/2.6.5/metadata/10.0.18362.0/Microsoft.Graphics.winmd")
        .input_default()
        .filters([
            "Microsoft.Graphics.Canvas.CanvasDevice",
            "Microsoft.Graphics.Canvas.CanvasSwapChain",
            "Microsoft.Graphics.Canvas.Text.CanvasTextFormat",
            "Microsoft.Graphics.Canvas.Text.CanvasTextLayout",
            "Microsoft.Graphics.Canvas.CanvasDrawingSession",
            "Microsoft.Graphics.Canvas.CanvasRenderTarget",
            "Microsoft.Graphics.Canvas.CanvasBitmap",
            "Microsoft.Graphics.Canvas.CanvasAlphaMode",
            "Microsoft.Graphics.Canvas.Text.CanvasTextAntialiasing",
            "Microsoft.Graphics.Canvas.Text.CanvasTextDirection",
            "Microsoft.UI.WindowId",
        ])
        .output(format!("{root}/ref/win2d.rs"))
        .write();

    builder()
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.foundation/2.6.5/metadata/Microsoft.Windows.AppNotifications.winmd")
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.foundation/2.6.5/metadata/Microsoft.Windows.AppNotifications.Builder.winmd")
        .input_default()
        .filters([
            "Microsoft.Windows.AppNotifications.AppNotificationManager",
            "Microsoft.Windows.AppNotifications.AppNotification",
            "Microsoft.Windows.AppNotifications.AppNotificationActivatedEventArgs",
            "Microsoft.Windows.AppNotifications.AppNotificationSetting",
            "Microsoft.Windows.AppNotifications.Builder.AppNotificationBuilder",
            "Microsoft.Windows.AppNotifications.Builder.AppNotificationButton",
        ])
        .output(format!("{root}/ref/appnotifications.rs"))
        .write();

    builder()
        .input("C:/Users/szz/.nuget/packages/microsoft.windowsappsdk.foundation/2.6.5/metadata/Microsoft.Windows.AppLifecycle.winmd")
        .input_default()
        .filters([
            "Microsoft.Windows.AppLifecycle.AppInstance",
            "Microsoft.Windows.AppLifecycle.AppActivationArguments",
            "Microsoft.Windows.AppLifecycle.ExtendedActivationKind",
        ])
        .output(format!("{root}/ref/applifecycle.rs"))
        .write();
}
