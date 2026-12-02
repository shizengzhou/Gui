//! Win2D's internal `ICanvasResourceWrapperNative` (COM, not in the public winmd).
//! IID/signature from Microsoft.Graphics.Win2D 1.4.0's Microsoft.Graphics.Canvas.native.h.

use windows_core::{GUID, HRESULT};

#[repr(C)]
pub struct ICanvasResourceWrapperNative_Vtbl {
    pub base__: windows_core::IUnknown_Vtbl,
    pub GetNativeResource: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        *const GUID,
        *mut *mut core::ffi::c_void,
    ) -> HRESULT,
}

windows_core::imp::define_interface!(
    ICanvasResourceWrapperNative,
    ICanvasResourceWrapperNative_Vtbl,
    0x5F10688D_EA55_4D55_A3B0_4DDB55C0C20A
);

impl ICanvasResourceWrapperNative {
    pub unsafe fn GetNativeResource(
        &self,
        device: *mut core::ffi::c_void,
        dpi: f32,
        iid: *const GUID,
        resource: *mut *mut core::ffi::c_void,
    ) -> HRESULT {
        unsafe {
            (windows_core::Interface::vtable(self).GetNativeResource)(
                windows_core::Interface::as_raw(self),
                device,
                dpi,
                iid,
                resource,
            )
        }
    }
}
