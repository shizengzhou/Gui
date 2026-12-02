windows_core::imp::define_winrt_interface!(
    ITextCompositionChangedEventArgs,
    ITextCompositionChangedEventArgs_Vtbl,
    0x04f420d2_ba9c_5f59_b8ac_0d8aa50a9240
);
impl ITextCompositionChangedEventArgs {
    pub fn StartIndex(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).StartIndex)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Length(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Length)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
}
#[repr(C)]
pub struct ITextCompositionChangedEventArgs_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub StartIndex:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub Length:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ITextCompositionEndedEventArgs,
    ITextCompositionEndedEventArgs_Vtbl,
    0x19d0a5c5_8d0f_5118_8c30_e709326f1283
);
impl ITextCompositionEndedEventArgs {
    pub fn StartIndex(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).StartIndex)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Length(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Length)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
}
#[repr(C)]
pub struct ITextCompositionEndedEventArgs_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub StartIndex:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub Length:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ITextCompositionStartedEventArgs,
    ITextCompositionStartedEventArgs_Vtbl,
    0xa604ff71_5d44_5859_8d71_72030ed78bc8
);
impl ITextCompositionStartedEventArgs {
    pub fn StartIndex(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).StartIndex)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Length(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Length)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
}
#[repr(C)]
pub struct ITextCompositionStartedEventArgs_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub StartIndex:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub Length:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TextCompositionChangedEventArgs(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    TextCompositionChangedEventArgs,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for TextCompositionChangedEventArgs {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ITextCompositionChangedEventArgs>();
}
unsafe impl windows_core::Interface for TextCompositionChangedEventArgs {
    type Vtable = <ITextCompositionChangedEventArgs as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID =
        <ITextCompositionChangedEventArgs as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for TextCompositionChangedEventArgs {
    type Target = ITextCompositionChangedEventArgs;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for TextCompositionChangedEventArgs {
    const NAME: &'static str = "Microsoft.UI.Xaml.Controls.TextCompositionChangedEventArgs";
}
unsafe impl Send for TextCompositionChangedEventArgs {}
unsafe impl Sync for TextCompositionChangedEventArgs {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TextCompositionEndedEventArgs(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    TextCompositionEndedEventArgs,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for TextCompositionEndedEventArgs {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ITextCompositionEndedEventArgs>();
}
unsafe impl windows_core::Interface for TextCompositionEndedEventArgs {
    type Vtable = <ITextCompositionEndedEventArgs as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID =
        <ITextCompositionEndedEventArgs as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for TextCompositionEndedEventArgs {
    type Target = ITextCompositionEndedEventArgs;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for TextCompositionEndedEventArgs {
    const NAME: &'static str = "Microsoft.UI.Xaml.Controls.TextCompositionEndedEventArgs";
}
unsafe impl Send for TextCompositionEndedEventArgs {}
unsafe impl Sync for TextCompositionEndedEventArgs {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TextCompositionStartedEventArgs(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    TextCompositionStartedEventArgs,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for TextCompositionStartedEventArgs {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ITextCompositionStartedEventArgs>();
}
unsafe impl windows_core::Interface for TextCompositionStartedEventArgs {
    type Vtable = <ITextCompositionStartedEventArgs as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID =
        <ITextCompositionStartedEventArgs as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for TextCompositionStartedEventArgs {
    type Target = ITextCompositionStartedEventArgs;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for TextCompositionStartedEventArgs {
    const NAME: &'static str = "Microsoft.UI.Xaml.Controls.TextCompositionStartedEventArgs";
}
unsafe impl Send for TextCompositionStartedEventArgs {}
unsafe impl Sync for TextCompositionStartedEventArgs {}
