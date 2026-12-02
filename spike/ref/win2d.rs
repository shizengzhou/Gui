#[repr(C)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct BitmapSize {
    pub width: u32,
    pub height: u32,
}
impl windows_core::imp::TypeKind for BitmapSize {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for BitmapSize {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"struct(Windows.Graphics.Imaging.BitmapSize;u4;u4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.Graphics.Imaging.BitmapSize");
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasActiveLayer(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasActiveLayer,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasActiveLayer {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasActiveLayer>();
}
unsafe impl windows_core::Interface for CanvasActiveLayer {
    type Vtable = <ICanvasActiveLayer as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasActiveLayer as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasActiveLayer {
    type Target = ICanvasActiveLayer;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasActiveLayer {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasActiveLayer";
}
unsafe impl Send for CanvasActiveLayer {}
unsafe impl Sync for CanvasActiveLayer {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasAlphaMode(pub i32);
impl CanvasAlphaMode {
    pub const Premultiplied: Self = Self(0);
    pub const Straight: Self = Self(1);
    pub const Ignore: Self = Self(2);
}
impl windows_core::imp::TypeKind for CanvasAlphaMode {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasAlphaMode {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasAlphaMode;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasAlphaMode");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasAntialiasing(pub i32);
impl CanvasAntialiasing {
    pub const Antialiased: Self = Self(0);
    pub const Aliased: Self = Self(1);
}
impl windows_core::imp::TypeKind for CanvasAntialiasing {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasAntialiasing {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasAntialiasing;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasAntialiasing");
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasBitmap(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasBitmap,
    windows_core::IUnknown,
    windows_core::IInspectable
);
windows_core::imp::required_hierarchy!(
    CanvasBitmap,
    ICanvasImage,
    ICanvasResourceCreator,
    ICanvasResourceCreatorWithDpi,
    IClosable,
    IDirect3DSurface,
    IGraphicsEffectSource
);
impl CanvasBitmap {
    pub fn CreateFromDirect3D11Surface<P0, P1>(
        resourcecreator: P0,
        surface: P1,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IDirect3DSurface>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromDirect3D11Surface)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                surface.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromDirect3D11SurfaceWithDpi<P0, P1>(
        resourcecreator: P0,
        surface: P1,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IDirect3DSurface>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromDirect3D11SurfaceWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                surface.param().abi(),
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromDirect3D11SurfaceWithDpiAndAlpha<P0, P1>(
        resourcecreator: P0,
        surface: P1,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IDirect3DSurface>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromDirect3D11SurfaceWithDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                surface.param().abi(),
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromBytes<P0>(
        resourcecreator: P0,
        bytes: &[u8],
        widthinpixels: i32,
        heightinpixels: i32,
        format: DirectXPixelFormat,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromBytes)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                bytes.len().try_into().unwrap(),
                bytes.as_ptr(),
                widthinpixels,
                heightinpixels,
                format,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromBytesWithDpi<P0>(
        resourcecreator: P0,
        bytes: &[u8],
        widthinpixels: i32,
        heightinpixels: i32,
        format: DirectXPixelFormat,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromBytesWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                bytes.len().try_into().unwrap(),
                bytes.as_ptr(),
                widthinpixels,
                heightinpixels,
                format,
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromBytesWithDpiAndAlpha<P0>(
        resourcecreator: P0,
        bytes: &[u8],
        widthinpixels: i32,
        heightinpixels: i32,
        format: DirectXPixelFormat,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromBytesWithDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                bytes.len().try_into().unwrap(),
                bytes.as_ptr(),
                widthinpixels,
                heightinpixels,
                format,
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromBytesWithBuffer<P0, P1>(
        resourcecreator: P0,
        buffer: P1,
        widthinpixels: i32,
        heightinpixels: i32,
        format: DirectXPixelFormat,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IBuffer>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromBytesWithBuffer)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                buffer.param().abi(),
                widthinpixels,
                heightinpixels,
                format,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromBytesWithBufferAndDpi<P0, P1>(
        resourcecreator: P0,
        buffer: P1,
        widthinpixels: i32,
        heightinpixels: i32,
        format: DirectXPixelFormat,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IBuffer>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromBytesWithBufferAndDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                buffer.param().abi(),
                widthinpixels,
                heightinpixels,
                format,
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromBytesWithBufferAndDpiAndAlpha<P0, P1>(
        resourcecreator: P0,
        buffer: P1,
        widthinpixels: i32,
        heightinpixels: i32,
        format: DirectXPixelFormat,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IBuffer>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromBytesWithBufferAndDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                buffer.param().abi(),
                widthinpixels,
                heightinpixels,
                format,
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromColors<P0>(
        resourcecreator: P0,
        colors: &[Color],
        widthinpixels: i32,
        heightinpixels: i32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromColors)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                colors.len().try_into().unwrap(),
                colors.as_ptr(),
                widthinpixels,
                heightinpixels,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromColorsWithDpi<P0>(
        resourcecreator: P0,
        colors: &[Color],
        widthinpixels: i32,
        heightinpixels: i32,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromColorsWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                colors.len().try_into().unwrap(),
                colors.as_ptr(),
                widthinpixels,
                heightinpixels,
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromColorsWithDpiAndAlpha<P0>(
        resourcecreator: P0,
        colors: &[Color],
        widthinpixels: i32,
        heightinpixels: i32,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromColorsWithDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                colors.len().try_into().unwrap(),
                colors.as_ptr(),
                widthinpixels,
                heightinpixels,
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromSoftwareBitmap<P0, P1>(
        resourcecreator: P0,
        sourcebitmap: P1,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<SoftwareBitmap>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromSoftwareBitmap)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                sourcebitmap.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromHstring<P0>(
        resourcecreator: P0,
        filename: &str,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromHstring)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(filename)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromHstringWithDpi<P0>(
        resourcecreator: P0,
        filename: &str,
        dpi: f32,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromHstringWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(filename)),
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromHstringWithDpiAndAlpha<P0>(
        resourcecreator: P0,
        filename: &str,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromHstringWithDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(filename)),
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromUri<P0, P1>(
        resourcecreator: P0,
        uri: P1,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<Uri>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromUri)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                uri.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromUriWithDpi<P0, P1>(
        resourcecreator: P0,
        uri: P1,
        dpi: f32,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<Uri>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromUriWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                uri.param().abi(),
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromUriWithDpiAndAlpha<P0, P1>(
        resourcecreator: P0,
        uri: P1,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<Uri>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromUriWithDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                uri.param().abi(),
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromStream<P0, P1>(
        resourcecreator: P0,
        stream: P1,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IRandomAccessStream>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromStream)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                stream.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromStreamWithDpi<P0, P1>(
        resourcecreator: P0,
        stream: P1,
        dpi: f32,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IRandomAccessStream>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromStreamWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                stream.param().abi(),
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn LoadAsyncFromStreamWithDpiAndAlpha<P0, P1>(
        resourcecreator: P0,
        stream: P1,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<windows_future::IAsyncOperation<Self>>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IRandomAccessStream>,
    {
        Self::ICanvasBitmapStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).LoadAsyncFromStreamWithDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                stream.param().abi(),
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    fn ICanvasBitmapStatics<R, F: FnOnce(&ICanvasBitmapStatics) -> windows_core::Result<R>>(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasBitmap, ICanvasBitmapStatics> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for CanvasBitmap {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasBitmap>();
}
unsafe impl windows_core::Interface for CanvasBitmap {
    type Vtable = <ICanvasBitmap as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasBitmap as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasBitmap {
    type Target = ICanvasBitmap;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasBitmap {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasBitmap";
}
unsafe impl Send for CanvasBitmap {}
unsafe impl Sync for CanvasBitmap {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasBitmapFileFormat(pub i32);
impl CanvasBitmapFileFormat {
    pub const Auto: Self = Self(0);
    pub const Bmp: Self = Self(1);
    pub const Png: Self = Self(2);
    pub const Jpeg: Self = Self(3);
    pub const Tiff: Self = Self(4);
    pub const Gif: Self = Self(5);
    pub const JpegXR: Self = Self(6);
}
impl windows_core::imp::TypeKind for CanvasBitmapFileFormat {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasBitmapFileFormat {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasBitmapFileFormat;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.CanvasBitmapFileFormat",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasBlend(pub i32);
impl CanvasBlend {
    pub const SourceOver: Self = Self(0);
    pub const Copy: Self = Self(1);
    pub const Min: Self = Self(2);
    pub const Add: Self = Self(3);
}
impl windows_core::imp::TypeKind for CanvasBlend {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasBlend {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasBlend;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasBlend");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasBufferPrecision(pub i32);
impl CanvasBufferPrecision {
    pub const Precision8UIntNormalized: Self = Self(0);
    pub const Precision8UIntNormalizedSrgb: Self = Self(1);
    pub const Precision16UIntNormalized: Self = Self(2);
    pub const Precision16Float: Self = Self(3);
    pub const Precision32Float: Self = Self(4);
}
impl windows_core::imp::TypeKind for CanvasBufferPrecision {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasBufferPrecision {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasBufferPrecision;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.CanvasBufferPrecision",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasCachedGeometry(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasCachedGeometry,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasCachedGeometry {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasCachedGeometry>();
}
unsafe impl windows_core::Interface for CanvasCachedGeometry {
    type Vtable = <ICanvasCachedGeometry as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasCachedGeometry as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasCachedGeometry {
    type Target = ICanvasCachedGeometry;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasCachedGeometry {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Geometry.CanvasCachedGeometry";
}
unsafe impl Send for CanvasCachedGeometry {}
unsafe impl Sync for CanvasCachedGeometry {}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CanvasClusterMetrics {
    pub character_count: i32,
    pub width: f32,
    pub properties: CanvasClusterProperties,
}
impl windows_core::imp::TypeKind for CanvasClusterMetrics {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasClusterMetrics {
    const SIGNATURE : windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice (b"struct(Microsoft.Graphics.Canvas.Text.CanvasClusterMetrics;i4;f4;enum(Microsoft.Graphics.Canvas.Text.CanvasClusterProperties;u4))") ;
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasClusterMetrics",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasClusterProperties(pub u32);
impl CanvasClusterProperties {
    pub const None: Self = Self(0);
    pub const CanWrapLineAfter: Self = Self(1);
    pub const Whitespace: Self = Self(2);
    pub const Newline: Self = Self(4);
    pub const SoftHyphen: Self = Self(8);
    pub const RightToLeft: Self = Self(16);
}
impl windows_core::imp::TypeKind for CanvasClusterProperties {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasClusterProperties {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasClusterProperties;u4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasClusterProperties",
    );
}
impl CanvasClusterProperties {
    pub const fn contains(&self, other: Self) -> bool {
        self.0 & other.0 == other.0
    }
}
impl core::ops::BitOr for CanvasClusterProperties {
    type Output = Self;
    fn bitor(self, other: Self) -> Self {
        Self(self.0 | other.0)
    }
}
impl core::ops::BitAnd for CanvasClusterProperties {
    type Output = Self;
    fn bitand(self, other: Self) -> Self {
        Self(self.0 & other.0)
    }
}
impl core::ops::BitOrAssign for CanvasClusterProperties {
    fn bitor_assign(&mut self, other: Self) {
        self.0.bitor_assign(other.0);
    }
}
impl core::ops::BitAndAssign for CanvasClusterProperties {
    fn bitand_assign(&mut self, other: Self) {
        self.0.bitand_assign(other.0);
    }
}
impl core::ops::Not for CanvasClusterProperties {
    type Output = Self;
    fn not(self) -> Self {
        Self(self.0.not())
    }
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasComposite(pub i32);
impl CanvasComposite {
    pub const SourceOver: Self = Self(0);
    pub const DestinationOver: Self = Self(1);
    pub const SourceIn: Self = Self(2);
    pub const DestinationIn: Self = Self(3);
    pub const SourceOut: Self = Self(4);
    pub const DestinationOut: Self = Self(5);
    pub const SourceAtop: Self = Self(6);
    pub const DestinationAtop: Self = Self(7);
    pub const Xor: Self = Self(8);
    pub const Add: Self = Self(9);
    pub const Copy: Self = Self(10);
    pub const BoundedCopy: Self = Self(11);
    pub const MaskInvert: Self = Self(12);
}
impl windows_core::imp::TypeKind for CanvasComposite {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasComposite {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasComposite;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasComposite");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasDebugLevel(pub i32);
impl CanvasDebugLevel {
    pub const None: Self = Self(0);
    pub const Error: Self = Self(1);
    pub const Warning: Self = Self(2);
    pub const Information: Self = Self(3);
}
impl windows_core::imp::TypeKind for CanvasDebugLevel {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasDebugLevel {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasDebugLevel;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasDebugLevel");
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasDevice(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasDevice,
    windows_core::IUnknown,
    windows_core::IInspectable
);
windows_core::imp::required_hierarchy!(
    CanvasDevice,
    ICanvasResourceCreator,
    IClosable,
    IDirect3DDevice
);
impl CanvasDevice {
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
            CanvasDevice,
            windows_core::imp::IGenericFactory,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    pub fn CreateWithForceSoftwareRendererOption(
        forcesoftwarerenderer: bool,
    ) -> windows_core::Result<Self> {
        Self::ICanvasDeviceFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithForceSoftwareRendererOption)(
                windows_core::Interface::as_raw(this),
                forcesoftwarerenderer,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromDirect3D11Device<P0>(direct3ddevice: P0) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<IDirect3DDevice>,
    {
        Self::ICanvasDeviceStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromDirect3D11Device)(
                windows_core::Interface::as_raw(this),
                direct3ddevice.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn GetSharedDevice() -> windows_core::Result<Self> {
        Self::ICanvasDeviceStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).GetSharedDevice)(
                windows_core::Interface::as_raw(this),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn GetSharedDeviceWithForceSoftwareRenderer(
        forcesoftwarerenderer: bool,
    ) -> windows_core::Result<Self> {
        Self::ICanvasDeviceStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).GetSharedDeviceWithForceSoftwareRenderer)(
                windows_core::Interface::as_raw(this),
                forcesoftwarerenderer,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn SetDebugLevel(value: CanvasDebugLevel) -> windows_core::Result<()> {
        Self::ICanvasDeviceStatics(|this| unsafe {
            (windows_core::Interface::vtable(this).SetDebugLevel)(
                windows_core::Interface::as_raw(this),
                value,
            )
            .ok()
        })
    }
    pub fn DebugLevel() -> windows_core::Result<CanvasDebugLevel> {
        Self::ICanvasDeviceStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).DebugLevel)(
                windows_core::Interface::as_raw(this),
                &mut result__,
            )
            .map(|| result__)
        })
    }
    fn ICanvasDeviceFactory<R, F: FnOnce(&ICanvasDeviceFactory) -> windows_core::Result<R>>(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasDevice, ICanvasDeviceFactory> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    fn ICanvasDeviceStatics<R, F: FnOnce(&ICanvasDeviceStatics) -> windows_core::Result<R>>(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasDevice, ICanvasDeviceStatics> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for CanvasDevice {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasDevice>();
}
unsafe impl windows_core::Interface for CanvasDevice {
    type Vtable = <ICanvasDevice as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasDevice as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasDevice {
    type Target = ICanvasDevice;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasDevice {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasDevice";
}
unsafe impl Send for CanvasDevice {}
unsafe impl Sync for CanvasDevice {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasDpiRounding(pub i32);
impl CanvasDpiRounding {
    pub const Floor: Self = Self(0);
    pub const Round: Self = Self(1);
    pub const Ceiling: Self = Self(2);
}
impl windows_core::imp::TypeKind for CanvasDpiRounding {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasDpiRounding {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasDpiRounding;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasDpiRounding");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasDrawTextOptions(pub u32);
impl CanvasDrawTextOptions {
    pub const Default: Self = Self(0);
    pub const NoPixelSnap: Self = Self(1);
    pub const Clip: Self = Self(2);
    pub const EnableColorFont: Self = Self(4);
}
impl windows_core::imp::TypeKind for CanvasDrawTextOptions {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasDrawTextOptions {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasDrawTextOptions;u4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasDrawTextOptions",
    );
}
impl CanvasDrawTextOptions {
    pub const fn contains(&self, other: Self) -> bool {
        self.0 & other.0 == other.0
    }
}
impl core::ops::BitOr for CanvasDrawTextOptions {
    type Output = Self;
    fn bitor(self, other: Self) -> Self {
        Self(self.0 | other.0)
    }
}
impl core::ops::BitAnd for CanvasDrawTextOptions {
    type Output = Self;
    fn bitand(self, other: Self) -> Self {
        Self(self.0 & other.0)
    }
}
impl core::ops::BitOrAssign for CanvasDrawTextOptions {
    fn bitor_assign(&mut self, other: Self) {
        self.0.bitor_assign(other.0);
    }
}
impl core::ops::BitAndAssign for CanvasDrawTextOptions {
    fn bitand_assign(&mut self, other: Self) {
        self.0.bitand_assign(other.0);
    }
}
impl core::ops::Not for CanvasDrawTextOptions {
    type Output = Self;
    fn not(self) -> Self {
        Self(self.0.not())
    }
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasDrawingSession(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasDrawingSession,
    windows_core::IUnknown,
    windows_core::IInspectable
);
windows_core::imp::required_hierarchy!(
    CanvasDrawingSession,
    ICanvasResourceCreator,
    ICanvasResourceCreatorWithDpi,
    IClosable
);
impl windows_core::RuntimeType for CanvasDrawingSession {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasDrawingSession>();
}
unsafe impl windows_core::Interface for CanvasDrawingSession {
    type Vtable = <ICanvasDrawingSession as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasDrawingSession as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasDrawingSession {
    type Target = ICanvasDrawingSession;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasDrawingSession {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasDrawingSession";
}
unsafe impl Send for CanvasDrawingSession {}
unsafe impl Sync for CanvasDrawingSession {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasFontFace(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasFontFace,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasFontFace {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasFontFace>();
}
unsafe impl windows_core::Interface for CanvasFontFace {
    type Vtable = <ICanvasFontFace as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasFontFace as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasFontFace {
    type Target = ICanvasFontFace;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasFontFace {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Text.CanvasFontFace";
}
unsafe impl Send for CanvasFontFace {}
unsafe impl Sync for CanvasFontFace {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasGeometry(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasGeometry,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasGeometry {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasGeometry>();
}
unsafe impl windows_core::Interface for CanvasGeometry {
    type Vtable = <ICanvasGeometry as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasGeometry as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasGeometry {
    type Target = ICanvasGeometry;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasGeometry {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Geometry.CanvasGeometry";
}
unsafe impl Send for CanvasGeometry {}
unsafe impl Sync for CanvasGeometry {}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CanvasGlyph {
    pub index: i32,
    pub advance: f32,
    pub advance_offset: f32,
    pub ascender_offset: f32,
}
impl windows_core::imp::TypeKind for CanvasGlyph {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasGlyph {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"struct(Microsoft.Graphics.Canvas.Text.CanvasGlyph;i4;f4;f4;f4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.Text.CanvasGlyph");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasGlyphOrientation(pub i32);
impl CanvasGlyphOrientation {
    pub const Upright: Self = Self(0);
    pub const Clockwise90Degrees: Self = Self(1);
    pub const Clockwise180Degrees: Self = Self(2);
    pub const Clockwise270Degrees: Self = Self(3);
}
impl windows_core::imp::TypeKind for CanvasGlyphOrientation {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasGlyphOrientation {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasGlyphOrientation;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasGlyphOrientation",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasGradientMesh(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasGradientMesh,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasGradientMesh {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasGradientMesh>();
}
unsafe impl windows_core::Interface for CanvasGradientMesh {
    type Vtable = <ICanvasGradientMesh as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasGradientMesh as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasGradientMesh {
    type Target = ICanvasGradientMesh;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasGradientMesh {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Geometry.CanvasGradientMesh";
}
unsafe impl Send for CanvasGradientMesh {}
unsafe impl Sync for CanvasGradientMesh {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasHorizontalAlignment(pub i32);
impl CanvasHorizontalAlignment {
    pub const Left: Self = Self(0);
    pub const Right: Self = Self(1);
    pub const Center: Self = Self(2);
    pub const Justified: Self = Self(3);
}
impl windows_core::imp::TypeKind for CanvasHorizontalAlignment {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasHorizontalAlignment {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasHorizontalAlignment;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasHorizontalAlignment",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasImageInterpolation(pub i32);
impl CanvasImageInterpolation {
    pub const NearestNeighbor: Self = Self(0);
    pub const Linear: Self = Self(1);
    pub const Cubic: Self = Self(2);
    pub const MultiSampleLinear: Self = Self(3);
    pub const Anisotropic: Self = Self(4);
    pub const HighQualityCubic: Self = Self(5);
}
impl windows_core::imp::TypeKind for CanvasImageInterpolation {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasImageInterpolation {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasImageInterpolation;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.CanvasImageInterpolation",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasLayerOptions(pub u32);
impl CanvasLayerOptions {
    pub const None: Self = Self(0);
    pub const InitializeFromBackground: Self = Self(1);
    pub const IgnoreAlpha: Self = Self(2);
}
impl windows_core::imp::TypeKind for CanvasLayerOptions {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasLayerOptions {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasLayerOptions;u4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasLayerOptions");
}
impl CanvasLayerOptions {
    pub const fn contains(&self, other: Self) -> bool {
        self.0 & other.0 == other.0
    }
}
impl core::ops::BitOr for CanvasLayerOptions {
    type Output = Self;
    fn bitor(self, other: Self) -> Self {
        Self(self.0 | other.0)
    }
}
impl core::ops::BitAnd for CanvasLayerOptions {
    type Output = Self;
    fn bitand(self, other: Self) -> Self {
        Self(self.0 & other.0)
    }
}
impl core::ops::BitOrAssign for CanvasLayerOptions {
    fn bitor_assign(&mut self, other: Self) {
        self.0.bitor_assign(other.0);
    }
}
impl core::ops::BitAndAssign for CanvasLayerOptions {
    fn bitand_assign(&mut self, other: Self) {
        self.0.bitand_assign(other.0);
    }
}
impl core::ops::Not for CanvasLayerOptions {
    type Output = Self;
    fn not(self) -> Self {
        Self(self.0.not())
    }
}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CanvasLineMetrics {
    pub character_count: i32,
    pub trailing_whitespace_count: i32,
    pub terminal_newline_count: i32,
    pub height: f32,
    pub baseline: f32,
    pub is_trimmed: bool,
    pub leading_whitespace_before: f32,
    pub leading_whitespace_after: f32,
}
impl windows_core::imp::TypeKind for CanvasLineMetrics {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasLineMetrics {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"struct(Microsoft.Graphics.Canvas.Text.CanvasLineMetrics;i4;i4;i4;f4;f4;b1;f4;f4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasLineMetrics",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasLineSpacingMode(pub i32);
impl CanvasLineSpacingMode {
    pub const Default: Self = Self(0);
    pub const Uniform: Self = Self(1);
    pub const Proportional: Self = Self(2);
}
impl windows_core::imp::TypeKind for CanvasLineSpacingMode {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasLineSpacingMode {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasLineSpacingMode;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasLineSpacingMode",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasLock(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasLock,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasLock {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasLock>();
}
unsafe impl windows_core::Interface for CanvasLock {
    type Vtable = <ICanvasLock as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasLock as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasLock {
    type Target = ICanvasLock;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasLock {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasLock";
}
unsafe impl Send for CanvasLock {}
unsafe impl Sync for CanvasLock {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasOpticalAlignment(pub i32);
impl CanvasOpticalAlignment {
    pub const Default: Self = Self(0);
    pub const NoSideBearings: Self = Self(1);
}
impl windows_core::imp::TypeKind for CanvasOpticalAlignment {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasOpticalAlignment {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasOpticalAlignment;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasOpticalAlignment",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasRenderTarget(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasRenderTarget,
    windows_core::IUnknown,
    windows_core::IInspectable
);
windows_core::imp::required_hierarchy!(
    CanvasRenderTarget,
    ICanvasImage,
    ICanvasResourceCreator,
    ICanvasResourceCreatorWithDpi,
    IClosable,
    IDirect3DSurface,
    IGraphicsEffectSource,
    CanvasBitmap
);
impl CanvasRenderTarget {
    pub fn CreateWithSize<P0>(resourcecreator: P0, size: Size) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreatorWithDpi>,
    {
        Self::ICanvasRenderTargetFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithSize)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                size,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateWithWidthAndHeight<P0>(
        resourcecreator: P0,
        width: f32,
        height: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreatorWithDpi>,
    {
        Self::ICanvasRenderTargetFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithWidthAndHeight)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                width,
                height,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateWithWidthAndHeightAndDpi<P0>(
        resourcecreator: P0,
        width: f32,
        height: f32,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasRenderTargetFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithWidthAndHeightAndDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                width,
                height,
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateWithWidthAndHeightAndDpiAndFormatAndAlpha<P0>(
        resourcecreator: P0,
        width: f32,
        height: f32,
        dpi: f32,
        format: DirectXPixelFormat,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasRenderTargetFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithWidthAndHeightAndDpiAndFormatAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                width,
                height,
                dpi,
                format,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromDirect3D11Surface<P0, P1>(
        resourcecreator: P0,
        surface: P1,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IDirect3DSurface>,
    {
        Self::ICanvasRenderTargetStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromDirect3D11Surface)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                surface.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromDirect3D11SurfaceWithDpi<P0, P1>(
        resourcecreator: P0,
        surface: P1,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IDirect3DSurface>,
    {
        Self::ICanvasRenderTargetStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromDirect3D11SurfaceWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                surface.param().abi(),
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateFromDirect3D11SurfaceWithDpiAndAlpha<P0, P1>(
        resourcecreator: P0,
        surface: P1,
        dpi: f32,
        alpha: CanvasAlphaMode,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<IDirect3DSurface>,
    {
        Self::ICanvasRenderTargetStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateFromDirect3D11SurfaceWithDpiAndAlpha)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                surface.param().abi(),
                dpi,
                alpha,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    fn ICanvasRenderTargetFactory<
        R,
        F: FnOnce(&ICanvasRenderTargetFactory) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            CanvasRenderTarget,
            ICanvasRenderTargetFactory,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    fn ICanvasRenderTargetStatics<
        R,
        F: FnOnce(&ICanvasRenderTargetStatics) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<
            CanvasRenderTarget,
            ICanvasRenderTargetStatics,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for CanvasRenderTarget {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasRenderTarget>();
}
unsafe impl windows_core::Interface for CanvasRenderTarget {
    type Vtable = <ICanvasRenderTarget as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasRenderTarget as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasRenderTarget {
    type Target = ICanvasRenderTarget;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasRenderTarget {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasRenderTarget";
}
unsafe impl Send for CanvasRenderTarget {}
unsafe impl Sync for CanvasRenderTarget {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasSpriteBatch(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasSpriteBatch,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasSpriteBatch {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasSpriteBatch>();
}
unsafe impl windows_core::Interface for CanvasSpriteBatch {
    type Vtable = <ICanvasSpriteBatch as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasSpriteBatch as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasSpriteBatch {
    type Target = ICanvasSpriteBatch;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasSpriteBatch {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasSpriteBatch";
}
unsafe impl Send for CanvasSpriteBatch {}
unsafe impl Sync for CanvasSpriteBatch {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasSpriteOptions(pub u32);
impl CanvasSpriteOptions {
    pub const None: Self = Self(0);
    pub const ClampToSourceRect: Self = Self(1);
}
impl windows_core::imp::TypeKind for CanvasSpriteOptions {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasSpriteOptions {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasSpriteOptions;u4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.CanvasSpriteOptions",
    );
}
impl CanvasSpriteOptions {
    pub const fn contains(&self, other: Self) -> bool {
        self.0 & other.0 == other.0
    }
}
impl core::ops::BitOr for CanvasSpriteOptions {
    type Output = Self;
    fn bitor(self, other: Self) -> Self {
        Self(self.0 | other.0)
    }
}
impl core::ops::BitAnd for CanvasSpriteOptions {
    type Output = Self;
    fn bitand(self, other: Self) -> Self {
        Self(self.0 & other.0)
    }
}
impl core::ops::BitOrAssign for CanvasSpriteOptions {
    fn bitor_assign(&mut self, other: Self) {
        self.0.bitor_assign(other.0);
    }
}
impl core::ops::BitAndAssign for CanvasSpriteOptions {
    fn bitand_assign(&mut self, other: Self) {
        self.0.bitand_assign(other.0);
    }
}
impl core::ops::Not for CanvasSpriteOptions {
    type Output = Self;
    fn not(self) -> Self {
        Self(self.0.not())
    }
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasSpriteSortMode(pub i32);
impl CanvasSpriteSortMode {
    pub const None: Self = Self(0);
    pub const Bitmap: Self = Self(1);
}
impl windows_core::imp::TypeKind for CanvasSpriteSortMode {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasSpriteSortMode {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasSpriteSortMode;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.CanvasSpriteSortMode",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasStrokeStyle(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasStrokeStyle,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasStrokeStyle {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasStrokeStyle>();
}
unsafe impl windows_core::Interface for CanvasStrokeStyle {
    type Vtable = <ICanvasStrokeStyle as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasStrokeStyle as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasStrokeStyle {
    type Target = ICanvasStrokeStyle;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasStrokeStyle {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Geometry.CanvasStrokeStyle";
}
unsafe impl Send for CanvasStrokeStyle {}
unsafe impl Sync for CanvasStrokeStyle {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasSvgDocument(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasSvgDocument,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasSvgDocument {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasSvgDocument>();
}
unsafe impl windows_core::Interface for CanvasSvgDocument {
    type Vtable = <ICanvasSvgDocument as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasSvgDocument as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasSvgDocument {
    type Target = ICanvasSvgDocument;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasSvgDocument {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Svg.CanvasSvgDocument";
}
unsafe impl Send for CanvasSvgDocument {}
unsafe impl Sync for CanvasSvgDocument {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasSwapChain(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasSwapChain,
    windows_core::IUnknown,
    windows_core::IInspectable
);
windows_core::imp::required_hierarchy!(
    CanvasSwapChain,
    ICanvasResourceCreator,
    ICanvasResourceCreatorWithDpi,
    IClosable
);
impl CanvasSwapChain {
    pub fn CreateWithSize<P0>(resourcecreator: P0, size: Size) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreatorWithDpi>,
    {
        Self::ICanvasSwapChainFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithSize)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                size,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateWithWidthAndHeight<P0>(
        resourcecreator: P0,
        width: f32,
        height: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreatorWithDpi>,
    {
        Self::ICanvasSwapChainFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithWidthAndHeight)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                width,
                height,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateWithWidthAndHeightAndDpi<P0>(
        resourcecreator: P0,
        width: f32,
        height: f32,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasSwapChainFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithWidthAndHeightAndDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                width,
                height,
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateWithAllOptions<P0>(
        resourcecreator: P0,
        width: f32,
        height: f32,
        dpi: f32,
        format: DirectXPixelFormat,
        buffercount: i32,
        alphamode: CanvasAlphaMode,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasSwapChainFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateWithAllOptions)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                width,
                height,
                dpi,
                format,
                buffercount,
                alphamode,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateForCoreWindowWithDpi<P0, P1>(
        resourcecreator: P0,
        corewindow: P1,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<CoreWindow>,
    {
        Self::ICanvasSwapChainStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateForCoreWindowWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                corewindow.param().abi(),
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateForCoreWindowWithAllOptions<P0, P1>(
        resourcecreator: P0,
        corewindow: P1,
        width: f32,
        height: f32,
        dpi: f32,
        format: DirectXPixelFormat,
        buffercount: i32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P1: windows_core::Param<CoreWindow>,
    {
        Self::ICanvasSwapChainStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateForCoreWindowWithAllOptions)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                corewindow.param().abi(),
                width,
                height,
                dpi,
                format,
                buffercount,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateForWindowIdWithDpi<P0>(
        resourcecreator: P0,
        windowid: WindowId,
        width: f32,
        height: f32,
        dpi: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasSwapChainStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateForWindowIdWithDpi)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                windowid,
                width,
                height,
                dpi,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn CreateForWindowIdWithAllOptions<P0>(
        resourcecreator: P0,
        windowid: WindowId,
        width: f32,
        height: f32,
        dpi: f32,
        format: DirectXPixelFormat,
        buffercount: i32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        Self::ICanvasSwapChainStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).CreateForWindowIdWithAllOptions)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                windowid,
                width,
                height,
                dpi,
                format,
                buffercount,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    fn ICanvasSwapChainFactory<
        R,
        F: FnOnce(&ICanvasSwapChainFactory) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasSwapChain, ICanvasSwapChainFactory> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    fn ICanvasSwapChainStatics<
        R,
        F: FnOnce(&ICanvasSwapChainStatics) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasSwapChain, ICanvasSwapChainStatics> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for CanvasSwapChain {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasSwapChain>();
}
unsafe impl windows_core::Interface for CanvasSwapChain {
    type Vtable = <ICanvasSwapChain as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasSwapChain as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasSwapChain {
    type Target = ICanvasSwapChain;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasSwapChain {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.CanvasSwapChain";
}
unsafe impl Send for CanvasSwapChain {}
unsafe impl Sync for CanvasSwapChain {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasSwapChainRotation(pub i32);
impl CanvasSwapChainRotation {
    pub const None: Self = Self(0);
    pub const Rotate90: Self = Self(1);
    pub const Rotate180: Self = Self(2);
    pub const Rotate270: Self = Self(3);
}
impl windows_core::imp::TypeKind for CanvasSwapChainRotation {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasSwapChainRotation {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasSwapChainRotation;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.CanvasSwapChainRotation",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasTextAntialiasing(pub i32);
impl CanvasTextAntialiasing {
    pub const Auto: Self = Self(0);
    pub const ClearType: Self = Self(1);
    pub const Grayscale: Self = Self(2);
    pub const Aliased: Self = Self(3);
}
impl windows_core::imp::TypeKind for CanvasTextAntialiasing {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasTextAntialiasing {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasTextAntialiasing;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasTextAntialiasing",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasTextDirection(pub i32);
impl CanvasTextDirection {
    pub const LeftToRightThenTopToBottom: Self = Self(0);
    pub const RightToLeftThenTopToBottom: Self = Self(1);
    pub const LeftToRightThenBottomToTop: Self = Self(2);
    pub const RightToLeftThenBottomToTop: Self = Self(3);
    pub const TopToBottomThenLeftToRight: Self = Self(4);
    pub const BottomToTopThenLeftToRight: Self = Self(5);
    pub const TopToBottomThenRightToLeft: Self = Self(6);
    pub const BottomToTopThenRightToLeft: Self = Self(7);
}
impl windows_core::imp::TypeKind for CanvasTextDirection {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasTextDirection {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasTextDirection;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasTextDirection",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasTextFormat(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasTextFormat,
    windows_core::IUnknown,
    windows_core::IInspectable
);
windows_core::imp::required_hierarchy!(CanvasTextFormat, IClosable);
impl CanvasTextFormat {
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
            CanvasTextFormat,
            windows_core::imp::IGenericFactory,
        > = windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    pub fn GetSystemFontFamilies()
    -> windows_core::Result<windows_core::Array<windows_core::HSTRING>> {
        Self::ICanvasTextFormatStatics(|this| unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(this).GetSystemFontFamilies)(
                windows_core::Interface::as_raw(this),
                &mut result_size__,
                &mut result__,
            )
            .map(|| {
                windows_core::Array::<windows_core::HSTRING>::from_raw_parts(
                    result__.cast(),
                    result_size__,
                )
            })
        })
    }
    pub fn GetSystemFontFamiliesFromLocaleList<P0>(
        localelist: P0,
    ) -> windows_core::Result<windows_core::Array<windows_core::HSTRING>>
    where
        P0: windows_core::Param<windows_collections::IVectorView<windows_core::HSTRING>>,
    {
        Self::ICanvasTextFormatStatics(|this| unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(this).GetSystemFontFamiliesFromLocaleList)(
                windows_core::Interface::as_raw(this),
                localelist.param().abi(),
                &mut result_size__,
                &mut result__,
            )
            .map(|| {
                windows_core::Array::<windows_core::HSTRING>::from_raw_parts(
                    result__.cast(),
                    result_size__,
                )
            })
        })
    }
    fn ICanvasTextFormatStatics<
        R,
        F: FnOnce(&ICanvasTextFormatStatics) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasTextFormat, ICanvasTextFormatStatics> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for CanvasTextFormat {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasTextFormat>();
}
unsafe impl windows_core::Interface for CanvasTextFormat {
    type Vtable = <ICanvasTextFormat as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasTextFormat as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasTextFormat {
    type Target = ICanvasTextFormat;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasTextFormat {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Text.CanvasTextFormat";
}
unsafe impl Send for CanvasTextFormat {}
unsafe impl Sync for CanvasTextFormat {}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasTextLayout(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasTextLayout,
    windows_core::IUnknown,
    windows_core::IInspectable
);
windows_core::imp::required_hierarchy!(CanvasTextLayout, IClosable);
impl CanvasTextLayout {
    pub fn Create<P0, P2>(
        resourcecreator: P0,
        textstring: &str,
        textformat: P2,
        requestedwidth: f32,
        requestedheight: f32,
    ) -> windows_core::Result<Self>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
        P2: windows_core::Param<CanvasTextFormat>,
    {
        Self::ICanvasTextLayoutFactory(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).Create)(
                windows_core::Interface::as_raw(this),
                resourcecreator.param().abi(),
                core::mem::transmute_copy(&windows_core::HSTRING::from(textstring)),
                textformat.param().abi(),
                requestedwidth,
                requestedheight,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        })
    }
    pub fn GetGlyphOrientationTransform(
        glyphorientation: CanvasGlyphOrientation,
        issideways: bool,
        position: windows_numerics::Vector2,
    ) -> windows_core::Result<windows_numerics::Matrix3x2> {
        Self::ICanvasTextLayoutStatics(|this| unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(this).GetGlyphOrientationTransform)(
                windows_core::Interface::as_raw(this),
                glyphorientation,
                issideways,
                position,
                &mut result__,
            )
            .map(|| result__)
        })
    }
    fn ICanvasTextLayoutFactory<
        R,
        F: FnOnce(&ICanvasTextLayoutFactory) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasTextLayout, ICanvasTextLayoutFactory> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
    fn ICanvasTextLayoutStatics<
        R,
        F: FnOnce(&ICanvasTextLayoutStatics) -> windows_core::Result<R>,
    >(
        callback: F,
    ) -> windows_core::Result<R> {
        static SHARED: windows_core::imp::FactoryCache<CanvasTextLayout, ICanvasTextLayoutStatics> =
            windows_core::imp::FactoryCache::new();
        SHARED.call(callback)
    }
}
impl windows_core::RuntimeType for CanvasTextLayout {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasTextLayout>();
}
unsafe impl windows_core::Interface for CanvasTextLayout {
    type Vtable = <ICanvasTextLayout as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasTextLayout as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasTextLayout {
    type Target = ICanvasTextLayout;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasTextLayout {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Text.CanvasTextLayout";
}
unsafe impl Send for CanvasTextLayout {}
unsafe impl Sync for CanvasTextLayout {}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CanvasTextLayoutRegion {
    pub character_index: i32,
    pub character_count: i32,
    pub layout_bounds: Rect,
}
impl windows_core::imp::TypeKind for CanvasTextLayoutRegion {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasTextLayoutRegion {
    const SIGNATURE : windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice (b"struct(Microsoft.Graphics.Canvas.Text.CanvasTextLayoutRegion;i4;i4;struct(Windows.Foundation.Rect;f4;f4;f4;f4))") ;
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasTextLayoutRegion",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasTextMeasuringMode(pub i32);
impl CanvasTextMeasuringMode {
    pub const Natural: Self = Self(0);
    pub const GdiClassic: Self = Self(1);
    pub const GdiNatural: Self = Self(2);
}
impl windows_core::imp::TypeKind for CanvasTextMeasuringMode {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasTextMeasuringMode {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasTextMeasuringMode;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasTextMeasuringMode",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasTextRenderingParameters(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasTextRenderingParameters,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasTextRenderingParameters {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasTextRenderingParameters>();
}
unsafe impl windows_core::Interface for CanvasTextRenderingParameters {
    type Vtable = <ICanvasTextRenderingParameters as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID =
        <ICanvasTextRenderingParameters as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasTextRenderingParameters {
    type Target = ICanvasTextRenderingParameters;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasTextRenderingParameters {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Text.CanvasTextRenderingParameters";
}
unsafe impl Send for CanvasTextRenderingParameters {}
unsafe impl Sync for CanvasTextRenderingParameters {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasTextTrimmingGranularity(pub i32);
impl CanvasTextTrimmingGranularity {
    pub const None: Self = Self(0);
    pub const Character: Self = Self(1);
    pub const Word: Self = Self(2);
}
impl windows_core::imp::TypeKind for CanvasTextTrimmingGranularity {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasTextTrimmingGranularity {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasTextTrimmingGranularity;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasTextTrimmingGranularity",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasTrimmingSign(pub i32);
impl CanvasTrimmingSign {
    pub const None: Self = Self(0);
    pub const Ellipsis: Self = Self(1);
}
impl windows_core::imp::TypeKind for CanvasTrimmingSign {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasTrimmingSign {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasTrimmingSign;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasTrimmingSign",
    );
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CanvasTypography(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CanvasTypography,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for CanvasTypography {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICanvasTypography>();
}
unsafe impl windows_core::Interface for CanvasTypography {
    type Vtable = <ICanvasTypography as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICanvasTypography as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CanvasTypography {
    type Target = ICanvasTypography;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CanvasTypography {
    const NAME: &'static str = "Microsoft.Graphics.Canvas.Text.CanvasTypography";
}
unsafe impl Send for CanvasTypography {}
unsafe impl Sync for CanvasTypography {}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasUnits(pub i32);
impl CanvasUnits {
    pub const Dips: Self = Self(0);
    pub const Pixels: Self = Self(1);
}
impl windows_core::imp::TypeKind for CanvasUnits {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasUnits {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.CanvasUnits;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.Graphics.Canvas.CanvasUnits");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasVerticalAlignment(pub i32);
impl CanvasVerticalAlignment {
    pub const Top: Self = Self(0);
    pub const Bottom: Self = Self(1);
    pub const Center: Self = Self(2);
}
impl windows_core::imp::TypeKind for CanvasVerticalAlignment {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasVerticalAlignment {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasVerticalAlignment;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasVerticalAlignment",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasVerticalGlyphOrientation(pub i32);
impl CanvasVerticalGlyphOrientation {
    pub const Default: Self = Self(0);
    pub const Stacked: Self = Self(1);
}
impl windows_core::imp::TypeKind for CanvasVerticalGlyphOrientation {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasVerticalGlyphOrientation {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasVerticalGlyphOrientation;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasVerticalGlyphOrientation",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct CanvasWordWrapping(pub i32);
impl CanvasWordWrapping {
    pub const Wrap: Self = Self(0);
    pub const NoWrap: Self = Self(1);
    pub const EmergencyBreak: Self = Self(2);
    pub const WholeWord: Self = Self(3);
    pub const Character: Self = Self(4);
}
impl windows_core::imp::TypeKind for CanvasWordWrapping {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for CanvasWordWrapping {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Microsoft.Graphics.Canvas.Text.CanvasWordWrapping;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Microsoft.Graphics.Canvas.Text.CanvasWordWrapping",
    );
}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct Color {
    pub a: u8,
    pub r: u8,
    pub g: u8,
    pub b: u8,
}
impl windows_core::imp::TypeKind for Color {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for Color {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"struct(Windows.UI.Color;u1;u1;u1;u1)");
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.UI.Color");
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CoreWindow(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    CoreWindow,
    windows_core::IUnknown,
    windows_core::IInspectable,
    ICoreWindow
);
impl windows_core::RuntimeType for CoreWindow {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ICoreWindow>();
}
unsafe impl windows_core::Interface for CoreWindow {
    type Vtable = <ICoreWindow as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ICoreWindow as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for CoreWindow {
    type Target = ICoreWindow;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for CoreWindow {
    const NAME: &'static str = "Windows.UI.Core.CoreWindow";
}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct Direct3DMultisampleDescription {
    pub count: i32,
    pub quality: i32,
}
impl windows_core::imp::TypeKind for Direct3DMultisampleDescription {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for Direct3DMultisampleDescription {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"struct(Windows.Graphics.DirectX.Direct3D11.Direct3DMultisampleDescription;i4;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Windows.Graphics.DirectX.Direct3D11.Direct3DMultisampleDescription",
    );
}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct Direct3DSurfaceDescription {
    pub width: i32,
    pub height: i32,
    pub format: DirectXPixelFormat,
    pub multisample_description: Direct3DMultisampleDescription,
}
impl windows_core::imp::TypeKind for Direct3DSurfaceDescription {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for Direct3DSurfaceDescription {
    const SIGNATURE : windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice (b"struct(Windows.Graphics.DirectX.Direct3D11.Direct3DSurfaceDescription;i4;i4;enum(Windows.Graphics.DirectX.DirectXPixelFormat;i4);struct(Windows.Graphics.DirectX.Direct3D11.Direct3DMultisampleDescription;i4;i4))") ;
    const NAME: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"Windows.Graphics.DirectX.Direct3D11.Direct3DSurfaceDescription",
    );
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct DirectXPixelFormat(pub i32);
impl DirectXPixelFormat {
    pub const Unknown: Self = Self(0);
    pub const R32G32B32A32Typeless: Self = Self(1);
    pub const R32G32B32A32Float: Self = Self(2);
    pub const R32G32B32A32UInt: Self = Self(3);
    pub const R32G32B32A32Int: Self = Self(4);
    pub const R32G32B32Typeless: Self = Self(5);
    pub const R32G32B32Float: Self = Self(6);
    pub const R32G32B32UInt: Self = Self(7);
    pub const R32G32B32Int: Self = Self(8);
    pub const R16G16B16A16Typeless: Self = Self(9);
    pub const R16G16B16A16Float: Self = Self(10);
    pub const R16G16B16A16UIntNormalized: Self = Self(11);
    pub const R16G16B16A16UInt: Self = Self(12);
    pub const R16G16B16A16IntNormalized: Self = Self(13);
    pub const R16G16B16A16Int: Self = Self(14);
    pub const R32G32Typeless: Self = Self(15);
    pub const R32G32Float: Self = Self(16);
    pub const R32G32UInt: Self = Self(17);
    pub const R32G32Int: Self = Self(18);
    pub const R32G8X24Typeless: Self = Self(19);
    pub const D32FloatS8X24UInt: Self = Self(20);
    pub const R32FloatX8X24Typeless: Self = Self(21);
    pub const X32TypelessG8X24UInt: Self = Self(22);
    pub const R10G10B10A2Typeless: Self = Self(23);
    pub const R10G10B10A2UIntNormalized: Self = Self(24);
    pub const R10G10B10A2UInt: Self = Self(25);
    pub const R11G11B10Float: Self = Self(26);
    pub const R8G8B8A8Typeless: Self = Self(27);
    pub const R8G8B8A8UIntNormalized: Self = Self(28);
    pub const R8G8B8A8UIntNormalizedSrgb: Self = Self(29);
    pub const R8G8B8A8UInt: Self = Self(30);
    pub const R8G8B8A8IntNormalized: Self = Self(31);
    pub const R8G8B8A8Int: Self = Self(32);
    pub const R16G16Typeless: Self = Self(33);
    pub const R16G16Float: Self = Self(34);
    pub const R16G16UIntNormalized: Self = Self(35);
    pub const R16G16UInt: Self = Self(36);
    pub const R16G16IntNormalized: Self = Self(37);
    pub const R16G16Int: Self = Self(38);
    pub const R32Typeless: Self = Self(39);
    pub const D32Float: Self = Self(40);
    pub const R32Float: Self = Self(41);
    pub const R32UInt: Self = Self(42);
    pub const R32Int: Self = Self(43);
    pub const R24G8Typeless: Self = Self(44);
    pub const D24UIntNormalizedS8UInt: Self = Self(45);
    pub const R24UIntNormalizedX8Typeless: Self = Self(46);
    pub const X24TypelessG8UInt: Self = Self(47);
    pub const R8G8Typeless: Self = Self(48);
    pub const R8G8UIntNormalized: Self = Self(49);
    pub const R8G8UInt: Self = Self(50);
    pub const R8G8IntNormalized: Self = Self(51);
    pub const R8G8Int: Self = Self(52);
    pub const R16Typeless: Self = Self(53);
    pub const R16Float: Self = Self(54);
    pub const D16UIntNormalized: Self = Self(55);
    pub const R16UIntNormalized: Self = Self(56);
    pub const R16UInt: Self = Self(57);
    pub const R16IntNormalized: Self = Self(58);
    pub const R16Int: Self = Self(59);
    pub const R8Typeless: Self = Self(60);
    pub const R8UIntNormalized: Self = Self(61);
    pub const R8UInt: Self = Self(62);
    pub const R8IntNormalized: Self = Self(63);
    pub const R8Int: Self = Self(64);
    pub const A8UIntNormalized: Self = Self(65);
    pub const R1UIntNormalized: Self = Self(66);
    pub const R9G9B9E5SharedExponent: Self = Self(67);
    pub const R8G8B8G8UIntNormalized: Self = Self(68);
    pub const G8R8G8B8UIntNormalized: Self = Self(69);
    pub const BC1Typeless: Self = Self(70);
    pub const BC1UIntNormalized: Self = Self(71);
    pub const BC1UIntNormalizedSrgb: Self = Self(72);
    pub const BC2Typeless: Self = Self(73);
    pub const BC2UIntNormalized: Self = Self(74);
    pub const BC2UIntNormalizedSrgb: Self = Self(75);
    pub const BC3Typeless: Self = Self(76);
    pub const BC3UIntNormalized: Self = Self(77);
    pub const BC3UIntNormalizedSrgb: Self = Self(78);
    pub const BC4Typeless: Self = Self(79);
    pub const BC4UIntNormalized: Self = Self(80);
    pub const BC4IntNormalized: Self = Self(81);
    pub const BC5Typeless: Self = Self(82);
    pub const BC5UIntNormalized: Self = Self(83);
    pub const BC5IntNormalized: Self = Self(84);
    pub const B5G6R5UIntNormalized: Self = Self(85);
    pub const B5G5R5A1UIntNormalized: Self = Self(86);
    pub const B8G8R8A8UIntNormalized: Self = Self(87);
    pub const B8G8R8X8UIntNormalized: Self = Self(88);
    pub const R10G10B10XRBiasA2UIntNormalized: Self = Self(89);
    pub const B8G8R8A8Typeless: Self = Self(90);
    pub const B8G8R8A8UIntNormalizedSrgb: Self = Self(91);
    pub const B8G8R8X8Typeless: Self = Self(92);
    pub const B8G8R8X8UIntNormalizedSrgb: Self = Self(93);
    pub const BC6HTypeless: Self = Self(94);
    pub const BC6H16UnsignedFloat: Self = Self(95);
    pub const BC6H16Float: Self = Self(96);
    pub const BC7Typeless: Self = Self(97);
    pub const BC7UIntNormalized: Self = Self(98);
    pub const BC7UIntNormalizedSrgb: Self = Self(99);
    pub const Ayuv: Self = Self(100);
    pub const Y410: Self = Self(101);
    pub const Y416: Self = Self(102);
    pub const NV12: Self = Self(103);
    pub const P010: Self = Self(104);
    pub const P016: Self = Self(105);
    pub const Opaque420: Self = Self(106);
    pub const Yuy2: Self = Self(107);
    pub const Y210: Self = Self(108);
    pub const Y216: Self = Self(109);
    pub const NV11: Self = Self(110);
    pub const AI44: Self = Self(111);
    pub const IA44: Self = Self(112);
    pub const P8: Self = Self(113);
    pub const A8P8: Self = Self(114);
    pub const B4G4R4A4UIntNormalized: Self = Self(115);
    pub const P208: Self = Self(130);
    pub const V208: Self = Self(131);
    pub const V408: Self = Self(132);
    pub const SamplerFeedbackMinMipOpaque: Self = Self(189);
    pub const SamplerFeedbackMipRegionUsedOpaque: Self = Self(190);
    pub const A4B4G4R4: Self = Self(191);
}
impl windows_core::imp::TypeKind for DirectXPixelFormat {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for DirectXPixelFormat {
    const SIGNATURE: windows_core::imp::ConstBuffer = windows_core::imp::ConstBuffer::from_slice(
        b"enum(Windows.Graphics.DirectX.DirectXPixelFormat;i4)",
    );
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.Graphics.DirectX.DirectXPixelFormat");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct FontStretch(pub i32);
impl FontStretch {
    pub const Undefined: Self = Self(0);
    pub const UltraCondensed: Self = Self(1);
    pub const ExtraCondensed: Self = Self(2);
    pub const Condensed: Self = Self(3);
    pub const SemiCondensed: Self = Self(4);
    pub const Normal: Self = Self(5);
    pub const SemiExpanded: Self = Self(6);
    pub const Expanded: Self = Self(7);
    pub const ExtraExpanded: Self = Self(8);
    pub const UltraExpanded: Self = Self(9);
}
impl windows_core::imp::TypeKind for FontStretch {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for FontStretch {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"enum(Windows.UI.Text.FontStretch;i4)");
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.UI.Text.FontStretch");
}
#[repr(transparent)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct FontStyle(pub i32);
impl FontStyle {
    pub const Normal: Self = Self(0);
    pub const Oblique: Self = Self(1);
    pub const Italic: Self = Self(2);
}
impl windows_core::imp::TypeKind for FontStyle {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for FontStyle {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"enum(Windows.UI.Text.FontStyle;i4)");
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.UI.Text.FontStyle");
}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct FontWeight {
    pub weight: u16,
}
impl windows_core::imp::TypeKind for FontWeight {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for FontWeight {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"struct(Windows.UI.Text.FontWeight;u2)");
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.UI.Text.FontWeight");
}
windows_core::imp::define_winrt_interface!(
    IBuffer,
    IBuffer_Vtbl,
    0x905a0fe0_bc53_11df_8c49_001e4fc686da
);
windows_core::imp::interface_hierarchy!(
    IBuffer,
    windows_core::IUnknown,
    windows_core::IInspectable
);
#[repr(C)]
pub struct IBuffer_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasActiveLayer,
    ICanvasActiveLayer_Vtbl,
    0x49ecfc58_5e1c_4ee3_8088_542f94e93c60
);
#[repr(C)]
pub struct ICanvasActiveLayer_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasBitmap,
    ICanvasBitmap_Vtbl,
    0xc57532ed_709e_4ac2_86be_a1ec3a7fa8fe
);
impl ICanvasBitmap {
    pub fn SizeInPixels(&self) -> windows_core::Result<BitmapSize> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SizeInPixels)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Size(&self) -> windows_core::Result<Size> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Size)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Bounds(&self) -> windows_core::Result<Rect> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Bounds)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Format(&self) -> windows_core::Result<DirectXPixelFormat> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Format)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn AlphaMode(&self) -> windows_core::Result<CanvasAlphaMode> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AlphaMode)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SaveToFileAsync(
        &self,
        filename: &str,
    ) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SaveToFileAsync)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(filename)),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SaveToFileWithBitmapFileFormatAsync(
        &self,
        filename: &str,
        fileformat: CanvasBitmapFileFormat,
    ) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SaveToFileWithBitmapFileFormatAsync)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(filename)),
                fileformat,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SaveToFileWithBitmapFileFormatAndQualityAsync(
        &self,
        filename: &str,
        fileformat: CanvasBitmapFileFormat,
        quality: f32,
    ) -> windows_core::Result<windows_future::IAsyncAction> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SaveToFileWithBitmapFileFormatAndQualityAsync)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(filename)),
                fileformat,
                quality,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SaveToStreamAsync<P0>(
        &self,
        stream: P0,
        fileformat: CanvasBitmapFileFormat,
    ) -> windows_core::Result<windows_future::IAsyncAction>
    where
        P0: windows_core::Param<IRandomAccessStream>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SaveToStreamAsync)(
                windows_core::Interface::as_raw(self),
                stream.param().abi(),
                fileformat,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SaveToStreamWithQualityAsync<P0>(
        &self,
        stream: P0,
        fileformat: CanvasBitmapFileFormat,
        quality: f32,
    ) -> windows_core::Result<windows_future::IAsyncAction>
    where
        P0: windows_core::Param<IRandomAccessStream>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SaveToStreamWithQualityAsync)(
                windows_core::Interface::as_raw(self),
                stream.param().abi(),
                fileformat,
                quality,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn GetPixelBytes(&self) -> windows_core::Result<windows_core::Array<u8>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).GetPixelBytes)(
                windows_core::Interface::as_raw(self),
                &mut result_size__,
                &mut result__,
            )
            .map(|| windows_core::Array::<u8>::from_raw_parts(result__.cast(), result_size__))
        }
    }
    pub fn GetPixelBytesWithSubrectangle(
        &self,
        left: i32,
        top: i32,
        width: i32,
        height: i32,
    ) -> windows_core::Result<windows_core::Array<u8>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).GetPixelBytesWithSubrectangle)(
                windows_core::Interface::as_raw(self),
                left,
                top,
                width,
                height,
                &mut result_size__,
                &mut result__,
            )
            .map(|| windows_core::Array::<u8>::from_raw_parts(result__.cast(), result_size__))
        }
    }
    pub fn GetPixelBytesWithBuffer<P0>(&self, buffer: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<IBuffer>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).GetPixelBytesWithBuffer)(
                windows_core::Interface::as_raw(self),
                buffer.param().abi(),
            )
            .ok()
        }
    }
    pub fn GetPixelBytesWithBufferAndSubrectangle<P0>(
        &self,
        buffer: P0,
        left: i32,
        top: i32,
        width: i32,
        height: i32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<IBuffer>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).GetPixelBytesWithBufferAndSubrectangle)(
                windows_core::Interface::as_raw(self),
                buffer.param().abi(),
                left,
                top,
                width,
                height,
            )
            .ok()
        }
    }
    pub fn GetPixelColors(&self) -> windows_core::Result<windows_core::Array<Color>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).GetPixelColors)(
                windows_core::Interface::as_raw(self),
                &mut result_size__,
                &mut result__,
            )
            .map(|| windows_core::Array::<Color>::from_raw_parts(result__.cast(), result_size__))
        }
    }
    pub fn GetPixelColorsWithSubrectangle(
        &self,
        left: i32,
        top: i32,
        width: i32,
        height: i32,
    ) -> windows_core::Result<windows_core::Array<Color>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).GetPixelColorsWithSubrectangle)(
                windows_core::Interface::as_raw(self),
                left,
                top,
                width,
                height,
                &mut result_size__,
                &mut result__,
            )
            .map(|| windows_core::Array::<Color>::from_raw_parts(result__.cast(), result_size__))
        }
    }
    pub fn SetPixelBytes(&self, valueelements: &[u8]) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetPixelBytes)(
                windows_core::Interface::as_raw(self),
                valueelements.len().try_into().unwrap(),
                valueelements.as_ptr(),
            )
            .ok()
        }
    }
    pub fn SetPixelBytesWithSubrectangle(
        &self,
        valueelements: &[u8],
        left: i32,
        top: i32,
        width: i32,
        height: i32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetPixelBytesWithSubrectangle)(
                windows_core::Interface::as_raw(self),
                valueelements.len().try_into().unwrap(),
                valueelements.as_ptr(),
                left,
                top,
                width,
                height,
            )
            .ok()
        }
    }
    pub fn SetPixelBytesWithBuffer<P0>(&self, buffer: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<IBuffer>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetPixelBytesWithBuffer)(
                windows_core::Interface::as_raw(self),
                buffer.param().abi(),
            )
            .ok()
        }
    }
    pub fn SetPixelBytesWithBufferAndSubrectangle<P0>(
        &self,
        buffer: P0,
        left: i32,
        top: i32,
        width: i32,
        height: i32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<IBuffer>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetPixelBytesWithBufferAndSubrectangle)(
                windows_core::Interface::as_raw(self),
                buffer.param().abi(),
                left,
                top,
                width,
                height,
            )
            .ok()
        }
    }
    pub fn SetPixelColors(&self, valueelements: &[Color]) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetPixelColors)(
                windows_core::Interface::as_raw(self),
                valueelements.len().try_into().unwrap(),
                valueelements.as_ptr(),
            )
            .ok()
        }
    }
    pub fn SetPixelColorsWithSubrectangle(
        &self,
        valueelements: &[Color],
        left: i32,
        top: i32,
        width: i32,
        height: i32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetPixelColorsWithSubrectangle)(
                windows_core::Interface::as_raw(self),
                valueelements.len().try_into().unwrap(),
                valueelements.as_ptr(),
                left,
                top,
                width,
                height,
            )
            .ok()
        }
    }
    pub fn CopyPixelsFromBitmap<P0>(&self, otherbitmap: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasBitmap>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).CopyPixelsFromBitmap)(
                windows_core::Interface::as_raw(self),
                otherbitmap.param().abi(),
            )
            .ok()
        }
    }
    pub fn CopyPixelsFromBitmapWithDestPoint<P0>(
        &self,
        otherbitmap: P0,
        destx: i32,
        desty: i32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasBitmap>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).CopyPixelsFromBitmapWithDestPoint)(
                windows_core::Interface::as_raw(self),
                otherbitmap.param().abi(),
                destx,
                desty,
            )
            .ok()
        }
    }
    pub fn CopyPixelsFromBitmapWithDestPointAndSourceRect<P0>(
        &self,
        otherbitmap: P0,
        destx: i32,
        desty: i32,
        sourcerectleft: i32,
        sourcerecttop: i32,
        sourcerectwidth: i32,
        sourcerectheight: i32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasBitmap>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).CopyPixelsFromBitmapWithDestPointAndSourceRect)(
                windows_core::Interface::as_raw(self),
                otherbitmap.param().abi(),
                destx,
                desty,
                sourcerectleft,
                sourcerecttop,
                sourcerectwidth,
                sourcerectheight,
            )
            .ok()
        }
    }
}
#[repr(C)]
pub struct ICanvasBitmap_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub SizeInPixels:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut BitmapSize) -> windows_core::HRESULT,
    pub Size: unsafe extern "system" fn(*mut core::ffi::c_void, *mut Size) -> windows_core::HRESULT,
    pub Bounds:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut Rect) -> windows_core::HRESULT,
    pub Format: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut DirectXPixelFormat,
    ) -> windows_core::HRESULT,
    pub AlphaMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasAlphaMode,
    ) -> windows_core::HRESULT,
    pub SaveToFileAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SaveToFileWithBitmapFileFormatAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        CanvasBitmapFileFormat,
        *mut *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub SaveToFileWithBitmapFileFormatAndQualityAsync:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            CanvasBitmapFileFormat,
            f32,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub SaveToStreamAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        CanvasBitmapFileFormat,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SaveToStreamWithQualityAsync: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        CanvasBitmapFileFormat,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetPixelBytes: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut u32,
        *mut *mut u8,
    ) -> windows_core::HRESULT,
    pub GetPixelBytesWithSubrectangle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        i32,
        i32,
        *mut u32,
        *mut *mut u8,
    ) -> windows_core::HRESULT,
    pub GetPixelBytesWithBuffer: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetPixelBytesWithBufferAndSubrectangle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        i32,
        i32,
        i32,
        i32,
    )
        -> windows_core::HRESULT,
    pub GetPixelColors: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut u32,
        *mut *mut Color,
    ) -> windows_core::HRESULT,
    pub GetPixelColorsWithSubrectangle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        i32,
        i32,
        *mut u32,
        *mut *mut Color,
    ) -> windows_core::HRESULT,
    pub SetPixelBytes:
        unsafe extern "system" fn(*mut core::ffi::c_void, u32, *const u8) -> windows_core::HRESULT,
    pub SetPixelBytesWithSubrectangle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        u32,
        *const u8,
        i32,
        i32,
        i32,
        i32,
    ) -> windows_core::HRESULT,
    pub SetPixelBytesWithBuffer: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetPixelBytesWithBufferAndSubrectangle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        i32,
        i32,
        i32,
        i32,
    )
        -> windows_core::HRESULT,
    pub SetPixelColors: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        u32,
        *const Color,
    ) -> windows_core::HRESULT,
    pub SetPixelColorsWithSubrectangle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        u32,
        *const Color,
        i32,
        i32,
        i32,
        i32,
    ) -> windows_core::HRESULT,
    pub CopyPixelsFromBitmap: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CopyPixelsFromBitmapWithDestPoint: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        i32,
        i32,
    ) -> windows_core::HRESULT,
    pub CopyPixelsFromBitmapWithDestPointAndSourceRect:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            i32,
            i32,
            i32,
            i32,
            i32,
            i32,
        ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasBitmapStatics,
    ICanvasBitmapStatics_Vtbl,
    0xc8948dea_a41d_4cc2_af9a_fdde01b606dc
);
#[repr(C)]
pub struct ICanvasBitmapStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateFromDirect3D11Surface: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromDirect3D11SurfaceWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromDirect3D11SurfaceWithDpiAndAlpha:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            CanvasAlphaMode,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub CreateFromBytes: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        u32,
        *const u8,
        i32,
        i32,
        DirectXPixelFormat,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromBytesWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        u32,
        *const u8,
        i32,
        i32,
        DirectXPixelFormat,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromBytesWithDpiAndAlpha: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        u32,
        *const u8,
        i32,
        i32,
        DirectXPixelFormat,
        f32,
        CanvasAlphaMode,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromBytesWithBuffer: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        i32,
        i32,
        DirectXPixelFormat,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromBytesWithBufferAndDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        i32,
        i32,
        DirectXPixelFormat,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromBytesWithBufferAndDpiAndAlpha: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        i32,
        i32,
        DirectXPixelFormat,
        f32,
        CanvasAlphaMode,
        *mut *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub CreateFromColors: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        u32,
        *const Color,
        i32,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromColorsWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        u32,
        *const Color,
        i32,
        i32,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromColorsWithDpiAndAlpha: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        u32,
        *const Color,
        i32,
        i32,
        f32,
        CanvasAlphaMode,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromSoftwareBitmap: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromHstring: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromHstringWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromHstringWithDpiAndAlpha: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        CanvasAlphaMode,
        *mut *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub LoadAsyncFromUri: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromUriWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromUriWithDpiAndAlpha: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        CanvasAlphaMode,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromStream: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromStreamWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LoadAsyncFromStreamWithDpiAndAlpha: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        CanvasAlphaMode,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasBrush,
    ICanvasBrush_Vtbl,
    0xf5d58591_c803_41b4_878e_79d92ab13295
);
windows_core::imp::interface_hierarchy!(
    ICanvasBrush,
    windows_core::IUnknown,
    windows_core::IInspectable
);
#[repr(C)]
pub struct ICanvasBrush_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasCachedGeometry,
    ICanvasCachedGeometry_Vtbl,
    0xba6cb114_e1a1_448d_ab7c_8d2b92674119
);
#[repr(C)]
pub struct ICanvasCachedGeometry_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasDevice,
    ICanvasDevice_Vtbl,
    0xa27f0b5d_ec2c_4d4f_948f_0aa1e95e33e6
);
impl ICanvasDevice {
    pub fn ForceSoftwareRenderer(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).ForceSoftwareRenderer)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn MaximumBitmapSizeInPixels(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).MaximumBitmapSizeInPixels)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn IsPixelFormatSupported(
        &self,
        pixelformat: DirectXPixelFormat,
    ) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).IsPixelFormatSupported)(
                windows_core::Interface::as_raw(self),
                pixelformat,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn IsBufferPrecisionSupported(
        &self,
        bufferprecision: CanvasBufferPrecision,
    ) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).IsBufferPrecisionSupported)(
                windows_core::Interface::as_raw(self),
                bufferprecision,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn MaximumCacheSize(&self) -> windows_core::Result<u64> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).MaximumCacheSize)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetMaximumCacheSize(&self, value: u64) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetMaximumCacheSize)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LowPriority(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LowPriority)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLowPriority(&self, value: bool) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLowPriority)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn DeviceLost<F>(&self, value: F) -> windows_core::Result<windows_core::EventRevoker>
    where
        F: Fn(windows_core::Ref<CanvasDevice>, windows_core::Ref<windows_core::IInspectable>)
            + Send
            + Sync
            + 'static,
    {
        let value: TypedEventHandler<CanvasDevice, windows_core::IInspectable> = {
            let com = windows_core::imp::DelegateBox::<
                TypedEventHandler<CanvasDevice, windows_core::IInspectable>,
                F,
            >::new(
                &TypedEventHandlerBox::<CanvasDevice, windows_core::IInspectable, F>::VTABLE,
                value,
            );
            unsafe { core::mem::transmute(windows_core::imp::box_new(com)) }
        };
        unsafe {
            let mut result__ = core::mem::zeroed();
            let token__ = (windows_core::Interface::vtable(self).DeviceLost)(
                windows_core::Interface::as_raw(self),
                windows_core::Interface::as_raw(&value),
                &mut result__,
            )
            .map(|| result__)?;
            Ok(windows_core::EventRevoker::new(
                self.clone(),
                token__,
                windows_core::Interface::vtable(self).RemoveDeviceLost,
            ))
        }
    }
    pub fn IsDeviceLost(&self, hresult: i32) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).IsDeviceLost)(
                windows_core::Interface::as_raw(self),
                hresult,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn RaiseDeviceLost(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).RaiseDeviceLost)(
                windows_core::Interface::as_raw(self),
            )
            .ok()
        }
    }
    pub fn Lock(&self) -> windows_core::Result<CanvasLock> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Lock)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn IsDeviceLost2(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).IsDeviceLost2)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetDeviceLostReason(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetDeviceLostReason)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
}
#[repr(C)]
pub struct ICanvasDevice_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub ForceSoftwareRenderer:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub MaximumBitmapSizeInPixels:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub IsPixelFormatSupported: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        DirectXPixelFormat,
        *mut bool,
    ) -> windows_core::HRESULT,
    pub IsBufferPrecisionSupported: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasBufferPrecision,
        *mut bool,
    ) -> windows_core::HRESULT,
    pub MaximumCacheSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut u64) -> windows_core::HRESULT,
    pub SetMaximumCacheSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, u64) -> windows_core::HRESULT,
    pub LowPriority:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub SetLowPriority:
        unsafe extern "system" fn(*mut core::ffi::c_void, bool) -> windows_core::HRESULT,
    pub DeviceLost: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut i64,
    ) -> windows_core::HRESULT,
    pub RemoveDeviceLost:
        unsafe extern "system" fn(*mut core::ffi::c_void, i64) -> windows_core::HRESULT,
    pub IsDeviceLost:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut bool) -> windows_core::HRESULT,
    pub RaiseDeviceLost: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
    pub Lock: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub IsDeviceLost2:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub GetDeviceLostReason:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasDeviceFactory,
    ICanvasDeviceFactory_Vtbl,
    0xe2c2bf21_5418_43b9_a2da_539e287c790f
);
#[repr(C)]
pub struct ICanvasDeviceFactory_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateWithForceSoftwareRendererOption: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        bool,
        *mut *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasDeviceStatics,
    ICanvasDeviceStatics_Vtbl,
    0x9b6e2b27_cd07_421a_8f69_0ae8a787fe8c
);
#[repr(C)]
pub struct ICanvasDeviceStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateFromDirect3D11Device: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetSharedDevice: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetSharedDeviceWithForceSoftwareRenderer:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            bool,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub SetDebugLevel: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasDebugLevel,
    ) -> windows_core::HRESULT,
    pub DebugLevel: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasDebugLevel,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasDrawingSession,
    ICanvasDrawingSession_Vtbl,
    0xf60afd09_e623_4be0_b750_578aa920b1db
);
impl ICanvasDrawingSession {
    pub fn Clear(&self, color: Color) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).Clear)(
                windows_core::Interface::as_raw(self),
                color,
            )
            .ok()
        }
    }
    pub fn ClearHdr(&self, color: windows_numerics::Vector4) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).ClearHdr)(
                windows_core::Interface::as_raw(self),
                color,
            )
            .ok()
        }
    }
    pub fn Flush(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).Flush)(windows_core::Interface::as_raw(self))
                .ok()
        }
    }
    pub fn DrawImageAtOrigin<P0>(&self, image: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageAtOrigin)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawImageAtOffset<P0>(
        &self,
        image: P0,
        offset: windows_numerics::Vector2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageAtOffset)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                offset,
            )
            .ok()
        }
    }
    pub fn DrawImageAtCoords<P0>(&self, image: P0, x: f32, y: f32) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageAtCoords)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                x,
                y,
            )
            .ok()
        }
    }
    pub fn DrawImageToRect<P0>(
        &self,
        bitmap: P0,
        destinationrectangle: Rect,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasBitmap>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageToRect)(
                windows_core::Interface::as_raw(self),
                bitmap.param().abi(),
                destinationrectangle,
            )
            .ok()
        }
    }
    pub fn DrawImageAtOffsetWithSourceRect<P0>(
        &self,
        image: P0,
        offset: windows_numerics::Vector2,
        sourcerectangle: Rect,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageAtOffsetWithSourceRect)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                offset,
                sourcerectangle,
            )
            .ok()
        }
    }
    pub fn DrawImageAtCoordsWithSourceRect<P0>(
        &self,
        image: P0,
        x: f32,
        y: f32,
        sourcerectangle: Rect,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageAtCoordsWithSourceRect)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                x,
                y,
                sourcerectangle,
            )
            .ok()
        }
    }
    pub fn DrawImageToRectWithSourceRect<P0>(
        &self,
        image: P0,
        destinationrectangle: Rect,
        sourcerectangle: Rect,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageToRectWithSourceRect)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                destinationrectangle,
                sourcerectangle,
            )
            .ok()
        }
    }
    pub fn DrawImageAtOffsetWithSourceRectAndOpacity<P0>(
        &self,
        image: P0,
        offset: windows_numerics::Vector2,
        sourcerectangle: Rect,
        opacity: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageAtOffsetWithSourceRectAndOpacity)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                offset,
                sourcerectangle,
                opacity,
            )
            .ok()
        }
    }
    pub fn DrawImageAtCoordsWithSourceRectAndOpacity<P0>(
        &self,
        image: P0,
        x: f32,
        y: f32,
        sourcerectangle: Rect,
        opacity: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageAtCoordsWithSourceRectAndOpacity)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                x,
                y,
                sourcerectangle,
                opacity,
            )
            .ok()
        }
    }
    pub fn DrawImageToRectWithSourceRectAndOpacity<P0>(
        &self,
        image: P0,
        destinationrectangle: Rect,
        sourcerectangle: Rect,
        opacity: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawImageToRectWithSourceRectAndOpacity)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                destinationrectangle,
                sourcerectangle,
                opacity,
            )
            .ok()
        }
    }
    pub fn DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolation<P0>(
        &self,
        image: P0,
        offset: windows_numerics::Vector2,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolation)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                offset,
                sourcerectangle,
                opacity,
                interpolation,
            )
            .ok()
        }
    }
    pub fn DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolation<P0>(
        &self,
        image: P0,
        x: f32,
        y: f32,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolation)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                x,
                y,
                sourcerectangle,
                opacity,
                interpolation,
            )
            .ok()
        }
    }
    pub fn DrawImageToRectWithSourceRectAndOpacityAndInterpolation<P0>(
        &self,
        image: P0,
        destinationrectangle: Rect,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageToRectWithSourceRectAndOpacityAndInterpolation)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                destinationrectangle,
                sourcerectangle,
                opacity,
                interpolation,
            )
            .ok()
        }
    }
    pub fn DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolationAndComposite<P0>(
        &self,
        image: P0,
        offset: windows_numerics::Vector2,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
        composite: CanvasComposite,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolationAndComposite)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                offset,
                sourcerectangle,
                opacity,
                interpolation,
                composite,
            )
            .ok()
        }
    }
    pub fn DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolationAndComposite<P0>(
        &self,
        image: P0,
        x: f32,
        y: f32,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
        composite: CanvasComposite,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolationAndComposite)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                x,
                y,
                sourcerectangle,
                opacity,
                interpolation,
                composite,
            )
            .ok()
        }
    }
    pub fn DrawImageToRectWithSourceRectAndOpacityAndInterpolationAndComposite<P0>(
        &self,
        image: P0,
        destinationrectangle: Rect,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
        composite: CanvasComposite,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasImage>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageToRectWithSourceRectAndOpacityAndInterpolationAndComposite)(
                windows_core::Interface::as_raw(self),
                image.param().abi(),
                destinationrectangle,
                sourcerectangle,
                opacity,
                interpolation,
                composite,
            )
            .ok()
        }
    }
    pub fn DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolationAndPerspective<P0>(
        &self,
        bitmap: P0,
        offset: windows_numerics::Vector2,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
        perspective: windows_numerics::Matrix4x4,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasBitmap>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolationAndPerspective)(
                windows_core::Interface::as_raw(self),
                bitmap.param().abi(),
                offset,
                sourcerectangle,
                opacity,
                interpolation,
                perspective,
            )
            .ok()
        }
    }
    pub fn DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolationAndPerspective<P0>(
        &self,
        bitmap: P0,
        x: f32,
        y: f32,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
        perspective: windows_numerics::Matrix4x4,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasBitmap>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolationAndPerspective)(
                windows_core::Interface::as_raw(self),
                bitmap.param().abi(),
                x,
                y,
                sourcerectangle,
                opacity,
                interpolation,
                perspective,
            )
            .ok()
        }
    }
    pub fn DrawImageToRectWithSourceRectAndOpacityAndInterpolationAndPerspective<P0>(
        &self,
        bitmap: P0,
        destinationrectangle: Rect,
        sourcerectangle: Rect,
        opacity: f32,
        interpolation: CanvasImageInterpolation,
        perspective: windows_numerics::Matrix4x4,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasBitmap>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawImageToRectWithSourceRectAndOpacityAndInterpolationAndPerspective)(
                windows_core::Interface::as_raw(self),
                bitmap.param().abi(),
                destinationrectangle,
                sourcerectangle,
                opacity,
                interpolation,
                perspective,
            )
            .ok()
        }
    }
    pub fn DrawLineWithBrush<P2>(
        &self,
        point0: windows_numerics::Vector2,
        point1: windows_numerics::Vector2,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineWithBrush)(
                windows_core::Interface::as_raw(self),
                point0,
                point1,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawLineAtCoordsWithBrush<P4>(
        &self,
        x0: f32,
        y0: f32,
        x1: f32,
        y1: f32,
        brush: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x0,
                y0,
                x1,
                y1,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawLineWithColor(
        &self,
        point0: windows_numerics::Vector2,
        point1: windows_numerics::Vector2,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineWithColor)(
                windows_core::Interface::as_raw(self),
                point0,
                point1,
                color,
            )
            .ok()
        }
    }
    pub fn DrawLineAtCoordsWithColor(
        &self,
        x0: f32,
        y0: f32,
        x1: f32,
        y1: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x0,
                y0,
                x1,
                y1,
                color,
            )
            .ok()
        }
    }
    pub fn DrawLineWithBrushAndStrokeWidth<P2>(
        &self,
        point0: windows_numerics::Vector2,
        point1: windows_numerics::Vector2,
        brush: P2,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                point0,
                point1,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawLineAtCoordsWithBrushAndStrokeWidth<P4>(
        &self,
        x0: f32,
        y0: f32,
        x1: f32,
        y1: f32,
        brush: P4,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineAtCoordsWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x0,
                y0,
                x1,
                y1,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawLineWithColorAndStrokeWidth(
        &self,
        point0: windows_numerics::Vector2,
        point1: windows_numerics::Vector2,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                point0,
                point1,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawLineAtCoordsWithColorAndStrokeWidth(
        &self,
        x0: f32,
        y0: f32,
        x1: f32,
        y1: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineAtCoordsWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x0,
                y0,
                x1,
                y1,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawLineWithBrushAndStrokeWidthAndStrokeStyle<P2, P4>(
        &self,
        point0: windows_numerics::Vector2,
        point1: windows_numerics::Vector2,
        brush: P2,
        strokewidth: f32,
        strokestyle: P4,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
        P4: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                point0,
                point1,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawLineAtCoordsWithBrushAndStrokeWidthAndStrokeStyle<P4, P6>(
        &self,
        x0: f32,
        y0: f32,
        x1: f32,
        y1: f32,
        brush: P4,
        strokewidth: f32,
        strokestyle: P6,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
        P6: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawLineAtCoordsWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x0,
                y0,
                x1,
                y1,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawLineWithColorAndStrokeWidthAndStrokeStyle<P4>(
        &self,
        point0: windows_numerics::Vector2,
        point1: windows_numerics::Vector2,
        color: Color,
        strokewidth: f32,
        strokestyle: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawLineWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                point0,
                point1,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawLineAtCoordsWithColorAndStrokeWidthAndStrokeStyle<P6>(
        &self,
        x0: f32,
        y0: f32,
        x1: f32,
        y1: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P6,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawLineAtCoordsWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x0,
                y0,
                x1,
                y1,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRectangleWithBrush<P1>(&self, rect: Rect, brush: P1) -> windows_core::Result<()>
    where
        P1: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleWithBrush)(
                windows_core::Interface::as_raw(self),
                rect,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRectangleAtCoordsWithBrush<P4>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        brush: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRectangleWithColor(&self, rect: Rect, color: Color) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleWithColor)(
                windows_core::Interface::as_raw(self),
                rect,
                color,
            )
            .ok()
        }
    }
    pub fn DrawRectangleAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                color,
            )
            .ok()
        }
    }
    pub fn DrawRectangleWithBrushAndStrokeWidth<P1>(
        &self,
        rect: Rect,
        brush: P1,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P1: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                rect,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRectangleAtCoordsWithBrushAndStrokeWidth<P4>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        brush: P4,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleAtCoordsWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRectangleWithColorAndStrokeWidth(
        &self,
        rect: Rect,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                rect,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRectangleAtCoordsWithColorAndStrokeWidth(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRectangleAtCoordsWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRectangleWithBrushAndStrokeWidthAndStrokeStyle<P1, P3>(
        &self,
        rect: Rect,
        brush: P1,
        strokewidth: f32,
        strokestyle: P3,
    ) -> windows_core::Result<()>
    where
        P1: windows_core::Param<ICanvasBrush>,
        P3: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRectangleWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                rect,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRectangleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle<P4, P6>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        brush: P4,
        strokewidth: f32,
        strokestyle: P6,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
        P6: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRectangleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRectangleWithColorAndStrokeWidthAndStrokeStyle<P3>(
        &self,
        rect: Rect,
        color: Color,
        strokewidth: f32,
        strokestyle: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRectangleWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                rect,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRectangleAtCoordsWithColorAndStrokeWidthAndStrokeStyle<P6>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P6,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRectangleAtCoordsWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillRectangleWithBrush<P1>(&self, rect: Rect, brush: P1) -> windows_core::Result<()>
    where
        P1: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillRectangleWithBrush)(
                windows_core::Interface::as_raw(self),
                rect,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillRectangleAtCoordsWithBrush<P4>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        brush: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillRectangleAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillRectangleWithColor(&self, rect: Rect, color: Color) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillRectangleWithColor)(
                windows_core::Interface::as_raw(self),
                rect,
                color,
            )
            .ok()
        }
    }
    pub fn FillRectangleAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillRectangleAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                color,
            )
            .ok()
        }
    }
    pub fn FillRectangleWithBrushAndOpacityBrush<P1, P2>(
        &self,
        rect: Rect,
        brush: P1,
        opacitybrush: P2,
    ) -> windows_core::Result<()>
    where
        P1: windows_core::Param<ICanvasBrush>,
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillRectangleWithBrushAndOpacityBrush)(
                windows_core::Interface::as_raw(self),
                rect,
                brush.param().abi(),
                opacitybrush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillRectangleAtCoordsWithBrushAndOpacityBrush<P4, P5>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        brush: P4,
        opacitybrush: P5,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
        P5: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillRectangleAtCoordsWithBrushAndOpacityBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                brush.param().abi(),
                opacitybrush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleWithBrush<P3>(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRoundedRectangleWithBrush)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleAtCoordsWithBrush<P6>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P6,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRoundedRectangleAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleWithColor(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRoundedRectangleWithColor)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRoundedRectangleAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleWithBrushAndStrokeWidth<P3>(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRoundedRectangleWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleAtCoordsWithBrushAndStrokeWidth<P6>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P6,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRoundedRectangleAtCoordsWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleWithColorAndStrokeWidth(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawRoundedRectangleWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleAtCoordsWithColorAndStrokeWidth(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRoundedRectangleAtCoordsWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleWithBrushAndStrokeWidthAndStrokeStyle<P3, P5>(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRoundedRectangleWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle<P6, P8>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P6,
        strokewidth: f32,
        strokestyle: P8,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<ICanvasBrush>,
        P8: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRoundedRectangleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleWithColorAndStrokeWidthAndStrokeStyle<P5>(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRoundedRectangleWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawRoundedRectangleAtCoordsWithColorAndStrokeWidthAndStrokeStyle<P8>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P8,
    ) -> windows_core::Result<()>
    where
        P8: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawRoundedRectangleAtCoordsWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillRoundedRectangleWithBrush<P3>(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillRoundedRectangleWithBrush)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillRoundedRectangleAtCoordsWithBrush<P6>(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P6,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillRoundedRectangleAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillRoundedRectangleWithColor(
        &self,
        rect: Rect,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillRoundedRectangleWithColor)(
                windows_core::Interface::as_raw(self),
                rect,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn FillRoundedRectangleAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillRoundedRectangleAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                w,
                h,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn DrawEllipseWithBrush<P3>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseWithBrush)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawEllipseAtCoordsWithBrush<P4>(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawEllipseWithColor(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseWithColor)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn DrawEllipseAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn DrawEllipseWithBrushAndStrokeWidth<P3>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radiusx,
                radiusy,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawEllipseAtCoordsWithBrushAndStrokeWidth<P4>(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P4,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseAtCoordsWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawEllipseWithColorAndStrokeWidth(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radiusx,
                radiusy,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawEllipseAtCoordsWithColorAndStrokeWidth(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawEllipseAtCoordsWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawEllipseWithBrushAndStrokeWidthAndStrokeStyle<P3, P5>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable (self) . DrawEllipseWithBrushAndStrokeWidthAndStrokeStyle) (windows_core::Interface::as_raw (self) , centerpoint , radiusx , radiusy , brush . param () . abi () , strokewidth , strokestyle . param () . abi () ,) . ok ()
        }
    }
    pub fn DrawEllipseAtCoordsWithBrushAndStrokeWidthAndStrokeStyle<P4, P6>(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P4,
        strokewidth: f32,
        strokestyle: P6,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
        P6: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawEllipseAtCoordsWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawEllipseWithColorAndStrokeWidthAndStrokeStyle<P5>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable (self) . DrawEllipseWithColorAndStrokeWidthAndStrokeStyle) (windows_core::Interface::as_raw (self) , centerpoint , radiusx , radiusy , color , strokewidth , strokestyle . param () . abi () ,) . ok ()
        }
    }
    pub fn DrawEllipseAtCoordsWithColorAndStrokeWidthAndStrokeStyle<P6>(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P6,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawEllipseAtCoordsWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillEllipseWithBrush<P3>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillEllipseWithBrush)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillEllipseAtCoordsWithBrush<P4>(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        brush: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillEllipseAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillEllipseWithColor(
        &self,
        centerpoint: windows_numerics::Vector2,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillEllipseWithColor)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn FillEllipseAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        radiusx: f32,
        radiusy: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillEllipseAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radiusx,
                radiusy,
                color,
            )
            .ok()
        }
    }
    pub fn DrawCircleWithBrush<P2>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleWithBrush)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCircleAtCoordsWithBrush<P3>(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCircleWithColor(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleWithColor)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                color,
            )
            .ok()
        }
    }
    pub fn DrawCircleAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                color,
            )
            .ok()
        }
    }
    pub fn DrawCircleWithBrushAndStrokeWidth<P2>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        brush: P2,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawCircleAtCoordsWithBrushAndStrokeWidth<P3>(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        brush: P3,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleAtCoordsWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawCircleWithColorAndStrokeWidth(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawCircleAtCoordsWithColorAndStrokeWidth(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleAtCoordsWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawCircleWithBrushAndStrokeWidthAndStrokeStyle<P2, P4>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        brush: P2,
        strokewidth: f32,
        strokestyle: P4,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
        P4: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCircleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle<P3, P5>(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        brush: P3,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawCircleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCircleWithColorAndStrokeWidthAndStrokeStyle<P4>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCircleWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCircleAtCoordsWithColorAndStrokeWidthAndStrokeStyle<P5>(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawCircleAtCoordsWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillCircleWithBrush<P2>(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillCircleWithBrush)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillCircleAtCoordsWithBrush<P3>(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillCircleAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillCircleWithColor(
        &self,
        centerpoint: windows_numerics::Vector2,
        radius: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillCircleWithColor)(
                windows_core::Interface::as_raw(self),
                centerpoint,
                radius,
                color,
            )
            .ok()
        }
    }
    pub fn FillCircleAtCoordsWithColor(
        &self,
        x: f32,
        y: f32,
        radius: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).FillCircleAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                radius,
                color,
            )
            .ok()
        }
    }
    pub fn DrawTextAtPointWithColor(
        &self,
        text: &str,
        point: windows_numerics::Vector2,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtPointWithColor)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                point,
                color,
            )
            .ok()
        }
    }
    pub fn DrawTextAtPointCoordsWithColor(
        &self,
        text: &str,
        x: f32,
        y: f32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtPointCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                x,
                y,
                color,
            )
            .ok()
        }
    }
    pub fn DrawTextAtPointWithBrushAndFormat<P2, P3>(
        &self,
        text: &str,
        point: windows_numerics::Vector2,
        brush: P2,
        format: P3,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
        P3: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtPointWithBrushAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                point,
                brush.param().abi(),
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextAtRectWithBrushAndFormat<P2, P3>(
        &self,
        text: &str,
        rectangle: Rect,
        brush: P2,
        format: P3,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
        P3: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtRectWithBrushAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                rectangle,
                brush.param().abi(),
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextAtPointCoordsWithBrushAndFormat<P3, P4>(
        &self,
        text: &str,
        x: f32,
        y: f32,
        brush: P3,
        format: P4,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<ICanvasBrush>,
        P4: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtPointCoordsWithBrushAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                x,
                y,
                brush.param().abi(),
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextAtRectCoordsWithBrushAndFormat<P5, P6>(
        &self,
        text: &str,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        brush: P5,
        format: P6,
    ) -> windows_core::Result<()>
    where
        P5: windows_core::Param<ICanvasBrush>,
        P6: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtRectCoordsWithBrushAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                x,
                y,
                w,
                h,
                brush.param().abi(),
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextAtPointWithColorAndFormat<P3>(
        &self,
        text: &str,
        point: windows_numerics::Vector2,
        color: Color,
        format: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtPointWithColorAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                point,
                color,
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextAtRectWithColorAndFormat<P3>(
        &self,
        text: &str,
        rectangle: Rect,
        color: Color,
        format: P3,
    ) -> windows_core::Result<()>
    where
        P3: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtRectWithColorAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                rectangle,
                color,
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextAtPointCoordsWithColorAndFormat<P4>(
        &self,
        text: &str,
        x: f32,
        y: f32,
        color: Color,
        format: P4,
    ) -> windows_core::Result<()>
    where
        P4: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtPointCoordsWithColorAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                x,
                y,
                color,
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextAtRectCoordsWithColorAndFormat<P6>(
        &self,
        text: &str,
        x: f32,
        y: f32,
        w: f32,
        h: f32,
        color: Color,
        format: P6,
    ) -> windows_core::Result<()>
    where
        P6: windows_core::Param<CanvasTextFormat>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextAtRectCoordsWithColorAndFormat)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(text)),
                x,
                y,
                w,
                h,
                color,
                format.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryWithBrush<P0, P2>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryWithColor<P0>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                color,
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtCoordsWithBrush<P0, P3>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtCoordsWithColor<P0>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                color,
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtOriginWithBrush<P0, P1>(
        &self,
        geometry: P0,
        brush: P1,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P1: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtOriginWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtOriginWithColor<P0>(
        &self,
        geometry: P0,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtOriginWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                color,
            )
            .ok()
        }
    }
    pub fn DrawGeometryWithBrushAndStrokeWidth<P0, P2>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        brush: P2,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawGeometryWithColorAndStrokeWidth<P0>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtCoordsWithBrushAndStrokeWidth<P0, P3>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        brush: P3,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtCoordsWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtCoordsWithColorAndStrokeWidth<P0>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtCoordsWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtOriginWithBrushAndStrokeWidth<P0, P1>(
        &self,
        geometry: P0,
        brush: P1,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P1: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtOriginWithBrushAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                brush.param().abi(),
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtOriginWithColorAndStrokeWidth<P0>(
        &self,
        geometry: P0,
        color: Color,
        strokewidth: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGeometryAtOriginWithColorAndStrokeWidth)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                color,
                strokewidth,
            )
            .ok()
        }
    }
    pub fn DrawGeometryWithBrushAndStrokeWidthAndStrokeStyle<P0, P2, P4>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        brush: P2,
        strokewidth: f32,
        strokestyle: P4,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P2: windows_core::Param<ICanvasBrush>,
        P4: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawGeometryWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryWithColorAndStrokeWidthAndStrokeStyle<P0, P4>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        color: Color,
        strokewidth: f32,
        strokestyle: P4,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P4: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawGeometryWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtCoordsWithBrushAndStrokeWidthAndStrokeStyle<P0, P3, P5>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        brush: P3,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P3: windows_core::Param<ICanvasBrush>,
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawGeometryAtCoordsWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtCoordsWithColorAndStrokeWidthAndStrokeStyle<P0, P5>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        color: Color,
        strokewidth: f32,
        strokestyle: P5,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P5: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawGeometryAtCoordsWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtOriginWithBrushAndStrokeWidthAndStrokeStyle<P0, P1, P3>(
        &self,
        geometry: P0,
        brush: P1,
        strokewidth: f32,
        strokestyle: P3,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P1: windows_core::Param<ICanvasBrush>,
        P3: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawGeometryAtOriginWithBrushAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                brush.param().abi(),
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGeometryAtOriginWithColorAndStrokeWidthAndStrokeStyle<P0, P3>(
        &self,
        geometry: P0,
        color: Color,
        strokewidth: f32,
        strokestyle: P3,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P3: windows_core::Param<CanvasStrokeStyle>,
    {
        unsafe {
            (windows_core::Interface::vtable(self)
                .DrawGeometryAtOriginWithColorAndStrokeWidthAndStrokeStyle)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                color,
                strokewidth,
                strokestyle.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillGeometryWithBrush<P0, P2>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillGeometryWithBrushAndOpacityBrush<P0, P2, P3>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        brush: P2,
        opacitybrush: P3,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P2: windows_core::Param<ICanvasBrush>,
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryWithBrushAndOpacityBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                brush.param().abi(),
                opacitybrush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillGeometryWithColor<P0>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                color,
            )
            .ok()
        }
    }
    pub fn FillGeometryAtCoordsWithBrush<P0, P3>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillGeometryAtCoordsWithBrushAndOpacityBrush<P0, P3, P4>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        brush: P3,
        opacitybrush: P4,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P3: windows_core::Param<ICanvasBrush>,
        P4: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryAtCoordsWithBrushAndOpacityBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                brush.param().abi(),
                opacitybrush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillGeometryAtCoordsWithColor<P0>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                color,
            )
            .ok()
        }
    }
    pub fn FillGeometryAtOriginWithBrush<P0, P1>(
        &self,
        geometry: P0,
        brush: P1,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P1: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryAtOriginWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillGeometryAtOriginWithBrushAndOpacityBrush<P0, P1, P2>(
        &self,
        geometry: P0,
        brush: P1,
        opacitybrush: P2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
        P1: windows_core::Param<ICanvasBrush>,
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryAtOriginWithBrushAndOpacityBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                brush.param().abi(),
                opacitybrush.param().abi(),
            )
            .ok()
        }
    }
    pub fn FillGeometryAtOriginWithColor<P0>(
        &self,
        geometry: P0,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).FillGeometryAtOriginWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                color,
            )
            .ok()
        }
    }
    pub fn DrawCachedGeometryWithBrush<P0, P2>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasCachedGeometry>,
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCachedGeometryWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCachedGeometryWithColor<P0>(
        &self,
        geometry: P0,
        offset: windows_numerics::Vector2,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasCachedGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCachedGeometryWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                offset,
                color,
            )
            .ok()
        }
    }
    pub fn DrawCachedGeometryAtCoordsWithBrush<P0, P3>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasCachedGeometry>,
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCachedGeometryAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCachedGeometryAtCoordsWithColor<P0>(
        &self,
        geometry: P0,
        x: f32,
        y: f32,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasCachedGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCachedGeometryAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                x,
                y,
                color,
            )
            .ok()
        }
    }
    pub fn DrawCachedGeometryAtOriginWithBrush<P0, P1>(
        &self,
        geometry: P0,
        brush: P1,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasCachedGeometry>,
        P1: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCachedGeometryAtOriginWithBrush)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawCachedGeometryAtOriginWithColor<P0>(
        &self,
        geometry: P0,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasCachedGeometry>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawCachedGeometryAtOriginWithColor)(
                windows_core::Interface::as_raw(self),
                geometry.param().abi(),
                color,
            )
            .ok()
        }
    }
    pub fn DrawTextLayoutWithBrush<P0, P2>(
        &self,
        textlayout: P0,
        point: windows_numerics::Vector2,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasTextLayout>,
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextLayoutWithBrush)(
                windows_core::Interface::as_raw(self),
                textlayout.param().abi(),
                point,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextLayoutAtCoordsWithBrush<P0, P3>(
        &self,
        textlayout: P0,
        x: f32,
        y: f32,
        brush: P3,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasTextLayout>,
        P3: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextLayoutAtCoordsWithBrush)(
                windows_core::Interface::as_raw(self),
                textlayout.param().abi(),
                x,
                y,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawTextLayoutWithColor<P0>(
        &self,
        textlayout: P0,
        point: windows_numerics::Vector2,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasTextLayout>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextLayoutWithColor)(
                windows_core::Interface::as_raw(self),
                textlayout.param().abi(),
                point,
                color,
            )
            .ok()
        }
    }
    pub fn DrawTextLayoutAtCoordsWithColor<P0>(
        &self,
        textlayout: P0,
        x: f32,
        y: f32,
        color: Color,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasTextLayout>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawTextLayoutAtCoordsWithColor)(
                windows_core::Interface::as_raw(self),
                textlayout.param().abi(),
                x,
                y,
                color,
            )
            .ok()
        }
    }
    pub fn DrawGradientMeshAtOrigin<P0>(&self, gradientmesh: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGradientMesh>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGradientMeshAtOrigin)(
                windows_core::Interface::as_raw(self),
                gradientmesh.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGradientMesh<P0>(
        &self,
        gradientmesh: P0,
        point: windows_numerics::Vector2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGradientMesh>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGradientMesh)(
                windows_core::Interface::as_raw(self),
                gradientmesh.param().abi(),
                point,
            )
            .ok()
        }
    }
    pub fn DrawGradientMeshAtCoords<P0>(
        &self,
        gradientmesh: P0,
        x: f32,
        y: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasGradientMesh>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGradientMeshAtCoords)(
                windows_core::Interface::as_raw(self),
                gradientmesh.param().abi(),
                x,
                y,
            )
            .ok()
        }
    }
    pub fn DrawSvgAtOrigin<P0>(
        &self,
        svgdocument: P0,
        viewportsize: Size,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasSvgDocument>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawSvgAtOrigin)(
                windows_core::Interface::as_raw(self),
                svgdocument.param().abi(),
                viewportsize,
            )
            .ok()
        }
    }
    pub fn DrawSvgAtPoint<P0>(
        &self,
        svgdocument: P0,
        viewportsize: Size,
        point: windows_numerics::Vector2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasSvgDocument>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawSvgAtPoint)(
                windows_core::Interface::as_raw(self),
                svgdocument.param().abi(),
                viewportsize,
                point,
            )
            .ok()
        }
    }
    pub fn DrawSvgAtCoords<P0>(
        &self,
        svgdocument: P0,
        viewportsize: Size,
        x: f32,
        y: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasSvgDocument>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawSvgAtCoords)(
                windows_core::Interface::as_raw(self),
                svgdocument.param().abi(),
                viewportsize,
                x,
                y,
            )
            .ok()
        }
    }
    pub fn Antialiasing(&self) -> windows_core::Result<CanvasAntialiasing> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Antialiasing)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetAntialiasing(&self, value: CanvasAntialiasing) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetAntialiasing)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn Blend(&self) -> windows_core::Result<CanvasBlend> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Blend)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetBlend(&self, value: CanvasBlend) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetBlend)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TextAntialiasing(&self) -> windows_core::Result<CanvasTextAntialiasing> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TextAntialiasing)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTextAntialiasing(&self, value: CanvasTextAntialiasing) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTextAntialiasing)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TextRenderingParameters(&self) -> windows_core::Result<CanvasTextRenderingParameters> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TextRenderingParameters)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetTextRenderingParameters<P0>(&self, value: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<CanvasTextRenderingParameters>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetTextRenderingParameters)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
            )
            .ok()
        }
    }
    pub fn Transform(&self) -> windows_core::Result<windows_numerics::Matrix3x2> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Transform)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTransform(&self, value: windows_numerics::Matrix3x2) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTransform)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn Units(&self) -> windows_core::Result<CanvasUnits> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Units)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetUnits(&self, value: CanvasUnits) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetUnits)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn EffectBufferPrecision(&self) -> windows_core::Result<CanvasBufferPrecision> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).EffectBufferPrecision)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
            .and_then(|r__: windows_reference::IReference<CanvasBufferPrecision>| r__.Value())
        }
    }
    pub fn SetEffectBufferPrecision(
        &self,
        value: Option<CanvasBufferPrecision>,
    ) -> windows_core::Result<()> {
        let value__ =
            value.map(<windows_reference::IReference<CanvasBufferPrecision> as From<_>>::from);
        unsafe {
            (windows_core::Interface::vtable(self).SetEffectBufferPrecision)(
                windows_core::Interface::as_raw(self),
                windows_core::Param::param(value__.as_ref()).abi(),
            )
            .ok()
        }
    }
    pub fn EffectTileSize(&self) -> windows_core::Result<BitmapSize> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).EffectTileSize)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetEffectTileSize(&self, value: BitmapSize) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetEffectTileSize)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn CreateLayerWithOpacity(&self, opacity: f32) -> windows_core::Result<CanvasActiveLayer> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateLayerWithOpacity)(
                windows_core::Interface::as_raw(self),
                opacity,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithOpacityBrush<P0>(
        &self,
        opacitybrush: P0,
    ) -> windows_core::Result<CanvasActiveLayer>
    where
        P0: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateLayerWithOpacityBrush)(
                windows_core::Interface::as_raw(self),
                opacitybrush.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithOpacityAndClipRectangle(
        &self,
        opacity: f32,
        cliprectangle: Rect,
    ) -> windows_core::Result<CanvasActiveLayer> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateLayerWithOpacityAndClipRectangle)(
                windows_core::Interface::as_raw(self),
                opacity,
                cliprectangle,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithOpacityBrushAndClipRectangle<P0>(
        &self,
        opacitybrush: P0,
        cliprectangle: Rect,
    ) -> windows_core::Result<CanvasActiveLayer>
    where
        P0: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateLayerWithOpacityBrushAndClipRectangle)(
                windows_core::Interface::as_raw(self),
                opacitybrush.param().abi(),
                cliprectangle,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithOpacityAndClipGeometry<P1>(
        &self,
        opacity: f32,
        clipgeometry: P1,
    ) -> windows_core::Result<CanvasActiveLayer>
    where
        P1: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateLayerWithOpacityAndClipGeometry)(
                windows_core::Interface::as_raw(self),
                opacity,
                clipgeometry.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithOpacityBrushAndClipGeometry<P0, P1>(
        &self,
        opacitybrush: P0,
        clipgeometry: P1,
    ) -> windows_core::Result<CanvasActiveLayer>
    where
        P0: windows_core::Param<ICanvasBrush>,
        P1: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateLayerWithOpacityBrushAndClipGeometry)(
                windows_core::Interface::as_raw(self),
                opacitybrush.param().abi(),
                clipgeometry.param().abi(),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithOpacityAndClipGeometryAndTransform<P1>(
        &self,
        opacity: f32,
        clipgeometry: P1,
        geometrytransform: windows_numerics::Matrix3x2,
    ) -> windows_core::Result<CanvasActiveLayer>
    where
        P1: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self)
                .CreateLayerWithOpacityAndClipGeometryAndTransform)(
                windows_core::Interface::as_raw(self),
                opacity,
                clipgeometry.param().abi(),
                geometrytransform,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithOpacityBrushAndClipGeometryAndTransform<P0, P1>(
        &self,
        opacitybrush: P0,
        clipgeometry: P1,
        geometrytransform: windows_numerics::Matrix3x2,
    ) -> windows_core::Result<CanvasActiveLayer>
    where
        P0: windows_core::Param<ICanvasBrush>,
        P1: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self)
                .CreateLayerWithOpacityBrushAndClipGeometryAndTransform)(
                windows_core::Interface::as_raw(self),
                opacitybrush.param().abi(),
                clipgeometry.param().abi(),
                geometrytransform,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateLayerWithAllOptions<P1, P3>(
        &self,
        opacity: f32,
        opacitybrush: P1,
        cliprectangle: Rect,
        clipgeometry: P3,
        geometrytransform: windows_numerics::Matrix3x2,
        options: CanvasLayerOptions,
    ) -> windows_core::Result<CanvasActiveLayer>
    where
        P1: windows_core::Param<ICanvasBrush>,
        P3: windows_core::Param<CanvasGeometry>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateLayerWithAllOptions)(
                windows_core::Interface::as_raw(self),
                opacity,
                opacitybrush.param().abi(),
                cliprectangle,
                clipgeometry.param().abi(),
                geometrytransform,
                options,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn DrawGlyphRun<P1, P6>(
        &self,
        point: windows_numerics::Vector2,
        fontface: P1,
        fontsize: f32,
        glyphs: &[CanvasGlyph],
        issideways: bool,
        bidilevel: u32,
        brush: P6,
    ) -> windows_core::Result<()>
    where
        P1: windows_core::Param<CanvasFontFace>,
        P6: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGlyphRun)(
                windows_core::Interface::as_raw(self),
                point,
                fontface.param().abi(),
                fontsize,
                glyphs.len().try_into().unwrap(),
                glyphs.as_ptr(),
                issideways,
                bidilevel,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawGlyphRunWithMeasuringMode<P1, P6>(
        &self,
        point: windows_numerics::Vector2,
        fontface: P1,
        fontsize: f32,
        glyphs: &[CanvasGlyph],
        issideways: bool,
        bidilevel: u32,
        brush: P6,
        measuringmode: CanvasTextMeasuringMode,
    ) -> windows_core::Result<()>
    where
        P1: windows_core::Param<CanvasFontFace>,
        P6: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGlyphRunWithMeasuringMode)(
                windows_core::Interface::as_raw(self),
                point,
                fontface.param().abi(),
                fontsize,
                glyphs.len().try_into().unwrap(),
                glyphs.as_ptr(),
                issideways,
                bidilevel,
                brush.param().abi(),
                measuringmode,
            )
            .ok()
        }
    }
    pub fn DrawGlyphRunWithMeasuringModeAndDescription<P1, P6>(
        &self,
        point: windows_numerics::Vector2,
        fontface: P1,
        fontsize: f32,
        glyphs: &[CanvasGlyph],
        issideways: bool,
        bidilevel: u32,
        brush: P6,
        measuringmode: CanvasTextMeasuringMode,
        localename: &str,
        textstring: &str,
        clustermapindices: &[i32],
        textposition: u32,
    ) -> windows_core::Result<()>
    where
        P1: windows_core::Param<CanvasFontFace>,
        P6: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawGlyphRunWithMeasuringModeAndDescription)(
                windows_core::Interface::as_raw(self),
                point,
                fontface.param().abi(),
                fontsize,
                glyphs.len().try_into().unwrap(),
                glyphs.as_ptr(),
                issideways,
                bidilevel,
                brush.param().abi(),
                measuringmode,
                core::mem::transmute_copy(&windows_core::HSTRING::from(localename)),
                core::mem::transmute_copy(&windows_core::HSTRING::from(textstring)),
                clustermapindices.len().try_into().unwrap(),
                clustermapindices.as_ptr(),
                textposition,
            )
            .ok()
        }
    }
    pub fn CreateSpriteBatch(&self) -> windows_core::Result<CanvasSpriteBatch> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateSpriteBatch)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateSpriteBatchWithSortMode(
        &self,
        sortmode: CanvasSpriteSortMode,
    ) -> windows_core::Result<CanvasSpriteBatch> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateSpriteBatchWithSortMode)(
                windows_core::Interface::as_raw(self),
                sortmode,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateSpriteBatchWithSortModeAndInterpolation(
        &self,
        sortmode: CanvasSpriteSortMode,
        interpolation: CanvasImageInterpolation,
    ) -> windows_core::Result<CanvasSpriteBatch> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateSpriteBatchWithSortModeAndInterpolation)(
                windows_core::Interface::as_raw(self),
                sortmode,
                interpolation,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn CreateSpriteBatchWithSortModeAndInterpolationAndOptions(
        &self,
        sortmode: CanvasSpriteSortMode,
        interpolation: CanvasImageInterpolation,
        options: CanvasSpriteOptions,
    ) -> windows_core::Result<CanvasSpriteBatch> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self)
                .CreateSpriteBatchWithSortModeAndInterpolationAndOptions)(
                windows_core::Interface::as_raw(self),
                sortmode,
                interpolation,
                options,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct ICanvasDrawingSession_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Clear: unsafe extern "system" fn(*mut core::ffi::c_void, Color) -> windows_core::HRESULT,
    pub ClearHdr: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector4,
    ) -> windows_core::HRESULT,
    pub Flush: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
    pub DrawImageAtOrigin: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawImageAtOffset: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
    ) -> windows_core::HRESULT,
    pub DrawImageAtCoords: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawImageToRect: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Rect,
    ) -> windows_core::HRESULT,
    pub DrawImageAtOffsetWithSourceRect: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Rect,
    ) -> windows_core::HRESULT,
    pub DrawImageAtCoordsWithSourceRect: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        Rect,
    ) -> windows_core::HRESULT,
    pub DrawImageToRectWithSourceRect: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Rect,
        Rect,
    ) -> windows_core::HRESULT,
    pub DrawImageAtOffsetWithSourceRectAndOpacity:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            Rect,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawImageAtCoordsWithSourceRectAndOpacity:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            Rect,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawImageToRectWithSourceRectAndOpacity: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Rect,
        Rect,
        f32,
    )
        -> windows_core::HRESULT,
    pub DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolation:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            Rect,
            f32,
            CanvasImageInterpolation,
        ) -> windows_core::HRESULT,
    pub DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolation:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            Rect,
            f32,
            CanvasImageInterpolation,
        ) -> windows_core::HRESULT,
    pub DrawImageToRectWithSourceRectAndOpacityAndInterpolation:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            Rect,
            Rect,
            f32,
            CanvasImageInterpolation,
        ) -> windows_core::HRESULT,
    pub DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolationAndComposite:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            Rect,
            f32,
            CanvasImageInterpolation,
            CanvasComposite,
        ) -> windows_core::HRESULT,
    pub DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolationAndComposite:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            Rect,
            f32,
            CanvasImageInterpolation,
            CanvasComposite,
        ) -> windows_core::HRESULT,
    pub DrawImageToRectWithSourceRectAndOpacityAndInterpolationAndComposite:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            Rect,
            Rect,
            f32,
            CanvasImageInterpolation,
            CanvasComposite,
        ) -> windows_core::HRESULT,
    pub DrawImageAtOffsetWithSourceRectAndOpacityAndInterpolationAndPerspective:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            Rect,
            f32,
            CanvasImageInterpolation,
            windows_numerics::Matrix4x4,
        ) -> windows_core::HRESULT,
    pub DrawImageAtCoordsWithSourceRectAndOpacityAndInterpolationAndPerspective:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            Rect,
            f32,
            CanvasImageInterpolation,
            windows_numerics::Matrix4x4,
        ) -> windows_core::HRESULT,
    pub DrawImageToRectWithSourceRectAndOpacityAndInterpolationAndPerspective:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            Rect,
            Rect,
            f32,
            CanvasImageInterpolation,
            windows_numerics::Matrix4x4,
        ) -> windows_core::HRESULT,
    pub DrawLineWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawLineAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawLineWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        windows_numerics::Vector2,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawLineAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawLineWithBrushAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawLineAtCoordsWithBrushAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
        f32,
    )
        -> windows_core::HRESULT,
    pub DrawLineWithColorAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        windows_numerics::Vector2,
        Color,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawLineAtCoordsWithColorAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        Color,
        f32,
    )
        -> windows_core::HRESULT,
    pub DrawLineWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            windows_numerics::Vector2,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawLineAtCoordsWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawLineWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            windows_numerics::Vector2,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawLineAtCoordsWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRectangleWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawRectangleAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawRectangleWithColor:
        unsafe extern "system" fn(*mut core::ffi::c_void, Rect, Color) -> windows_core::HRESULT,
    pub DrawRectangleAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawRectangleWithBrushAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        *mut core::ffi::c_void,
        f32,
    )
        -> windows_core::HRESULT,
    pub DrawRectangleAtCoordsWithBrushAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawRectangleWithColorAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        Color,
        f32,
    )
        -> windows_core::HRESULT,
    pub DrawRectangleAtCoordsWithColorAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            Color,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawRectangleWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            Rect,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRectangleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRectangleWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            Rect,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRectangleAtCoordsWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub FillRectangleWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillRectangleAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillRectangleWithColor:
        unsafe extern "system" fn(*mut core::ffi::c_void, Rect, Color) -> windows_core::HRESULT,
    pub FillRectangleAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub FillRectangleWithBrushAndOpacityBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub FillRectangleAtCoordsWithBrushAndOpacityBrush:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub DrawRoundedRectangleWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        f32,
        f32,
        Color,
    )
        -> windows_core::HRESULT,
    pub DrawRoundedRectangleWithBrushAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            Rect,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleAtCoordsWithBrushAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleWithColorAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            Rect,
            f32,
            f32,
            Color,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleAtCoordsWithColorAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            f32,
            f32,
            Color,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            Rect,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            Rect,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawRoundedRectangleAtCoordsWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub FillRoundedRectangleWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillRoundedRectangleAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub FillRoundedRectangleWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Rect,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub FillRoundedRectangleAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        f32,
        f32,
        Color,
    )
        -> windows_core::HRESULT,
    pub DrawEllipseWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawEllipseAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawEllipseWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawEllipseAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawEllipseWithBrushAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        f32,
        *mut core::ffi::c_void,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawEllipseAtCoordsWithBrushAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawEllipseWithColorAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        f32,
        Color,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawEllipseAtCoordsWithColorAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            Color,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawEllipseWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawEllipseAtCoordsWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawEllipseWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawEllipseAtCoordsWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub FillEllipseWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillEllipseAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillEllipseWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub FillEllipseAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawCircleWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawCircleAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawCircleWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawCircleAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawCircleWithBrushAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        *mut core::ffi::c_void,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawCircleAtCoordsWithBrushAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawCircleWithColorAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        Color,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawCircleAtCoordsWithColorAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            Color,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawCircleWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawCircleAtCoordsWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawCircleWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawCircleAtCoordsWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub FillCircleWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillCircleAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillCircleWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub FillCircleAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawTextAtPointWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawTextAtPointCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawTextAtPointWithBrushAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawTextAtRectWithBrushAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Rect,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawTextAtPointCoordsWithBrushAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub DrawTextAtRectCoordsWithBrushAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub DrawTextAtPointWithColorAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Color,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawTextAtRectWithColorAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Rect,
        Color,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawTextAtPointCoordsWithColorAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        Color,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub DrawTextAtRectCoordsWithColorAndFormat: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        f32,
        Color,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub DrawGeometryWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawGeometryWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawGeometryAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawGeometryAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawGeometryAtOriginWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawGeometryAtOriginWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawGeometryWithBrushAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
        f32,
    )
        -> windows_core::HRESULT,
    pub DrawGeometryWithColorAndStrokeWidth: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Color,
        f32,
    )
        -> windows_core::HRESULT,
    pub DrawGeometryAtCoordsWithBrushAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawGeometryAtCoordsWithColorAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            Color,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawGeometryAtOriginWithBrushAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawGeometryAtOriginWithColorAndStrokeWidth:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            Color,
            f32,
        ) -> windows_core::HRESULT,
    pub DrawGeometryWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawGeometryWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawGeometryAtCoordsWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawGeometryAtCoordsWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawGeometryAtOriginWithBrushAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub DrawGeometryAtOriginWithColorAndStrokeWidthAndStrokeStyle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            Color,
            f32,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub FillGeometryWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillGeometryWithBrushAndOpacityBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub FillGeometryWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Color,
    ) -> windows_core::HRESULT,
    pub FillGeometryAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillGeometryAtCoordsWithBrushAndOpacityBrush:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub FillGeometryAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub FillGeometryAtOriginWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FillGeometryAtOriginWithBrushAndOpacityBrush:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub FillGeometryAtOriginWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawCachedGeometryWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawCachedGeometryWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawCachedGeometryAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub DrawCachedGeometryAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        Color,
    )
        -> windows_core::HRESULT,
    pub DrawCachedGeometryAtOriginWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub DrawCachedGeometryAtOriginWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Color,
    )
        -> windows_core::HRESULT,
    pub DrawTextLayoutWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawTextLayoutAtCoordsWithBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawTextLayoutWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawTextLayoutAtCoordsWithColor: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        Color,
    ) -> windows_core::HRESULT,
    pub DrawGradientMeshAtOrigin: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawGradientMesh: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
    ) -> windows_core::HRESULT,
    pub DrawGradientMeshAtCoords: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
    ) -> windows_core::HRESULT,
    pub DrawSvgAtOrigin: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Size,
    ) -> windows_core::HRESULT,
    pub DrawSvgAtPoint: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Size,
        windows_numerics::Vector2,
    ) -> windows_core::HRESULT,
    pub DrawSvgAtCoords: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Size,
        f32,
        f32,
    ) -> windows_core::HRESULT,
    pub Antialiasing: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasAntialiasing,
    ) -> windows_core::HRESULT,
    pub SetAntialiasing: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasAntialiasing,
    ) -> windows_core::HRESULT,
    pub Blend: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasBlend,
    ) -> windows_core::HRESULT,
    pub SetBlend:
        unsafe extern "system" fn(*mut core::ffi::c_void, CanvasBlend) -> windows_core::HRESULT,
    pub TextAntialiasing: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasTextAntialiasing,
    ) -> windows_core::HRESULT,
    pub SetTextAntialiasing: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasTextAntialiasing,
    ) -> windows_core::HRESULT,
    pub TextRenderingParameters: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetTextRenderingParameters: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub Transform: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut windows_numerics::Matrix3x2,
    ) -> windows_core::HRESULT,
    pub SetTransform: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Matrix3x2,
    ) -> windows_core::HRESULT,
    pub Units: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasUnits,
    ) -> windows_core::HRESULT,
    pub SetUnits:
        unsafe extern "system" fn(*mut core::ffi::c_void, CanvasUnits) -> windows_core::HRESULT,
    pub EffectBufferPrecision: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetEffectBufferPrecision: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub EffectTileSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut BitmapSize) -> windows_core::HRESULT,
    pub SetEffectTileSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, BitmapSize) -> windows_core::HRESULT,
    pub CreateLayerWithOpacity: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateLayerWithOpacityBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateLayerWithOpacityAndClipRectangle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        Rect,
        *mut *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub CreateLayerWithOpacityBrushAndClipRectangle:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            Rect,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub CreateLayerWithOpacityAndClipGeometry: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
    pub CreateLayerWithOpacityBrushAndClipGeometry:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub CreateLayerWithOpacityAndClipGeometryAndTransform:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            *mut core::ffi::c_void,
            windows_numerics::Matrix3x2,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub CreateLayerWithOpacityBrushAndClipGeometryAndTransform:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            windows_numerics::Matrix3x2,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub CreateLayerWithAllOptions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        *mut core::ffi::c_void,
        Rect,
        *mut core::ffi::c_void,
        windows_numerics::Matrix3x2,
        CanvasLayerOptions,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawGlyphRun: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
        f32,
        u32,
        *const CanvasGlyph,
        bool,
        u32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawGlyphRunWithMeasuringMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut core::ffi::c_void,
        f32,
        u32,
        *const CanvasGlyph,
        bool,
        u32,
        *mut core::ffi::c_void,
        CanvasTextMeasuringMode,
    ) -> windows_core::HRESULT,
    pub DrawGlyphRunWithMeasuringModeAndDescription:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            windows_numerics::Vector2,
            *mut core::ffi::c_void,
            f32,
            u32,
            *const CanvasGlyph,
            bool,
            u32,
            *mut core::ffi::c_void,
            CanvasTextMeasuringMode,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            u32,
            *const i32,
            u32,
        ) -> windows_core::HRESULT,
    pub CreateSpriteBatch: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateSpriteBatchWithSortMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasSpriteSortMode,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateSpriteBatchWithSortModeAndInterpolation:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            CanvasSpriteSortMode,
            CanvasImageInterpolation,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
    pub CreateSpriteBatchWithSortModeAndInterpolationAndOptions:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            CanvasSpriteSortMode,
            CanvasImageInterpolation,
            CanvasSpriteOptions,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasFontFace,
    ICanvasFontFace_Vtbl,
    0x5199d129_4ef9_4dee_b74c_4dc910201a7f
);
#[repr(C)]
pub struct ICanvasFontFace_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasGeometry,
    ICanvasGeometry_Vtbl,
    0x74ea89fa_c87c_4d0d_9057_2743b8db67ee
);
#[repr(C)]
pub struct ICanvasGeometry_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasGradientMesh,
    ICanvasGradientMesh_Vtbl,
    0x6bfc2bf1_0a7a_449c_a7ef_6706321b0c1a
);
#[repr(C)]
pub struct ICanvasGradientMesh_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasImage,
    ICanvasImage_Vtbl,
    0x794966d3_6a64_47e9_8da8_b46aaa24d53b
);
windows_core::imp::interface_hierarchy!(
    ICanvasImage,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl ICanvasImage {
    pub fn GetBounds<P0>(&self, resourcecreator: P0) -> windows_core::Result<Rect>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetBounds)(
                windows_core::Interface::as_raw(self),
                resourcecreator.param().abi(),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetBoundsWithTransform<P0>(
        &self,
        resourcecreator: P0,
        transform: windows_numerics::Matrix3x2,
    ) -> windows_core::Result<Rect>
    where
        P0: windows_core::Param<ICanvasResourceCreator>,
    {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetBoundsWithTransform)(
                windows_core::Interface::as_raw(self),
                resourcecreator.param().abi(),
                transform,
                &mut result__,
            )
            .map(|| result__)
        }
    }
}
#[repr(C)]
pub struct ICanvasImage_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub GetBounds: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut Rect,
    ) -> windows_core::HRESULT,
    pub GetBoundsWithTransform: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Matrix3x2,
        *mut Rect,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasLock,
    ICanvasLock_Vtbl,
    0x7a0e8498_fba9_4fb0_aa8c_6a48b5ee3e4f
);
#[repr(C)]
pub struct ICanvasLock_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasRenderTarget,
    ICanvasRenderTarget_Vtbl,
    0x2d4c7349_9a32_41b9_b3cc_caf1b7e1099b
);
impl ICanvasRenderTarget {
    pub fn CreateDrawingSession(&self) -> windows_core::Result<CanvasDrawingSession> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateDrawingSession)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct ICanvasRenderTarget_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateDrawingSession: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasRenderTargetFactory,
    ICanvasRenderTargetFactory_Vtbl,
    0x620dfdbb_9d08_406c_bfe6_d9b81e6df8e7
);
#[repr(C)]
pub struct ICanvasRenderTargetFactory_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateWithSize: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Size,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateWithWidthAndHeight: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateWithWidthAndHeightAndDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateWithWidthAndHeightAndDpiAndFormatAndAlpha:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            f32,
            f32,
            DirectXPixelFormat,
            CanvasAlphaMode,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasRenderTargetStatics,
    ICanvasRenderTargetStatics_Vtbl,
    0xc7d1fe37_dd57_45d7_bcc1_15625a21e8d5
);
#[repr(C)]
pub struct ICanvasRenderTargetStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateFromDirect3D11Surface: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromDirect3D11SurfaceWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateFromDirect3D11SurfaceWithDpiAndAlpha:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            *mut core::ffi::c_void,
            f32,
            CanvasAlphaMode,
            *mut *mut core::ffi::c_void,
        ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasResourceCreator,
    ICanvasResourceCreator_Vtbl,
    0x8f6d8aa8_492f_4bc6_b3d0_e7f5eae84b11
);
windows_core::imp::interface_hierarchy!(
    ICanvasResourceCreator,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl ICanvasResourceCreator {
    pub fn Device(&self) -> windows_core::Result<CanvasDevice> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Device)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct ICanvasResourceCreator_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Device: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasResourceCreatorWithDpi,
    ICanvasResourceCreatorWithDpi_Vtbl,
    0x1a75b512_e9fa_49e6_a876_38cae194013e
);
windows_core::imp::interface_hierarchy!(
    ICanvasResourceCreatorWithDpi,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl ICanvasResourceCreatorWithDpi {
    pub fn Dpi(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Dpi)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn ConvertPixelsToDips(&self, pixels: i32) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).ConvertPixelsToDips)(
                windows_core::Interface::as_raw(self),
                pixels,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn ConvertDipsToPixels(
        &self,
        dips: f32,
        dpirounding: CanvasDpiRounding,
    ) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).ConvertDipsToPixels)(
                windows_core::Interface::as_raw(self),
                dips,
                dpirounding,
                &mut result__,
            )
            .map(|| result__)
        }
    }
}
#[repr(C)]
pub struct ICanvasResourceCreatorWithDpi_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Dpi: unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub ConvertPixelsToDips:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut f32) -> windows_core::HRESULT,
    pub ConvertDipsToPixels: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        CanvasDpiRounding,
        *mut i32,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasSpriteBatch,
    ICanvasSpriteBatch_Vtbl,
    0xa065dce4_a7f2_4df4_8405_ea9e3a215bf8
);
#[repr(C)]
pub struct ICanvasSpriteBatch_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasStrokeStyle,
    ICanvasStrokeStyle_Vtbl,
    0xfd3e1cd2_6019_40a1_b315_267eef6c2aeb
);
#[repr(C)]
pub struct ICanvasStrokeStyle_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasSvgDocument,
    ICanvasSvgDocument_Vtbl,
    0xa0e34929_3551_44fe_a670_d9b3fd800516
);
#[repr(C)]
pub struct ICanvasSvgDocument_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasSwapChain,
    ICanvasSwapChain_Vtbl,
    0x882e3c3a_5725_409c_9e76_f80b3bacf1b4
);
impl ICanvasSwapChain {
    pub fn Present(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).Present)(windows_core::Interface::as_raw(self))
                .ok()
        }
    }
    pub fn PresentWithSyncInterval(&self, syncinterval: i32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).PresentWithSyncInterval)(
                windows_core::Interface::as_raw(self),
                syncinterval,
            )
            .ok()
        }
    }
    pub fn ResizeBuffersWithSize(&self, newsize: Size) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).ResizeBuffersWithSize)(
                windows_core::Interface::as_raw(self),
                newsize,
            )
            .ok()
        }
    }
    pub fn ResizeBuffersWithWidthAndHeight(
        &self,
        newwidth: f32,
        newheight: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).ResizeBuffersWithWidthAndHeight)(
                windows_core::Interface::as_raw(self),
                newwidth,
                newheight,
            )
            .ok()
        }
    }
    pub fn ResizeBuffersWithWidthAndHeightAndDpi(
        &self,
        newwidth: f32,
        newheight: f32,
        newdpi: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).ResizeBuffersWithWidthAndHeightAndDpi)(
                windows_core::Interface::as_raw(self),
                newwidth,
                newheight,
                newdpi,
            )
            .ok()
        }
    }
    pub fn ResizeBuffersWithAllOptions(
        &self,
        newwidth: f32,
        newheight: f32,
        newdpi: f32,
        newformat: DirectXPixelFormat,
        buffercount: i32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).ResizeBuffersWithAllOptions)(
                windows_core::Interface::as_raw(self),
                newwidth,
                newheight,
                newdpi,
                newformat,
                buffercount,
            )
            .ok()
        }
    }
    pub fn Size(&self) -> windows_core::Result<Size> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Size)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SizeInPixels(&self) -> windows_core::Result<BitmapSize> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SizeInPixels)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Format(&self) -> windows_core::Result<DirectXPixelFormat> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Format)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn BufferCount(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).BufferCount)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn AlphaMode(&self) -> windows_core::Result<CanvasAlphaMode> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).AlphaMode)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn Rotation(&self) -> windows_core::Result<CanvasSwapChainRotation> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Rotation)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetRotation(&self, value: CanvasSwapChainRotation) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetRotation)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn SourceSize(&self) -> windows_core::Result<Size> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).SourceSize)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetSourceSize(&self, value: Size) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetSourceSize)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TransformMatrix(&self) -> windows_core::Result<windows_numerics::Matrix3x2> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TransformMatrix)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTransformMatrix(
        &self,
        value: windows_numerics::Matrix3x2,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTransformMatrix)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn CreateDrawingSession(
        &self,
        clearcolor: Color,
    ) -> windows_core::Result<CanvasDrawingSession> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CreateDrawingSession)(
                windows_core::Interface::as_raw(self),
                clearcolor,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn WaitForVerticalBlank(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).WaitForVerticalBlank)(
                windows_core::Interface::as_raw(self),
            )
            .ok()
        }
    }
}
#[repr(C)]
pub struct ICanvasSwapChain_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Present: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
    pub PresentWithSyncInterval:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32) -> windows_core::HRESULT,
    pub ResizeBuffersWithSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, Size) -> windows_core::HRESULT,
    pub ResizeBuffersWithWidthAndHeight:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32, f32) -> windows_core::HRESULT,
    pub ResizeBuffersWithWidthAndHeightAndDpi:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32, f32, f32) -> windows_core::HRESULT,
    pub ResizeBuffersWithAllOptions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        DirectXPixelFormat,
        i32,
    ) -> windows_core::HRESULT,
    pub Size: unsafe extern "system" fn(*mut core::ffi::c_void, *mut Size) -> windows_core::HRESULT,
    pub SizeInPixels:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut BitmapSize) -> windows_core::HRESULT,
    pub Format: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut DirectXPixelFormat,
    ) -> windows_core::HRESULT,
    pub BufferCount:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub AlphaMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasAlphaMode,
    ) -> windows_core::HRESULT,
    pub Rotation: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasSwapChainRotation,
    ) -> windows_core::HRESULT,
    pub SetRotation: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasSwapChainRotation,
    ) -> windows_core::HRESULT,
    pub SourceSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut Size) -> windows_core::HRESULT,
    pub SetSourceSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, Size) -> windows_core::HRESULT,
    pub TransformMatrix: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut windows_numerics::Matrix3x2,
    ) -> windows_core::HRESULT,
    pub SetTransformMatrix: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Matrix3x2,
    ) -> windows_core::HRESULT,
    pub CreateDrawingSession: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        Color,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub WaitForVerticalBlank:
        unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasSwapChainFactory,
    ICanvasSwapChainFactory_Vtbl,
    0x133c25cb_ed3c_492b_bffe_7509b521842b
);
#[repr(C)]
pub struct ICanvasSwapChainFactory_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateWithSize: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        Size,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateWithWidthAndHeight: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateWithWidthAndHeightAndDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateWithAllOptions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        DirectXPixelFormat,
        i32,
        CanvasAlphaMode,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasSwapChainStatics,
    ICanvasSwapChainStatics_Vtbl,
    0x05376d8f_3e8d_4a82_9838_691680d32a52
);
#[repr(C)]
pub struct ICanvasSwapChainStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub CreateForCoreWindowWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateForCoreWindowWithAllOptions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        f32,
        DirectXPixelFormat,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateForWindowIdWithDpi: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        WindowId,
        f32,
        f32,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub CreateForWindowIdWithAllOptions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        WindowId,
        f32,
        f32,
        f32,
        DirectXPixelFormat,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextFormat,
    ICanvasTextFormat_Vtbl,
    0xaf61bfdc_eabb_4d38_ba1b_afb340612d33
);
impl ICanvasTextFormat {
    pub fn Direction(&self) -> windows_core::Result<CanvasTextDirection> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Direction)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetDirection(&self, value: CanvasTextDirection) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetDirection)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn FontFamily(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).FontFamily)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetFontFamily(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontFamily)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn FontSize(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).FontSize)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetFontSize(&self, value: f32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontSize)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn FontStretch(&self) -> windows_core::Result<FontStretch> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).FontStretch)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetFontStretch(&self, value: FontStretch) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontStretch)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn FontStyle(&self) -> windows_core::Result<FontStyle> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).FontStyle)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetFontStyle(&self, value: FontStyle) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontStyle)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn FontWeight(&self) -> windows_core::Result<FontWeight> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).FontWeight)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetFontWeight(&self, value: FontWeight) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontWeight)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn IncrementalTabStop(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).IncrementalTabStop)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetIncrementalTabStop(&self, value: f32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetIncrementalTabStop)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LineSpacing(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LineSpacing)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLineSpacing(&self, value: f32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLineSpacing)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LineSpacingBaseline(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LineSpacingBaseline)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLineSpacingBaseline(&self, value: f32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLineSpacingBaseline)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LocaleName(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LocaleName)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetLocaleName(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLocaleName)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn VerticalAlignment(&self) -> windows_core::Result<CanvasVerticalAlignment> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).VerticalAlignment)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetVerticalAlignment(&self, value: CanvasVerticalAlignment) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetVerticalAlignment)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn HorizontalAlignment(&self) -> windows_core::Result<CanvasHorizontalAlignment> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HorizontalAlignment)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetHorizontalAlignment(
        &self,
        value: CanvasHorizontalAlignment,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetHorizontalAlignment)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TrimmingGranularity(&self) -> windows_core::Result<CanvasTextTrimmingGranularity> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingGranularity)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTrimmingGranularity(
        &self,
        value: CanvasTextTrimmingGranularity,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingGranularity)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TrimmingDelimiter(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingDelimiter)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetTrimmingDelimiter(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingDelimiter)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn TrimmingDelimiterCount(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingDelimiterCount)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTrimmingDelimiterCount(&self, value: i32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingDelimiterCount)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn WordWrapping(&self) -> windows_core::Result<CanvasWordWrapping> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).WordWrapping)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetWordWrapping(&self, value: CanvasWordWrapping) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetWordWrapping)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn Options(&self) -> windows_core::Result<CanvasDrawTextOptions> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Options)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetOptions(&self, value: CanvasDrawTextOptions) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetOptions)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn VerticalGlyphOrientation(&self) -> windows_core::Result<CanvasVerticalGlyphOrientation> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).VerticalGlyphOrientation)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetVerticalGlyphOrientation(
        &self,
        value: CanvasVerticalGlyphOrientation,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetVerticalGlyphOrientation)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn OpticalAlignment(&self) -> windows_core::Result<CanvasOpticalAlignment> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).OpticalAlignment)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetOpticalAlignment(&self, value: CanvasOpticalAlignment) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetOpticalAlignment)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LastLineWrapping(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LastLineWrapping)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLastLineWrapping(&self, value: bool) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLastLineWrapping)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LineSpacingMode(&self) -> windows_core::Result<CanvasLineSpacingMode> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LineSpacingMode)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLineSpacingMode(&self, value: CanvasLineSpacingMode) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLineSpacingMode)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TrimmingSign(&self) -> windows_core::Result<CanvasTrimmingSign> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingSign)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTrimmingSign(&self, value: CanvasTrimmingSign) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingSign)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn CustomTrimmingSign(&self) -> windows_core::Result<ICanvasTextInlineObject> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CustomTrimmingSign)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetCustomTrimmingSign<P0>(&self, value: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasTextInlineObject>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetCustomTrimmingSign)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
            )
            .ok()
        }
    }
}
#[repr(C)]
pub struct ICanvasTextFormat_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Direction: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasTextDirection,
    ) -> windows_core::HRESULT,
    pub SetDirection: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasTextDirection,
    ) -> windows_core::HRESULT,
    pub FontFamily: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetFontFamily: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub FontSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub SetFontSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32) -> windows_core::HRESULT,
    pub FontStretch: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut FontStretch,
    ) -> windows_core::HRESULT,
    pub SetFontStretch:
        unsafe extern "system" fn(*mut core::ffi::c_void, FontStretch) -> windows_core::HRESULT,
    pub FontStyle:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut FontStyle) -> windows_core::HRESULT,
    pub SetFontStyle:
        unsafe extern "system" fn(*mut core::ffi::c_void, FontStyle) -> windows_core::HRESULT,
    pub FontWeight:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut FontWeight) -> windows_core::HRESULT,
    pub SetFontWeight:
        unsafe extern "system" fn(*mut core::ffi::c_void, FontWeight) -> windows_core::HRESULT,
    pub IncrementalTabStop:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub SetIncrementalTabStop:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32) -> windows_core::HRESULT,
    pub LineSpacing:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub SetLineSpacing:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32) -> windows_core::HRESULT,
    pub LineSpacingBaseline:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub SetLineSpacingBaseline:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32) -> windows_core::HRESULT,
    pub LocaleName: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetLocaleName: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub VerticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasVerticalAlignment,
    ) -> windows_core::HRESULT,
    pub SetVerticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasVerticalAlignment,
    ) -> windows_core::HRESULT,
    pub HorizontalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasHorizontalAlignment,
    ) -> windows_core::HRESULT,
    pub SetHorizontalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasHorizontalAlignment,
    ) -> windows_core::HRESULT,
    pub TrimmingGranularity: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasTextTrimmingGranularity,
    ) -> windows_core::HRESULT,
    pub SetTrimmingGranularity: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasTextTrimmingGranularity,
    ) -> windows_core::HRESULT,
    pub TrimmingDelimiter: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetTrimmingDelimiter: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub TrimmingDelimiterCount:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub SetTrimmingDelimiterCount:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32) -> windows_core::HRESULT,
    pub WordWrapping: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasWordWrapping,
    ) -> windows_core::HRESULT,
    pub SetWordWrapping: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasWordWrapping,
    ) -> windows_core::HRESULT,
    pub Options: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasDrawTextOptions,
    ) -> windows_core::HRESULT,
    pub SetOptions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasDrawTextOptions,
    ) -> windows_core::HRESULT,
    pub VerticalGlyphOrientation: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasVerticalGlyphOrientation,
    ) -> windows_core::HRESULT,
    pub SetVerticalGlyphOrientation: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasVerticalGlyphOrientation,
    ) -> windows_core::HRESULT,
    pub OpticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasOpticalAlignment,
    ) -> windows_core::HRESULT,
    pub SetOpticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasOpticalAlignment,
    ) -> windows_core::HRESULT,
    pub LastLineWrapping:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub SetLastLineWrapping:
        unsafe extern "system" fn(*mut core::ffi::c_void, bool) -> windows_core::HRESULT,
    pub LineSpacingMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasLineSpacingMode,
    ) -> windows_core::HRESULT,
    pub SetLineSpacingMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasLineSpacingMode,
    ) -> windows_core::HRESULT,
    pub TrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasTrimmingSign,
    ) -> windows_core::HRESULT,
    pub SetTrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasTrimmingSign,
    ) -> windows_core::HRESULT,
    pub CustomTrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetCustomTrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextFormatStatics,
    ICanvasTextFormatStatics_Vtbl,
    0x8a927515_33fc_4c92_a6aa_94a8f29c140b
);
#[repr(C)]
pub struct ICanvasTextFormatStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub GetSystemFontFamilies: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut u32,
        *mut *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetSystemFontFamiliesFromLocaleList: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut u32,
        *mut *mut *mut core::ffi::c_void,
    )
        -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextInlineObject,
    ICanvasTextInlineObject_Vtbl,
    0x7a89ee99_ce2a_47fa_9dd2_0a6825f6053f
);
windows_core::imp::interface_hierarchy!(
    ICanvasTextInlineObject,
    windows_core::IUnknown,
    windows_core::IInspectable
);
#[repr(C)]
pub struct ICanvasTextInlineObject_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextLayout,
    ICanvasTextLayout_Vtbl,
    0xbae63e54_48ae_4446_a2c7_b6ef93806c20
);
impl ICanvasTextLayout {
    pub fn GetFormatChangeIndices(&self) -> windows_core::Result<windows_core::Array<i32>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).GetFormatChangeIndices)(
                windows_core::Interface::as_raw(self),
                &mut result_size__,
                &mut result__,
            )
            .map(|| windows_core::Array::<i32>::from_raw_parts(result__.cast(), result_size__))
        }
    }
    pub fn Direction(&self) -> windows_core::Result<CanvasTextDirection> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Direction)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetDirection(&self, value: CanvasTextDirection) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetDirection)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn DefaultFontFamily(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).DefaultFontFamily)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn DefaultFontSize(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).DefaultFontSize)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn DefaultFontStretch(&self) -> windows_core::Result<FontStretch> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).DefaultFontStretch)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn DefaultFontStyle(&self) -> windows_core::Result<FontStyle> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).DefaultFontStyle)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn DefaultFontWeight(&self) -> windows_core::Result<FontWeight> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).DefaultFontWeight)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn IncrementalTabStop(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).IncrementalTabStop)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetIncrementalTabStop(&self, value: f32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetIncrementalTabStop)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LineSpacing(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LineSpacing)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLineSpacing(&self, value: f32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLineSpacing)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LineSpacingBaseline(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LineSpacingBaseline)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLineSpacingBaseline(&self, value: f32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLineSpacingBaseline)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn DefaultLocaleName(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).DefaultLocaleName)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn VerticalAlignment(&self) -> windows_core::Result<CanvasVerticalAlignment> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).VerticalAlignment)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetVerticalAlignment(&self, value: CanvasVerticalAlignment) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetVerticalAlignment)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn HorizontalAlignment(&self) -> windows_core::Result<CanvasHorizontalAlignment> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HorizontalAlignment)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetHorizontalAlignment(
        &self,
        value: CanvasHorizontalAlignment,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetHorizontalAlignment)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TrimmingGranularity(&self) -> windows_core::Result<CanvasTextTrimmingGranularity> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingGranularity)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTrimmingGranularity(
        &self,
        value: CanvasTextTrimmingGranularity,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingGranularity)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TrimmingDelimiter(&self) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingDelimiter)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn SetTrimmingDelimiter(&self, value: &str) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingDelimiter)(
                windows_core::Interface::as_raw(self),
                core::mem::transmute_copy(&windows_core::HSTRING::from(value)),
            )
            .ok()
        }
    }
    pub fn TrimmingDelimiterCount(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingDelimiterCount)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTrimmingDelimiterCount(&self, value: i32) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingDelimiterCount)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn WordWrapping(&self) -> windows_core::Result<CanvasWordWrapping> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).WordWrapping)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetWordWrapping(&self, value: CanvasWordWrapping) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetWordWrapping)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn Options(&self) -> windows_core::Result<CanvasDrawTextOptions> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Options)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetOptions(&self, value: CanvasDrawTextOptions) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetOptions)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LineSpacingMode(&self) -> windows_core::Result<CanvasLineSpacingMode> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LineSpacingMode)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLineSpacingMode(&self, value: CanvasLineSpacingMode) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLineSpacingMode)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn TrimmingSign(&self) -> windows_core::Result<CanvasTrimmingSign> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).TrimmingSign)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetTrimmingSign(&self, value: CanvasTrimmingSign) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetTrimmingSign)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn CustomTrimmingSign(&self) -> windows_core::Result<ICanvasTextInlineObject> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).CustomTrimmingSign)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetCustomTrimmingSign<P0>(&self, value: P0) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasTextInlineObject>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetCustomTrimmingSign)(
                windows_core::Interface::as_raw(self),
                value.param().abi(),
            )
            .ok()
        }
    }
    pub fn RequestedSize(&self) -> windows_core::Result<Size> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).RequestedSize)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetRequestedSize(&self, value: Size) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetRequestedSize)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn GetMinimumLineLength(&self) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetMinimumLineLength)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetBrush(&self, characterindex: i32) -> windows_core::Result<ICanvasBrush> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetBrush)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn GetCustomBrush(
        &self,
        characterindex: i32,
    ) -> windows_core::Result<windows_core::IInspectable> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetCustomBrush)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn GetFontFamily(&self, characterindex: i32) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetFontFamily)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn GetFontSize(&self, characterindex: i32) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetFontSize)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetFontStretch(&self, characterindex: i32) -> windows_core::Result<FontStretch> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetFontStretch)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetFontStyle(&self, characterindex: i32) -> windows_core::Result<FontStyle> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetFontStyle)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetFontWeight(&self, characterindex: i32) -> windows_core::Result<FontWeight> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetFontWeight)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetLocaleName(&self, characterindex: i32) -> windows_core::Result<String> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetLocaleName)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| {
                let hstring: windows_core::HSTRING = core::mem::transmute(result__);
                hstring.to_string_lossy()
            })
        }
    }
    pub fn GetStrikethrough(&self, characterindex: i32) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetStrikethrough)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetUnderline(&self, characterindex: i32) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetUnderline)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetInlineObject(
        &self,
        characterindex: i32,
    ) -> windows_core::Result<ICanvasTextInlineObject> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetInlineObject)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn SetColor(
        &self,
        characterindex: i32,
        charactercount: i32,
        color: Color,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetColor)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                color,
            )
            .ok()
        }
    }
    pub fn SetBrush<P2>(
        &self,
        characterindex: i32,
        charactercount: i32,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasBrush>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetBrush)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn SetCustomBrush<P2>(
        &self,
        characterindex: i32,
        charactercount: i32,
        brush: P2,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<windows_core::IInspectable>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetCustomBrush)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                brush.param().abi(),
            )
            .ok()
        }
    }
    pub fn SetFontFamily(
        &self,
        characterindex: i32,
        charactercount: i32,
        fontfamily: &str,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontFamily)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                core::mem::transmute_copy(&windows_core::HSTRING::from(fontfamily)),
            )
            .ok()
        }
    }
    pub fn SetFontSize(
        &self,
        characterindex: i32,
        charactercount: i32,
        fontsize: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontSize)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                fontsize,
            )
            .ok()
        }
    }
    pub fn SetFontStretch(
        &self,
        characterindex: i32,
        charactercount: i32,
        fontstretch: FontStretch,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontStretch)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                fontstretch,
            )
            .ok()
        }
    }
    pub fn SetFontStyle(
        &self,
        characterindex: i32,
        charactercount: i32,
        fontstyle: FontStyle,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontStyle)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                fontstyle,
            )
            .ok()
        }
    }
    pub fn SetFontWeight(
        &self,
        characterindex: i32,
        charactercount: i32,
        fontweight: FontWeight,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetFontWeight)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                fontweight,
            )
            .ok()
        }
    }
    pub fn SetLocaleName(
        &self,
        characterindex: i32,
        charactercount: i32,
        name: &str,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLocaleName)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                core::mem::transmute_copy(&windows_core::HSTRING::from(name)),
            )
            .ok()
        }
    }
    pub fn SetStrikethrough(
        &self,
        characterindex: i32,
        charactercount: i32,
        hasstrikethrough: bool,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetStrikethrough)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                hasstrikethrough,
            )
            .ok()
        }
    }
    pub fn SetUnderline(
        &self,
        characterindex: i32,
        charactercount: i32,
        hasunderline: bool,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetUnderline)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                hasunderline,
            )
            .ok()
        }
    }
    pub fn SetInlineObject<P2>(
        &self,
        characterindex: i32,
        charactercount: i32,
        inlineobject: P2,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<ICanvasTextInlineObject>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetInlineObject)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                inlineobject.param().abi(),
            )
            .ok()
        }
    }
    pub fn DrawToTextRenderer<P0>(
        &self,
        textrenderer: P0,
        position: windows_numerics::Vector2,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasTextRenderer>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawToTextRenderer)(
                windows_core::Interface::as_raw(self),
                textrenderer.param().abi(),
                position,
            )
            .ok()
        }
    }
    pub fn DrawToTextRendererWithCoords<P0>(
        &self,
        textrenderer: P0,
        x: f32,
        y: f32,
    ) -> windows_core::Result<()>
    where
        P0: windows_core::Param<ICanvasTextRenderer>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).DrawToTextRendererWithCoords)(
                windows_core::Interface::as_raw(self),
                textrenderer.param().abi(),
                x,
                y,
            )
            .ok()
        }
    }
    pub fn LineMetrics(&self) -> windows_core::Result<windows_core::Array<CanvasLineMetrics>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).LineMetrics)(
                windows_core::Interface::as_raw(self),
                &mut result_size__,
                &mut result__,
            )
            .map(|| {
                windows_core::Array::<CanvasLineMetrics>::from_raw_parts(
                    result__.cast(),
                    result_size__,
                )
            })
        }
    }
    pub fn ClusterMetrics(
        &self,
    ) -> windows_core::Result<windows_core::Array<CanvasClusterMetrics>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).ClusterMetrics)(
                windows_core::Interface::as_raw(self),
                &mut result_size__,
                &mut result__,
            )
            .map(|| {
                windows_core::Array::<CanvasClusterMetrics>::from_raw_parts(
                    result__.cast(),
                    result_size__,
                )
            })
        }
    }
    pub fn SetTypography<P2>(
        &self,
        characterindex: i32,
        charactercount: i32,
        typography: P2,
    ) -> windows_core::Result<()>
    where
        P2: windows_core::Param<CanvasTypography>,
    {
        unsafe {
            (windows_core::Interface::vtable(self).SetTypography)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                typography.param().abi(),
            )
            .ok()
        }
    }
    pub fn GetTypography(&self, characterindex: i32) -> windows_core::Result<CanvasTypography> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetTypography)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
    pub fn LayoutBounds(&self) -> windows_core::Result<Rect> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LayoutBounds)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn LayoutBoundsIncludingTrailingWhitespace(&self) -> windows_core::Result<Rect> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LayoutBoundsIncludingTrailingWhitespace)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn LineCount(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LineCount)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn MaximumBidiReorderingDepth(&self) -> windows_core::Result<i32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).MaximumBidiReorderingDepth)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn DrawBounds(&self) -> windows_core::Result<Rect> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).DrawBounds)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn HitTest(&self, point: windows_numerics::Vector2) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HitTest)(
                windows_core::Interface::as_raw(self),
                point,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn HitTestWithCoords(&self, x: f32, y: f32) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HitTestWithCoords)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn HitTestWithDescription(
        &self,
        point: windows_numerics::Vector2,
        textlayoutregion: &mut CanvasTextLayoutRegion,
    ) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HitTestWithDescription)(
                windows_core::Interface::as_raw(self),
                point,
                textlayoutregion,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn HitTestWithDescriptionAndCoords(
        &self,
        x: f32,
        y: f32,
        textlayoutregion: &mut CanvasTextLayoutRegion,
    ) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HitTestWithDescriptionAndCoords)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                textlayoutregion,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn HitTestWithDescriptionAndTrailingSide(
        &self,
        point: windows_numerics::Vector2,
        textlayoutregion: &mut CanvasTextLayoutRegion,
        trailingsideofcharacter: &mut bool,
    ) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HitTestWithDescriptionAndTrailingSide)(
                windows_core::Interface::as_raw(self),
                point,
                textlayoutregion,
                trailingsideofcharacter,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn HitTestWithDescriptionAndCoordsAndTrailingSide(
        &self,
        x: f32,
        y: f32,
        textlayoutregion: &mut CanvasTextLayoutRegion,
        trailingsideofcharacter: &mut bool,
    ) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).HitTestWithDescriptionAndCoordsAndTrailingSide)(
                windows_core::Interface::as_raw(self),
                x,
                y,
                textlayoutregion,
                trailingsideofcharacter,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetCaretPosition(
        &self,
        characterindex: i32,
        trailingsideofcharacter: bool,
    ) -> windows_core::Result<windows_numerics::Vector2> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetCaretPosition)(
                windows_core::Interface::as_raw(self),
                characterindex,
                trailingsideofcharacter,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetCaretPositionWithDescription(
        &self,
        characterindex: i32,
        trailingsideofcharacter: bool,
        textlayoutregion: &mut CanvasTextLayoutRegion,
    ) -> windows_core::Result<windows_numerics::Vector2> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetCaretPositionWithDescription)(
                windows_core::Interface::as_raw(self),
                characterindex,
                trailingsideofcharacter,
                textlayoutregion,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetCharacterRegions(
        &self,
        characterindex: i32,
        charactercount: i32,
    ) -> windows_core::Result<windows_core::Array<CanvasTextLayoutRegion>> {
        unsafe {
            let mut result__ = core::ptr::null_mut();
            let mut result_size__ = 0;
            (windows_core::Interface::vtable(self).GetCharacterRegions)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                &mut result_size__,
                &mut result__,
            )
            .map(|| {
                windows_core::Array::<CanvasTextLayoutRegion>::from_raw_parts(
                    result__.cast(),
                    result_size__,
                )
            })
        }
    }
    pub fn GetPairKerning(&self, characterindex: i32) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetPairKerning)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetPairKerning(
        &self,
        characterindex: i32,
        charactercount: i32,
        haspairkerning: bool,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetPairKerning)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                haspairkerning,
            )
            .ok()
        }
    }
    pub fn GetLeadingCharacterSpacing(&self, characterindex: i32) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetLeadingCharacterSpacing)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetTrailingCharacterSpacing(&self, characterindex: i32) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetTrailingCharacterSpacing)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn GetMinimumCharacterAdvance(&self, characterindex: i32) -> windows_core::Result<f32> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).GetMinimumCharacterAdvance)(
                windows_core::Interface::as_raw(self),
                characterindex,
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetCharacterSpacing(
        &self,
        characterindex: i32,
        charactercount: i32,
        leadingspacing: f32,
        trailingspacing: f32,
        minimumadvance: f32,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetCharacterSpacing)(
                windows_core::Interface::as_raw(self),
                characterindex,
                charactercount,
                leadingspacing,
                trailingspacing,
                minimumadvance,
            )
            .ok()
        }
    }
    pub fn VerticalGlyphOrientation(&self) -> windows_core::Result<CanvasVerticalGlyphOrientation> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).VerticalGlyphOrientation)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetVerticalGlyphOrientation(
        &self,
        value: CanvasVerticalGlyphOrientation,
    ) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetVerticalGlyphOrientation)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn OpticalAlignment(&self) -> windows_core::Result<CanvasOpticalAlignment> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).OpticalAlignment)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetOpticalAlignment(&self, value: CanvasOpticalAlignment) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetOpticalAlignment)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn LastLineWrapping(&self) -> windows_core::Result<bool> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).LastLineWrapping)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
    pub fn SetLastLineWrapping(&self, value: bool) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).SetLastLineWrapping)(
                windows_core::Interface::as_raw(self),
                value,
            )
            .ok()
        }
    }
    pub fn Device(&self) -> windows_core::Result<CanvasDevice> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Device)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .and_then(|| windows_core::imp::from_abi(result__))
        }
    }
}
#[repr(C)]
pub struct ICanvasTextLayout_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub GetFormatChangeIndices: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut u32,
        *mut *mut i32,
    ) -> windows_core::HRESULT,
    pub Direction: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasTextDirection,
    ) -> windows_core::HRESULT,
    pub SetDirection: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasTextDirection,
    ) -> windows_core::HRESULT,
    pub DefaultFontFamily: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DefaultFontSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub DefaultFontStretch: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut FontStretch,
    ) -> windows_core::HRESULT,
    pub DefaultFontStyle:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut FontStyle) -> windows_core::HRESULT,
    pub DefaultFontWeight:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut FontWeight) -> windows_core::HRESULT,
    pub IncrementalTabStop:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub SetIncrementalTabStop:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32) -> windows_core::HRESULT,
    pub LineSpacing:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub SetLineSpacing:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32) -> windows_core::HRESULT,
    pub LineSpacingBaseline:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub SetLineSpacingBaseline:
        unsafe extern "system" fn(*mut core::ffi::c_void, f32) -> windows_core::HRESULT,
    pub DefaultLocaleName: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub VerticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasVerticalAlignment,
    ) -> windows_core::HRESULT,
    pub SetVerticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasVerticalAlignment,
    ) -> windows_core::HRESULT,
    pub HorizontalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasHorizontalAlignment,
    ) -> windows_core::HRESULT,
    pub SetHorizontalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasHorizontalAlignment,
    ) -> windows_core::HRESULT,
    pub TrimmingGranularity: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasTextTrimmingGranularity,
    ) -> windows_core::HRESULT,
    pub SetTrimmingGranularity: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasTextTrimmingGranularity,
    ) -> windows_core::HRESULT,
    pub TrimmingDelimiter: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetTrimmingDelimiter: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub TrimmingDelimiterCount:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub SetTrimmingDelimiterCount:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32) -> windows_core::HRESULT,
    pub WordWrapping: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasWordWrapping,
    ) -> windows_core::HRESULT,
    pub SetWordWrapping: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasWordWrapping,
    ) -> windows_core::HRESULT,
    pub Options: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasDrawTextOptions,
    ) -> windows_core::HRESULT,
    pub SetOptions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasDrawTextOptions,
    ) -> windows_core::HRESULT,
    pub LineSpacingMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasLineSpacingMode,
    ) -> windows_core::HRESULT,
    pub SetLineSpacingMode: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasLineSpacingMode,
    ) -> windows_core::HRESULT,
    pub TrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasTrimmingSign,
    ) -> windows_core::HRESULT,
    pub SetTrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasTrimmingSign,
    ) -> windows_core::HRESULT,
    pub CustomTrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetCustomTrimmingSign: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub RequestedSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut Size) -> windows_core::HRESULT,
    pub SetRequestedSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, Size) -> windows_core::HRESULT,
    pub GetMinimumLineLength:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut f32) -> windows_core::HRESULT,
    pub GetBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetCustomBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetFontFamily: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetFontSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut f32) -> windows_core::HRESULT,
    pub GetFontStretch: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut FontStretch,
    ) -> windows_core::HRESULT,
    pub GetFontStyle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut FontStyle,
    ) -> windows_core::HRESULT,
    pub GetFontWeight: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut FontWeight,
    ) -> windows_core::HRESULT,
    pub GetLocaleName: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetStrikethrough:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut bool) -> windows_core::HRESULT,
    pub GetUnderline:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut bool) -> windows_core::HRESULT,
    pub GetInlineObject: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetColor:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, i32, Color) -> windows_core::HRESULT,
    pub SetBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetCustomBrush: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetFontFamily: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetFontSize:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, i32, f32) -> windows_core::HRESULT,
    pub SetFontStretch: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        FontStretch,
    ) -> windows_core::HRESULT,
    pub SetFontStyle: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        FontStyle,
    ) -> windows_core::HRESULT,
    pub SetFontWeight: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        FontWeight,
    ) -> windows_core::HRESULT,
    pub SetLocaleName: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub SetStrikethrough:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, i32, bool) -> windows_core::HRESULT,
    pub SetUnderline:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, i32, bool) -> windows_core::HRESULT,
    pub SetInlineObject: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub DrawToTextRenderer: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
    ) -> windows_core::HRESULT,
    pub DrawToTextRendererWithCoords: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
    ) -> windows_core::HRESULT,
    pub LineMetrics: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut u32,
        *mut *mut CanvasLineMetrics,
    ) -> windows_core::HRESULT,
    pub ClusterMetrics: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut u32,
        *mut *mut CanvasClusterMetrics,
    ) -> windows_core::HRESULT,
    pub SetTypography: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub GetTypography: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
    pub LayoutBounds:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut Rect) -> windows_core::HRESULT,
    pub LayoutBoundsIncludingTrailingWhitespace:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut Rect) -> windows_core::HRESULT,
    pub LineCount:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub MaximumBidiReorderingDepth:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut i32) -> windows_core::HRESULT,
    pub DrawBounds:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut Rect) -> windows_core::HRESULT,
    pub HitTest: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut bool,
    ) -> windows_core::HRESULT,
    pub HitTestWithCoords: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut bool,
    ) -> windows_core::HRESULT,
    pub HitTestWithDescription: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut CanvasTextLayoutRegion,
        *mut bool,
    ) -> windows_core::HRESULT,
    pub HitTestWithDescriptionAndCoords: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut CanvasTextLayoutRegion,
        *mut bool,
    ) -> windows_core::HRESULT,
    pub HitTestWithDescriptionAndTrailingSide: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        windows_numerics::Vector2,
        *mut CanvasTextLayoutRegion,
        *mut bool,
        *mut bool,
    )
        -> windows_core::HRESULT,
    pub HitTestWithDescriptionAndCoordsAndTrailingSide:
        unsafe extern "system" fn(
            *mut core::ffi::c_void,
            f32,
            f32,
            *mut CanvasTextLayoutRegion,
            *mut bool,
            *mut bool,
        ) -> windows_core::HRESULT,
    pub GetCaretPosition: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        bool,
        *mut windows_numerics::Vector2,
    ) -> windows_core::HRESULT,
    pub GetCaretPositionWithDescription: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        bool,
        *mut CanvasTextLayoutRegion,
        *mut windows_numerics::Vector2,
    ) -> windows_core::HRESULT,
    pub GetCharacterRegions: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        *mut u32,
        *mut *mut CanvasTextLayoutRegion,
    ) -> windows_core::HRESULT,
    pub GetPairKerning:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut bool) -> windows_core::HRESULT,
    pub SetPairKerning:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, i32, bool) -> windows_core::HRESULT,
    pub GetLeadingCharacterSpacing:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut f32) -> windows_core::HRESULT,
    pub GetTrailingCharacterSpacing:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut f32) -> windows_core::HRESULT,
    pub GetMinimumCharacterAdvance:
        unsafe extern "system" fn(*mut core::ffi::c_void, i32, *mut f32) -> windows_core::HRESULT,
    pub SetCharacterSpacing: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        i32,
        i32,
        f32,
        f32,
        f32,
    ) -> windows_core::HRESULT,
    pub VerticalGlyphOrientation: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasVerticalGlyphOrientation,
    ) -> windows_core::HRESULT,
    pub SetVerticalGlyphOrientation: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasVerticalGlyphOrientation,
    ) -> windows_core::HRESULT,
    pub OpticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut CanvasOpticalAlignment,
    ) -> windows_core::HRESULT,
    pub SetOpticalAlignment: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasOpticalAlignment,
    ) -> windows_core::HRESULT,
    pub LastLineWrapping:
        unsafe extern "system" fn(*mut core::ffi::c_void, *mut bool) -> windows_core::HRESULT,
    pub SetLastLineWrapping:
        unsafe extern "system" fn(*mut core::ffi::c_void, bool) -> windows_core::HRESULT,
    pub Device: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextLayoutFactory,
    ICanvasTextLayoutFactory_Vtbl,
    0x9c1f7179_acd0_4680_93d5_95a6247e8f6b
);
#[repr(C)]
pub struct ICanvasTextLayoutFactory_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Create: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        *mut core::ffi::c_void,
        f32,
        f32,
        *mut *mut core::ffi::c_void,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextLayoutStatics,
    ICanvasTextLayoutStatics_Vtbl,
    0x7f2b8ffd_6935_4f60_b409_6394a19c5ebc
);
#[repr(C)]
pub struct ICanvasTextLayoutStatics_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub GetGlyphOrientationTransform: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        CanvasGlyphOrientation,
        bool,
        windows_numerics::Vector2,
        *mut windows_numerics::Matrix3x2,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextRenderer,
    ICanvasTextRenderer_Vtbl,
    0x9aaeece5_8d09_4a64_b322_af030421b2e4
);
windows_core::imp::interface_hierarchy!(
    ICanvasTextRenderer,
    windows_core::IUnknown,
    windows_core::IInspectable
);
#[repr(C)]
pub struct ICanvasTextRenderer_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTextRenderingParameters,
    ICanvasTextRenderingParameters_Vtbl,
    0xb20bf738_edb9_4eec_a12f_b6ae32e8ace6
);
#[repr(C)]
pub struct ICanvasTextRenderingParameters_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ICanvasTypography,
    ICanvasTypography_Vtbl,
    0xf15bc312_447f_44ed_8bec_7e40f4a4dfc8
);
#[repr(C)]
pub struct ICanvasTypography_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    IClosable,
    IClosable_Vtbl,
    0x30d5a829_7fa4_4026_83bb_d75bae4ea99e
);
windows_core::imp::interface_hierarchy!(
    IClosable,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl IClosable {
    pub fn Close(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).Close)(windows_core::Interface::as_raw(self))
                .ok()
        }
    }
}
#[repr(C)]
pub struct IClosable_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Close: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    ICoreWindow,
    ICoreWindow_Vtbl,
    0x79b9d5f2_879e_4b89_b798_79e47598030c
);
windows_core::imp::interface_hierarchy!(
    ICoreWindow,
    windows_core::IUnknown,
    windows_core::IInspectable
);
#[repr(C)]
pub struct ICoreWindow_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    IDirect3DDevice,
    IDirect3DDevice_Vtbl,
    0xa37624ab_8d5f_4650_9d3e_9eae3d9bc670
);
windows_core::imp::interface_hierarchy!(
    IDirect3DDevice,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl IDirect3DDevice {
    pub fn Trim(&self) -> windows_core::Result<()> {
        unsafe {
            (windows_core::Interface::vtable(self).Trim)(windows_core::Interface::as_raw(self)).ok()
        }
    }
}
#[repr(C)]
pub struct IDirect3DDevice_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Trim: unsafe extern "system" fn(*mut core::ffi::c_void) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IDirect3DSurface,
    IDirect3DSurface_Vtbl,
    0x0bf4a146_13c1_4694_bee3_7abf15eaf586
);
windows_core::imp::interface_hierarchy!(
    IDirect3DSurface,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl IDirect3DSurface {
    pub fn Description(&self) -> windows_core::Result<Direct3DSurfaceDescription> {
        unsafe {
            let mut result__ = core::mem::zeroed();
            (windows_core::Interface::vtable(self).Description)(
                windows_core::Interface::as_raw(self),
                &mut result__,
            )
            .map(|| result__)
        }
    }
}
#[repr(C)]
pub struct IDirect3DSurface_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
    pub Description: unsafe extern "system" fn(
        *mut core::ffi::c_void,
        *mut Direct3DSurfaceDescription,
    ) -> windows_core::HRESULT,
}
windows_core::imp::define_winrt_interface!(
    IGraphicsEffectSource,
    IGraphicsEffectSource_Vtbl,
    0x2d8f9ddc_4339_4eb9_9216_f9deb75658a2
);
windows_core::imp::interface_hierarchy!(
    IGraphicsEffectSource,
    windows_core::IUnknown,
    windows_core::IInspectable
);
#[repr(C)]
pub struct IGraphicsEffectSource_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    IRandomAccessStream,
    IRandomAccessStream_Vtbl,
    0x905a0fe1_bc53_11df_8c49_001e4fc686da
);
windows_core::imp::interface_hierarchy!(
    IRandomAccessStream,
    windows_core::IUnknown,
    windows_core::IInspectable
);
#[repr(C)]
pub struct IRandomAccessStream_Vtbl {
    pub base__: windows_core::IInspectable_Vtbl,
}
windows_core::imp::define_winrt_interface!(
    ISoftwareBitmap,
    ISoftwareBitmap_Vtbl,
    0x689e0708_7eef_483f_963f_da938818e073
);
#[repr(C)]
pub struct ISoftwareBitmap_Vtbl {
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
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Rect {
    pub x: f32,
    pub y: f32,
    pub width: f32,
    pub height: f32,
}
impl windows_core::imp::TypeKind for Rect {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for Rect {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"struct(Windows.Foundation.Rect;f4;f4;f4;f4)");
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.Foundation.Rect");
}
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Size {
    pub width: f32,
    pub height: f32,
}
impl windows_core::imp::TypeKind for Size {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for Size {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"struct(Windows.Foundation.Size;f4;f4)");
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Windows.Foundation.Size");
}
#[repr(transparent)]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct SoftwareBitmap(windows_core::IUnknown);
windows_core::imp::interface_hierarchy!(
    SoftwareBitmap,
    windows_core::IUnknown,
    windows_core::IInspectable
);
impl windows_core::RuntimeType for SoftwareBitmap {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::for_class::<Self, ISoftwareBitmap>();
}
unsafe impl windows_core::Interface for SoftwareBitmap {
    type Vtable = <ISoftwareBitmap as windows_core::Interface>::Vtable;
    const IID: windows_core::GUID = <ISoftwareBitmap as windows_core::Interface>::IID;
    const INSPECTABLE: bool = true;
}
impl core::ops::Deref for SoftwareBitmap {
    type Target = ISoftwareBitmap;
    fn deref(&self) -> &Self::Target {
        unsafe { core::mem::transmute(self) }
    }
}
impl windows_core::RuntimeName for SoftwareBitmap {
    const NAME: &'static str = "Windows.Graphics.Imaging.SoftwareBitmap";
}
unsafe impl Send for SoftwareBitmap {}
unsafe impl Sync for SoftwareBitmap {}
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
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct WindowId {
    pub value: u64,
}
impl windows_core::imp::TypeKind for WindowId {
    type TypeKind = windows_core::imp::CopyType;
}
impl windows_core::RuntimeType for WindowId {
    const SIGNATURE: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"struct(Microsoft.UI.WindowId;u8)");
    const NAME: windows_core::imp::ConstBuffer =
        windows_core::imp::ConstBuffer::from_slice(b"Microsoft.UI.WindowId");
}
