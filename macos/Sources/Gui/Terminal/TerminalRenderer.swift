import AppKit
import Metal
import QuartzCore
import Foundation

enum TerminalSearchMatchKind: Equatable {
    case none
    case match
    case selectedMatch
}

enum TerminalCursorVisualStyle: Equatable {
    case hidden
    case block
    case blockHollow
    case bar
    case underline
    case lock
}

struct TerminalGridMetrics {
    var cols: Int
    var rows: Int
    var cellWidthPx: UInt32
    var cellHeightPx: UInt32
}

struct TerminalViewRenderState {
    var isFocused: Bool
    var cursorBlinkOn: Bool
    var preedit: String?
    var hoverLinkCells: Set<Int> = []
    var focusGainedAt: TimeInterval? = nil
    var mousePositionPx: SIMD2<Float>? = nil
    var mousePressed: Bool = false
    var frameTime: TimeInterval = ProcessInfo.processInfo.systemUptime
}

private struct ShaderUniforms {
    var viewport: SIMD2<Float>
    var colorFlags: UInt32
    var pad: UInt32 = 0
}

private struct BackgroundUniforms {
    var viewport: SIMD2<Float>
    var offset: SIMD2<Float>
    var scale: SIMD2<Float>
    var bgColor: UInt32
    var imageOpacity: Float
    var repeatFlag: UInt32
    var colorFlags: UInt32
}

private struct GlyphInstance {
    var rect: SIMD4<Float>
    var uv: SIMD4<Float>
    var color: UInt32
    var flags: UInt32
    var bgColor: UInt32 = 0
    var pad1: UInt32 = 0
}

private struct RectInstance {
    var rect: SIMD4<Float>
    var color: UInt32
    var style: UInt32
    var thickness: Float
    var radius: Float
}

private struct ImageInstance {
    var rect: SIMD4<Float>
    var uv: SIMD4<Float>
}

struct TerminalRenderSnapshot {
    var cellWidthPx: CGFloat = 8
    var cellHeightPx: CGFloat = 16
    var paddingLeftPx: CGFloat = 0
    var paddingRightPx: CGFloat = 0
    var paddingTopPx: CGFloat = 0
    var paddingBottomPx: CGFloat = 0
    var scale: CGFloat = 2
    var cols: Int = 80
    var rows: Int = 24
    var cursor: TerminalCursorState = TerminalCursorState()
    var scrollbar: TerminalScrollbarState = TerminalScrollbarState()
}

/// Metal renderer for the terminal content area, following Ghostty's model:
/// a full-glyph atlas rasterized with CoreText, per-cell instanced quads for
/// text and decorations, and row-level caching driven by the render state's
/// dirty flags.
final class TerminalRenderer {
    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    constant uint COLOR_FLAG_DISPLAY_P3 = 1u;
    constant uint COLOR_FLAG_LINEAR_BLENDING = 2u;
    constant uint COLOR_FLAG_LINEAR_CORRECTION = 4u;

    struct Uniforms {
        float2 viewport;
        uint color_flags;
        uint pad;
    };

    struct BackgroundUniforms {
        float2 viewport;
        float2 offset;
        float2 scale;
        uint bg_color;
        float image_opacity;
        uint repeat_flag;
        uint color_flags;
    };

    struct FullscreenOut {
        float4 position [[position]];
    };

    vertex FullscreenOut fullscreen_vertex(uint vid [[vertex_id]]) {
        float4 position;
        position.x = (vid == 2) ? 3.0 : -1.0;
        position.y = (vid == 0) ? -3.0 : 1.0;
        position.zw = 1.0;
        FullscreenOut out;
        out.position = position;
        return out;
    }

    // Color space conversion matching Ghostty's shaders.metal:
    // D50-adapted sRGB to XYZ and XYZ to Display P3 matrices.
    constant float3x3 sRGB_XYZ = transpose(float3x3(
      0.4360747, 0.3850649, 0.1430804,
      0.2225045, 0.7168786, 0.0606169,
      0.0139322, 0.0971045, 0.7141733
    ));
    constant float3x3 XYZ_DP3 = transpose(float3x3(
      2.40414768, -0.99010704, -0.39759019,
     -0.84239098,  1.79905954,  0.01597023,
      0.04838763, -0.09752546,  1.27393636
    ));
    constant float3x3 sRGB_DP3 = XYZ_DP3 * sRGB_XYZ;

    float4 linearize(float4 srgb) {
        bool3 cutoff = srgb.rgb <= 0.04045;
        float3 lower = srgb.rgb / 12.92;
        float3 higher = pow((srgb.rgb + 0.055) / 1.055, 2.4);
        srgb.rgb = mix(higher, lower, float3(cutoff));
        return srgb;
    }
    float linearize(float v) {
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4);
    }

    float4 unlinearize(float4 linear) {
        bool3 cutoff = linear.rgb <= 0.0031308;
        float3 lower = linear.rgb * 12.92;
        float3 higher = pow(linear.rgb, 1.0 / 2.4) * 1.055 - 0.055;
        linear.rgb = mix(higher, lower, float3(cutoff));
        return linear;
    }
    float unlinearize(float v) {
        return v <= 0.0031308 ? v * 12.92 : pow(v, 1.0 / 2.4) * 1.055 - 0.055;
    }

    float luminance(float3 color) {
        return dot(color, float3(0.2126, 0.7152, 0.0722));
    }

    float4 unpackColor(uint c) {
        return float4(
            float((c >> 0) & 0xFFu) / 255.0,
            float((c >> 8) & 0xFFu) / 255.0,
            float((c >> 16) & 0xFFu) / 255.0,
            float((c >> 24) & 0xFFu) / 255.0);
    }

    // Loads a 4 byte non-premultiplied RGBA color, converts it to the output
    // color space (Display P3), optionally linearizes and premultiplies it.
    float4 load_color(uint packed, uint flags) {
        float4 color = unpackColor(packed);
        bool display_p3 = (flags & COLOR_FLAG_DISPLAY_P3) != 0u;
        bool linear = (flags & COLOR_FLAG_LINEAR_BLENDING) != 0u;
        if (display_p3 && !linear) {
            color.rgb *= color.a;
            return color;
        }
        color = linearize(color);
        if (!display_p3) {
            color.rgb = sRGB_DP3 * color.rgb;
        }
        if (!linear) {
            color = unlinearize(color);
        }
        color.rgb *= color.a;
        return color;
    }

    fragment float4 bg_color_fragment(FullscreenOut in [[stage_in]],
                                      constant BackgroundUniforms& u [[buffer(0)]]) {
        return load_color(u.bg_color, u.color_flags);
    }

    fragment float4 bg_image_fragment(FullscreenOut in [[stage_in]],
                                      constant BackgroundUniforms& u [[buffer(0)]],
                                      texture2d<float> image [[texture(0)]]) {
        float2 tex_coord = (in.position.xy - u.offset) * u.scale;
        if (u.repeat_flag != 0u) {
            float2 tex_size = float2(image.get_width(), image.get_height());
            tex_coord = fmod(fmod(tex_coord, tex_size) + tex_size, tex_size);
        }
        constexpr sampler s(coord::pixel, address::clamp_to_zero, filter::linear);
        float4 rgba = image.sample(s, tex_coord);
        if ((u.color_flags & COLOR_FLAG_LINEAR_BLENDING) == 0u) {
            rgba = unlinearize(rgba);
        }
        rgba.rgb *= rgba.a;
        uint opaque = (u.bg_color & 0x00FFFFFFu) | 0xFF000000u;
        float4 bg_color = load_color(opaque, u.color_flags);
        float bg_alpha = float((u.bg_color >> 24) & 0xFFu) / 255.0;
        float alpha = max(bg_alpha, 0.000001);
        rgba *= min(u.image_opacity, 1.0 / alpha);
        rgba += max(float4(0.0), float4(bg_color.rgb, 1.0) * (1.0 - rgba.a));
        rgba *= bg_alpha;
        return rgba;
    }

    struct GlyphInstance {
        float4 rect;
        float4 uv;
        uint color;
        uint flags;
        uint bg_color;
        uint pad1;
    };

    struct RectInstance {
        float4 rect;
        uint color;
        uint style;
        float thickness;
        float radius;
    };

    struct GlyphOut {
        float4 position [[position]];
        float4 color [[flat]];
        float4 bg_color [[flat]];
        float2 uv;
        uint atlas [[flat]];
        uint color_flags [[flat]];
    };

    vertex GlyphOut glyph_vertex(uint vid [[vertex_id]],
                                 uint iid [[instance_id]],
                                 const device GlyphInstance* instances [[buffer(0)]],
                                 constant Uniforms& u [[buffer(1)]]) {
        GlyphInstance in = instances[iid];
        float2 corner = float2((vid == 1 || vid == 3) ? 1.0 : 0.0,
                               (vid == 2 || vid == 3) ? 1.0 : 0.0);
        float2 px = in.rect.xy + corner * in.rect.zw;
        float2 ndc = float2(px.x / u.viewport.x * 2.0 - 1.0,
                            1.0 - px.y / u.viewport.y * 2.0);
        GlyphOut out;
        out.position = float4(ndc, 0.0, 1.0);
        uint linear_flags = (u.color_flags & COLOR_FLAG_DISPLAY_P3) | COLOR_FLAG_LINEAR_BLENDING;
        out.color = load_color(in.color, linear_flags);
        out.bg_color = load_color(in.bg_color, linear_flags);
        out.uv = in.uv.xy + corner * in.uv.zw;
        out.atlas = in.flags;
        out.color_flags = u.color_flags;
        return out;
    }

    fragment float4 glyph_fragment(GlyphOut in [[stage_in]],
                                   texture2d<float> grayscale [[texture(0)]],
                                   texture2d<float> colorAtlas [[texture(1)]]) {
        constexpr sampler s(coord::pixel, address::clamp_to_edge, filter::nearest);
        bool linear_blending = (in.color_flags & COLOR_FLAG_LINEAR_BLENDING) != 0u;
        if (in.atlas == 0u) {
            float4 color = in.color;
            if (!linear_blending) {
                if (color.a > 0.0) {
                    color.rgb /= color.a;
                    color = unlinearize(color);
                    color.rgb *= color.a;
                }
            }
            float a = grayscale.sample(s, in.uv).r;
            if ((in.color_flags & COLOR_FLAG_LINEAR_CORRECTION) != 0u) {
                float4 bg = in.bg_color;
                float fg_l = luminance(color.rgb);
                float bg_l = luminance(bg.rgb);
                if (abs(fg_l - bg_l) > 0.001) {
                    float blend_l = linearize(unlinearize(fg_l) * a + unlinearize(bg_l) * (1.0 - a));
                    a = clamp((blend_l - bg_l) / (fg_l - bg_l), 0.0, 1.0);
                }
            }
            color *= a;
            return color;
        }
        float4 color = colorAtlas.sample(s, in.uv);
        if (linear_blending) {
            return color;
        }
        if (color.a > 0.0) {
            color.rgb /= color.a;
            color = unlinearize(color);
            color.rgb *= color.a;
        }
        return color;
    }

    struct RectOut {
        float4 position [[position]];
        float4 color [[flat]];
        float2 local;
        float2 size;
        uint style;
        float thickness;
        float radius;
    };

    vertex RectOut rect_vertex(uint vid [[vertex_id]],
                               uint iid [[instance_id]],
                               const device RectInstance* instances [[buffer(0)]],
                               constant Uniforms& u [[buffer(1)]]) {
        RectInstance in = instances[iid];
        float2 corner = float2((vid == 1 || vid == 3) ? 1.0 : 0.0,
                               (vid == 2 || vid == 3) ? 1.0 : 0.0);
        float2 px = in.rect.xy + corner * in.rect.zw;
        float2 ndc = float2(px.x / u.viewport.x * 2.0 - 1.0,
                            1.0 - px.y / u.viewport.y * 2.0);
        RectOut out;
        out.position = float4(ndc, 0.0, 1.0);
        out.color = load_color(in.color, u.color_flags);
        out.local = corner * in.rect.zw;
        out.size = in.rect.zw;
        out.style = in.style;
        out.thickness = in.thickness;
        out.radius = in.radius;
        return out;
    }

    static float roundedBoxSDF(float2 p, float2 halfSize, float r) {
        float2 q = abs(p) - halfSize + r;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    }

    fragment float4 rect_fragment(RectOut in [[stage_in]]) {
        float t = max(in.thickness, 1.0);
        float alpha = 1.0;
        float2 p = in.local;
        if (in.style == 0u) {
            alpha = 1.0;
        } else if (in.style == 4u) {
            float2 center = in.size * 0.5;
            float d = roundedBoxSDF(p - center, in.size * 0.5, min(in.radius, min(in.size.x, in.size.y) * 0.5));
            alpha = clamp(0.5 - d, 0.0, 1.0);
        } else if (in.style == 5u) {
            float edge = min(min(p.x, in.size.x - p.x), min(p.y, in.size.y - p.y));
            alpha = clamp(t - edge + 0.5, 0.0, 1.0);
        } else if (in.style == 1u) {
            float mid = in.size.y * 0.5;
            float period = max(4.0, t * 4.0);
            float center = mid - sin(p.x / period * 6.28318530718) * (in.size.y * 0.5 - t * 0.5);
            float d = abs(p.y - center);
            alpha = clamp(0.5 + t * 0.5 - d, 0.0, 1.0);
        } else if (in.style == 2u) {
            float period = max(2.0, t * 3.0);
            float on = (fmod(p.x, period) < t * 1.5) ? 1.0 : 0.0;
            float d = abs(p.y - in.size.y * 0.5);
            alpha = on * clamp(0.5 + t * 0.5 - d, 0.0, 1.0);
        } else if (in.style == 3u) {
            float period = max(4.0, t * 5.5);
            float on = (fmod(p.x, period) < t * 3.5) ? 1.0 : 0.0;
            float d = abs(p.y - in.size.y * 0.5);
            alpha = on * clamp(0.5 + t * 0.5 - d, 0.0, 1.0);
        }
        float a = alpha;
        return in.color * a;
    }

    struct ImageInstance {
        float4 rect;
        float4 uv;
    };

    struct ImageOut {
        float4 position [[position]];
        float2 uv;
        uint color_flags [[flat]];
    };

    vertex ImageOut image_vertex(uint vid [[vertex_id]],
                                 const device ImageInstance* instances [[buffer(0)]],
                                 constant Uniforms& u [[buffer(1)]]) {
        ImageInstance in = instances[0];
        float2 corner = float2((vid == 1 || vid == 3) ? 1.0 : 0.0,
                               (vid == 2 || vid == 3) ? 1.0 : 0.0);
        float2 px = in.rect.xy + corner * in.rect.zw;
        float2 ndc = float2(px.x / u.viewport.x * 2.0 - 1.0,
                            1.0 - px.y / u.viewport.y * 2.0);
        ImageOut out;
        out.position = float4(ndc, 0.0, 1.0);
        out.uv = in.uv.xy + corner * in.uv.zw;
        out.color_flags = u.color_flags;
        return out;
    }

    fragment float4 image_fragment(ImageOut in [[stage_in]],
                                   texture2d<float> image [[texture(0)]]) {
        constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
        float4 rgba = image.sample(s, in.uv);
        if ((in.color_flags & COLOR_FLAG_LINEAR_BLENDING) == 0u) {
            rgba = unlinearize(rgba);
        }
        rgba.rgb *= rgba.a;
        return rgba;
    }
    """

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let glyphVertexFn: MTLFunction
    private let glyphFragmentFn: MTLFunction
    private let rectVertexFn: MTLFunction
    private let rectFragmentFn: MTLFunction
    private let imageVertexFn: MTLFunction
    private let imageFragmentFn: MTLFunction
    private let fullscreenVertexFn: MTLFunction
    private let bgColorFragmentFn: MTLFunction
    private let bgImageFragmentFn: MTLFunction
    private var glyphPipeline: MTLRenderPipelineState
    private var rectPipeline: MTLRenderPipelineState
    private var imagePipeline: MTLRenderPipelineState
    private var bgColorPipeline: MTLRenderPipelineState
    private var bgImagePipeline: MTLRenderPipelineState
    private var pipelinePixelFormat: MTLPixelFormat = .bgra8Unorm
    private var colorFlags: UInt32 = 0
    private var customShaderProgram: TerminalCustomShaderProgram?
    private var customShaderPaths: [String] = []
    private(set) var customShaderCompileCount = 0
    private var customShaderPixelFormat: MTLPixelFormat?
    private var customTextureA: MTLTexture?
    private var customTextureB: MTLTexture?
    private var shadertoyClock = ShadertoyClock()
    private var shadertoyUniformBuilder = ShadertoyUniformBuilder()
    private var customUniformBuffers: [MTLBuffer?] = [nil, nil, nil]

    var hasActiveCustomShaders: Bool {
        !(customShaderProgram?.isEmpty ?? true)
    }

    private var shaper: TerminalTextShaper?
    private var fontSet: TerminalFontSet?
    private let publishLock = NSLock()
    private var published = TerminalRenderSnapshot()

    private var grayTexture: MTLTexture?
    private var colorTexture: MTLTexture?
    private var backgroundTexture: MTLTexture?
    private var backgroundTextureKey: String?

    private var viewportPx: CGSize = .zero
    private var scale: CGFloat = 2
    private var paddingLeftPx: CGFloat = 0
    private var paddingRightPx: CGFloat = 0
    private var paddingTopPx: CGFloat = 0
    private var paddingBottomPx: CGFloat = 0

    private(set) var gridCols = 0
    private(set) var gridRows = 0

    private struct CachedRow {
        var id: UInt64
        var cells: [TerminalCell]
        var rectsBg: [RectInstance]
        var underGlyphs: [GlyphInstance]
        var glyphs: [GlyphInstance]
        var overGlyphs: [GlyphInstance]
    }

    private var rowCache: [Int: CachedRow] = [:]
    private var latestCellsByRow: [Int: [TerminalCell]] = [:]
    private var pendingFullRebuild = true
    private var lastOverrideRow: Int?
    private var lastDefaultBg: Rgb?
    private var lastDefaultFg: Rgb?
    private var lastHighlight = TerminalHighlightState()

    private let inFlight = DispatchSemaphore(value: 3)
    private var glyphBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var rectBuffers: [MTLBuffer?] = [nil, nil, nil]
    private var bufferSlot = 0

    private struct CachedImageTexture {
        var generation: UInt64
        var texture: MTLTexture
        var width: Int
        var height: Int
        var lastUsedFrame: UInt64
    }

    private struct PreparedImage {
        var layer: Int
        var instance: ImageInstance
        var texture: MTLTexture
    }

    private var imageTextures: [UInt32: CachedImageTexture] = [:]
    private var frameCounter: UInt64 = 0
    private let maxImageTextures = 16

    private struct PipelineSet {
        var glyph: MTLRenderPipelineState
        var rect: MTLRenderPipelineState
        var image: MTLRenderPipelineState
        var bgColor: MTLRenderPipelineState
        var bgImage: MTLRenderPipelineState
    }

    private static func makePipelines(
        device: MTLDevice,
        glyphVertex: MTLFunction,
        glyphFragment: MTLFunction,
        rectVertex: MTLFunction,
        rectFragment: MTLFunction,
        imageVertex: MTLFunction,
        imageFragment: MTLFunction,
        fullscreenVertex: MTLFunction,
        bgColorFragment: MTLFunction,
        bgImageFragment: MTLFunction,
        pixelFormat: MTLPixelFormat
    ) -> PipelineSet? {
        func makePipeline(vertex: MTLFunction, fragment: MTLFunction, label: String) -> MTLRenderPipelineState? {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.label = label
            descriptor.vertexFunction = vertex
            descriptor.fragmentFunction = fragment
            descriptor.colorAttachments[0].pixelFormat = pixelFormat
            let attachment = descriptor.colorAttachments[0]!
            attachment.isBlendingEnabled = true
            attachment.rgbBlendOperation = .add
            attachment.alphaBlendOperation = .add
            attachment.sourceRGBBlendFactor = .one
            attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
            attachment.sourceAlphaBlendFactor = .one
            attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: descriptor)
        }

        guard let glyph = makePipeline(vertex: glyphVertex, fragment: glyphFragment, label: "terminal-glyph"),
              let rect = makePipeline(vertex: rectVertex, fragment: rectFragment, label: "terminal-rect"),
              let image = makePipeline(vertex: imageVertex, fragment: imageFragment, label: "terminal-image"),
              let bgColor = makePipeline(vertex: fullscreenVertex, fragment: bgColorFragment, label: "terminal-bg-color"),
              let bgImage = makePipeline(vertex: fullscreenVertex, fragment: bgImageFragment, label: "terminal-bg-image")
        else { return nil }
        return PipelineSet(glyph: glyph, rect: rect, image: image, bgColor: bgColor, bgImage: bgImage)
    }

    static func outputPixelFormat(for blending: AlphaBlending) -> MTLPixelFormat {
        blending.isLinear ? .bgra8Unorm_srgb : .bgra8Unorm
    }

    static func colorFlags(alphaBlending: AlphaBlending, colorspace: WindowColorspace) -> UInt32 {
        var flags: UInt32 = 0
        if colorspace == .displayP3 { flags |= 1 }
        if alphaBlending.isLinear { flags |= 2 }
        if alphaBlending.isCorrected { flags |= 4 }
        return flags
    }

    static func make(initialBlending: AlphaBlending = .native) -> TerminalRenderer? {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue()
        else { return nil }
        let pixelFormat = outputPixelFormat(for: initialBlending)
        guard let library = try? device.makeLibrary(source: shaderSource, options: nil),
              let glyphVertex = library.makeFunction(name: "glyph_vertex"),
              let glyphFragment = library.makeFunction(name: "glyph_fragment"),
              let rectVertex = library.makeFunction(name: "rect_vertex"),
              let rectFragment = library.makeFunction(name: "rect_fragment"),
              let imageVertex = library.makeFunction(name: "image_vertex"),
              let imageFragment = library.makeFunction(name: "image_fragment"),
              let fullscreenVertex = library.makeFunction(name: "fullscreen_vertex"),
              let bgColorFragment = library.makeFunction(name: "bg_color_fragment"),
              let bgImageFragment = library.makeFunction(name: "bg_image_fragment"),
              let pipelines = makePipelines(
                  device: device,
                  glyphVertex: glyphVertex,
                  glyphFragment: glyphFragment,
                  rectVertex: rectVertex,
                  rectFragment: rectFragment,
                  imageVertex: imageVertex,
                  imageFragment: imageFragment,
                  fullscreenVertex: fullscreenVertex,
                  bgColorFragment: bgColorFragment,
                  bgImageFragment: bgImageFragment,
                  pixelFormat: pixelFormat
              )
        else { return nil }

        return TerminalRenderer(
            device: device,
            queue: queue,
            glyphVertexFn: glyphVertex,
            glyphFragmentFn: glyphFragment,
            rectVertexFn: rectVertex,
            rectFragmentFn: rectFragment,
            imageVertexFn: imageVertex,
            imageFragmentFn: imageFragment,
            fullscreenVertexFn: fullscreenVertex,
            bgColorFragmentFn: bgColorFragment,
            bgImageFragmentFn: bgImageFragment,
            pipelines: pipelines,
            pixelFormat: pixelFormat
        )
    }

    private init(
        device: MTLDevice,
        queue: MTLCommandQueue,
        glyphVertexFn: MTLFunction,
        glyphFragmentFn: MTLFunction,
        rectVertexFn: MTLFunction,
        rectFragmentFn: MTLFunction,
        imageVertexFn: MTLFunction,
        imageFragmentFn: MTLFunction,
        fullscreenVertexFn: MTLFunction,
        bgColorFragmentFn: MTLFunction,
        bgImageFragmentFn: MTLFunction,
        pipelines: PipelineSet,
        pixelFormat: MTLPixelFormat
    ) {
        self.device = device
        self.queue = queue
        self.glyphVertexFn = glyphVertexFn
        self.glyphFragmentFn = glyphFragmentFn
        self.rectVertexFn = rectVertexFn
        self.rectFragmentFn = rectFragmentFn
        self.imageVertexFn = imageVertexFn
        self.imageFragmentFn = imageFragmentFn
        self.fullscreenVertexFn = fullscreenVertexFn
        self.bgColorFragmentFn = bgColorFragmentFn
        self.bgImageFragmentFn = bgImageFragmentFn
        self.glyphPipeline = pipelines.glyph
        self.rectPipeline = pipelines.rect
        self.imagePipeline = pipelines.image
        self.bgColorPipeline = pipelines.bgColor
        self.bgImagePipeline = pipelines.bgImage
        self.pipelinePixelFormat = pixelFormat
    }

    // MARK: - Layout & configuration

    func invalidateAll() {
        pendingFullRebuild = true
        rowCache.removeAll(keepingCapacity: true)
        publishLock.lock()
        latestCellsByRow.removeAll(keepingCapacity: true)
        published.cursor = TerminalCursorState()
        publishLock.unlock()
        lastOverrideRow = nil
        lastDefaultBg = nil
        lastDefaultFg = nil
        lastHighlight = TerminalHighlightState()
        backgroundTexture = nil
        backgroundTextureKey = nil
    }

    func prepare(
        config: GuiConfig,
        fontSet preparedFonts: TerminalFontSet,
        viewportPx: CGSize,
        scale: CGFloat,
        tokens: ThemeTokens
    ) -> TerminalGridMetrics {
        self.viewportPx = viewportPx
        self.scale = max(1, scale)
        let targetPixelFormat = Self.outputPixelFormat(for: config.alphaBlending)
        let flags = Self.colorFlags(alphaBlending: config.alphaBlending, colorspace: config.windowColorspace)
        let pixelFormatChanged = targetPixelFormat != pipelinePixelFormat
        if targetPixelFormat != pipelinePixelFormat || flags != colorFlags {
            if targetPixelFormat != pipelinePixelFormat,
               let rebuilt = Self.makePipelines(
                   device: device,
                   glyphVertex: glyphVertexFn,
                   glyphFragment: glyphFragmentFn,
                   rectVertex: rectVertexFn,
                   rectFragment: rectFragmentFn,
                   imageVertex: imageVertexFn,
                   imageFragment: imageFragmentFn,
                   fullscreenVertex: fullscreenVertexFn,
                   bgColorFragment: bgColorFragmentFn,
                   bgImageFragment: bgImageFragmentFn,
                   pixelFormat: targetPixelFormat
               )
            {
                glyphPipeline = rebuilt.glyph
                rectPipeline = rebuilt.rect
                imagePipeline = rebuilt.image
                bgColorPipeline = rebuilt.bgColor
                bgImagePipeline = rebuilt.bgImage
                pipelinePixelFormat = targetPixelFormat
            }
            colorFlags = flags
        }

        // Match Ghostty (generic.zig): recompile custom shaders only when the
        // configured path list changes (plus when the render target pixel
        // format changes, which forces a new pipeline). File mtimes are not
        // watched, so editing a shader on disk requires a config reload.
        let pathsChanged = customShaderPaths != config.customShaders
        let shaderFormatChanged = customShaderPixelFormat != pipelinePixelFormat
        if pathsChanged || shaderFormatChanged {
            customShaderPaths = config.customShaders
            customShaderPixelFormat = pipelinePixelFormat
            if config.customShaders.isEmpty {
                customShaderProgram = nil
            } else {
                let compiled = TerminalCustomShaderProgram.compile(
                    device: device,
                    paths: config.customShaders,
                    pixelFormat: pipelinePixelFormat
                )
                customShaderProgram = compiled.isEmpty ? nil : compiled
                customShaderCompileCount += 1
            }
            if pathsChanged || pixelFormatChanged || shaderFormatChanged {
                customTextureA = nil
                customTextureB = nil
            }
            pendingFullRebuild = true
        }

        if preparedFonts.key != fontSet?.key || shaper == nil {
            fontSet = preparedFonts
            if let existing = shaper {
                existing.reset(fonts: preparedFonts)
            } else {
                shaper = TerminalTextShaper(fonts: preparedFonts)
            }
            grayTexture = nil
            colorTexture = nil
            pendingFullRebuild = true
        }

        let style = Self.styleHash(config: config, tokens: tokens)
        if lastStyleHash != style {
            lastStyleHash = style
            pendingFullRebuild = true
        }

        paddingLeftPx = round(CGFloat(config.paddingLeft) * self.scale)
        paddingRightPx = round(CGFloat(config.paddingRight) * self.scale)
        paddingTopPx = round(CGFloat(config.paddingTop) * self.scale)
        paddingBottomPx = round(CGFloat(config.paddingBottom) * self.scale)

        guard let font = fontSet else {
            return TerminalGridMetrics(cols: gridCols, rows: gridRows, cellWidthPx: 8, cellHeightPx: 16)
        }
        let usableW = max(1, viewportPx.width - paddingLeftPx - paddingRightPx)
        let usableH = max(1, viewportPx.height - paddingTopPx - paddingBottomPx)
        let cols = max(2, Int(floor(usableW / font.cellWidth)))
        let rows = max(2, Int(floor(usableH / font.cellHeight)))
        if config.windowPaddingBalance != .disabled {
            let explicit = TerminalPaddingBalance(
                top: Int(paddingTopPx),
                bottom: Int(paddingBottomPx),
                left: Int(paddingLeftPx),
                right: Int(paddingRightPx)
            )
            let balanced = TerminalPaddingBalancer.balanced(
                viewportWidth: Int(viewportPx.width.rounded()),
                viewportHeight: Int(viewportPx.height.rounded()),
                cols: cols,
                rows: rows,
                cellWidth: Int(font.cellWidth.rounded()),
                cellHeight: Int(font.cellHeight.rounded()),
                explicit: explicit,
                mode: config.windowPaddingBalance
            )
            paddingLeftPx = CGFloat(balanced.left)
            paddingRightPx = CGFloat(balanced.right)
            paddingTopPx = CGFloat(balanced.top)
            paddingBottomPx = CGFloat(balanced.bottom)
        }
        if cols != gridCols || rows != gridRows {
            gridCols = cols
            gridRows = rows
            pendingFullRebuild = true
        }

        publishLock.lock()
        published.cellWidthPx = font.cellWidth
        published.cellHeightPx = font.cellHeight
        published.paddingLeftPx = paddingLeftPx
        published.paddingRightPx = paddingRightPx
        published.paddingTopPx = paddingTopPx
        published.paddingBottomPx = paddingBottomPx
        published.scale = self.scale
        published.cols = cols
        published.rows = rows
        publishLock.unlock()

        return TerminalGridMetrics(
            cols: cols,
            rows: rows,
            cellWidthPx: UInt32(max(1, round(font.cellWidth))),
            cellHeightPx: UInt32(max(1, round(font.cellHeight)))
        )
    }

    private var lastStyleHash: Int?

    private static func metricKey(_ adjust: MetricAdjust) -> String {
        "\(adjust.isPercent ? "%" : "px"):\(adjust.amount)"
    }

    static func styleHash(config: GuiConfig, tokens: ThemeTokens) -> Int {
        var hasher = Hasher()
        let theme = tokens.terminal
        hasher.combine(theme.name)
        hasher.combine(theme.background)
        hasher.combine(theme.foreground)
        hasher.combine(theme.cursor)
        hasher.combine(theme.selectionBackground)
        hasher.combine(theme.selectionForeground)
        for color in theme.palette {
            hasher.combine(color)
        }
        hasher.combine(tokens.light)
        hasher.combine(config.cursorStyle)
        hasher.combine(config.cursorOpacity)
        hasher.combine(config.cursorTextColor)
        hasher.combine(config.cursorBlink)
        hasher.combine(config.boldColor)
        hasher.combine(config.faintOpacity)
        hasher.combine(config.fontShapingBreakCursor)
        hasher.combine(config.minimumContrast)
        hasher.combine(config.backgroundOpacity)
        hasher.combine(config.backgroundImage)
        hasher.combine(config.backgroundImageOpacity)
        hasher.combine(config.backgroundImageFit)
        hasher.combine(config.backgroundImagePosition)
        hasher.combine(config.backgroundImageRepeat)
        hasher.combine(config.paddingLeft)
        hasher.combine(config.paddingRight)
        hasher.combine(config.paddingTop)
        hasher.combine(config.paddingBottom)
        hasher.combine(config.windowPaddingBalance)
        hasher.combine(config.windowPaddingColor)
        hasher.combine(metricKey(config.adjustUnderlinePosition))
        hasher.combine(metricKey(config.adjustUnderlineThickness))
        hasher.combine(metricKey(config.adjustStrikethroughPosition))
        hasher.combine(metricKey(config.adjustStrikethroughThickness))
        hasher.combine(metricKey(config.adjustOverlinePosition))
        hasher.combine(metricKey(config.adjustOverlineThickness))
        hasher.combine(metricKey(config.adjustCursorThickness))
        hasher.combine(metricKey(config.adjustCursorHeight))
        hasher.combine(config.searchForeground)
        hasher.combine(config.searchBackground)
        hasher.combine(config.searchSelectedForeground)
        hasher.combine(config.searchSelectedBackground)
        hasher.combine(config.backgroundOpacityCells)
        return hasher.finalize()
    }

    // MARK: - Published snapshot for the UI thread

    func snapshot() -> TerminalRenderSnapshot {
        publishLock.lock(); defer { publishLock.unlock() }
        return published
    }

    func lineText(row: Int) -> String? {
        guard let cells = lineCellTexts(row: row) else { return nil }
        return cells.joined()
    }

    /// Per-column cell text for a row (one entry per grid column, spaces for
    /// empty cells). Used to map URL detector ranges back to columns.
    func lineCellTexts(row: Int) -> [String]? {
        publishLock.lock(); defer { publishLock.unlock() }
        guard row >= 0, row < published.rows else { return nil }
        let cols = published.cols
        guard cols > 0 else { return nil }
        var chars = [String](repeating: " ", count: cols)
        if let cells = latestCellsByRow[row] {
            for cell in cells where cell.col >= 0 && cell.col < cols {
                chars[cell.col] = cell.text.isEmpty ? " " : cell.text
            }
        }
        return chars
    }

    // MARK: - Drawing

    func draw(
        drawable: CAMetalDrawable,
        reader: TerminalRenderFrameReader,
        config: GuiConfig,
        tokens: ThemeTokens,
        state: TerminalViewRenderState,
        backgroundImage: TerminalBackgroundImage?
    ) {
        guard let fontSet, let shaper else { return }
        guard viewportPx.width > 0, viewportPx.height > 0 else { return }

        let cellW = fontSet.cellWidth
        let cellH = fontSet.cellHeight
        let baseline = fontSet.baselineFromTop
        let originX = CGFloat(paddingLeftPx)
        let originY = CGFloat(paddingTopPx)

        var finalBgRects: [RectInstance] = []
        var finalUnderGlyphs: [GlyphInstance] = []
        var finalGlyphs: [GlyphInstance] = []
        var finalOverGlyphs: [GlyphInstance] = []
        var cursorUnderGlyphs: [GlyphInstance] = []
        var cursorOverGlyphs: [GlyphInstance] = []
        var finalRectsMid: [RectInstance] = []
        var overlayGlyphs: [GlyphInstance] = []
        var imagePlacements: [TerminalImagePlacement] = []
        var backgroundLayout: TerminalBackgroundLayout?
        var activeBackgroundTexture: MTLTexture?
        var renderBgColorPacked: UInt32 = 0
        var built = false
        var latestMeta: TerminalRenderMeta?
        var finalResolvedCursorStyle: TerminalCursorVisualStyle = .hidden

        for _ in 0..<2 {
            shaper.clearOverflow()
            var prepared = false
            var isFullRebuild = false
            var forcedRows: Set<Int> = []
            var blockOverrideActive = false
            var resolvedCursorStyle: TerminalCursorVisualStyle = .hidden
            var cursorSpan: ClosedRange<Int> = 0...0
            var cursorOverrideRow: Int?
            var overflow = false

            let meta = reader.readFrame { meta, row in
                if !prepared {
                    prepared = true
                    let sizeChanged: Bool
                    if let lastRows = lastMetaRows, let lastCols = lastMetaCols {
                        sizeChanged = lastRows != meta.rows || lastCols != meta.cols
                    } else {
                        sizeChanged = false
                    }
                    let full = pendingFullRebuild
                        || meta.fullDirty
                        || lastDefaultBg != meta.defaultBg
                        || lastDefaultFg != meta.defaultFg
                        || sizeChanged

                    isFullRebuild = full
                    lastDefaultBg = meta.defaultBg
                    lastDefaultFg = meta.defaultFg
                    let highlight = TerminalHighlightState(
                        selectionHash: meta.selectionHash,
                        selectionRows: meta.selectionRows,
                        searchMatchCells: meta.searchMatchCells,
                        activeSearchCells: meta.activeSearchCells,
                        linkCells: state.hoverLinkCells
                    )
                    let highlightRows = TerminalHighlightState.changedRows(from: lastHighlight, to: highlight)
                    lastHighlight = highlight
                    pendingFullRebuild = false

                    resolvedCursorStyle = Self.resolveCursorStyle(
                        cursor: meta.cursor,
                        terminalStyle: Self.effectiveCursorStyle(config: config, cursorStyle: meta.cursor.style),
                        isFocused: state.isFocused,
                        blinkOn: state.cursorBlinkOn,
                        preeditActive: !(state.preedit?.isEmpty ?? true)
                    )
                    blockOverrideActive = resolvedCursorStyle == .block && state.isFocused
                    cursorOverrideRow = blockOverrideActive ? meta.cursor.row : nil

                    if full {
                        rowCache.removeAll(keepingCapacity: true)
                        publishLock.lock()
                        latestCellsByRow.removeAll(keepingCapacity: true)
                        publishLock.unlock()
                    }
                    if !full { forcedRows.formUnion(highlightRows) }
                    if let row = cursorOverrideRow { forcedRows.insert(row) }
                    if let last = lastOverrideRow { forcedRows.insert(last) }
                }

                let needsRebuild = isFullRebuild
                    || meta.fullDirty
                    || row.dirty
                    || rowCache[row.y] == nil
                    || rowCache[row.y]!.id != row.id
                    || forcedRows.contains(row.y)

                if needsRebuild && !overflow {
                    let cells = row.readCells()
                    var overrideRange: ClosedRange<Int>?
                    if blockOverrideActive, row.y == meta.cursor.row {
                        overrideRange = Self.cursorSpan(cursor: meta.cursor, cells: cells)
                    }
                    if var payload = buildRow(
                        y: row.y,
                        cells: cells,
                        meta: meta,
                        config: config,
                        tokens: tokens,
                        shaper: shaper,
                        cellW: cellW,
                        cellH: cellH,
                        baseline: baseline,
                        overrideRange: overrideRange,
                        linkCells: state.hoverLinkCells,
                        cursorCol: (config.fontShapingBreakCursor
                            && meta.cursor.inViewport
                            && meta.cursor.row == row.y) ? meta.cursor.col : nil
                    ) {
                        payload.id = row.id
                        rowCache[row.y] = payload
                        publishLock.lock()
                        latestCellsByRow[row.y] = cells
                        publishLock.unlock()
                    } else {
                        overflow = true
                    }
                }
            }

            if shaper.atlasOverflow { overflow = true }
            if overflow {
                resetAtlases(shaper: shaper)
                pendingFullRebuild = true
                lastOverrideRow = nil
                rowCache.removeAll(keepingCapacity: true)
                publishLock.lock()
                latestCellsByRow.removeAll(keepingCapacity: true)
                publishLock.unlock()
                continue
            }
            guard let meta else { return }
            latestMeta = meta
            finalResolvedCursorStyle = resolvedCursorStyle

            if let lastRows = lastMetaRows, lastRows != meta.rows || lastMetaCols != meta.cols {
                let rows = meta.rows
                rowCache = rowCache.filter { $0.key < rows }
                publishLock.lock()
                latestCellsByRow = latestCellsByRow.filter { $0.key < rows }
                publishLock.unlock()
            }
            lastMetaRows = meta.rows
            lastMetaCols = meta.cols

            lastOverrideRow = cursorOverrideRow
            publishLock.lock()
            published.cursor = meta.cursor
            published.scrollbar = meta.scrollbar
            publishLock.unlock()

            if resolvedCursorStyle != .hidden {
                cursorSpan = Self.cursorSpan(cursor: meta.cursor, cells: latestCellsByRow[meta.cursor.row])
            }

            // Background color and image pass.
            let bgAlpha = Float(max(0, min(1, config.backgroundOpacity)))
            renderBgColorPacked = Self.packColor(
                meta.defaultBg.r,
                meta.defaultBg.g,
                meta.defaultBg.b,
                UInt8(max(0, min(255, round(bgAlpha * 255.0))))
            )
            activeBackgroundTexture = nil
            backgroundLayout = nil
            if let image = backgroundImage {
                if backgroundTextureKey != image.key || backgroundTexture == nil {
                    backgroundTexture = makeImageTexture(image)
                    backgroundTextureKey = backgroundTexture != nil ? image.key : nil
                }
                if let texture = backgroundTexture,
                   config.backgroundImageOpacity > 0.0001
                {
                    let imageSize = CGSize(
                        width: image.width,
                        height: image.height
                    )
                    backgroundLayout = TerminalBackgroundLayout.make(
                        viewport: viewportPx,
                        image: imageSize,
                        fit: config.backgroundImageFit,
                        position: config.backgroundImagePosition
                    )
                    if backgroundLayout != nil {
                        activeBackgroundTexture = texture
                    }
                }
            } else if backgroundTexture != nil {
                backgroundTexture = nil
                backgroundTextureKey = nil
            }

            let cw = Float(cellW)
            let ch = Float(cellH)
            imagePlacements = meta.imagePlacements

            // Cursor glyphs (sprite face, or the lock icon for password input).
            let cursorRowTop = originY + CGFloat(meta.cursor.row) * cellH
            var frameCursorUnder: [GlyphInstance] = []
            var frameCursorOver: [GlyphInstance] = []
            let cursorRowCells = latestCellsByRow[meta.cursor.row] ?? []
            let cursorCell = cursorRowCells.first(where: {
                $0.col <= meta.cursor.col && meta.cursor.col < $0.col + max(1, $0.width)
            })
            let cursorBgBase = cursorCell?.bg ?? meta.defaultBg
            let cursorBgPacked = Self.packColor(cursorBgBase.r, cursorBgBase.g, cursorBgBase.b, 255)
            if resolvedCursorStyle != .hidden {
                let cursorColorBase = meta.cursor.color ?? meta.defaultFg
                let cursorAlpha: UInt8 = state.isFocused
                    ? UInt8(max(0, min(255, round(config.cursorOpacity * 255.0))))
                    : 255
                let cursorPacked = Self.packColor(
                    cursorColorBase.r,
                    cursorColorBase.g,
                    cursorColorBase.b,
                    cursorAlpha
                )
                switch resolvedCursorStyle {
                case .block, .blockHollow, .bar, .underline:
                    let sprite: UInt32
                    switch resolvedCursorStyle {
                    case .block: sprite = TerminalSpriteSpecial.cursorRect
                    case .blockHollow: sprite = TerminalSpriteSpecial.cursorHollowRect
                    case .bar: sprite = TerminalSpriteSpecial.cursorBar
                    case .underline: sprite = TerminalSpriteSpecial.cursorUnderline
                    default: sprite = TerminalSpriteSpecial.cursorRect
                    }
                    if let raster = shaper.rasterSprite(codepoint: sprite, widthCells: cursorSpan.count),
                       !raster.empty
                    {
                        let glyph = Self.glyphInstance(
                            raster: raster,
                            col: cursorSpan.lowerBound,
                            rowTop: cursorRowTop,
                            baseline: baseline,
                            cellW: cellW,
                            originX: originX,
                            packedColor: cursorPacked,
                            packedBgColor: cursorBgPacked
                        )
                        if resolvedCursorStyle == .block {
                            frameCursorUnder.append(glyph)
                        } else {
                            frameCursorOver.append(glyph)
                        }
                    }
                case .lock:
                    // Ghostty constrains the lock icon to the cursor's cell
                    // span; wide characters give the lock two cells.
                    let lockWidthCells = max(1, min(2, cursorSpan.count))
                    let shaped = shaper.shape(
                        cells: [TerminalShapeCell(col: cursorSpan.lowerBound, text: "\u{F023}", width: lockWidthCells)],
                        variant: .regular
                    )
                    for glyph in shaped {
                        let raster: RasterGlyph?
                        if let sprite = glyph.sprite {
                            raster = shaper.rasterSprite(codepoint: sprite, widthCells: glyph.spriteCells)
                        } else {
                            raster = shaper.rasterGlyph(
                                fontID: glyph.fontID,
                                glyphID: glyph.glyphID,
                                icon: glyph.isIcon,
                                codepoint: glyph.codepoint,
                                widthCells: lockWidthCells,
                                constraint: NerdFontConstraint(
                                    size: .fitCover1,
                                    alignVertical: .center,
                                    alignHorizontal: .center,
                                    height: .icon
                                )
                            )
                        }
                        guard let raster, !raster.empty else { continue }
                        frameCursorOver.append(Self.glyphInstance(
                            raster: raster,
                            col: glyph.col,
                            rowTop: cursorRowTop,
                            baseline: baseline,
                            cellW: cellW,
                            originX: originX,
                            xOffset: glyph.xOffset,
                            yOffset: glyph.yOffset,
                            packedColor: cursorPacked,
                            packedBgColor: cursorBgPacked
                        ))
                    }
                case .hidden:
                    break
                }
            }

            // IME preedit overlay.
            var framePreeditRects: [RectInstance] = []
            var framePreeditGlyphs: [GlyphInstance] = []
            if let preedit = state.preedit, !preedit.isEmpty, meta.cursor.inViewport {
                let cx = Float(originX) + Float(meta.cursor.col) * cw
                let cy = Float(originY) + Float(meta.cursor.row) * ch
                let advance = Float(shaper.measureAdvance(text: preedit, variant: .regular))
                let inset = Float(round(2.0 * scale))
                let bgWidth = max(cw, advance + 4.0 * Float(scale))
                let accentSoft = tokens.accentSoft()
                let accent = tokens.accent()
                framePreeditRects.append(RectInstance(
                    rect: SIMD4<Float>(cx, cy, bgWidth, ch),
                    color: Self.packColor(accentSoft.r, accentSoft.g, accentSoft.b, UInt8(round(0.92 * 255))),
                    style: 0,
                    thickness: 0,
                    radius: 0
                ))
                let shaped = shaper.shape(
                    cells: [TerminalShapeCell(col: 0, text: preedit, width: 1)],
                    variant: .regular
                )
                let fg = meta.defaultFg
                let packedFg = Self.packColor(fg.r, fg.g, fg.b, 255)
                let penX = cx + Float(inset)
                let penY = cy + Float(baseline)
                for glyph in shaped {
                    let raster: RasterGlyph?
                    if let sprite = glyph.sprite {
                        raster = shaper.rasterSprite(codepoint: sprite, widthCells: glyph.spriteCells)
                    } else {
                        raster = shaper.rasterGlyph(
                            fontID: glyph.fontID,
                            glyphID: glyph.glyphID,
                            icon: glyph.isIcon,
                            codepoint: glyph.codepoint,
                            widthCells: glyph.constraintWidth
                        )
                    }
                    guard let raster else { continue }
                    if raster.empty { continue }
                    let gx = penX + Float(glyph.col) * cw + Float(glyph.xOffset) + Float(raster.left)
                    let gy = penY - Float(glyph.yOffset) + Float(raster.top)
                    let packedBg = Self.packColor(meta.defaultBg.r, meta.defaultBg.g, meta.defaultBg.b, 255)
                    framePreeditGlyphs.append(GlyphInstance(
                        rect: SIMD4<Float>(gx, gy, Float(raster.width), Float(raster.height)),
                        uv: SIMD4<Float>(Float(raster.x), Float(raster.y), Float(raster.width), Float(raster.height)),
                        color: packedFg,
                        flags: UInt32(raster.atlas),
                        bgColor: packedBg
                    ))
                }
                framePreeditRects.append(RectInstance(
                    rect: SIMD4<Float>(cx, cy + ch - 2.0 * Float(scale), bgWidth, 2.0 * Float(scale)),
                    color: Self.packColor(accent.r, accent.g, accent.b, accent.a),
                    style: 0,
                    thickness: 0,
                    radius: 0
                ))
            }

            if shaper.atlasOverflow {
                resetAtlases(shaper: shaper)
                pendingFullRebuild = true
                lastOverrideRow = nil
                rowCache.removeAll(keepingCapacity: true)
                publishLock.lock()
                latestCellsByRow.removeAll(keepingCapacity: true)
                publishLock.unlock()
                continue
            }

            for y in 0..<meta.rows {
                guard let row = rowCache[y] else { continue }
                finalBgRects.append(contentsOf: row.rectsBg)
                finalUnderGlyphs.append(contentsOf: row.underGlyphs)
                finalGlyphs.append(contentsOf: row.glyphs)
                finalOverGlyphs.append(contentsOf: row.overGlyphs)
            }
            if config.windowPaddingColor != .background {
                let topCells = latestCellsByRow[0] ?? []
                let bottomCells = latestCellsByRow[meta.rows - 1] ?? []
                let topNever = TerminalPaddingExtension.rowNeverExtendBg(
                    cells: topCells,
                    cols: meta.cols,
                    defaultBg: meta.defaultBg,
                    semanticPrompt: meta.promptRows.contains(0)
                )
                let bottomNever = TerminalPaddingExtension.rowNeverExtendBg(
                    cells: bottomCells,
                    cols: meta.cols,
                    defaultBg: meta.defaultBg,
                    semanticPrompt: meta.promptRows.contains(meta.rows - 1)
                )
                let selectionOverlay = tokens.terminal.selectionBackground
                let accent = tokens.accent()
                let paddingRects = TerminalPaddingExtension.makeRects(
                    viewportWidth: viewportPx.width,
                    viewportHeight: viewportPx.height,
                    originX: originX,
                    originY: originY,
                    cols: meta.cols,
                    rows: meta.rows,
                    cellW: cellW,
                    cellH: cellH,
                    mode: config.windowPaddingColor,
                    topNeverExtend: topNever,
                    bottomNeverExtend: bottomNever
                ) { row, col in
                    guard let cells = latestCellsByRow[row],
                          let cell = cells.first(where: { $0.col <= col && col < $0.col + max(1, $0.width) })
                    else { return nil }
                    let key = row * 65536 + cell.col
                    let search: TerminalSearchMatchKind = meta.activeSearchCells.contains(key)
                        ? .selectedMatch
                        : (meta.searchMatchCells.contains(key) ? .match : .none)
                    return Self.composeBackground(
                        cell: cell,
                        defaultBg: meta.defaultBg,
                        search: search,
                        selectionOverlay: selectionOverlay,
                        accent: accent,
                        config: config
                    )
                }
                finalBgRects.append(contentsOf: paddingRects.map { rect in
                    RectInstance(
                        rect: SIMD4<Float>(rect.x, rect.y, rect.width, rect.height),
                        color: rect.color,
                        style: 0,
                        thickness: 0,
                        radius: 0
                    )
                })
            }
            cursorUnderGlyphs.append(contentsOf: frameCursorUnder)
            cursorOverGlyphs.append(contentsOf: frameCursorOver)
            finalRectsMid.append(contentsOf: framePreeditRects)
            overlayGlyphs.append(contentsOf: framePreeditGlyphs)

            built = true
            break
        }

        guard built else { return }
        guard drawable.texture.pixelFormat == pipelinePixelFormat else { return }
        let preparedImages = prepareImageDraws(
            imagePlacements,
            reader: reader,
            cellWidth: Float(cellW),
            cellHeight: Float(cellH)
        )
        let customShaderActive = hasActiveCustomShaders
            && ensureCustomShaderTextures(
                width: drawable.texture.width,
                height: drawable.texture.height
            )
        let terminalTargetTexture = customShaderActive ? customTextureB! : drawable.texture
        inFlight.wait()
        guard let commandBuffer = queue.makeCommandBuffer() else {
            inFlight.signal()
            return
        }
        let semaphore = inFlight
        commandBuffer.addCompletedHandler { _ in semaphore.signal() }

        // Layer order: background, block cursor and decorations, text,
        // strikethrough/non-block cursor/preedit, then UI overlays.
        let underGlyphs = cursorUnderGlyphs + finalUnderGlyphs
        let allGlyphs = underGlyphs + finalGlyphs + finalOverGlyphs + cursorOverGlyphs + overlayGlyphs
        let allRects = finalBgRects + finalRectsMid
        let bgCount = finalBgRects.count
        let underGlyphBase = 0
        let underGlyphCount = underGlyphs.count
        let textGlyphBase = underGlyphCount
        let textGlyphCount = finalGlyphs.count
        let overGlyphBase = textGlyphBase + textGlyphCount
        let overGlyphCount = finalOverGlyphs.count
        let cursorOverGlyphBase = overGlyphBase + overGlyphCount
        let cursorOverGlyphCount = cursorOverGlyphs.count
        let preeditGlyphBase = cursorOverGlyphBase + cursorOverGlyphCount
        let preeditGlyphCount = overlayGlyphs.count
        let midCount = finalRectsMid.count

        bufferSlot = (bufferSlot + 1) % 3
        let glyphBuffer = uploadBuffer(&glyphBuffers[bufferSlot], array: allGlyphs)
        let rectBuffer = uploadBuffer(&rectBuffers[bufferSlot], array: allRects)

        syncAtlasTextures(shaper: shaper)

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = terminalTargetTexture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else {
            commandBuffer.commit()
            return
        }

        var uniforms = ShaderUniforms(
            viewport: SIMD2<Float>(Float(viewportPx.width), Float(viewportPx.height)),
            colorFlags: colorFlags
        )
        let uniformLength = MemoryLayout<ShaderUniforms>.stride

        func encodeRects(_ buffer: MTLBuffer?, base: Int, count: Int) {
            guard let buffer, count > 0 else { return }
            encoder.setRenderPipelineState(rectPipeline)
            encoder.setVertexBuffer(buffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: uniformLength, index: 1)
            encoder.drawPrimitives(
                type: .triangleStrip,
                vertexStart: 0,
                vertexCount: 4,
                instanceCount: count,
                baseInstance: base
            )
        }

        func encodeGlyphs(_ buffer: MTLBuffer?, base: Int, count: Int) {
            guard let buffer, count > 0 else { return }
            encoder.setRenderPipelineState(glyphPipeline)
            encoder.setVertexBuffer(buffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: uniformLength, index: 1)
            encoder.setFragmentTexture(grayTexture, index: 0)
            encoder.setFragmentTexture(colorTexture, index: 1)
            encoder.drawPrimitives(
                type: .triangleStrip,
                vertexStart: 0,
                vertexCount: 4,
                instanceCount: count,
                baseInstance: base
            )
        }

        func encodeImages(layer: Int) {
            let items = preparedImages.filter { $0.layer == layer }
            guard !items.isEmpty else { return }
            encoder.setRenderPipelineState(imagePipeline)
            for item in items {
                var instance = item.instance
                encoder.setVertexBytes(&instance, length: MemoryLayout<ImageInstance>.stride, index: 0)
                encoder.setVertexBytes(&uniforms, length: uniformLength, index: 1)
                encoder.setFragmentTexture(item.texture, index: 0)
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            }
        }

        func encodeBackground() {
            var bgUniforms = BackgroundUniforms(
                viewport: SIMD2<Float>(Float(viewportPx.width), Float(viewportPx.height)),
                offset: SIMD2<Float>(0, 0),
                scale: SIMD2<Float>(0, 0),
                bgColor: renderBgColorPacked,
                imageOpacity: Float(max(0, min(1, config.backgroundImageOpacity))),
                repeatFlag: config.backgroundImageRepeat ? 1 : 0,
                colorFlags: colorFlags
            )
            encoder.setRenderPipelineState(bgColorPipeline)
            encoder.setFragmentBytes(&bgUniforms, length: MemoryLayout<BackgroundUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            if let texture = activeBackgroundTexture, let layout = backgroundLayout {
                bgUniforms.offset = SIMD2<Float>(layout.offsetX, layout.offsetY)
                bgUniforms.scale = SIMD2<Float>(layout.scaleX, layout.scaleY)
                encoder.setRenderPipelineState(bgImagePipeline)
                encoder.setFragmentBytes(&bgUniforms, length: MemoryLayout<BackgroundUniforms>.stride, index: 0)
                encoder.setFragmentTexture(texture, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            }
        }

        encodeBackground()
        encodeImages(layer: 0)
        encodeRects(rectBuffer, base: 0, count: bgCount)
        encodeImages(layer: 1)
        encodeGlyphs(glyphBuffer, base: underGlyphBase, count: underGlyphCount)
        encodeGlyphs(glyphBuffer, base: textGlyphBase, count: textGlyphCount)
        encodeGlyphs(glyphBuffer, base: overGlyphBase, count: overGlyphCount)
        encodeGlyphs(glyphBuffer, base: cursorOverGlyphBase, count: cursorOverGlyphCount)
        encodeRects(rectBuffer, base: bgCount, count: midCount)
        encodeGlyphs(glyphBuffer, base: preeditGlyphBase, count: preeditGlyphCount)
        encodeImages(layer: 2)

        encoder.endEncoding()

        if customShaderActive,
           let program = customShaderProgram,
           let textureA = customTextureA,
           let textureB = customTextureB,
           let meta = latestMeta
        {
            shadertoyClock.tick(
                now: state.frameTime,
                focused: state.isFocused,
                focusGainedAt: state.focusGainedAt
            )
            let cursorRect: SIMD4<Float>?
            var cursorColor = SIMD4<Float>(1, 1, 1, 1)
            var shaderCursorStyle: Int32 = 0
            if meta.cursor.inViewport {
                let span = Self.cursorSpan(cursor: meta.cursor, cells: latestCellsByRow[meta.cursor.row])
                let x = Float(paddingLeftPx) + Float(span.lowerBound) * Float(cellW)
                let y = Float(paddingTopPx) + Float(meta.cursor.row) * Float(cellH)
                let width = Float(span.count) * Float(cellW)
                cursorRect = SIMD4<Float>(x, y, width, Float(cellH))
                let color = meta.cursor.color ?? meta.defaultFg
                cursorColor = SIMD4<Float>(
                    Float(color.r) / 255.0,
                    Float(color.g) / 255.0,
                    Float(color.b) / 255.0,
                    1
                )
            } else {
                cursorRect = nil
            }
            if meta.cursor.passwordInput || finalResolvedCursorStyle == .lock {
                shaderCursorStyle = 4
            } else {
                switch Self.effectiveCursorStyle(config: config, cursorStyle: meta.cursor.style) {
                case 0: shaderCursorStyle = 2
                case 2: shaderCursorStyle = 3
                case 3: shaderCursorStyle = 1
                default: shaderCursorStyle = 0
                }
            }
            var context = ShadertoyUniformContext(
                viewportPx: SIMD2<Float>(Float(drawable.texture.width), Float(drawable.texture.height)),
                tokens: tokens,
                config: config
            )
            context.time = shadertoyClock.time
            context.timeDelta = shadertoyClock.timeDelta
            context.frameRate = shadertoyClock.frameRate
            context.frame = shadertoyClock.frame
            context.timeFocus = shadertoyClock.timeFocus
            context.isFocused = state.isFocused
            context.background = meta.defaultBg
            context.foreground = meta.defaultFg
            context.cursorRect = cursorRect
            context.cursorColor = cursorColor
            context.cursorStyle = shaderCursorStyle
            context.cursorVisible = meta.cursor.visible
            context.mousePositionPx = state.mousePositionPx
            context.mousePressed = state.mousePressed
            var shadertoyUniforms = shadertoyUniformBuilder.update(context)
            let uniformLength = MemoryLayout<ShadertoyUniforms>.stride
            if customUniformBuffers[bufferSlot] == nil
                || customUniformBuffers[bufferSlot]!.length < uniformLength
            {
                customUniformBuffers[bufferSlot] = device.makeBuffer(
                    length: uniformLength,
                    options: .storageModeShared
                )
            }
            if let uniformBuffer = customUniformBuffers[bufferSlot] {
                program.encodePasses(
                    commandBuffer: commandBuffer,
                    sourceTexture: textureB,
                    scratchA: textureA,
                    scratchB: textureB,
                    destinationTexture: drawable.texture,
                    uniforms: &shadertoyUniforms,
                    uniformBuffer: uniformBuffer
                )
            }
        }

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func ensureCustomShaderTextures(width: Int, height: Int) -> Bool {
        if let a = customTextureA,
           let b = customTextureB,
           a.width == width,
           a.height == height,
           b.width == width,
           b.height == height,
           a.pixelFormat == pipelinePixelFormat,
           b.pixelFormat == pipelinePixelFormat
        {
            return true
        }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: pipelinePixelFormat,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        guard let a = device.makeTexture(descriptor: descriptor),
              let b = device.makeTexture(descriptor: descriptor)
        else {
            customTextureA = nil
            customTextureB = nil
            return false
        }
        a.label = "custom-shader-a"
        b.label = "custom-shader-b"
        customTextureA = a
        customTextureB = b
        return true
    }

    private var lastMetaRows: Int?
    private var lastMetaCols: Int?

    private func prepareImageDraws(
        _ placements: [TerminalImagePlacement],
        reader: TerminalRenderFrameReader,
        cellWidth: Float,
        cellHeight: Float
    ) -> [PreparedImage] {
        guard !placements.isEmpty else {
            pruneImageTextures(keeping: [])
            return []
        }
        frameCounter &+= 1
        let sorted = placements.sorted { a, b in
            if a.layer != b.layer { return a.layer < b.layer }
            if a.z != b.z { return a.z < b.z }
            return a.placementID < b.placementID
        }
        var prepared: [PreparedImage] = []
        var used: Set<UInt32> = []
        for placement in sorted {
            guard placement.pixelWidth > 0, placement.pixelHeight > 0 else { continue }
            guard let cached = imageTexture(for: placement, reader: reader) else { continue }
            let imageW = Float(cached.width)
            let imageH = Float(cached.height)
            guard imageW > 0, imageH > 0 else { continue }
            var sourceW = Float(placement.sourceWidth)
            var sourceH = Float(placement.sourceHeight)
            if sourceW <= 0 { sourceW = imageW - Float(placement.sourceX) }
            if sourceH <= 0 { sourceH = imageH - Float(placement.sourceY) }
            guard sourceW > 0, sourceH > 0 else { continue }
            let u0 = max(0, min(1, Float(placement.sourceX) / imageW))
            let v0 = max(0, min(1, Float(placement.sourceY) / imageH))
            let uSize = min(1 - u0, sourceW / imageW)
            let vSize = min(1 - v0, sourceH / imageH)
            let x = Float(paddingLeftPx) + Float(placement.viewportCol) * cellWidth + Float(placement.cellOffsetX)
            let y = Float(paddingTopPx) + Float(placement.viewportRow) * cellHeight + Float(placement.cellOffsetY)
            prepared.append(PreparedImage(
                layer: placement.layer,
                instance: ImageInstance(
                    rect: SIMD4<Float>(x, y, Float(placement.pixelWidth), Float(placement.pixelHeight)),
                    uv: SIMD4<Float>(u0, v0, uSize, vSize)
                ),
                texture: cached.texture
            ))
            used.insert(placement.imageID)
        }
        pruneImageTextures(keeping: used)
        return prepared
    }

    private func imageTexture(
        for placement: TerminalImagePlacement,
        reader: TerminalRenderFrameReader
    ) -> CachedImageTexture? {
        if var cached = imageTextures[placement.imageID], cached.generation == placement.generation {
            cached.lastUsedFrame = frameCounter
            imageTextures[placement.imageID] = cached
            return cached
        }
        guard var kitty = reader.readKittyImage(id: placement.imageID) else { return nil }
        if var cached = imageTextures[placement.imageID], cached.generation == kitty.generation {
            cached.lastUsedFrame = frameCounter
            imageTextures[placement.imageID] = cached
            return cached
        }
        guard let rgba = Self.convertKittyPixels(kitty), let texture = makeImageTexture(width: kitty.width, height: kitty.height, rgba: rgba) else {
            return nil
        }
        let entry = CachedImageTexture(
            generation: kitty.generation,
            texture: texture,
            width: kitty.width,
            height: kitty.height,
            lastUsedFrame: frameCounter
        )
        imageTextures[placement.imageID] = entry
        return entry
    }

    private func pruneImageTextures(keeping used: Set<UInt32>) {
        guard imageTextures.count > maxImageTextures else { return }
        let candidates = imageTextures
            .filter { !used.contains($0.key) }
            .sorted { $0.value.lastUsedFrame < $1.value.lastUsedFrame }
        for (id, _) in candidates where imageTextures.count > maxImageTextures {
            imageTextures.removeValue(forKey: id)
        }
    }

    static func convertKittyPixels(_ image: TerminalKittyImage) -> [UInt8]? {
        let count = image.width * image.height
        guard count > 0 else { return nil }
        let source = image.pixels
        var out = [UInt8](repeating: 0, count: count * 4)
        switch image.format {
        case 0: // RGB
            guard source.count >= count * 3 else { return nil }
            source.withUnsafeBytes { raw in
                let src = raw.bindMemory(to: UInt8.self)
                for i in 0..<count {
                    let s = i * 3
                    let d = i * 4
                    out[d] = src[s]
                    out[d + 1] = src[s + 1]
                    out[d + 2] = src[s + 2]
                    out[d + 3] = 255
                }
            }
        case 1: // RGBA
            guard source.count >= count * 4 else { return nil }
            source.withUnsafeBytes { raw in
                guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
                out.withUnsafeMutableBytes { dst in
                    guard let d = dst.bindMemory(to: UInt8.self).baseAddress else { return }
                    memcpy(d, base, count * 4)
                }
            }
        case 3: // GRAY_ALPHA
            guard source.count >= count * 2 else { return nil }
            source.withUnsafeBytes { raw in
                let src = raw.bindMemory(to: UInt8.self)
                for i in 0..<count {
                    let gray = src[i * 2]
                    let alpha = src[i * 2 + 1]
                    let d = i * 4
                    out[d] = gray
                    out[d + 1] = gray
                    out[d + 2] = gray
                    out[d + 3] = alpha
                }
            }
        case 4: // GRAY
            guard source.count >= count else { return nil }
            source.withUnsafeBytes { raw in
                let src = raw.bindMemory(to: UInt8.self)
                for i in 0..<count {
                    let gray = src[i]
                    let d = i * 4
                    out[d] = gray
                    out[d + 1] = gray
                    out[d + 2] = gray
                    out[d + 3] = 255
                }
            }
        default:
            return nil
        }
        return out
    }

    private func makeImageTexture(_ image: TerminalBackgroundImage) -> MTLTexture? {
        guard image.width > 0, image.height > 0,
              image.pixels.count >= image.width * image.height * 4
        else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm_srgb,
            width: image.width,
            height: image.height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        image.pixels.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            texture.replace(
                region: MTLRegionMake2D(0, 0, image.width, image.height),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: image.width * 4
            )
        }
        return texture
    }

    private func makeImageTexture(width: Int, height: Int, rgba: [UInt8]) -> MTLTexture? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm_srgb,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        rgba.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            texture.replace(
                region: MTLRegionMake2D(0, 0, width, height),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: width * 4
            )
        }
        return texture
    }

    private func uploadBuffer<T>(_ buffer: inout MTLBuffer?, array: [T]) -> MTLBuffer? {
        guard !array.isEmpty else { return nil }
        let byteCount = array.count * MemoryLayout<T>.stride
        if buffer == nil || buffer!.length < byteCount {
            buffer = device.makeBuffer(length: max(byteCount, 4096), options: .storageModeShared)
        }
        guard let buffer else { return nil }
        array.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            buffer.contents().copyMemory(from: base, byteCount: byteCount)
        }
        return buffer
    }

    private func resetAtlases(shaper: TerminalTextShaper) {
        shaper.grayAtlas.reset()
        shaper.colorAtlas.reset()
        shaper.resetRasterCache()
        grayTexture = nil
        colorTexture = nil
    }

    private func syncAtlasTextures(shaper: TerminalTextShaper) {
        syncAtlas(shaper.grayAtlas, texture: &grayTexture)
        syncAtlas(shaper.colorAtlas, texture: &colorTexture)
    }

    private func syncAtlas(_ atlas: GlyphAtlas, texture: inout MTLTexture?) {
        if texture == nil || texture!.width != atlas.size || texture!.height != atlas.size {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: atlas.format == .grayscale ? .r8Unorm : .rgba8Unorm_srgb,
                width: atlas.size,
                height: atlas.size,
                mipmapped: false
            )
            descriptor.usage = [.shaderRead]
            descriptor.storageMode = .shared
            guard let newTexture = device.makeTexture(descriptor: descriptor) else { return }
            for y in 0..<atlas.size {
                let region = MTLRegionMake2D(0, y, atlas.size, 1)
                atlas.data.withUnsafeBytes { raw in
                    guard let base = raw.baseAddress else { return }
                    newTexture.replace(
                        region: region,
                        mipmapLevel: 0,
                        withBytes: base.advanced(by: y * atlas.bytesPerRow),
                        bytesPerRow: atlas.bytesPerRow
                    )
                }
            }
            texture = newTexture
            atlas.clearDirty()
        } else if let dirty = atlas.dirtyRect, dirty.width > 0, dirty.height > 0 {
            let region = MTLRegionMake2D(dirty.x, dirty.y, dirty.width, dirty.height)
            atlas.data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                let offset = dirty.y * atlas.bytesPerRow + dirty.x * atlas.bytesPerPixel
                texture!.replace(
                    region: region,
                    mipmapLevel: 0,
                    withBytes: base.advanced(by: offset),
                    bytesPerRow: atlas.bytesPerRow
                )
            }
            atlas.clearDirty()
        }
    }

    // MARK: - Row building

    private func buildRow(
        y: Int,
        cells: [TerminalCell],
        meta: TerminalRenderMeta,
        config: GuiConfig,
        tokens: ThemeTokens,
        shaper: TerminalTextShaper,
        cellW: CGFloat,
        cellH: CGFloat,
        baseline: CGFloat,
        overrideRange: ClosedRange<Int>?,
        linkCells: Set<Int>,
        cursorCol: Int? = nil
    ) -> CachedRow? {
        var rectsBg: [RectInstance] = []
        var underGlyphs: [GlyphInstance] = []
        var glyphs: [GlyphInstance] = []
        var overGlyphs: [GlyphInstance] = []
        var cellBgByCol: [Int: UInt32] = [:]

        let originX = CGFloat(paddingLeftPx)
        let originY = CGFloat(paddingTopPx)
        let rowTop = originY + CGFloat(y) * cellH

        let selectionOverlay = tokens.terminal.selectionBackground
        let accent = tokens.accent()
        let blockCursorFg = config.cursorTextColor ?? meta.defaultBg
        let defaultBgPacked = Self.packColor(meta.defaultBg.r, meta.defaultBg.g, meta.defaultBg.b, 255)

        func opaqueGlyphBg(_ composed: UInt32?) -> UInt32 {
            guard let composed else { return defaultBgPacked }
            let alpha = Int((composed >> 24) & 0xFF)
            if alpha >= 255 { return composed }
            if alpha <= 0 { return defaultBgPacked }
            let af = Double(alpha) / 255.0
            let base = meta.defaultBg
            func mix(_ overlay: Int, _ baseChannel: UInt8) -> UInt8 {
                let value = Double(overlay) * af + Double(baseChannel) * (1.0 - af)
                return UInt8(max(0, min(255, Int(value.rounded()))))
            }
            return Self.packColor(
                mix(Int(composed & 0xFF), base.r),
                mix(Int((composed >> 8) & 0xFF), base.g),
                mix(Int((composed >> 16) & 0xFF), base.b),
                255
            )
        }

        func finalForeground(_ cell: TerminalCell) -> Rgb {
            let searchKey = y * 65536 + cell.col
            let search: TerminalSearchMatchKind = meta.activeSearchCells.contains(searchKey)
                ? .selectedMatch
                : (meta.searchMatchCells.contains(searchKey) ? .match : .none)
            let isBlockCursor = overrideRange?.contains(cell.col) ?? false
            var fg = Self.resolveForeground(
                cell: cell,
                search: search,
                selectionForeground: tokens.terminal.selectionForeground,
                isBlockCursor: isBlockCursor,
                blockCursorForeground: blockCursorFg,
                defaultBg: meta.defaultBg,
                config: config
            )
            if cell.faint {
                let bg = cell.bg ?? meta.defaultBg
                fg = ThemeTokens.mixRgb(from: bg, to: fg, amount: config.faintOpacity)
            }
            return fg
        }

        func appendSprite(
            _ cp: UInt32,
            _ color: UInt32,
            _ cell: TerminalCell,
            _ bgColor: UInt32,
            into target: inout [GlyphInstance]
        ) {
            let widthCells = max(1, min(2, cell.width))
            guard let raster = shaper.rasterSprite(codepoint: cp, widthCells: widthCells), !raster.empty else {
                return
            }
            target.append(Self.glyphInstance(
                raster: raster,
                col: cell.col,
                rowTop: rowTop,
                baseline: baseline,
                cellW: cellW,
                originX: originX,
                packedColor: color,
                packedBgColor: bgColor
            ))
        }

        for cell in cells {
            let cellX = originX + CGFloat(cell.col) * cellW
            let cellWidth = CGFloat(cell.width) * cellW

            // Background + highlights.
            let key = y * 65536 + cell.col
            let search: TerminalSearchMatchKind = meta.activeSearchCells.contains(key)
                ? .selectedMatch
                : (meta.searchMatchCells.contains(key) ? .match : .none)
            let composedBg = Self.composeBackground(
                cell: cell,
                defaultBg: meta.defaultBg,
                search: search,
                selectionOverlay: selectionOverlay,
                accent: accent,
                config: config
            )
            if let packed = composedBg {
                rectsBg.append(RectInstance(
                    rect: SIMD4<Float>(Float(cellX), Float(rowTop), Float(cellWidth), Float(cellH)),
                    color: packed,
                    style: 0,
                    thickness: 0,
                    radius: 0
                ))
            }
            let glyphBg = opaqueGlyphBg(composedBg)
            cellBgByCol[cell.col] = glyphBg

            // Match xterm/Ghostty: invisible cells keep their background
            // but drop all foreground glyphs and decorations.
            if cell.invisible { continue }

            let fg = finalForeground(cell)
            let fgPacked = Self.packColor(fg.r, fg.g, fg.b, 255)

            var underlineStyle = cell.underlineStyle
            if linkCells.contains(key) {
                underlineStyle = Self.linkUnderlineStyle(existing: cell.underlineStyle)
            }
            if underlineStyle != 0 {
                let ulRgb = cell.underlineColor ?? fg
                let ulPacked = Self.packColor(ulRgb.r, ulRgb.g, ulRgb.b, 255)
                let sprite: UInt32
                switch underlineStyle {
                case 2: sprite = TerminalSpriteSpecial.underlineDouble
                case 3: sprite = TerminalSpriteSpecial.underlineCurly
                case 4: sprite = TerminalSpriteSpecial.underlineDotted
                case 5: sprite = TerminalSpriteSpecial.underlineDashed
                default: sprite = TerminalSpriteSpecial.underline
                }
                appendSprite(sprite, ulPacked, cell, glyphBg, into: &underGlyphs)
            }

            if cell.overline {
                appendSprite(TerminalSpriteSpecial.overline, fgPacked, cell, glyphBg, into: &underGlyphs)
            }

            if cell.strikethrough {
                appendSprite(TerminalSpriteSpecial.strikethrough, fgPacked, cell, glyphBg, into: &overGlyphs)
            }
        }

        // Shaped text runs.
        var index = 0
        while index < cells.count {
            let first = cells[index]
            if first.invisible || first.text.isEmpty {
                index += 1
                continue
            }
            let firstFg = finalForeground(first)
            let firstVariant = TerminalFontVariant(bold: first.bold, italic: first.italic)
            var run: [TerminalShapeCell] = [
                TerminalShapeCell(col: first.col, text: first.text, width: first.width)
            ]
            var nextExpectedCol = first.col + first.width
            var j = index + 1
            if !Self.cellContainsCursor(col: first.col, width: first.width, cursorCol: cursorCol) {
                while j < cells.count {
                    let cell = cells[j]
                    if cell.invisible || cell.text.isEmpty { break }
                    if cell.col != nextExpectedCol { break }
                    if TerminalFontVariant(bold: cell.bold, italic: cell.italic) != firstVariant { break }
                    if finalForeground(cell) != firstFg { break }
                    if Self.cellContainsCursor(col: cell.col, width: cell.width, cursorCol: cursorCol) { break }
                    run.append(TerminalShapeCell(col: cell.col, text: cell.text, width: cell.width))
                    nextExpectedCol = cell.col + cell.width
                    j += 1
                }
            }

            let shaped = shaper.shape(cells: run, variant: firstVariant)
            let packed = Self.packColor(firstFg.r, firstFg.g, firstFg.b, 255)
            for glyph in shaped {
                let raster: RasterGlyph?
                if let sprite = glyph.sprite {
                    raster = shaper.rasterSprite(codepoint: sprite, widthCells: glyph.spriteCells)
                } else {
                    let constraintWidth = TerminalTextShaper.constraintWidth(
                        cells: cells,
                        col: glyph.col,
                        cols: meta.cols,
                        fallbackWidth: glyph.constraintWidth
                    )
                    raster = shaper.rasterGlyph(
                        fontID: glyph.fontID,
                        glyphID: glyph.glyphID,
                        icon: glyph.isIcon,
                        codepoint: glyph.codepoint,
                        widthCells: constraintWidth
                    )
                }
                guard let raster else {
                    if shaper.atlasOverflow { return nil }
                    continue
                }
                if raster.empty { continue }
                glyphs.append(Self.glyphInstance(
                    raster: raster,
                    col: glyph.col,
                    rowTop: rowTop,
                    baseline: baseline,
                    cellW: cellW,
                    originX: originX,
                    xOffset: glyph.xOffset,
                    yOffset: glyph.yOffset,
                    packedColor: packed,
                    packedBgColor: cellBgByCol[glyph.col] ?? defaultBgPacked
                ))
            }
            index = j
        }

        if shaper.atlasOverflow { return nil }
        return CachedRow(
            id: 0,
            cells: cells,
            rectsBg: rectsBg,
            underGlyphs: underGlyphs,
            glyphs: glyphs,
            overGlyphs: overGlyphs
        )
    }

    private static func glyphInstance(
        raster: RasterGlyph,
        col: Int,
        rowTop: CGFloat,
        baseline: CGFloat,
        cellW: CGFloat,
        originX: CGFloat,
        xOffset: Int = 0,
        yOffset: Int = 0,
        packedColor: UInt32,
        packedBgColor: UInt32 = 0
    ) -> GlyphInstance {
        let penX = originX + CGFloat(col) * cellW + CGFloat(xOffset)
        let penY = rowTop + baseline - CGFloat(yOffset)
        let gx = Float(penX + CGFloat(raster.left))
        let gy = Float(penY + CGFloat(raster.top))
        return GlyphInstance(
            rect: SIMD4<Float>(gx, gy, Float(raster.width), Float(raster.height)),
            uv: SIMD4<Float>(Float(raster.x), Float(raster.y), Float(raster.width), Float(raster.height)),
            color: packedColor,
            flags: UInt32(raster.atlas),
            bgColor: packedBgColor
        )
    }

    /// Ghostty's link highlight: a single underline, or a double underline
    /// when the cell already has a single underline.
    static func linkUnderlineStyle(existing: Int) -> Int {
        existing == 1 ? 2 : 1
    }

    /// True when `font-shaping-break = cursor` should break the shaping run at
    /// this cell (the cursor's cell or either half of a wide cell under it).
    static func cellContainsCursor(col: Int, width: Int, cursorCol: Int?) -> Bool {
        guard let cursorCol else { return false }
        return col == cursorCol || (width == 2 && col + 1 == cursorCol)
    }

    /// Pair of cell colors fed to Ghostty's `TerminalColor` resolution.
    ///
    /// `TerminalCell` stores inverse cells with foreground and background
    /// already swapped: `cell.fg` is Ghostty's `final_bg` and `cell.bg` is the
    /// raw foreground (`fg_style`). `bold-color` only affects `fg_style`.
    /// Ghostty's `cell-foreground`/`cell-background` pick `fg_style` or
    /// `final_bg`, swapped when the style is inverse.
    static func choiceColors(
        cell: TerminalCell,
        defaultBg: Rgb,
        config: GuiConfig
    ) -> (foreground: Rgb, background: Rgb) {
        var styleFg = cell.inverse ? (cell.bg ?? cell.fg) : cell.fg
        if cell.bold && !cell.fgExplicit, let boldColor = config.boldColor {
            styleFg = boldColor
        }
        let finalBg = cell.inverse ? cell.fg : (cell.bg ?? defaultBg)
        if cell.inverse {
            return (foreground: finalBg, background: styleFg)
        }
        return (foreground: styleFg, background: finalBg)
    }

    /// Ghostty's foreground precedence for a cell: the block-cursor text color
    /// wins, then the selection foreground, then the selected/ordinary search
    /// foreground, then the cell's own foreground.
    static func resolveForeground(
        cell: TerminalCell,
        search: TerminalSearchMatchKind,
        selectionForeground: Rgb?,
        isBlockCursor: Bool,
        blockCursorForeground: Rgb,
        defaultBg: Rgb,
        config: GuiConfig
    ) -> Rgb {
        if isBlockCursor {
            return blockCursorForeground
        }
        let colors = choiceColors(cell: cell, defaultBg: defaultBg, config: config)
        if cell.selected {
            return selectionForeground ?? colors.foreground
        }
        switch search {
        case .selectedMatch:
            return config.searchSelectedForeground.resolve(
                cellForeground: colors.foreground,
                cellBackground: colors.background
            )
        case .match:
            return config.searchForeground.resolve(
                cellForeground: colors.foreground,
                cellBackground: colors.background
            )
        case .none:
            return colors.foreground
        }
    }

    static func composeBackground(
        cell: TerminalCell,
        defaultBg: Rgb,
        search: TerminalSearchMatchKind,
        selectionOverlay: Rgb?,
        accent: Rgba,
        config: GuiConfig
    ) -> UInt32? {
        if cell.selected {
            let base = cell.bg
            var pr = 0.0
            var pg = 0.0
            var pb = 0.0
            var pa = 0.0
            if let base {
                pr = Double(base.r) / 255.0
                pg = Double(base.g) / 255.0
                pb = Double(base.b) / 255.0
                pa = 1.0
            }
            let r: Double
            let g: Double
            let b: Double
            let a: Double
            if let selectionOverlay {
                r = Double(selectionOverlay.r) / 255.0
                g = Double(selectionOverlay.g) / 255.0
                b = Double(selectionOverlay.b) / 255.0
                a = 1.0
            } else {
                r = Double(accent.r) / 255.0
                g = Double(accent.g) / 255.0
                b = Double(accent.b) / 255.0
                a = 0.35 * Double(accent.a) / 255.0
            }
            let outA = a + pa * (1.0 - a)
            guard outA > 0.001 else { return nil }
            let keep = pa * (1.0 - a)
            func channel(_ value: Double) -> UInt8 {
                UInt8(max(0, min(255, Int((value * 255.0).rounded()))))
            }
            return packColor(
                channel((r * a + pr * keep) / outA),
                channel((g * a + pg * keep) / outA),
                channel((b * a + pb * keep) / outA),
                channel(outA)
            )
        }

        let colors = choiceColors(cell: cell, defaultBg: defaultBg, config: config)
        switch search {
        case .selectedMatch:
            let bg = config.searchSelectedBackground.resolve(
                cellForeground: colors.foreground,
                cellBackground: colors.background
            )
            return packColor(bg.r, bg.g, bg.b, 255)
        case .match:
            let bg = config.searchBackground.resolve(
                cellForeground: colors.foreground,
                cellBackground: colors.background
            )
            return packColor(bg.r, bg.g, bg.b, 255)
        case .none:
            if cell.inverse {
                let bg = colors.background
                return packColor(bg.r, bg.g, bg.b, 255)
            }
            guard let base = cell.bg else { return nil }
            if config.backgroundOpacityCells {
                let opacity = max(0.0, min(1.0, config.backgroundOpacity))
                let alpha = UInt8(max(0, min(255, Int(255.0 * opacity))))
                return packColor(base.r, base.g, base.b, alpha)
            }
            return packColor(base.r, base.g, base.b, 255)
        }
    }

    private static func packColor(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8) -> UInt32 {
        UInt32(r) | (UInt32(g) << 8) | (UInt32(b) << 16) | (UInt32(a) << 24)
    }

    /// Cursor visuals following Ghostty's `renderer.Cursor.Style` plus a
    /// `hidden` state for when nothing should be drawn at all.
    static func resolveCursorStyle(
        cursor: TerminalCursorState,
        terminalStyle: Int,
        isFocused: Bool,
        blinkOn: Bool,
        preeditActive: Bool
    ) -> TerminalCursorVisualStyle {
        guard cursor.inViewport else { return .hidden }
        if preeditActive { return .hidden }
        if cursor.passwordInput { return .lock }
        guard cursor.visible else { return .hidden }
        if !isFocused { return .blockHollow }
        if !blinkOn { return .hidden }
        switch terminalStyle {
        case 0: return .bar
        case 2: return .underline
        case 3: return .blockHollow
        default: return .block
        }
    }

    private static func effectiveCursorStyle(config: GuiConfig, cursorStyle: Int) -> Int {
        switch config.cursorStyle {
        case .auto: return cursorStyle
        case .bar: return 0
        case .block: return 1
        case .underline: return 2
        case .blockHollow: return 3
        }
    }

    static func cursorSpan(cursor: TerminalCursorState, cells: [TerminalCell]?) -> ClosedRange<Int> {
        if cursor.wideTail, cursor.col > 0 {
            return (cursor.col - 1)...cursor.col
        }
        if let cells, cells.contains(where: { $0.col == cursor.col && $0.width == 2 }) {
            return cursor.col...(cursor.col + 1)
        }
        return cursor.col...cursor.col
    }
}
