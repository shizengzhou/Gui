// Patched for the Gui P0 spike.
//
// windows-reactor 0.101 links TryCreatePackageDependency / AddPackageDependency from
// api-ms-win-appmodel-runtime-l1-1-5.dll. Those entry points are Windows 11 only, and a
// static import makes the executable fail to load on Windows 10 even when the
// self-contained path (which never calls them) is in use. Resolve them at runtime so the
// module loads on Windows 10; framework-dependent startup on Windows 10 now reports
// E_NOTIMPL instead of a loader failure.

windows_core::link!("kernel32.dll" "system" fn LoadLibraryW(lplibfilename : windows_core::PCWSTR) -> *mut core::ffi::c_void);
windows_core::link!("kernel32.dll" "system" fn GetProcAddress(hmodule : *mut core::ffi::c_void, lpprocname : *const u8) -> *mut core::ffi::c_void);

fn resolve(name: &'static std::ffi::CStr) -> Option<*mut core::ffi::c_void> {
    unsafe {
        let module = LoadLibraryW(windows_core::w!("kernelbase.dll"));
        if module.is_null() {
            return None;
        }
        let address = GetProcAddress(module, name.as_ptr() as *const u8);
        (!address.is_null()).then_some(address)
    }
}

pub unsafe fn AddPackageDependency(
    packagedependencyid: windows_core::PCWSTR,
    rank: INT32,
    options: AddPackageDependencyOptions,
    packagedependencycontext: *mut PACKAGEDEPENDENCY_CONTEXT,
    packagefullname: *mut windows_core::PWSTR,
) -> windows_core::HRESULT {
    type Fn = unsafe extern "system" fn(
        windows_core::PCWSTR,
        INT32,
        AddPackageDependencyOptions,
        *mut PACKAGEDEPENDENCY_CONTEXT,
        *mut windows_core::PWSTR,
    ) -> windows_core::HRESULT;

    static RESOLVED: std::sync::OnceLock<Option<usize>> = std::sync::OnceLock::new();
    let address = *RESOLVED.get_or_init(|| resolve(c"AddPackageDependency").map(|p| p as usize));
    match address {
        Some(address) => {
            let function: Fn = unsafe { std::mem::transmute(address as *mut core::ffi::c_void) };
            unsafe {
                function(
                    packagedependencyid,
                    rank,
                    options,
                    packagedependencycontext,
                    packagefullname,
                )
            }
        }
        None => windows_core::HRESULT(0x8000_4001_u32 as i32),
    }
}

pub unsafe fn TryCreatePackageDependency(
    user: PSID,
    packagefamilyname: windows_core::PCWSTR,
    minversion: PACKAGE_VERSION,
    packagedependencyprocessorarchitectures: PackageDependencyProcessorArchitectures,
    lifetimekind: PackageDependencyLifetimeKind,
    lifetimeartifact: windows_core::PCWSTR,
    options: CreatePackageDependencyOptions,
    packagedependencyid: *mut windows_core::PWSTR,
) -> windows_core::HRESULT {
    type Fn = unsafe extern "system" fn(
        PSID,
        windows_core::PCWSTR,
        PACKAGE_VERSION,
        PackageDependencyProcessorArchitectures,
        PackageDependencyLifetimeKind,
        windows_core::PCWSTR,
        CreatePackageDependencyOptions,
        *mut windows_core::PWSTR,
    ) -> windows_core::HRESULT;

    static RESOLVED: std::sync::OnceLock<Option<usize>> = std::sync::OnceLock::new();
    let address = *RESOLVED.get_or_init(|| resolve(c"TryCreatePackageDependency").map(|p| p as usize));
    match address {
        Some(address) => {
            let function: Fn = unsafe { std::mem::transmute(address as *mut core::ffi::c_void) };
            unsafe {
                function(
                    user,
                    packagefamilyname,
                    minversion,
                    packagedependencyprocessorarchitectures,
                    lifetimekind,
                    lifetimeartifact,
                    options,
                    packagedependencyid,
                )
            }
        }
        None => windows_core::HRESULT(0x8000_4001_u32 as i32),
    }
}
