#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotification(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotification,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl AppNotification {
    pub fn CreateInstance(payload: &str) -> windows_core::Result<Self> {
        Self::IAppNotificationFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateInstance)(
                windows_core::Interface::as_raw(this),
                core::mem::transmute_copy(&windows_core::HSTRING::from(payload)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    fn IAppNotificationFactory<
        R,
        F: FnOnce(&IAppNotificationFactory) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<AppNotification, IAppNotificationFactory> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for AppNotification {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotification>();
}
unsafe impl windows_core::Interface for AppNotification {
    type Vtable = <IAppNotification as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IAppNotification as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotification {
    type Target = IAppNotification;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotification {
    const NAME: &'static str = "Microsoft.Windows.AppNotifications.AppNotification";
}
unsafe impl Send for AppNotification {}
unsafe impl Sync for AppNotification {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationActivatedEventArgs(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationActivatedEventArgs,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for AppNotificationActivatedEventArgs {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationActivatedEventArgs>();
}
unsafe impl windows_core::Interface for AppNotificationActivatedEventArgs {
    type Vtable = <IAppNotificationActivatedEventArgs as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID =
        <IAppNotificationActivatedEventArgs as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationActivatedEventArgs {
    type Target = IAppNotificationActivatedEventArgs;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationActivatedEventArgs {
    const NAME: &'static str =
        "Microsoft.Windows.AppNotifications.AppNotificationActivatedEventArgs";
}
unsafe impl Send for AppNotificationActivatedEventArgs {}
unsafe impl Sync for AppNotificationActivatedEventArgs {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationAudioLooping(pub i32);
impl AppNotificationAudioLooping {
    pub const None: Self = Self(0);
    pub const Loop: Self = Self(1);
}
impl windows_core::imp::TypeKind for AppNotificationAudioLooping {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationAudioLooping {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.Builder.AppNotificationAudioLooping;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.Builder.AppNotificationAudioLooping",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationBuilder(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationBuilder,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl AppNotificationBuilder {
    pub fn new() -> windows_core::Result<Self> {
        Self::IActivationFactory(|f| f.ActivateInstance::<Self>())
    }
    fn IActivationFactory<
        R,
        F: FnOnce(&windows_core::imp::IGenericFactory) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            AppNotificationBuilder,
            windows_core::imp::IGenericFactory,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    pub fn IsUrgentScenarioSupported() -> windows_core::Result<bool> {
        Self::IAppNotificationBuilderStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).IsUrgentScenarioSupported)(
                windows_core::Interface::as_raw(this),
                &mut result__,
            )
            .map(|| result__)
        })
    }
    fn IAppNotificationBuilderStatics<
        R,
        F: FnOnce(&IAppNotificationBuilderStatics) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            AppNotificationBuilder,
            IAppNotificationBuilderStatics,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for AppNotificationBuilder {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationBuilder>();
}
unsafe impl windows_core::Interface for AppNotificationBuilder {
    type Vtable = <IAppNotificationBuilder as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IAppNotificationBuilder as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationBuilder {
    type Target = IAppNotificationBuilder;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationBuilder {
    const NAME: &'static str = "Microsoft.Windows.AppNotifications.Builder.AppNotificationBuilder";
}
unsafe impl Send for AppNotificationBuilder {}
unsafe impl Sync for AppNotificationBuilder {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationButton(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationButton,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl AppNotificationButton {
    pub fn new() -> windows_core::Result<Self> {
        Self::IActivationFactory(|f| f.ActivateInstance::<Self>())
    }
    fn IActivationFactory<
        R,
        F: FnOnce(&windows_core::imp::IGenericFactory) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            AppNotificationButton,
            windows_core::imp::IGenericFactory,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    pub fn CreateInstance(content: &str) -> windows_core::Result<Self> {
        Self::IAppNotificationButtonFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateInstance)(
                windows_core::Interface::as_raw(this),
                core::mem::transmute_copy(&windows_core::HSTRING::from(content)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn IsToolTipSupported() -> windows_core::Result<bool> {
        Self::IAppNotificationButtonStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).IsToolTipSupported)(
                windows_core::Interface::as_raw(this),
                &mut result__,
            )
            .map(|| result__)
        })
    }
    pub fn IsButtonStyleSupported() -> windows_core::Result<bool> {
        Self::IAppNotificationButtonStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).IsButtonStyleSupported)(
                windows_core::Interface::as_raw(this),
                &mut result__,
            )
            .map(|| result__)
        })
    }
    fn IAppNotificationButtonFactory<
        R,
        F: FnOnce(&IAppNotificationButtonFactory) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            AppNotificationButton,
            IAppNotificationButtonFactory,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    fn IAppNotificationButtonStatics<
        R,
        F: FnOnce(&IAppNotificationButtonStatics) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            AppNotificationButton,
            IAppNotificationButtonStatics,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for AppNotificationButton {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationButton>();
}
unsafe impl windows_core::Interface for AppNotificationButton {
    type Vtable = <IAppNotificationButton as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IAppNotificationButton as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationButton {
    type Target = IAppNotificationButton;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationButton {
    const NAME: &'static str = "Microsoft.Windows.AppNotifications.Builder.AppNotificationButton";
}
unsafe impl Send for AppNotificationButton {}
unsafe impl Sync for AppNotificationButton {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationButtonStyle(pub i32);
impl AppNotificationButtonStyle {
    pub const Default: Self = Self(0);
    pub const Success: Self = Self(1);
    pub const Critical: Self = Self(2);
}
impl windows_core::imp::TypeKind for AppNotificationButtonStyle {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationButtonStyle {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.Builder.AppNotificationButtonStyle;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.Builder.AppNotificationButtonStyle",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationComboBox(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationComboBox,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for AppNotificationComboBox {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationComboBox>();
}
unsafe impl windows_core::Interface for AppNotificationComboBox {
    type Vtable = <IAppNotificationComboBox as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IAppNotificationComboBox as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationComboBox {
    type Target = IAppNotificationComboBox;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationComboBox {
    const NAME: &'static str = "Microsoft.Windows.AppNotifications.Builder.AppNotificationComboBox";
}
unsafe impl Send for AppNotificationComboBox {}
unsafe impl Sync for AppNotificationComboBox {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationDuration(pub i32);
impl AppNotificationDuration {
    pub const Default: Self = Self(0);
    pub const Long: Self = Self(1);
}
impl windows_core::imp::TypeKind for AppNotificationDuration {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationDuration {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.Builder.AppNotificationDuration;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.Builder.AppNotificationDuration",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationImageCrop(pub i32);
impl AppNotificationImageCrop {
    pub const Default: Self = Self(0);
    pub const Circle: Self = Self(1);
}
impl windows_core::imp::TypeKind for AppNotificationImageCrop {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationImageCrop {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.Builder.AppNotificationImageCrop;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.Builder.AppNotificationImageCrop",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationManager(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationManager,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl AppNotificationManager {
    pub fn Default() -> windows_core::Result<Self> {
        Self::IAppNotificationManagerStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).Default)(
                windows_core::Interface::as_raw(this),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn IsSupported() -> windows_core::Result<bool> {
        Self::IAppNotificationManagerStatics2(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).IsSupported)(
                windows_core::Interface::as_raw(this),
                &mut result__,
            )
            .map(|| result__)
        })
    }
    fn IAppNotificationManagerStatics<
        R,
        F: FnOnce(&IAppNotificationManagerStatics) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            AppNotificationManager,
            IAppNotificationManagerStatics,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    fn IAppNotificationManagerStatics2<
        R,
        F: FnOnce(&IAppNotificationManagerStatics2) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            AppNotificationManager,
            IAppNotificationManagerStatics2,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for AppNotificationManager {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationManager>();
}
unsafe impl windows_core::Interface for AppNotificationManager {
    type Vtable = <IAppNotificationManager as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IAppNotificationManager as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationManager {
    type Target = IAppNotificationManager;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationManager {
    const NAME: &'static str = "Microsoft.Windows.AppNotifications.AppNotificationManager";
}
unsafe impl Send for AppNotificationManager {}
unsafe impl Sync for AppNotificationManager {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationPriority(pub i32);
impl AppNotificationPriority {
    pub const Default: Self = Self(0);
    pub const High: Self = Self(1);
}
impl windows_core::imp::TypeKind for AppNotificationPriority {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationPriority {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.AppNotificationPriority;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.AppNotificationPriority",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationProgressBar(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationProgressBar,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for AppNotificationProgressBar {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationProgressBar>();
}
unsafe impl windows_core::Interface for AppNotificationProgressBar {
    type Vtable = <IAppNotificationProgressBar as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IAppNotificationProgressBar as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationProgressBar {
    type Target = IAppNotificationProgressBar;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationProgressBar {
    const NAME: &'static str =
        "Microsoft.Windows.AppNotifications.Builder.AppNotificationProgressBar";
}
unsafe impl Send for AppNotificationProgressBar {}
unsafe impl Sync for AppNotificationProgressBar {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationProgressData(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationProgressData,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for AppNotificationProgressData {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationProgressData>();
}
unsafe impl windows_core::Interface for AppNotificationProgressData {
    type Vtable = <IAppNotificationProgressData as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IAppNotificationProgressData as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationProgressData {
    type Target = IAppNotificationProgressData;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationProgressData {
    const NAME: &'static str = "Microsoft.Windows.AppNotifications.AppNotificationProgressData";
}
unsafe impl Send for AppNotificationProgressData {}
unsafe impl Sync for AppNotificationProgressData {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationProgressResult(pub i32);
impl AppNotificationProgressResult {
    pub const Succeeded: Self = Self(0);
    pub const AppNotificationNotFound: Self = Self(1);
    pub const Unsupported: Self = Self(2);
}
impl windows_core::imp::TypeKind for AppNotificationProgressResult {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationProgressResult {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.AppNotificationProgressResult;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.AppNotificationProgressResult",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationScenario(pub i32);
impl AppNotificationScenario {
    pub const Default: Self = Self(0);
    pub const Reminder: Self = Self(1);
    pub const Alarm: Self = Self(2);
    pub const IncomingCall: Self = Self(3);
    pub const Urgent: Self = Self(4);
}
impl windows_core::imp::TypeKind for AppNotificationScenario {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationScenario {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.Builder.AppNotificationScenario;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.Builder.AppNotificationScenario",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationSetting(pub i32);
impl AppNotificationSetting {
    pub const Enabled: Self = Self(0);
    pub const DisabledForApplication: Self = Self(1);
    pub const DisabledForUser: Self = Self(2);
    pub const DisabledByGroupPolicy: Self = Self(3);
    pub const DisabledByManifest: Self = Self(4);
    pub const Unsupported: Self = Self(5);
}
impl windows_core::imp::TypeKind for AppNotificationSetting {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationSetting {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.AppNotificationSetting;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.AppNotificationSetting",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct AppNotificationSoundEvent(pub i32);
impl AppNotificationSoundEvent {
    pub const Default: Self = Self(0);
    pub const IM: Self = Self(1);
    pub const Mail: Self = Self(2);
    pub const Reminder: Self = Self(3);
    pub const SMS: Self = Self(4);
    pub const Alarm: Self = Self(5);
    pub const Alarm2: Self = Self(6);
    pub const Alarm3: Self = Self(7);
    pub const Alarm4: Self = Self(8);
    pub const Alarm5: Self = Self(9);
    pub const Alarm6: Self = Self(10);
    pub const Alarm7: Self = Self(11);
    pub const Alarm8: Self = Self(12);
    pub const Alarm9: Self = Self(13);
    pub const Alarm10: Self = Self(14);
    pub const Call: Self = Self(15);
    pub const Call2: Self = Self(16);
    pub const Call3: Self = Self(17);
    pub const Call4: Self = Self(18);
    pub const Call5: Self = Self(19);
    pub const Call6: Self = Self(20);
    pub const Call7: Self = Self(21);
    pub const Call8: Self = Self(22);
    pub const Call9: Self = Self(23);
    pub const Call10: Self = Self(24);
}
impl windows_core::imp::TypeKind for AppNotificationSoundEvent {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for AppNotificationSoundEvent {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Windows.AppNotifications.Builder.AppNotificationSoundEvent;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Windows.AppNotifications.Builder.AppNotificationSoundEvent",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppNotificationTextProperties(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    AppNotificationTextProperties,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for AppNotificationTextProperties {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IAppNotificationTextProperties>();
}
unsafe impl windows_core::Interface for AppNotificationTextProperties {
    type Vtable = <IAppNotificationTextProperties as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID =
        <IAppNotificationTextProperties as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for AppNotificationTextProperties {
    type Target = IAppNotificationTextProperties;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for AppNotificationTextProperties {
    const NAME: &'static str =
        "Microsoft.Windows.AppNotifications.Builder.AppNotificationTextProperties";
}
unsafe impl Send for AppNotificationTextProperties {}
unsafe impl Sync for AppNotificationTextProperties {}
windows_core::imp::define_winrt_interface!(
    IAppNotification,
    IAppNotification_Vtbl,
    0x373a6917_4116_5657_936a_15f99afdd667
);
impl IAppNotification {
    pub fn Tag(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Tag)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetTag(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTag)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn Group(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Group)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetGroup(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetGroup)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn Id(&self) -> windows_core::Result<u32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Id)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Payload(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Payload)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn Progress(&self) -> windows_core::Result<AppNotificationProgressData> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Progress)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetProgress<P0>(&self, value: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<AppNotificationProgressData>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetProgress)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
            )
            .ok()
        }
    }
    pub fn Expiration(&self) -> windows_core::Result<windows_time::DateTime> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Expiration)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetExpiration(&self, value: windows_time::DateTime) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetExpiration)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn ExpiresOnReboot(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).ExpiresOnReboot)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetExpiresOnReboot(&self, value: bool) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetExpiresOnReboot)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn Priority(&self) -> windows_core::Result<AppNotificationPriority> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Priority)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetPriority(&self, value: AppNotificationPriority) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetPriority)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn SuppressDisplay(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SuppressDisplay)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetSuppressDisplay(&self, value: bool) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetSuppressDisplay)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
}
#[repr(C)]
pub struct IAppNotification_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Tag: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetTag: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Group: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetGroup: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Id: unsafe extern "system" fn(*mut core::ffi::c_void, *mut u32) -> windows_core::HRESULT,
    pub Payload: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Progress: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetProgress: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Expiration: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut windows_time::DateTime,
    ) -> windows_core::HRESULT,
    pub SetExpiration: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_time::DateTime,
    ) -> windows_core::HRESULT,
    pub ExpiresOnReboot:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub SetExpiresOnReboot:
        unsafe extern "system" fn(*mut core::ffi::c_void, bool) -> windows_core::HRESULT,
    pub Priority: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut AppNotificationPriority,
    ) -> windows_core::HRESULT,
    pub SetPriority: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        AppNotificationPriority,
    ) -> windows_core::HRESULT,
    pub SuppressDisplay:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub SetSuppressDisplay:
        unsafe extern "system" fn(*mut core::ffi::c_void, bool) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationActivatedEventArgs,
    IAppNotificationActivatedEventArgs_Vtbl,
    0x7a8afaf9_31cb_51d5_82be_db6bd5878b77
);
impl IAppNotificationActivatedEventArgs {
    pub fn Argument(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Argument)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn UserInput(
        &self,
    ) -> windows_core::Result<windows_collections::IMap<windows_core::HSTRING, windows_core::HSTRING>>
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).UserInput)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct IAppNotificationActivatedEventArgs_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Argument: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub UserInput: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationActivatedEventArgs2,
    IAppNotificationActivatedEventArgs2_Vtbl,
    0x52c06b9b_2c50_5037_9416_a3be47b9d5bd
);
impl IAppNotificationActivatedEventArgs2 {
    pub fn Arguments(
        &self,
    ) -> windows_core::Result<windows_collections::IMap<windows_core::HSTRING, windows_core::HSTRING>>
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Arguments)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct IAppNotificationActivatedEventArgs2_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Arguments: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationBuilder,
    IAppNotificationBuilder_Vtbl,
    0xe801d31f_ce03_505c_adec_8a02724ec9de
);
impl IAppNotificationBuilder {
    pub fn AddArgument(
        &self,
        key: &str,
        value: &str,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddArgument)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(key)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetTimeStamp(
        &self,
        value: windows_time::DateTime,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetTimeStamp)(
                windows_core::Interface::as_raw(self),
                value,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetDuration(
        &self,
        duration: AppNotificationDuration,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetDuration)(
                windows_core::Interface::as_raw(self),
                duration,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetScenario(
        &self,
        value: AppNotificationScenario,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetScenario)(
                windows_core::Interface::as_raw(self),
                value,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn AddText(&self, text: &str) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddText)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn AddText2<P1>(
        &self,
        text: &str,
        properties: P1,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P1: windows_core::Param<AppNotificationTextProperties>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddText2)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                properties.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAttributionText(&self, text: &str) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAttributionText)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAttributionText2(
        &self,
        text: &str,
        language: &str,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAttributionText2)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(language)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetInlineImage<P0>(&self, imageuri: P0) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetInlineImage)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetInlineImage2<P0>(
        &self,
        imageuri: P0,
        imagecrop: AppNotificationImageCrop,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetInlineImage2)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                imagecrop,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetInlineImage3<P0>(
        &self,
        imageuri: P0,
        imagecrop: AppNotificationImageCrop,
        alternatetext: &str,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetInlineImage3)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                imagecrop,
                core::mem::transmute_copy(&windows_core::HSTRING::from(alternatetext)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAppLogoOverride<P0>(
        &self,
        imageuri: P0,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAppLogoOverride)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAppLogoOverride2<P0>(
        &self,
        imageuri: P0,
        imagecrop: AppNotificationImageCrop,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAppLogoOverride2)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                imagecrop,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAppLogoOverride3<P0>(
        &self,
        imageuri: P0,
        imagecrop: AppNotificationImageCrop,
        alternatetext: &str,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAppLogoOverride3)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                imagecrop,
                core::mem::transmute_copy(&windows_core::HSTRING::from(alternatetext)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetHeroImage<P0>(&self, imageuri: P0) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetHeroImage)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetHeroImage2<P0>(
        &self,
        imageuri: P0,
        alternatetext: &str,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetHeroImage2)(
                windows_core::Interface::as_raw(self),
                imageuri.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(alternatetext)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAudioUri<P0>(&self, audiouri: P0) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAudioUri)(
                windows_core::Interface::as_raw(self),
                audiouri.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAudioUri2<P0>(
        &self,
        audiouri: P0,
        r#loop: AppNotificationAudioLooping,
    ) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAudioUri2)(
                windows_core::Interface::as_raw(self),
                audiouri.param().abi(),
                r#loop,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAudioEvent(
        &self,
        appnotificationsoundevent: AppNotificationSoundEvent,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAudioEvent)(
                windows_core::Interface::as_raw(self),
                appnotificationsoundevent,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetAudioEvent2(
        &self,
        appnotificationsoundevent: AppNotificationSoundEvent,
        r#loop: AppNotificationAudioLooping,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetAudioEvent2)(
                windows_core::Interface::as_raw(self),
                appnotificationsoundevent,
                r#loop,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn MuteAudio(&self) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).MuteAudio)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn AddTextBox(&self, id: &str) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddTextBox)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(id)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn AddTextBox2(
        &self,
        id: &str,
        placeholdertext: &str,
        title: &str,
    ) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddTextBox2)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(id)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(placeholdertext)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(title)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn AddButton<P0>(&self, value: P0) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<AppNotificationButton>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddButton)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn AddComboBox<P0>(&self, value: P0) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<AppNotificationComboBox>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddComboBox)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn AddProgressBar<P0>(&self, value: P0) -> windows_core::Result<AppNotificationBuilder>
    where
        P0: windows_core::Param<AppNotificationProgressBar>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddProgressBar)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn BuildNotification(&self) -> windows_core::Result<AppNotification> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).BuildNotification)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetTag(&self, value: &str) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetTag)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetGroup(&self, group: &str) -> windows_core::Result<AppNotificationBuilder> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetGroup)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(group)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct IAppNotificationBuilder_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub AddArgument: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetTimeStamp: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_time::DateTime,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetDuration: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        AppNotificationDuration,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetScenario: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        AppNotificationScenario,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddText: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddText2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAttributionText: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAttributionText2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInlineImage: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInlineImage2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        AppNotificationImageCrop,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInlineImage3: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        AppNotificationImageCrop,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAppLogoOverride: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAppLogoOverride2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        AppNotificationImageCrop,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAppLogoOverride3: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        AppNotificationImageCrop,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetHeroImage: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetHeroImage2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAudioUri: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAudioUri2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        AppNotificationAudioLooping,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAudioEvent: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        AppNotificationSoundEvent,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetAudioEvent2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        AppNotificationSoundEvent,
        AppNotificationAudioLooping,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub MuteAudio: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddTextBox: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddTextBox2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddButton: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddComboBox: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddProgressBar: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub BuildNotification: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetTag: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetGroup: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationBuilderStatics,
    IAppNotificationBuilderStatics_Vtbl,
    0xc7042d2a_d319_520e_a314_50081c8888cc
);
#[repr(C)]
pub struct IAppNotificationBuilderStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub IsUrgentScenarioSupported:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationButton,
    IAppNotificationButton_Vtbl,
    0xa7c03031_5634_5098_aec9_47ecb60c3499
);
impl IAppNotificationButton {
    pub fn Content(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Content)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetContent(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetContent)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn Arguments(
        &self,
    ) -> windows_core::Result<windows_collections::IMap<windows_core::HSTRING, windows_core::HSTRING>>
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Arguments)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetArguments<P0>(&self, value: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<
                windows_collections::IMap<windows_core::HSTRING, windows_core::HSTRING>,
            >,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetArguments)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
            )
            .ok()
        }
    }
    pub fn Icon(&self) -> windows_core::Result<Uri> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Icon)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetIcon<P0>(&self, value: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetIcon)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
            )
            .ok()
        }
    }
    pub fn ToolTip(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).ToolTip)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetToolTip(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetToolTip)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn ContextMenuPlacement(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).ContextMenuPlacement)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetContextMenuPlacement(&self, value: bool) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetContextMenuPlacement)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn ButtonStyle(&self) -> windows_core::Result<AppNotificationButtonStyle> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).ButtonStyle)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetButtonStyle(&self, value: AppNotificationButtonStyle) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetButtonStyle)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn InputId(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).InputId)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetInputId(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetInputId)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn InvokeUri(&self) -> windows_core::Result<Uri> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).InvokeUri)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetInvokeUri<P0>(&self, value: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetInvokeUri)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
            )
            .ok()
        }
    }
    pub fn TargetAppId(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TargetAppId)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetTargetAppId(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTargetAppId)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn AddArgument(
        &self,
        key: &str,
        value: &str,
    ) -> windows_core::Result<AppNotificationButton> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AddArgument)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(key)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetIcon2<P0>(&self, value: P0) -> windows_core::Result<AppNotificationButton>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetIcon2)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetToolTip2(&self, value: &str) -> windows_core::Result<AppNotificationButton> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetToolTip2)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetContextMenuPlacement2(&self) -> windows_core::Result<AppNotificationButton> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetContextMenuPlacement2)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetButtonStyle2(
        &self,
        value: AppNotificationButtonStyle,
    ) -> windows_core::Result<AppNotificationButton> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetButtonStyle2)(
                windows_core::Interface::as_raw(self),
                value,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetInputId2(&self, value: &str) -> windows_core::Result<AppNotificationButton> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetInputId2)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetInvokeUri2<P0>(&self, protocoluri: P0) -> windows_core::Result<AppNotificationButton>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetInvokeUri2)(
                windows_core::Interface::as_raw(self),
                protocoluri.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetInvokeUri3<P0>(
        &self,
        protocoluri: P0,
        targetappid: &str,
    ) -> windows_core::Result<AppNotificationButton>
    where
        P0: windows_core::Param<Uri>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SetInvokeUri3)(
                windows_core::Interface::as_raw(self),
                protocoluri.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(targetappid)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct IAppNotificationButton_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Content: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetContent: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Arguments: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetArguments: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Icon: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetIcon: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub ToolTip: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetToolTip: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub ContextMenuPlacement:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub SetContextMenuPlacement:
        unsafe extern "system" fn(*mut core::ffi::c_void, bool) -> windows_core::HRESULT,
    pub ButtonStyle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut AppNotificationButtonStyle,
    ) -> windows_core::HRESULT,
    pub SetButtonStyle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        AppNotificationButtonStyle,
    ) -> windows_core::HRESULT,
    pub InputId: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInputId: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub InvokeUri: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInvokeUri: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub TargetAppId: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetTargetAppId: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub AddArgument: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetIcon2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetToolTip2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetContextMenuPlacement2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetButtonStyle2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        AppNotificationButtonStyle,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInputId2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInvokeUri2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetInvokeUri3: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationButtonFactory,
    IAppNotificationButtonFactory_Vtbl,
    0x4f109286_0a6d_5a5e_9e8f_9fe31669fbb8
);
#[repr(C)]
pub struct IAppNotificationButtonFactory_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateInstance: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationButtonStatics,
    IAppNotificationButtonStatics_Vtbl,
    0xfead7c18_4144_59a4_9611_86b7e8191853
);
#[repr(C)]
pub struct IAppNotificationButtonStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub IsToolTipSupported:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub IsButtonStyleSupported:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationComboBox,
    IAppNotificationComboBox_Vtbl,
    0x4547c9e2_4815_538c_be26_040ce17f8b62
);
#[repr(C)]
pub struct IAppNotificationComboBox_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationFactory,
    IAppNotificationFactory_Vtbl,
    0x9ffee485_184a_5c65_87a9_c1d94469dbe7
);
#[repr(C)]
pub struct IAppNotificationFactory_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateInstance: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationManager,
    IAppNotificationManager_Vtbl,
    0x55129688_b4bd_550b_ae6b_c24061954d91
);
impl IAppNotificationManager {
    pub fn Register(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).Register)(windows_core::Interface::as_raw(self))
                .ok()
        }
    }
    pub fn Unregister(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).Unregister)(windows_core::Interface::as_raw(
                self,
            ))
            .ok()
        }
    }
    pub fn UnregisterAll(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).UnregisterAll)(windows_core::Interface::as_raw(
                self,
            ))
            .ok()
        }
    }
    pub fn NotificationInvoked<F>(
        &self,
        handler: F,
    ) -> windows_core::Result<windows_core::EventRevoker>
    where
        F: Fn(
                windows_core::Ref<AppNotificationManager>,
                windows_core::Ref<AppNotificationActivatedEventArgs>,
            ) + Send
            + Sync
            + 'static,
    {
        let handler: TypedEventHandler<AppNotificationManager, AppNotificationActivatedEventArgs> = {
            let com =
                windows_core::imp::DelegateBox::<
                    TypedEventHandler<AppNotificationManager, AppNotificationActivatedEventArgs>,
                    F,
                >::new(
                    &TypedEventHandlerBox::<
                        AppNotificationManager,
                        AppNotificationActivatedEventArgs,
                        F,
                    >::VTABLE,
                    handler,
                );
            unsafe { core::mem::transmute(windows_core::imp::box_new(com)) }
        };
        unsafe {
            let mut result__ = core::mem::zeroed();
            let token__ = (windows_core::Interface::vtable(self).NotificationInvoked)(
                windows_core::Interface::as_raw(self),
                windows_core::Interface::as_raw(&handler),
                &mut result__,
            )
            .map(|| result__)?;
            Ok(windows_core::EventRevoker::new(
                self.clone(),
                token__,
                windows_core::Interface::vtable(self).RemoveNotificationInvoked,
            ))
        }
    }
    pub fn Show<P0>(&self, notification: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<AppNotification>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).Show)(
                windows_core::Interface::as_raw(self),
                notification.param().abi(),
            )
            .ok()
        }
    }
    pub fn UpdateAsync<P0>(
        &self,
        data: P0,
        tag: &str,
        group: &str,
    ) -> windows_core::Result<windows_future::IAsyncOperation<AppNotificationProgressResult>>
    where
        P0: windows_core::Param<AppNotificationProgressData>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).UpdateAsync)(
                windows_core::Interface::as_raw(self),
                data.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(tag)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(group)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn UpdateAsync2<P0>(
        &self,
        data: P0,
        tag: &str,
    ) -> windows_core::Result<windows_future::IAsyncOperation<AppNotificationProgressResult>>
    where
        P0: windows_core::Param<AppNotificationProgressData>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).UpdateAsync2)(
                windows_core::Interface::as_raw(self),
                data.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(tag)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn Setting(&self) -> windows_core::Result<AppNotificationSetting> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Setting)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn RemoveByIdAsync(
        &self,
        notificationid: u32,
    ) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).RemoveByIdAsync)(
                windows_core::Interface::as_raw(self),
                notificationid,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn RemoveByTagAsync(
        &self,
        tag: &str,
    ) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).RemoveByTagAsync)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(tag)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn RemoveByTagAndGroupAsync(
        &self,
        tag: &str,
        group: &str,
    ) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).RemoveByTagAndGroupAsync)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(tag)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(group)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn RemoveByGroupAsync(
        &self,
        group: &str,
    ) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).RemoveByGroupAsync)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(group)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn RemoveAllAsync(&self) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).RemoveAllAsync)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn GetAllAsync(
        &self,
    ) -> windows_core::Result<
        windows_future::IAsyncOperation<windows_collections::IVector<AppNotification>>,
    > {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetAllAsync)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct IAppNotificationManager_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Register: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
    pub Unregister: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
    pub UnregisterAll: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
    pub NotificationInvoked: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut i64,
    ) -> windows_core::HRESULT,
    pub RemoveNotificationInvoked:
        unsafe extern "system" fn(*mut core::ffi::c_void, i64) -> windows_core::HRESULT,
    pub Show: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub UpdateAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub UpdateAsync2: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Setting: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut AppNotificationSetting,
    ) -> windows_core::HRESULT,
    pub RemoveByIdAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        u32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub RemoveByTagAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub RemoveByTagAndGroupAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub RemoveByGroupAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub RemoveAllAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetAllAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationManager2,
    IAppNotificationManager2_Vtbl,
    0x38ba268d_e0c7_522e_a79d_8a29dcdd7135
);
impl IAppNotificationManager2 {
    pub fn Register<P1>(&self, displayname: &str, iconuri: P1) -> windows_core::Result<()>
    where
        P1: windows_core::Param<Uri>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).Register)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(displayname)),
                iconuri.param().abi(),
            )
            .ok()
        }
    }
}
#[repr(C)]
pub struct IAppNotificationManager2_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Register: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationManagerStatics,
    IAppNotificationManagerStatics_Vtbl,
    0x6cfc0d8d_84a3_5592_b4c6_e3e7e7c680e4
);
#[repr(C)]
pub struct IAppNotificationManagerStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Default: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationManagerStatics2,
    IAppNotificationManagerStatics2_Vtbl,
    0x6eb42a35_e82f_5732_98f1_129705602f2e
);
#[repr(C)]
pub struct IAppNotificationManagerStatics2_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub IsSupported:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationProgressBar,
    IAppNotificationProgressBar_Vtbl,
    0xfced62f2_2074_5641_8630_87a14315ac86
);
#[repr(C)]
pub struct IAppNotificationProgressBar_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationProgressData,
    IAppNotificationProgressData_Vtbl,
    0x4debfac0_809d_55cb_b879_924821876b97
);
#[repr(C)]
pub struct IAppNotificationProgressData_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    IAppNotificationTextProperties,
    IAppNotificationTextProperties_Vtbl,
    0x23a30d0b_5258_5853_932e_9521a3642afb
);
#[repr(C)]
pub struct IAppNotificationTextProperties_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    IUriRuntimeClass,
    IUriRuntimeClass_Vtbl,
    0x9e365e57_48b2_4160_956f_c7385120bbfc
);
#[repr(C)]
pub struct IUriRuntimeClass_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TypedEventHandler<TSender, TResult>(
    windows_core::IUnknown,
    core::marker::PhantomData<TSender>,
    core::marker::PhantomData<TResult>,
)
where
    TSender: windows_core::RuntimeType + 'static,
    TResult: windows_core::RuntimeType + 'static;
unsafe impl<
    TSender: windows_core::RuntimeType + 'static,
    TResult: windows_core::RuntimeType + 'static,
> windows_core::Interface for TypedEventHandler<TSender, TResult>
{
    type Vtable = TypedEventHandler_Vtbl<TSender, TResult>;
    const IID: windows_core::GUID =
        windows_core::GUID::from_signature(<Self as windows_core::RuntimeType>::SIGNATURE);
}
impl<TSender: windows_core::RuntimeType + 'static, TResult: windows_core::RuntimeType + 'static>
    windows_core::RuntimeType for TypedEventHandler<TSender, TResult>
{
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::new()
        .push_slice(b"pinterface({9de1c534-6ae1-11e0-84e1-18a905bcc53f}")
        .push_slice(b";")
        .push_other(TSender::SIGNATURE)
        .push_slice(b";")
        .push_other(TResult::SIGNATURE)
        .push_slice(b")");
}
#[repr(C)]
pub struct TypedEventHandler_Vtbl<TSender, TResult>
where
    TSender: windows_core::RuntimeType + 'static,
    TResult: windows_core::RuntimeType + 'static,
{
    base__: windows_core::IUnknown_Vtbl,
    Invoke: unsafe extern "system" fn(
        this: *mut core::ffi::c_void,
        sender: windows_core::imp::AbiType<TSender>,
        args: windows_core::imp::AbiType<TResult>,
    ) -> windows_core::HRESULT,
    TSender: core::marker::PhantomData<TSender>,
    TResult: core::marker::PhantomData<TResult>,
}
struct TypedEventHandlerBox<
    TSender,
    TResult,
    F: Fn(windows_core::Ref<TSender>, windows_core::Ref<TResult>) + Send + Sync + 'static,
>(core::marker::PhantomData<(TSender, TResult, fn() -> F)>)
where
    TSender: windows_core::RuntimeType + 'static,
    TResult: windows_core::RuntimeType + 'static;
impl<
    TSender: windows_core::RuntimeType + 'static,
    TResult: windows_core::RuntimeType + 'static,
    F: Fn(windows_core::Ref<TSender>, windows_core::Ref<TResult>) + Send + Sync + 'static,
> TypedEventHandlerBox<TSender, TResult, F>
{
    const VTABLE : TypedEventHandler_Vtbl < TSender , TResult , > = TypedEventHandler_Vtbl::< TSender , TResult , > { base__ : windows_core::IUnknown_Vtbl { QueryInterface : windows_core::imp::DelegateBox::< TypedEventHandler < TSender , TResult > , F >::QueryInterface , AddRef : windows_core::imp::DelegateBox::< TypedEventHandler < TSender , TResult > , F >::AddRef , Release : windows_core::imp::DelegateBox::< TypedEventHandler < TSender , TResult > , F >::Release , } , Invoke : Self::Invoke , TSender : core::marker::PhantomData::< TSender > , TResult : core::marker::PhantomData::< TResult > } ;
    unsafe extern "system" fn Invoke(
        this: *mut core::ffi::c_void,
        sender: windows_core::imp::AbiType<TSender>,
        args: windows_core::imp::AbiType<TResult>,
    ) -> windows_core::HRESULT {
        unsafe {
            let this = &*(this as *mut *mut core::ffi::c_void
                as *mut windows_core::imp::DelegateBox<TypedEventHandler<TSender, TResult>, F>);
            (this.invoke)(
                core::mem::transmute_copy(&sender),
                core::mem::transmute_copy(&args),
            );
            windows_core::HRESULT(0)
        }
    }
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Uri(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(Uri, windows_core::IUnknown, windows_core::IInspectable);
impl windows_core::RuntimeType for Uri {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, IUriRuntimeClass>();
}
unsafe impl windows_core::Interface for Uri {
    type Vtable = <IUriRuntimeClass as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <IUriRuntimeClass as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for Uri {
    type Target = IUriRuntimeClass;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for Uri {
    const NAME: &'static str = "Windows.Foundation.Uri";
}
unsafe impl Send for Uri {}
unsafe impl Sync for Uri {}
