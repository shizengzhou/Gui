//! Unpackaged toast P0: AppNotificationManager (WASDK) + an explicit AUMID.
//!
//! The shipped C# Gui uses the same shape: `SetCurrentProcessExplicitAppUserModelID`, then
//! `AppNotificationManager.Default` with `Register()`/`NotificationInvoked` on the activation
//! launch and `Show()` for the toast. The WASDK runtime owns the COM activator registration.

use crate::appnotifications::{AppNotificationBuilder, AppNotificationManager};
use windows_core::Interface;

#[link(name = "shell32")]
unsafe extern "system" {
    fn SetCurrentProcessExplicitAppUserModelID(app_user_model_id: *const u16) -> i32;
}

/// One identity for every build location; the Start menu shortcut must carry the same AUMID.
pub const AUMID: &str = "GuiSpike.P0";

fn log(message: String) {
    eprintln!("{message}");
    use std::io::Write;
    if let Ok(mut file) = std::fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(std::env::temp_dir().join("gui-spike-toast.log"))
    {
        let _ = writeln!(file, "{message}");
    }
}

pub fn set_identity() {
    let id: Vec<u16> = AUMID.encode_utf16().chain(std::iter::once(0)).collect();
    let result = unsafe { SetCurrentProcessExplicitAppUserModelID(id.as_ptr()) };
    log(format!("toast: aumid {AUMID} result={result}"));
}

pub fn init() {
    let manager = match AppNotificationManager::Default() {
        Ok(manager) => manager,
        Err(error) => {
            log(format!("toast: Default failed: {error:?}"));
            return;
        }
    };
    if let Err(error) = manager.NotificationInvoked(|_sender, args| {
        let argument = args
            .unwrap()
            .cast::<crate::appnotifications::IAppNotificationActivatedEventArgs>()
            .ok()
            .and_then(|args| args.Argument().ok())
            .unwrap_or_default();
        log(format!("toast invoked argument={argument:?} pid={}", std::process::id()));
        crate::chrome::activate();
    }) {
        log(format!("toast: NotificationInvoked failed: {error:?}"));
    }
    match manager.Register() {
        Ok(()) => eprintln!("toast: registered"),
        Err(error) => eprintln!("toast: Register failed: {error:?}"),
    }
}

pub fn show() {
    let manager = match AppNotificationManager::Default() {
        Ok(manager) => manager,
        Err(error) => {
            log(format!("toast: Default failed: {error:?}"));
            return;
        }
    };
    let result = (|| -> windows_core::Result<()> {
        let builder = AppNotificationBuilder::new()?;
        let builder = builder.AddText("Gui spike")?;
        let builder = builder.AddText("Notification activation P0 - click to test")?;
        let builder = builder.AddArgument("action", "spike")?;
        let notification = builder.BuildNotification()?;
        manager.Show(&notification)?;
        Ok(())
    })();
    match result {
        Ok(()) => eprintln!("toast shown"),
        Err(error) => eprintln!("toast show failed: {error:?}"),
    }
}
