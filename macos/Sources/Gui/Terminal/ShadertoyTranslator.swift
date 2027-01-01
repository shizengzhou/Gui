import Foundation
import ShaderCompiler

struct ShadertoyTranslationError: Error, Equatable, CustomStringConvertible {
    enum Kind: String {
        case compile
        case file
        case tooLarge
    }

    let kind: Kind
    let message: String

    var description: String {
        "\(kind.rawValue) error: \(message)"
    }

    static func compile(_ message: String) -> ShadertoyTranslationError {
        ShadertoyTranslationError(kind: .compile, message: message)
    }

    static func file(_ message: String) -> ShadertoyTranslationError {
        ShadertoyTranslationError(kind: .file, message: message)
    }

    static func tooLarge(_ message: String) -> ShadertoyTranslationError {
        ShadertoyTranslationError(kind: .tooLarge, message: message)
    }
}

/// Shadertoy shader compiler backed by Ghostty's real glslang + SPIRV-Cross
/// pipeline (see Tools/shader-compiler and Tools/build-shader-compiler.sh).
enum ShadertoyTranslator {
    /// Fragment entry point emitted by SPIRV-Cross for the generated MSL.
    static let fragmentEntryPoint = "main0"
    /// Full-screen triangle vertex entry point appended to the generated MSL.
    static let vertexEntryPoint = "gsh_fullscreen_vertex"

    /// Compile a Shadertoy shader to Metal Shading Language, without the
    /// full-screen vertex helper.
    static func compileMSL(_ source: String) throws -> String {
        var mslPointer: UnsafeMutablePointer<CChar>?
        var errorPointer: UnsafeMutablePointer<CChar>?
        defer {
            if let mslPointer { gui_shader_free(UnsafeMutableRawPointer(mslPointer)) }
            if let errorPointer { gui_shader_free(UnsafeMutableRawPointer(errorPointer)) }
        }
        let status = source.withCString { pointer in
            gui_shadertoy_compile_msl(pointer, source.utf8.count, &mslPointer, &errorPointer)
        }
        if status == GUI_SHADER_OK, let mslPointer {
            return String(cString: mslPointer)
        }
        if let errorPointer {
            throw ShadertoyTranslationError.compile(String(cString: errorPointer))
        }
        throw ShadertoyTranslationError.compile("shader compiler failed with status \(status)")
    }

    /// Compile a Shadertoy shader to MSL with the full-screen triangle vertex
    /// function appended, ready for `MTLDevice.makeLibrary(source:)`.
    static func translate(_ source: String) throws -> String {
        let msl = try compileMSL(source)
        return msl + "\n" + fullscreenVertexMSL + "\n"
    }

    /// Reflect the `Globals` uniform block member offsets of the compiled
    /// shader (std140 layout as seen by SPIRV-Cross).
    static func uniformOffsets(_ source: String) throws -> [String: Int] {
        let box = UniformOffsetBox()
        var errorPointer: UnsafeMutablePointer<CChar>?
        defer {
            if let errorPointer { gui_shader_free(UnsafeMutableRawPointer(errorPointer)) }
        }
        let status = withExtendedLifetime(box) {
            source.withCString { pointer in
                gui_shadertoy_uniform_offsets(
                    pointer,
                    source.utf8.count,
                    shaderUniformOffsetCallback,
                    Unmanaged.passUnretained(box).toOpaque(),
                    &errorPointer
                )
            }
        }
        if status == GUI_SHADER_OK {
            return box.offsets
        }
        if let errorPointer {
            throw ShadertoyTranslationError.compile(String(cString: errorPointer))
        }
        throw ShadertoyTranslationError.compile("uniform reflection failed with status \(status)")
    }

    static var compilerVersion: String {
        String(cString: gui_shader_compiler_version())
    }

    /// Same full-screen triangle as the terminal renderer's
    /// `fullscreen_vertex`: (-1,-1), (3,-1), (-1,3) in clip space.
    static let fullscreenVertexMSL = """
    struct GshFullscreenOut {
        float4 position [[position]];
    };

    vertex GshFullscreenOut gsh_fullscreen_vertex(uint vid [[vertex_id]]) {
        float4 position;
        position.x = (vid == 2) ? 3.0 : -1.0;
        position.y = (vid == 0) ? -3.0 : 1.0;
        position.zw = 1.0;
        GshFullscreenOut out;
        out.position = position;
        return out;
    }
    """
}

private final class UniformOffsetBox {
    var offsets: [String: Int] = [:]
}

private func shaderUniformOffsetCallback(
    _ userdata: UnsafeMutableRawPointer?,
    _ name: UnsafePointer<CChar>?,
    _ offset: UInt32
) {
    guard let userdata, let name else { return }
    let box = Unmanaged<UniformOffsetBox>.fromOpaque(userdata).takeUnretainedValue()
    box.offsets[String(cString: name)] = Int(offset)
}
