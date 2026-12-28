import Dispatch
import Foundation
import Metal
import XCTest
@testable import Gui

final class CustomShaderTests: XCTestCase {
    private static let crtSource = """
    // This shader is NOT BUILD INTO Ghostty. This is only here for unit tests.

    // Loosely based on postprocessing shader by inigo quilez, License Creative
    // Commons Attribution-NonCommercial-ShareAlike 3.0 Unported License.

    vec2 curve(vec2 uv)
    {
        uv = (uv - 0.5) * 2.0;
        uv *= 1.1;
        uv.x *= 1.0 + pow((abs(uv.y) / 5.0), 2.0);
        uv.y *= 1.0 + pow((abs(uv.x) / 4.0), 2.0);
        uv  = (uv / 2.0) + 0.5;
        uv =  uv *0.92 + 0.04;
        return uv;
    }
    void mainImage( out vec4 fragColor, in vec2 fragCoord )
    {
        vec2 q = fragCoord.xy / iResolution.xy;
        vec2 uv = q;
        uv = curve( uv );
        vec3 oricol = texture( iChannel0, vec2(q.x,q.y) ).xyz;
        vec3 col;
        float x =  sin(0.3*iTime+uv.y*21.0)*sin(0.7*iTime+uv.y*29.0)*sin(0.3+0.33*iTime+uv.y*31.0)*0.0017;

        col.r = texture(iChannel0,vec2(x+uv.x+0.001,uv.y+0.001)).x+0.05;
        col.g = texture(iChannel0,vec2(x+uv.x+0.000,uv.y-0.002)).y+0.05;
        col.b = texture(iChannel0,vec2(x+uv.x-0.002,uv.y+0.000)).z+0.05;
        col.r += 0.08*texture(iChannel0,0.75*vec2(x+0.025, -0.027)+vec2(uv.x+0.001,uv.y+0.001)).x;
        col.g += 0.05*texture(iChannel0,0.75*vec2(x+-0.022, -0.02)+vec2(uv.x+0.000,uv.y-0.002)).y;
        col.b += 0.08*texture(iChannel0,0.75*vec2(x+-0.02, -0.018)+vec2(uv.x-0.002,uv.y+0.000)).z;

        col = clamp(col*0.6+0.4*col*col*1.0,0.0,1.0);

        float vig = (0.0 + 1.0*16.0*uv.x*uv.y*(1.0-uv.x)*(1.0-uv.y));
        col *= vec3(pow(vig,0.3));

        col *= vec3(0.95,1.05,0.95);
        col *= 2.8;

        float scans = clamp( 0.35+0.35*sin(3.5*iTime+uv.y*iResolution.y*1.5), 0.0, 1.0);

        float s = pow(scans,1.7);
        col = col*vec3( 0.4+0.7*s) ;

        col *= 1.0+0.01*sin(110.0*iTime);
        if (uv.x < 0.0 || uv.x > 1.0)
            col *= 0.0;
        if (uv.y < 0.0 || uv.y > 1.0)
            col *= 0.0;

        col*=1.0-0.65*vec3(clamp((mod(fragCoord.x, 2.0)-1.0)*2.0,0.0,1.0));

        float comp = smoothstep( 0.1, 0.9, sin(iTime) );

        // Remove the next line to stop cross-fade between original and postprocess
    //  col = mix( col, oricol, comp );

        fragColor = vec4(col,1.0);
    }
    """

    private static let focusSource = """
    // Test shader for iTimeFocus and iFocus
    // Shows border when focused, green fade that restarts on each focus gain
    void mainImage(out vec4 fragColor, in vec2 fragCoord) {
        vec2 uv = fragCoord / iResolution.xy;

        // Sample the terminal content
        vec4 terminal = texture2D(iChannel0, uv);
        vec3 color = terminal.rgb;

        if (iFocus > 0) {
            // FOCUSED: Add border and fading green overlay

            // Calculate time since focus was gained
            float timeSinceFocus = iTime - iTimeFocus;

            // Green fade: starts at 1.0 (full green), fades to 0.0 over 3 seconds
            float fadeOut = max(0.0, 1.0 - (timeSinceFocus / 3.0));

            // Add green overlay that fades out
            color = mix(color, vec3(0.0, 1.0, 0.0), fadeOut * 0.4);

            // Add border (5 pixels)
            float borderSize = 5.0;
            vec2 pixelCoord = fragCoord;
            bool isBorder = pixelCoord.x < borderSize ||
                           pixelCoord.x > iResolution.x - borderSize ||
                           pixelCoord.y < borderSize ||
                           pixelCoord.y > iResolution.y - borderSize;

            if (isBorder) {
                // Bright cyan border that pulses subtly
                float pulse = sin(timeSinceFocus * 2.0) * 0.1 + 0.9;
                color = vec3(0.0, 1.0, 1.0) * pulse;
            }
        } else {
            // UNFOCUSED: Solid red overlay (no border)
            color = mix(color, vec3(1.0, 0.0, 0.0), 0.3);
        }

        fragColor = vec4(color, 1.0);
    }
    """

    private static let invalidSource = """
    vec2 curve(vec2 uv)
    {
        uv = (uv - 0.5) * 2.0;
        return uv;
    }

    // Missing mainImage!
    """

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-shader-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func writeShader(_ source: String, named name: String, in directory: URL) throws -> String {
        let url = directory.appendingPathComponent(name)
        try source.write(to: url, atomically: true, encoding: .utf8)
        return url.path
    }

    private func makeTexture(device: MTLDevice, width: Int, height: Int) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        return try XCTUnwrap(device.makeTexture(descriptor: descriptor))
    }

    func testCustomShaderConfigRepeatedQuotesRelativeResetAndAnimation() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        var config = GuiConfig()
        XCTAssertTrue(config.customShaders.isEmpty)
        XCTAssertEqual(config.customShaderAnimation, .focused)

        let base = directory.appendingPathComponent("config", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        config.applyText(
            """
            custom-shader = "shaders/first.glsl"
            custom-shader = /absolute/second.glsl
            """,
            baseDirectory: base
        )
        XCTAssertEqual(
            config.customShaders,
            [
                base.appendingPathComponent("shaders/first.glsl").standardizedFileURL.path,
                "/absolute/second.glsl",
            ]
        )

        let home = FileManager.default.homeDirectoryForCurrentUser.path
        config.applyText("custom-shader = ~/gui-shader-test.glsl\n", baseDirectory: base)
        XCTAssertEqual(config.customShaders.last, home + "/gui-shader-test.glsl")

        config.applyText("custom-shader =\n", baseDirectory: base)
        XCTAssertTrue(config.customShaders.isEmpty)

        config.applyText("custom-shader = first.glsl\ncustom-shader = \"\"\n", baseDirectory: base)
        XCTAssertTrue(config.customShaders.isEmpty)

        config.applyText("custom-shader = ?optional.glsl\n", baseDirectory: base)
        XCTAssertEqual(config.customShaders, [base.appendingPathComponent("optional.glsl").standardizedFileURL.path])

        config.applyText("custom-shader-animation = false\n", baseDirectory: base)
        XCTAssertEqual(config.customShaderAnimation, .off)
        XCTAssertFalse(config.customShaderAnimation.isActive(isFocused: true))
        config.applyText("custom-shader-animation = always\n", baseDirectory: base)
        XCTAssertEqual(config.customShaderAnimation, .always)
        XCTAssertTrue(config.customShaderAnimation.isActive(isFocused: false))
        config.applyText("custom-shader-animation = true\n", baseDirectory: base)
        XCTAssertEqual(config.customShaderAnimation, .focused)
        XCTAssertTrue(config.customShaderAnimation.isActive(isFocused: true))
        XCTAssertFalse(config.customShaderAnimation.isActive(isFocused: false))
        config.applyText("custom-shader-animation = nonsense\n", baseDirectory: base)
        XCTAssertEqual(config.customShaderAnimation, .focused)

        let configURL = base.appendingPathComponent("config")
        try "custom-shader = relative.glsl\ncustom-shader = \"quoted.glsl\"\n".write(
            to: configURL,
            atomically: true,
            encoding: .utf8
        )
        let loaded = GuiConfig.load(from: configURL)
        XCTAssertEqual(
            loaded.customShaders,
            [
                base.appendingPathComponent("relative.glsl").standardizedFileURL.path,
                base.appendingPathComponent("quoted.glsl").standardizedFileURL.path,
            ]
        )
    }

    func testShadertoyTranslatorCRTFocusAndInvalidSources() throws {
        let crt = try ShadertoyTranslator.translate(Self.crtSource)
        XCTAssertTrue(crt.contains("struct Globals"))
        XCTAssertTrue(crt.contains("fragment main0_out main0("))
        XCTAssertTrue(crt.contains("constant Globals&"))
        XCTAssertTrue(crt.contains("[[buffer(1)]]"))
        XCTAssertTrue(crt.contains("texture2d<float> iChannel0 [[texture(0)]]"))
        XCTAssertTrue(crt.contains("sampler iChannel0Smplr [[sampler(0)]]"))
        XCTAssertTrue(crt.contains("iChannel0.sample(iChannel0Smplr,"))
        XCTAssertTrue(crt.contains("gsh_fullscreen_vertex"))
        XCTAssertTrue(crt.contains("gl_FragCoord [[position]]"))
        XCTAssertTrue(crt.contains("iResolution"))
        XCTAssertTrue(crt.contains("iTime"))
        XCTAssertFalse(crt.contains("texture2D"))
        XCTAssertFalse(crt.contains("gsh_fn_"))
        XCTAssertFalse(crt.contains("ShadertoyUniforms"))

        let focus = try ShadertoyTranslator.translate(Self.focusSource)
        XCTAssertTrue(focus.contains("iFocus"))
        XCTAssertTrue(focus.contains("iTimeFocus"))
        XCTAssertTrue(focus.contains("iTime"))
        XCTAssertTrue(focus.contains("iChannel0.sample(iChannel0Smplr,"))
        XCTAssertTrue(focus.contains("mix("))
        XCTAssertTrue(focus.contains("fast::max("))
        XCTAssertTrue(focus.contains("float3(0.0, 1.0, 0.0)"))
        XCTAssertFalse(focus.contains("gsh_fn_"))
        XCTAssertFalse(focus.contains("texture2D"))

        XCTAssertThrowsError(try ShadertoyTranslator.translate(Self.invalidSource)) { error in
            let description = String(describing: error)
            XCTAssertTrue(description.contains("mainImage"), "unexpected error: \(description)")
            XCTAssertTrue(description.contains("glslang"), "unexpected error: \(description)")
            XCTAssertTrue(description.contains("ERROR:"), "unexpected error: \(description)")
            XCTAssertTrue(description.contains("No function definition"), "unexpected error: \(description)")
        }
    }

    func testShadertoyTranslatorSupportsStandardGlslAndRejectsInvalidShaders() throws {
        let source = """
        #define SCALE 2.0
        #define DOUBLE(x) ((x) * 2.0)
        #if 0
        const float bias = 0.0;
        #elif defined(SCALE)
        const float bias = 0.25;
        #else
        const float bias = 0.5;
        #endif

        struct Sample {
            float value;
            vec2 offset;
        };

        Sample gState = Sample(bias, vec2(0.25, 0.5));

        float adjust(in float value, out float doubled, inout vec2 offset) {
            doubled = value * SCALE;
            offset += vec2(1.0, 0.5);
            return value + bias;
        }

        void mainImage(out vec4 fragColor, in vec2 fragCoord) {
            gState.offset *= 2.0;
            vec2 uv = fragCoord / iResolution.xy;
            float doubled;
            vec2 offset = vec2(0.0);
            float value = adjust(uv.x, doubled, offset);
            vec2 weights[2];
            weights[0] = vec2(0.25, 0.75);
            weights[1] = vec2(0.5, 0.5);
            float sum = 0.0;
            for (int i = 0; i < 2; i++) {
                if (i == 1) {
                    continue;
                }
                sum += weights[i].x;
            }
            int guard = 0;
            while (guard < 4) {
                guard++;
                if (guard > 2) {
                    break;
                }
            }
            vec4 base = texture(iChannel0, uv + offset * 0.001);
            vec3 swizzled = base.rgb;
            swizzled.rg = swizzled.gr;
            bool bright = dot(swizzled, vec3(1.0)) > 0.5 && iMouse.x >= 0.0;
            vec3 tinted = bright ? swizzled * 1.2 : swizzled * 0.8;
            float pulse = smoothstep(0.0, 1.0, iTime) * step(0.1, iTimeDelta);
            vec4 paletteColor = vec4(iPalette[3], 1.0);
            vec4 cursor = iCurrentCursor + iPreviousCursor;
            float cursorTime = iTimeCursorChange;
            vec2 channel = iChannelResolution[0].xy;
            vec4 date = iDate;
            float rate = iSampleRate + iFrameRate;
            int frame = iFrame + int(iCursorVisible) + int(iCurrentCursorStyle) + int(iPreviousCursorStyle);
            int styleOk = (iCurrentCursorStyle == CURSORSTYLE_BAR) ? 2 : 1;
            float doubledByMacro = DOUBLE(0.5);
            vec3 chrome = iBackgroundColor + iForegroundColor + iCursorColor + iCursorText
                + iSelectionForegroundColor + iSelectionBackgroundColor;
            fragColor = vec4(tinted * (value + doubled + sum + pulse) + paletteColor.rgb * 0.001
                + cursor.rgb * 0.0001 + chrome * 0.0001 + channel.xyy * 0.001 + date.rgb * 0.0001
                + vec3(rate * 0.0001 + float(frame + styleOk) + cursorTime * 0.0001 + doubledByMacro * 0.0001), 1.0);
        }
        """
        let msl = try ShadertoyTranslator.translate(source)
        XCTAssertTrue(msl.contains("struct Sample"))
        XCTAssertTrue(msl.contains("mainImage("))
        XCTAssertTrue(msl.contains("iChannel0.sample("))
        XCTAssertTrue(msl.contains("iChannel0Smplr"))
        XCTAssertTrue(msl.contains("[[buffer(1)]]"))
        XCTAssertTrue(msl.contains("gsh_fullscreen_vertex"))
        XCTAssertFalse(msl.contains("gsh_fn_"))
        XCTAssertFalse(msl.contains("CURSORSTYLE_BAR"))

        if let device = MTLCreateSystemDefaultDevice() {
            let library = try device.makeLibrary(source: msl, options: nil)
            XCTAssertNotNil(library.makeFunction(name: ShadertoyTranslator.fragmentEntryPoint))
            XCTAssertNotNil(library.makeFunction(name: ShadertoyTranslator.vertexEntryPoint))
        }

        // These must fail in glslang/SPIRV-Cross, never in the Metal compiler.
        let invalidCases: [(String, String)] = [
            (Self.invalidSource, "mainImage"),
            ("void mainImage(out vec4 c, in vec2 p) { c = vec4(unknownFunction(p)); }", "unknownFunction"),
            ("void mainImage(out vec4 c, in vec2 p) { c = 1.0; }", "cannot convert"),
            ("void mainImage(in vec4 c, in vec2 p) {}", "parameter storage qualifiers"),
            ("void mainImage(out vec4 c, in vec2 p) { c = texture(iChannel1, p); }", "iChannel1"),
            ("void mainImage(out vec4 c, in vec2 p) { c = vec4(unknownSymbol); }", "unknownSymbol"),
            ("void mainImage(out vec4 c, in vec2 p) { c = iChannel0; }", "sampler2D"),
            ("uniform float u; void mainImage(out vec4 c, in vec2 p) { c = vec4(u); }", "non-opaque uniforms outside a block"),
            ("void mainImage(out vec4 c, in vec2 p) {\n  float x = 1.0\n  c = vec4(x);\n}", "0:57"),
        ]
        for (shader, expected) in invalidCases {
            XCTAssertThrowsError(try ShadertoyTranslator.translate(shader)) { error in
                guard let translationError = error as? ShadertoyTranslationError else {
                    XCTFail("unexpected error type for '\(shader)': \(error)")
                    return
                }
                XCTAssertEqual(translationError.kind, .compile)
                let description = translationError.description
                XCTAssertTrue(
                    description.contains("glslang"),
                    "expected glslang diagnostics for '\(shader)': \(description)"
                )
                XCTAssertTrue(
                    description.contains("ERROR:"),
                    "expected glslang diagnostics for '\(shader)': \(description)"
                )
                XCTAssertTrue(
                    description.localizedCaseInsensitiveContains(expected),
                    "expected '\(expected)' in error for '\(shader)': \(description)"
                )
                XCTAssertFalse(description.contains("Metal failed"))
            }
        }
    }

    func testMetalCustomShaderProgramCompilesCRTFocusAndSkipsBadFiles() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let crtPath = try writeShader(Self.crtSource, named: "crt.glsl", in: directory)
        let focusPath = try writeShader(Self.focusSource, named: "focus.glsl", in: directory)
        let invalidPath = try writeShader(Self.invalidSource, named: "invalid.glsl", in: directory)
        let missingPath = directory.appendingPathComponent("missing.glsl").path
        let oversizedPath = directory.appendingPathComponent("oversized.glsl").path
        try Data(repeating: 0x20, count: 4 * 1024 * 1024 + 1).write(to: URL(fileURLWithPath: oversizedPath))

        let program = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [crtPath, focusPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertFalse(program.isEmpty)
        XCTAssertEqual(program.passes.count, 2)

        let mixed = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [missingPath, invalidPath, oversizedPath, crtPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(mixed.passes.count, 1)
        XCTAssertEqual(mixed.passes.first?.path, crtPath)

        let invalidOnly = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [invalidPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertTrue(invalidOnly.isEmpty)
    }

    func testMetalCustomShaderMultiPassChainingAndReadback() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let firstPath = try writeShader(
            """
            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                vec2 uv = fragCoord / iResolution.xy;
                fragColor = vec4(1.0, 0.0, 0.0, 1.0);
            }
            """,
            named: "first.glsl",
            in: directory
        )
        let samplerPath = try writeShader(
            """
            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                vec2 uv = fragCoord / iResolution.xy;
                vec4 source = texture(iChannel0, uv);
                fragColor = vec4(0.0, source.r, 0.0, 1.0);
            }
            """,
            named: "sample.glsl",
            in: directory
        )

        let width = 4
        let height = 4
        let source = try makeTexture(device: device, width: width, height: height)
        let scratchA = try makeTexture(device: device, width: width, height: height)
        let scratchB = try makeTexture(device: device, width: width, height: height)
        let destination = try makeTexture(device: device, width: width, height: height)
        let uniformBuffer = try XCTUnwrap(device.makeBuffer(
            length: MemoryLayout<ShadertoyUniforms>.stride,
            options: .storageModeShared
        ))

        let clear = try XCTUnwrap(device.makeCommandQueue()?.makeCommandBuffer())
        let clearPass = MTLRenderPassDescriptor()
        clearPass.colorAttachments[0].texture = source
        clearPass.colorAttachments[0].loadAction = .clear
        clearPass.colorAttachments[0].storeAction = .store
        clearPass.colorAttachments[0].clearColor = MTLClearColor(red: 1, green: 0, blue: 0, alpha: 1)
        let clearEncoder = try XCTUnwrap(clear.makeRenderCommandEncoder(descriptor: clearPass))
        clearEncoder.endEncoding()
        clear.commit()
        clear.waitUntilCompleted()

        let chain = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [firstPath, samplerPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(chain.passes.count, 2)

        var uniforms = ShadertoyUniforms()
        uniforms.resolution = ShadertoyPackedFloat3(x: Float(width), y: Float(height), z: 1)
        uniforms.channelResolution[0] = SIMD4<Float>(Float(width), Float(height), 1, 0)

        let queue = try XCTUnwrap(device.makeCommandQueue())
        let commandBuffer = try XCTUnwrap(queue.makeCommandBuffer())
        chain.encodePasses(
            commandBuffer: commandBuffer,
            sourceTexture: source,
            scratchA: scratchA,
            scratchB: scratchB,
            destinationTexture: destination,
            uniforms: &uniforms,
            uniformBuffer: uniformBuffer
        )
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        XCTAssertEqual(commandBuffer.status, .completed)

        var pixel = [UInt8](repeating: 0, count: 4)
        destination.getBytes(
            &pixel,
            bytesPerRow: width * 4,
            from: MTLRegionMake2D(0, 0, 1, 1),
            mipmapLevel: 0
        )
        XCTAssertEqual(pixel[0], 0)
        XCTAssertEqual(pixel[1], 255)
        XCTAssertEqual(pixel[2], 0)
        XCTAssertEqual(pixel[3], 255)

        let single = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [samplerPath],
            pixelFormat: .bgra8Unorm
        )
        let singleCommand = try XCTUnwrap(queue.makeCommandBuffer())
        single.encodePasses(
            commandBuffer: singleCommand,
            sourceTexture: source,
            scratchA: scratchA,
            scratchB: scratchB,
            destinationTexture: destination,
            uniforms: &uniforms,
            uniformBuffer: uniformBuffer
        )
        singleCommand.commit()
        singleCommand.waitUntilCompleted()
        destination.getBytes(
            &pixel,
            bytesPerRow: width * 4,
            from: MTLRegionMake2D(0, 0, 1, 1),
            mipmapLevel: 0
        )
        XCTAssertEqual(pixel[0], 0)
        XCTAssertEqual(pixel[1], 255)
        XCTAssertEqual(pixel[2], 0)
        XCTAssertEqual(pixel[3], 255)
    }

    func testShadertoyUniformLayoutMatchesMetalStruct() {
        let layout = MemoryLayout<ShadertoyUniforms>.self
        // std140 layout of Ghostty's shadertoy prefix Globals block:
        // vec3 resolution (12 bytes) + scalars up to frame, float iChannelTime[4]
        // with 16-byte array stride, vec3 palette[256] with 16-byte stride.
        XCTAssertEqual(layout.stride, 4496)
        XCTAssertEqual(layout.alignment, 16)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.resolution), 0)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.time), 12)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.timeDelta), 16)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.frameRate), 20)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.frame), 24)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.channelTime), 32)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.channelResolution), 96)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.mouse), 160)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.date), 176)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.sampleRate), 192)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.currentCursor), 208)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.previousCursor), 224)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.currentCursorColor), 240)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.previousCursorColor), 256)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.currentCursorStyle), 272)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.previousCursorStyle), 276)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.cursorVisible), 280)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.cursorChangeTime), 284)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.timeFocus), 288)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.focus), 292)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.palette), 304)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.backgroundColor), 4400)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.foregroundColor), 4416)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.cursorColor), 4432)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.cursorText), 4448)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.selectionForegroundColor), 4464)
        XCTAssertEqual(MemoryLayout<ShadertoyUniforms>.offset(of: \.selectionBackgroundColor), 4480)
    }

    func testShadertoyUniformLayoutMatchesCompiledGlsl() throws {
        let source = """
        void mainImage(out vec4 color, in vec2 pixel) {
            color = vec4(iSelectionForegroundColor + iSelectionBackgroundColor, 1.0)
                + vec4(iResolution, iTime)
                + vec4(float(iFrame) + iTimeDelta + iFrameRate + iSampleRate
                    + iTimeCursorChange + iTimeFocus + float(iFocus), 0.0, 0.0, 0.0)
                + vec4(iChannelTime[0] + iChannelResolution[0].x + iMouse.x + iDate.x, 0.0, 0.0, 0.0)
                + vec4(iCurrentCursor.x + iPreviousCursor.x + iCurrentCursorColor.x + iPreviousCursorColor.x, 0.0, 0.0, 0.0)
                + vec4(float(iCurrentCursorStyle + iPreviousCursorStyle + iCursorVisible), 0.0, 0.0, 0.0)
                + vec4(iPalette[3], 1.0)
                + vec4(iBackgroundColor + iForegroundColor + iCursorColor + iCursorText, 1.0);
        }
        """
        let reflected = try ShadertoyTranslator.uniformOffsets(source)
        let members: [(String, PartialKeyPath<ShadertoyUniforms>)] = [
            ("iResolution", \.resolution),
            ("iTime", \.time),
            ("iTimeDelta", \.timeDelta),
            ("iFrameRate", \.frameRate),
            ("iFrame", \.frame),
            ("iChannelTime", \.channelTime),
            ("iChannelResolution", \.channelResolution),
            ("iMouse", \.mouse),
            ("iDate", \.date),
            ("iSampleRate", \.sampleRate),
            ("iCurrentCursor", \.currentCursor),
            ("iPreviousCursor", \.previousCursor),
            ("iCurrentCursorColor", \.currentCursorColor),
            ("iPreviousCursorColor", \.previousCursorColor),
            ("iCurrentCursorStyle", \.currentCursorStyle),
            ("iPreviousCursorStyle", \.previousCursorStyle),
            ("iCursorVisible", \.cursorVisible),
            ("iTimeCursorChange", \.cursorChangeTime),
            ("iTimeFocus", \.timeFocus),
            ("iFocus", \.focus),
            ("iPalette", \.palette),
            ("iBackgroundColor", \.backgroundColor),
            ("iForegroundColor", \.foregroundColor),
            ("iCursorColor", \.cursorColor),
            ("iCursorText", \.cursorText),
            ("iSelectionForegroundColor", \.selectionForegroundColor),
            ("iSelectionBackgroundColor", \.selectionBackgroundColor),
        ]
        XCTAssertEqual(reflected.count, members.count)
        for (glslName, keyPath) in members {
            let reflectedOffset = try XCTUnwrap(reflected[glslName], "missing reflected member \(glslName)")
            let swiftOffset = try XCTUnwrap(MemoryLayout<ShadertoyUniforms>.offset(of: keyPath))
            XCTAssertEqual(reflectedOffset, swiftOffset, "offset mismatch for \(glslName)")
        }
    }

    func testShadertoyClockTracksTimeFocusAndFrame() {
        var clock = ShadertoyClock()
        clock.tick(now: 100, focused: false, focusGainedAt: nil)
        XCTAssertEqual(clock.time, 0)
        XCTAssertEqual(clock.timeDelta, 0)
        XCTAssertEqual(clock.frame, 1)
        XCTAssertEqual(clock.frameRate, 60)
        XCTAssertEqual(clock.timeFocus, 0)

        clock.tick(now: 100.5, focused: true, focusGainedAt: 100.25)
        XCTAssertEqual(clock.time, 0.5, accuracy: 0.0001)
        XCTAssertEqual(clock.timeDelta, 0.5, accuracy: 0.0001)
        XCTAssertEqual(clock.frame, 2)
        XCTAssertEqual(clock.frameRate, 2, accuracy: 0.0001)
        XCTAssertEqual(clock.timeFocus, 0.25, accuracy: 0.0001)

        clock.tick(now: 101, focused: false, focusGainedAt: nil)
        XCTAssertEqual(clock.time, 1.0, accuracy: 0.0001)
        XCTAssertEqual(clock.frame, 3)
        XCTAssertEqual(clock.timeFocus, 0.25, accuracy: 0.0001)

        clock.tick(now: 101.5, focused: true, focusGainedAt: 101.25)
        XCTAssertEqual(clock.frame, 4)
        XCTAssertEqual(clock.timeFocus, 1.25, accuracy: 0.0001)

        var initialFocused = ShadertoyClock()
        initialFocused.tick(now: 10, focused: true, focusGainedAt: 9.5)
        XCTAssertEqual(initialFocused.timeFocus, 0, accuracy: 0.0001)
        XCTAssertEqual(initialFocused.time, 0)
    }

    func testShadertoyUniformBuilderFillsThemeFocusCursorAndMouse() throws {
        var config = GuiConfig()
        config.cursorTextColor = Rgb(1, 2, 3)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        var builder = ShadertoyUniformBuilder()
        var context = ShadertoyUniformContext(
            viewportPx: SIMD2<Float>(800, 600),
            tokens: tokens,
            config: config,
            time: 2.5,
            timeDelta: 0.02,
            frameRate: 50,
            frame: 7,
            timeFocus: 1.25,
            isFocused: true,
            background: Rgb(10, 20, 30),
            foreground: Rgb(200, 210, 220),
            cursorRect: SIMD4<Float>(12, 34, 8, 16),
            cursorColor: SIMD4<Float>(0.25, 0.5, 0.75, 1),
            cursorStyle: 2,
            cursorVisible: true,
            mousePositionPx: SIMD2<Float>(100, 200),
            mousePressed: true,
            date: Date(timeIntervalSince1970: 1_700_000_000)
        )

        var uniforms = builder.update(context)
        XCTAssertEqual(uniforms.resolution, ShadertoyPackedFloat3(x: 800, y: 600, z: 1))
        XCTAssertEqual(uniforms.channelResolution[0], SIMD4<Float>(800, 600, 1, 0))
        XCTAssertEqual(uniforms.channelTime[0], SIMD4<Float>(2.5, 0, 0, 0))
        XCTAssertEqual(uniforms.time, 2.5)
        XCTAssertEqual(uniforms.timeDelta, 0.02)
        XCTAssertEqual(uniforms.frameRate, 50)
        XCTAssertEqual(uniforms.frame, 7)
        XCTAssertEqual(uniforms.mouse, SIMD4<Float>(100, 200, 100, 200))
        XCTAssertEqual(uniforms.date.x, 2023)
        XCTAssertEqual(uniforms.date.y, 10)
        XCTAssertEqual(uniforms.date.z, 14)
        XCTAssertEqual(uniforms.date.w, 22 * 3600 + 13 * 60 + 20, accuracy: 1.5)
        XCTAssertEqual(uniforms.currentCursor, SIMD4<Float>(12, 34, 8, 16))
        XCTAssertEqual(uniforms.previousCursor, .zero)
        XCTAssertEqual(uniforms.currentCursorColor, SIMD4<Float>(0.25, 0.5, 0.75, 1))
        XCTAssertEqual(uniforms.previousCursorColor, .zero)
        XCTAssertEqual(uniforms.currentCursorStyle, 2)
        XCTAssertEqual(uniforms.previousCursorStyle, 0)
        XCTAssertEqual(uniforms.cursorVisible, 1)
        XCTAssertEqual(uniforms.cursorChangeTime, 2.5)
        XCTAssertEqual(uniforms.timeFocus, 1.25)
        XCTAssertEqual(uniforms.focus, 1)
        XCTAssertEqual(uniforms.backgroundColor, SIMD3<Float>(10.0 / 255, 20.0 / 255, 30.0 / 255))
        XCTAssertEqual(uniforms.foregroundColor, SIMD3<Float>(200.0 / 255, 210.0 / 255, 220.0 / 255))
        let expectedCursor = tokens.terminal.cursor ?? tokens.terminal.foreground
        XCTAssertEqual(
            uniforms.cursorColor,
            SIMD3<Float>(
                Float(expectedCursor.r) / 255,
                Float(expectedCursor.g) / 255,
                Float(expectedCursor.b) / 255
            )
        )
        XCTAssertEqual(uniforms.cursorText, SIMD3<Float>(1.0 / 255, 2.0 / 255, 3.0 / 255))
        XCTAssertEqual(
            uniforms.selectionBackgroundColor,
            SIMD3<Float>(
                Float(tokens.terminal.selectionBackground!.r) / 255,
                Float(tokens.terminal.selectionBackground!.g) / 255,
                Float(tokens.terminal.selectionBackground!.b) / 255
            )
        )
        let paletteEntry = tokens.terminal.palette[42]
        XCTAssertEqual(
            uniforms.palette[42],
            SIMD3<Float>(
                Float(paletteEntry.r) / 255,
                Float(paletteEntry.g) / 255,
                Float(paletteEntry.b) / 255
            )
        )

        context.time = 3.0
        context.isFocused = false
        context.cursorRect = SIMD4<Float>(20, 34, 8, 16)
        context.cursorColor = SIMD4<Float>(1, 0, 0, 1)
        context.cursorStyle = 3
        context.cursorVisible = false
        context.mousePositionPx = nil
        context.mousePressed = false
        uniforms = builder.update(context)
        XCTAssertEqual(uniforms.previousCursor, SIMD4<Float>(12, 34, 8, 16))
        XCTAssertEqual(uniforms.previousCursorColor, SIMD4<Float>(0.25, 0.5, 0.75, 1))
        XCTAssertEqual(uniforms.currentCursor, SIMD4<Float>(20, 34, 8, 16))
        XCTAssertEqual(uniforms.currentCursorColor, SIMD4<Float>(1, 0, 0, 1))
        XCTAssertEqual(uniforms.previousCursorStyle, 2)
        XCTAssertEqual(uniforms.currentCursorStyle, 3)
        XCTAssertEqual(uniforms.cursorVisible, 0)
        XCTAssertEqual(uniforms.cursorChangeTime, 3.0)
        XCTAssertEqual(uniforms.focus, 0)
        XCTAssertEqual(uniforms.mouse, .zero)
    }

    func testRenderWorkerCustomShaderAnimationGating() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shaderPath = try writeShader(Self.focusSource, named: "focus.glsl", in: directory)

        func runWorker(animation: CustomShaderAnimation, isFocused: Bool, wait: TimeInterval) -> Int {
            let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
            defer { session.close() }
            var config = GuiConfig()
            config.customShaders = [shaderPath]
            config.customShaderAnimation = animation
            let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
            let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
            let worker = TerminalRenderWorker()
            let lock = NSLock()
            var calls = 0
            worker.update(
                session: session,
                layer: nil,
                fontSet: fonts,
                config: config,
                tokens: tokens,
                viewportPx: CGSize(width: 400, height: 200),
                scale: 2,
                isFocused: isFocused,
                cursorBlinkOn: false,
                preedit: nil,
                backgroundImage: nil,
                onNeedsMainRender: {
                    lock.lock()
                    calls += 1
                    lock.unlock()
                }
            )
            worker.requestFrame()
            Thread.sleep(forTimeInterval: wait)
            worker.stop()
            lock.lock()
            defer { lock.unlock() }
            return calls
        }

        let activeFrames = runWorker(animation: .focused, isFocused: true, wait: 0.25)
        XCTAssertGreaterThanOrEqual(activeFrames, 2)

        let unfocusedFrames = runWorker(animation: .focused, isFocused: false, wait: 0.15)
        XCTAssertEqual(unfocusedFrames, 1)

        let offFrames = runWorker(animation: .off, isFocused: true, wait: 0.15)
        XCTAssertEqual(offFrames, 1)

        let alwaysFrames = runWorker(animation: .always, isFocused: false, wait: 0.25)
        XCTAssertGreaterThanOrEqual(alwaysFrames, 2)
    }

    func testRenderWorkerWithNoCustomShadersDoesNotAnimate() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        let config = GuiConfig()
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        let worker = TerminalRenderWorker()
        let lock = NSLock()
        var calls = 0
        worker.update(
            session: session,
            layer: nil,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: false,
            preedit: nil,
            backgroundImage: nil,
            onNeedsMainRender: {
                lock.lock()
                calls += 1
                lock.unlock()
            }
        )
        worker.requestFrame()
        Thread.sleep(forTimeInterval: 0.15)
        worker.stop()
        lock.lock()
        defer { lock.unlock() }
        XCTAssertEqual(calls, 1)
    }

    private func renderPixels(
        program: TerminalCustomShaderProgram,
        device: MTLDevice,
        uniforms: inout ShadertoyUniforms,
        width: Int = 4,
        height: Int = 4,
        sourceBytes: [UInt8]? = nil
    ) throws -> [UInt8] {
        let source = try makeTexture(device: device, width: width, height: height)
        let scratchA = try makeTexture(device: device, width: width, height: height)
        let scratchB = try makeTexture(device: device, width: width, height: height)
        let destination = try makeTexture(device: device, width: width, height: height)
        let uniformBuffer = try XCTUnwrap(device.makeBuffer(
            length: MemoryLayout<ShadertoyUniforms>.stride,
            options: .storageModeShared
        ))
        let queue = try XCTUnwrap(device.makeCommandQueue())
        if let sourceBytes {
            XCTAssertEqual(sourceBytes.count, width * height * 4)
            sourceBytes.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    source.replace(
                        region: MTLRegionMake2D(0, 0, width, height),
                        mipmapLevel: 0,
                        withBytes: base,
                        bytesPerRow: width * 4
                    )
                }
            }
        } else {
            let clear = try XCTUnwrap(queue.makeCommandBuffer())
            let clearPass = MTLRenderPassDescriptor()
            clearPass.colorAttachments[0].texture = source
            clearPass.colorAttachments[0].loadAction = .clear
            clearPass.colorAttachments[0].storeAction = .store
            clearPass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
            let clearEncoder = try XCTUnwrap(clear.makeRenderCommandEncoder(descriptor: clearPass))
            clearEncoder.endEncoding()
            clear.commit()
            clear.waitUntilCompleted()
        }

        let commandBuffer = try XCTUnwrap(queue.makeCommandBuffer())
        program.encodePasses(
            commandBuffer: commandBuffer,
            sourceTexture: source,
            scratchA: scratchA,
            scratchB: scratchB,
            destinationTexture: destination,
            uniforms: &uniforms,
            uniformBuffer: uniformBuffer
        )
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        XCTAssertEqual(commandBuffer.status, .completed)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        destination.getBytes(
            &pixels,
            bytesPerRow: width * 4,
            from: MTLRegionMake2D(0, 0, width, height),
            mipmapLevel: 0
        )
        return pixels
    }

    private func renderFirstPixel(
        program: TerminalCustomShaderProgram,
        device: MTLDevice,
        uniforms: inout ShadertoyUniforms
    ) throws -> [UInt8] {
        let pixels = try renderPixels(program: program, device: device, uniforms: &uniforms)
        return Array(pixels[0..<4])
    }

    func testMetalCustomShaderUniformsReachMetalStructFields() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shaderPath = try writeShader(
            """
            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                float blue = iChannelResolution[0].x / 1000.0;
                float green = iTime;
                float red = iTimeFocus * 0.5;
                fragColor = vec4(red, green, blue, float(iFocus));
            }
            """,
            named: "uniforms.glsl",
            in: directory
        )
        let program = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [shaderPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(program.passes.count, 1)
        var uniforms = ShadertoyUniforms()
        uniforms.resolution = ShadertoyPackedFloat3(x: 400, y: 300, z: 1)
        uniforms.channelResolution[0] = SIMD4<Float>(400, 300, 1, 0)
        uniforms.time = 0.5
        uniforms.timeFocus = 0.75
        uniforms.focus = 1
        let pixel = try renderFirstPixel(program: program, device: device, uniforms: &uniforms)
        XCTAssertEqual(Int(pixel[0]), Int((0.4 * 255).rounded()), accuracy: 2)
        XCTAssertEqual(Int(pixel[1]), Int((0.5 * 255).rounded()), accuracy: 2)
        XCTAssertEqual(Int(pixel[2]), Int((0.375 * 255).rounded()), accuracy: 2)
        XCTAssertEqual(pixel[3], 255)

        uniforms.focus = 0
        let unfocusedPixel = try renderFirstPixel(program: program, device: device, uniforms: &uniforms)
        XCTAssertEqual(unfocusedPixel[3], 0)
    }

    func testMetalCustomShaderPaletteAndThemeColorsReachMetalStructFields() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shaderPath = try writeShader(
            """
            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                fragColor = vec4(iPalette[3].r, iBackgroundColor.g, iCursorText.b, 1.0);
            }
            """,
            named: "palette.glsl",
            in: directory
        )
        let program = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [shaderPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(program.passes.count, 1)
        var config = GuiConfig()
        config.cursorTextColor = Rgb(10, 20, 200)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        var builder = ShadertoyUniformBuilder()
        let context = ShadertoyUniformContext(
            viewportPx: SIMD2<Float>(4, 4),
            tokens: tokens,
            config: config,
            isFocused: true
        )
        var uniforms = builder.update(context)
        let pixel = try renderFirstPixel(program: program, device: device, uniforms: &uniforms)
        let paletteEntry = tokens.terminal.palette[3]
        let background = tokens.terminal.background
        XCTAssertEqual(Int(pixel[0]), Int((Float(config.cursorTextColor!.b) / 255.0 * 255.0).rounded()), accuracy: 2)
        XCTAssertEqual(Int(pixel[1]), Int((Float(background.g) / 255.0 * 255.0).rounded()), accuracy: 2)
        XCTAssertEqual(Int(pixel[2]), Int((Float(paletteEntry.r) / 255.0 * 255.0).rounded()), accuracy: 2)
        XCTAssertEqual(pixel[3], 255)
    }

    func testRendererPrepareCompilesValidShadersAndClearsInvalidOnes() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let validPath = try writeShader(Self.focusSource, named: "focus.glsl", in: directory)
        let invalidPath = try writeShader(Self.invalidSource, named: "invalid.glsl", in: directory)
        let missingPath = directory.appendingPathComponent("missing.glsl").path
        guard let renderer = TerminalRenderer.make() else {
            throw XCTSkip("TerminalRenderer is unavailable in this environment")
        }
        var config = GuiConfig()
        config.customShaders = [validPath]
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        _ = renderer.prepare(
            config: config,
            fontSet: fonts,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            tokens: tokens
        )
        XCTAssertTrue(renderer.hasActiveCustomShaders)
        XCTAssertEqual(renderer.customShaderCompileCount, 1)

        // Ghostty (generic.zig) only recompiles when the custom-shader path
        // list changes; repeated prepares (even with edited shader files or
        // other config changes) reuse the compiled program.
        try writeShader(
            "void mainImage(out vec4 c, in vec2 p) { c = vec4(1.0, 0.0, 0.0, 1.0); }",
            named: "focus.glsl",
            in: directory
        )
        config.cursorBlink.toggle()
        _ = renderer.prepare(
            config: config,
            fontSet: fonts,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            tokens: tokens
        )
        XCTAssertEqual(renderer.customShaderCompileCount, 1)
        XCTAssertTrue(renderer.hasActiveCustomShaders)

        config.customShaders = [invalidPath, missingPath]
        _ = renderer.prepare(
            config: config,
            fontSet: fonts,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            tokens: tokens
        )
        XCTAssertFalse(renderer.hasActiveCustomShaders)
        XCTAssertEqual(renderer.customShaderCompileCount, 2)

        config.customShaders = [validPath, invalidPath]
        _ = renderer.prepare(
            config: config,
            fontSet: fonts,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            tokens: tokens
        )
        XCTAssertTrue(renderer.hasActiveCustomShaders)
        XCTAssertEqual(renderer.customShaderCompileCount, 3)

        config.customShaders = []
        _ = renderer.prepare(
            config: config,
            fontSet: fonts,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            tokens: tokens
        )
        XCTAssertFalse(renderer.hasActiveCustomShaders)
        // Clearing the list drops the program without compiling anything.
        XCTAssertEqual(renderer.customShaderCompileCount, 3)
    }

    func testRenderWorkerInvalidShaderOrHiddenWindowDoesNotAnimate() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let invalidPath = try writeShader(Self.invalidSource, named: "invalid.glsl", in: directory)
        let validPath = try writeShader(Self.focusSource, named: "focus.glsl", in: directory)

        func runWorker(shader: String, isVisible: Bool) -> Int {
            let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
            defer { session.close() }
            var config = GuiConfig()
            config.customShaders = [shader]
            config.customShaderAnimation = .always
            let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
            let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
            let worker = TerminalRenderWorker()
            let lock = NSLock()
            var calls = 0
            worker.update(
                session: session,
                layer: nil,
                fontSet: fonts,
                config: config,
                tokens: tokens,
                viewportPx: CGSize(width: 400, height: 200),
                scale: 2,
                isFocused: true,
                cursorBlinkOn: false,
                preedit: nil,
                backgroundImage: nil,
                isVisible: isVisible,
                onNeedsMainRender: {
                    lock.lock()
                    calls += 1
                    lock.unlock()
                }
            )
            worker.requestFrame()
            Thread.sleep(forTimeInterval: 0.15)
            worker.stop()
            lock.lock()
            defer { lock.unlock() }
            return calls
        }

        XCTAssertEqual(runWorker(shader: invalidPath, isVisible: true), 1)
        XCTAssertEqual(runWorker(shader: validPath, isVisible: false), 0)
    }

    func testMetalCustomShaderSupportsStructGlobalsSwitchArraysAndPreprocessor() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shaderPath = try writeShader(
            """
            struct Pair {
                float a;
                vec2 b;
            };

            Pair gPair = Pair(0.125, vec2(0.25, 0.5));
            float gCount = 2.0;
            float gBias = 0.0;

            #define TWICE(v) ((v) * 2.0)
            #if defined(TWICE)
            #define BIAS_VALUE 0.0625
            #else
            #define BIAS_VALUE 9.0
            #endif

            float sum3(float values[3]) {
                return values[0] + values[1] + values[2];
            }

            void adjust(inout float value, out float doubled) {
                value *= 2.0;
                doubled = value + gCount;
            }

            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                gBias += BIAS_VALUE;
                gCount += 1.0;
                gPair.a += 0.125;
                gPair.b *= 2.0;
                float values[3] = float[3](0.0625, 0.125, 0.0625);
                float arrsum = sum3(values);
                float grid[2][2] = float[2][2](float[2](0.25, 0.5), float[2](0.75, 1.0));
                float gridv = grid[1][0];
                int mode = 2;
                float sw = 0.0;
                switch (mode) {
                    case 1: sw = 0.125; break;
                    case 2: sw = 0.375; break;
                    default: sw = 0.875; break;
                }
                float v = 0.5;
                float doubled;
                adjust(v, doubled);
                fragColor = vec4(
                    gPair.a + gBias,
                    arrsum + (gridv - 0.75),
                    sw,
                    TWICE(0.125) + v * 0.25
                );
            }
            """,
            named: "features.glsl",
            in: directory
        )
        let program = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [shaderPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(program.passes.count, 1)
        let msl = try ShadertoyTranslator.translate(try String(contentsOfFile: shaderPath, encoding: .utf8))
        XCTAssertTrue(msl.contains("struct Pair"))
        var uniforms = ShadertoyUniforms()
        let pixels = try renderPixels(program: program, device: device, uniforms: &uniforms)
        XCTAssertEqual(Int(pixels[0]), Int((0.375 * 255).rounded()), accuracy: 2, "blue")
        XCTAssertEqual(Int(pixels[1]), Int((0.25 * 255).rounded()), accuracy: 2, "green")
        XCTAssertEqual(Int(pixels[2]), Int((0.3125 * 255).rounded()), accuracy: 2, "red")
        XCTAssertEqual(Int(pixels[3]), Int((0.5 * 255).rounded()), accuracy: 2, "alpha")
    }

    func testMetalCustomShaderSupportsMatrixBuiltins() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shaderPath = try writeShader(
            """
            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                // Columns: (1,2,3), (0,1,4), (5,6,0); determinant is 1.
                mat3 m = mat3(1.0, 2.0, 3.0, 0.0, 1.0, 4.0, 5.0, 6.0, 0.0);
                float det = determinant(m);
                mat3 inv = inverse(m);
                mat3 product = m * inv;
                float diag = product[0][0] + product[1][1] + product[2][2];
                mat3 tr = transpose(m);
                mat2 outer = outerProduct(vec2(2.0, 3.0), vec2(4.0, 5.0));
                mat3 comp = matrixCompMult(m, m);
                fragColor = vec4(
                    det * 0.25,
                    diag / 3.0,
                    tr[0].z / 10.0,
                    (outer[0][1] + comp[2][0]) / 100.0
                );
            }
            """,
            named: "matrix.glsl",
            in: directory
        )
        let program = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [shaderPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(program.passes.count, 1)
        var uniforms = ShadertoyUniforms()
        let pixels = try renderPixels(program: program, device: device, uniforms: &uniforms)
        // BGRA output: blue=tr[0].z/10=0.5, green=diag/3=1.0,
        // red=det*0.25=0.25, alpha=(outer[0][1]+comp[2][0])/100=0.37.
        XCTAssertEqual(Int(pixels[0]), Int((0.5 * 255).rounded()), accuracy: 2, "blue")
        XCTAssertEqual(Int(pixels[1]), 255, accuracy: 2, "green")
        XCTAssertEqual(Int(pixels[2]), Int((0.25 * 255).rounded()), accuracy: 2, "red")
        XCTAssertEqual(Int(pixels[3]), Int((0.37 * 255).rounded()), accuracy: 2, "alpha")
    }

    private func texturePattern(width: Int = 4, height: Int = 4) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let r = 40 + 50 * x
                let g = 60 + 40 * y
                let b = 20
                let offset = (y * width + x) * 4
                // BGRA8 memory order.
                bytes[offset + 0] = UInt8(b)
                bytes[offset + 1] = UInt8(g)
                bytes[offset + 2] = UInt8(r)
                bytes[offset + 3] = 255
            }
        }
        return bytes
    }

    func testMetalCustomShaderSupportsTextureBuiltinsAndSamplerModes() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let pattern = texturePattern()

        let builtinsPath = try writeShader(
            """
            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                ivec2 size = textureSize(iChannel0, 0);
                vec4 fetched = texelFetch(iChannel0, ivec2(2, 1), 0);
                vec4 lod = textureLod(iChannel0, vec2(0.625, 0.375), 0.0);
                fragColor = vec4(float(size.x) / 8.0, fetched.r, lod.g, 1.0);
            }
            """,
            named: "texture-builtins.glsl",
            in: directory
        )
        let builtinsProgram = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [builtinsPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(builtinsProgram.passes.count, 1)
        var uniforms = ShadertoyUniforms()
        let builtins = try renderPixels(
            program: builtinsProgram,
            device: device,
            uniforms: &uniforms,
            sourceBytes: pattern
        )
        // BGRA: blue = lod.g (texel y=1 -> 100), green = fetched.r (x=2 -> 140),
        // red = size.x/8 = 0.5 -> 128, alpha = 1 -> 255.
        XCTAssertEqual(Int(builtins[0]), 100, accuracy: 2, "textureLod green")
        XCTAssertEqual(Int(builtins[1]), 140, accuracy: 2, "texelFetch red")
        XCTAssertEqual(Int(builtins[2]), Int((0.5 * 255).rounded()), accuracy: 2, "textureSize")
        XCTAssertEqual(builtins[3], 255)

        let samplerPath = try writeShader(
            """
            void mainImage(out vec4 fragColor, in vec2 fragCoord) {
                vec4 low = texture(iChannel0, vec2(-1.0, -1.0));
                vec4 high = texture(iChannel0, vec2(2.0, 2.0));
                vec4 mid = texture(iChannel0, vec2(0.25, 0.125));
                fragColor = vec4(low.r, high.g, mid.r, 1.0);
            }
            """,
            named: "sampler-modes.glsl",
            in: directory
        )
        let samplerProgram = TerminalCustomShaderProgram.compile(
            device: device,
            paths: [samplerPath],
            pixelFormat: .bgra8Unorm
        )
        XCTAssertEqual(samplerProgram.passes.count, 1)
        let sampler = try renderPixels(
            program: samplerProgram,
            device: device,
            uniforms: &uniforms,
            sourceBytes: pattern
        )
        // clamp_to_edge: low -> texel (0,0) r=40, high -> texel (3,3) g=180.
        // linear: u=0.25 is halfway between centers 0.125 and 0.375 along row 0,
        // so r = (40 + 90) / 2 = 65.
        // BGRA: blue = mid.r 65, green = high.g 180, red = low.r 40.
        XCTAssertEqual(Int(sampler[0]), 65, accuracy: 3, "linear midpoint red")
        XCTAssertEqual(Int(sampler[1]), 180, accuracy: 2, "clamp high green")
        XCTAssertEqual(Int(sampler[2]), 40, accuracy: 2, "clamp low red")
        XCTAssertEqual(sampler[3], 255)
    }

    func testShaderCompilerConcurrentCompilationIsSafe() throws {
        let lock = NSLock()
        var failures: [String] = []
        var outputs: [String] = []
        DispatchQueue.concurrentPerform(iterations: 8) { index in
            do {
                let msl = try ShadertoyTranslator.translate(index % 2 == 0 ? Self.crtSource : Self.focusSource)
                lock.lock()
                outputs.append(msl)
                lock.unlock()
            } catch {
                lock.lock()
                failures.append("\(index): \(error)")
                lock.unlock()
            }
        }
        XCTAssertEqual(failures, [])
        XCTAssertEqual(outputs.count, 8)
        XCTAssertTrue(outputs.allSatisfy { $0.contains("fragment main0_out main0(") })
        XCTAssertTrue(outputs.allSatisfy { $0.contains("gsh_fullscreen_vertex") })
    }
}
