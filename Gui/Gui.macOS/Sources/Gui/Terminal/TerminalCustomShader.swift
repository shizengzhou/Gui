import Foundation
import Metal

/// A packed `vec3` (12 bytes, 4-byte aligned) matching the std140/MSL
/// layout of the `Globals.iResolution` member. Swift's `SIMD3` pads to 16
/// bytes, which would put `iTime` at the wrong offset.
struct ShadertoyPackedFloat3: Equatable {
    var x: Float = 0
    var y: Float = 0
    var z: Float = 0
}

/// Matches the std140 layout of the Ghostty shadertoy prefix's `Globals`
/// uniform block, which is also the layout SPIRV-Cross emits into MSL.
struct ShadertoyUniforms {
    var resolution: ShadertoyPackedFloat3 = .init()
    var time: Float = 0
    var timeDelta: Float = 0
    var frameRate: Float = 60
    var frame: Int32 = 0
    var pad0: Float = 0
    var channelTime: InlineArray<4, SIMD4<Float>> = InlineArray(repeating: .zero)
    var channelResolution: InlineArray<4, SIMD4<Float>> = InlineArray(repeating: .zero)
    var mouse: SIMD4<Float> = .zero
    var date: SIMD4<Float> = .zero
    var sampleRate: Float = 0
    var pad1: (Float, Float, Float) = (0, 0, 0)
    var currentCursor: SIMD4<Float> = .zero
    var previousCursor: SIMD4<Float> = .zero
    var currentCursorColor: SIMD4<Float> = .zero
    var previousCursorColor: SIMD4<Float> = .zero
    var currentCursorStyle: Int32 = 0
    var previousCursorStyle: Int32 = 0
    var cursorVisible: Int32 = 0
    var cursorChangeTime: Float = 0
    var timeFocus: Float = 0
    var focus: Int32 = 1
    var pad2: (Float, Float) = (0, 0)
    var palette: InlineArray<256, SIMD3<Float>> = InlineArray(repeating: .zero)
    var backgroundColor: SIMD3<Float> = .zero
    var foregroundColor: SIMD3<Float> = .zero
    var cursorColor: SIMD3<Float> = .zero
    var cursorText: SIMD3<Float> = .zero
    var selectionForegroundColor: SIMD3<Float> = .zero
    var selectionBackgroundColor: SIMD3<Float> = .zero
}

struct ShadertoyClock {
    private(set) var origin: TimeInterval?
    private(set) var last: TimeInterval?
    private(set) var time: Float = 0
    private(set) var timeDelta: Float = 0
    private(set) var frameRate: Float = 60
    private(set) var frame: Int32 = 0
    private(set) var timeFocus: Float = 0
    private var lastFocused: Bool?

    mutating func tick(now: TimeInterval, focused: Bool, focusGainedAt: TimeInterval?) {
        if origin == nil {
            origin = now
            last = now
            time = 0
            timeDelta = 0
            frameRate = 60
            frame = 0
        } else if let last {
            let delta = max(0, now - last)
            timeDelta = Float(delta)
            if delta > 0 {
                frameRate = min(240, max(1, Float(1.0 / delta)))
            }
        }
        time = Float(max(0, now - (origin ?? now)))
        frame &+= 1
        last = now
        if let previous = lastFocused {
            if !previous, focused {
                timeFocus = Float(max(0, (focusGainedAt ?? now) - (origin ?? now)))
            }
        } else if focused, let focusGainedAt {
            timeFocus = Float(max(0, focusGainedAt - (origin ?? now)))
        }
        lastFocused = focused
    }
}

struct ShadertoyUniformContext {
    var viewportPx: SIMD2<Float>
    var tokens: ThemeTokens
    var config: GuiConfig
    var time: Float = 0
    var timeDelta: Float = 0
    var frameRate: Float = 60
    var frame: Int32 = 0
    var timeFocus: Float = 0
    var isFocused: Bool = true
    var background: Rgb? = nil
    var foreground: Rgb? = nil
    var cursorRect: SIMD4<Float>? = nil
    var cursorColor: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1)
    var cursorStyle: Int32 = 0
    var cursorVisible: Bool = false
    var mousePositionPx: SIMD2<Float>? = nil
    var mousePressed: Bool = false
    var date: Date = Date()
}

struct ShadertoyUniformBuilder {
    private var previousCursor: SIMD4<Float> = .zero
    private var previousCursorColor: SIMD4<Float> = .zero
    private var currentCursor: SIMD4<Float> = .zero
    private var currentCursorColor: SIMD4<Float> = .zero
    private var previousCursorStyle: Int32 = 0
    private var currentCursorStyle: Int32 = 0
    private var cursorChangeTime: Float = 0

    mutating func update(_ context: ShadertoyUniformContext) -> ShadertoyUniforms {
        var uniforms = ShadertoyUniforms()
        uniforms.resolution = ShadertoyPackedFloat3(
            x: context.viewportPx.x,
            y: context.viewportPx.y,
            z: 1
        )
        uniforms.time = context.time
        uniforms.timeDelta = context.timeDelta
        uniforms.frameRate = context.frameRate
        uniforms.frame = context.frame
        uniforms.channelTime[0] = SIMD4<Float>(context.time, 0, 0, 0)
        uniforms.channelResolution[0] = SIMD4<Float>(context.viewportPx.x, context.viewportPx.y, 1, 0)
        uniforms.mouse = context.mousePositionPx.map { position in
            SIMD4<Float>(
                position.x,
                position.y,
                context.mousePressed ? position.x : 0,
                context.mousePressed ? position.y : 0
            )
        } ?? .zero
        uniforms.date = Self.dateUniform(context.date)
        uniforms.sampleRate = 0

        if let rect = context.cursorRect {
            if rect != currentCursor || context.cursorColor != currentCursorColor {
                previousCursor = currentCursor
                previousCursorColor = currentCursorColor
                currentCursor = rect
                currentCursorColor = context.cursorColor
                cursorChangeTime = context.time
            }
        }
        previousCursorStyle = currentCursorStyle
        currentCursorStyle = context.cursorStyle
        uniforms.currentCursor = currentCursor
        uniforms.previousCursor = previousCursor
        uniforms.currentCursorColor = currentCursorColor
        uniforms.previousCursorColor = previousCursorColor
        uniforms.currentCursorStyle = currentCursorStyle
        uniforms.previousCursorStyle = previousCursorStyle
        uniforms.cursorVisible = context.cursorVisible ? 1 : 0
        uniforms.cursorChangeTime = cursorChangeTime
        uniforms.timeFocus = context.timeFocus
        uniforms.focus = context.isFocused ? 1 : 0

        let theme = context.tokens.terminal
        let background = context.background ?? theme.background
        let foreground = context.foreground ?? theme.foreground
        uniforms.backgroundColor = Self.rgb(background)
        uniforms.foregroundColor = Self.rgb(foreground)
        uniforms.cursorColor = Self.rgb(theme.cursor ?? theme.foreground)
        uniforms.cursorText = Self.rgb(context.config.cursorTextColor ?? theme.background)
        uniforms.selectionForegroundColor = Self.rgb(theme.selectionForeground ?? theme.foreground)
        uniforms.selectionBackgroundColor = Self.rgb(theme.selectionBackground ?? theme.background)
        for index in 0..<256 {
            uniforms.palette[index] = Self.rgb(theme.palette[index])
        }
        return uniforms
    }

    private static func rgb(_ color: Rgb) -> SIMD3<Float> {
        SIMD3<Float>(
            Float(color.r) / 255.0,
            Float(color.g) / 255.0,
            Float(color.b) / 255.0
        )
    }

    private static func dateUniform(_ date: Date) -> SIMD4<Float> {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? TimeZone.current
        let components = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second, .nanosecond],
            from: date
        )
        let seconds = Float((components.hour ?? 0) * 3600 + (components.minute ?? 0) * 60 + (components.second ?? 0))
            + Float(components.nanosecond ?? 0) / 1_000_000_000
        return SIMD4<Float>(
            Float(components.year ?? 0),
            Float((components.month ?? 1) - 1),
            Float(components.day ?? 1),
            seconds
        )
    }
}

struct TerminalCustomShaderProgram {
    struct Pass {
        let path: String
        let pipeline: MTLRenderPipelineState
    }

    let passes: [Pass]
    let sampler: MTLSamplerState?

    var isEmpty: Bool { passes.isEmpty }

    static func compile(device: MTLDevice, paths: [String], pixelFormat: MTLPixelFormat) -> TerminalCustomShaderProgram {
        var passes: [Pass] = []
        let sampler = makeSampler(device: device)
        for path in paths {
            do {
                let url = URL(fileURLWithPath: path)
                let data: Data
                do {
                    data = try Data(contentsOf: url)
                } catch {
                    throw ShadertoyTranslationError.file("cannot read \(path): \(error.localizedDescription)")
                }
                guard data.count <= 4 * 1024 * 1024 else {
                    throw ShadertoyTranslationError.tooLarge("\(path): shader file exceeds 4 MiB")
                }
                let source = String(decoding: data, as: UTF8.self)
                let msl = try ShadertoyTranslator.translate(source)
                let library: MTLLibrary
                do {
                    library = try device.makeLibrary(source: msl, options: nil)
                } catch {
                    throw ShadertoyTranslationError.compile("\(path): Metal failed to compile translated MSL: \(error)")
                }
                guard let vertex = library.makeFunction(name: ShadertoyTranslator.vertexEntryPoint),
                      let fragment = library.makeFunction(name: ShadertoyTranslator.fragmentEntryPoint)
                else {
                    throw ShadertoyTranslationError.compile("\(path): translated MSL is missing its entry points")
                }
                let descriptor = MTLRenderPipelineDescriptor()
                descriptor.label = "custom-shader-\(url.lastPathComponent)"
                descriptor.vertexFunction = vertex
                descriptor.fragmentFunction = fragment
                descriptor.colorAttachments[0].pixelFormat = pixelFormat
                let pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
                passes.append(Pass(path: path, pipeline: pipeline))
            } catch {
                log("failed to load \(path): \(error)")
            }
        }
        return TerminalCustomShaderProgram(passes: passes, sampler: sampler)
    }

    /// Shadertoy-style sampling, matching Ghostty's Metal sampler options:
    /// linear min/mag filters with clamp-to-edge addressing.
    private static func makeSampler(device: MTLDevice) -> MTLSamplerState? {
        let descriptor = MTLSamplerDescriptor()
        descriptor.minFilter = .linear
        descriptor.magFilter = .linear
        descriptor.sAddressMode = .clampToEdge
        descriptor.tAddressMode = .clampToEdge
        return device.makeSamplerState(descriptor: descriptor)
    }

    func encodePasses(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        scratchA: MTLTexture,
        scratchB: MTLTexture,
        destinationTexture: MTLTexture,
        uniforms: inout ShadertoyUniforms,
        uniformBuffer: MTLBuffer
    ) {
        guard !passes.isEmpty else { return }
        var source = sourceTexture
        let uniformLength = MemoryLayout<ShadertoyUniforms>.stride
        uniformBuffer.contents().copyMemory(from: &uniforms, byteCount: uniformLength)
        for (index, pass) in passes.enumerated() {
            let target: MTLTexture
            if index == passes.count - 1 {
                target = destinationTexture
            } else {
                target = source === scratchA ? scratchB : scratchA
            }
            let descriptor = MTLRenderPassDescriptor()
            descriptor.colorAttachments[0].texture = target
            descriptor.colorAttachments[0].loadAction = .clear
            descriptor.colorAttachments[0].storeAction = .store
            descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
                return
            }
            encoder.setRenderPipelineState(pass.pipeline)
            // The Ghostty shader prefix declares `Globals` at binding 1 and
            // SPIRV-Cross (MSL_ENABLE_DECORATION_BINDING) emits `[[buffer(1)]]`,
            // `[[texture(0)]]` and `[[sampler(0)]]`.
            encoder.setFragmentBuffer(uniformBuffer, offset: 0, index: 1)
            encoder.setFragmentTexture(source, index: 0)
            if let sampler {
                encoder.setFragmentSamplerState(sampler, index: 0)
            }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            source = target
        }
    }

    private static func log(_ message: String) {
        let line = "Gui: custom-shader: \(message)\n"
        if let data = line.data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }
}
