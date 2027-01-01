import Foundation
import GuiCoreFFI

/// Thin Swift wrappers over the shared Rust Gui core C ABI (`gui_core.h`).
enum GuiCoreBridge {
    static func string(_ key: String, chinese: Bool) -> String {
        let language: Int32 = chinese ? 1 : 0
        return key.utf8.withContiguousStorageIfAvailable { keyBuffer -> String in
            let bytes = query { dst, cap, outLen in
                gui_strings_get(
                    language,
                    UnsafeRawPointer(keyBuffer.baseAddress)?.assumingMemoryBound(to: CChar.self),
                    keyBuffer.count,
                    dst,
                    cap,
                    outLen
                )
            }
            return String(decoding: bytes, as: UTF8.self)
        } ?? ""
    }

    static func goToTab(_ slot: Int, chinese: Bool) -> String {
        let language: Int32 = chinese ? 1 : 0
        return String(decoding: query { dst, cap, outLen in
            gui_strings_go_to_tab(language, Int32(slot), dst, cap, outLen)
        }, as: UTF8.self)
    }

    static func actionCatalogJSON(chinese: Bool) -> Data {
        let language: Int32 = chinese ? 1 : 0
        return Data(query { dst, cap, outLen in
            gui_action_catalog_json(language, dst, cap, outLen)
        })
    }

    static func themeState(light: Bool, windowLight: Bool, terminal: TerminalTheme) -> GuiThemeState {
        let palette = terminal.palette
        let normal = palette.count > 4 ? palette[4] : Rgb(0, 0, 0)
        let bright = palette.count > 12 ? palette[12] : Rgb(0, 0, 0)
        return GuiThemeState(
            light: light ? 1 : 0,
            window_light: windowLight ? 1 : 0,
            custom: terminal.custom ? 1 : 0,
            design: terminal.design ? 1 : 0,
            background: GuiRgb(r: terminal.background.r, g: terminal.background.g, b: terminal.background.b),
            foreground: GuiRgb(r: terminal.foreground.r, g: terminal.foreground.g, b: terminal.foreground.b),
            accent_normal: GuiRgb(r: normal.r, g: normal.g, b: normal.b),
            accent_bright: GuiRgb(r: bright.r, g: bright.g, b: bright.b)
        )
    }

    static func tokenRgba(_ token: Int32, state: GuiThemeState, argInt: Int32 = 0, argDouble: Double = 0) -> Rgba {
        var copy = state
        let color = gui_theme_token_rgba(token, &copy, argInt, argDouble)
        return Rgba(color.a, color.r, color.g, color.b)
    }

    static func tokenRgb(_ token: Int32, state: GuiThemeState, argInt: Int32 = 0, argDouble: Double = 0) -> Rgb {
        var copy = state
        let color = gui_theme_token_rgb(token, &copy, argInt, argDouble)
        return Rgb(color.r, color.g, color.b)
    }

    static func perceivedLuminance(_ color: Rgb) -> Double {
        gui_theme_perceived_luminance(GuiRgb(r: color.r, g: color.g, b: color.b))
    }

    static func mixRgb(from: Rgb, to: Rgb, amount: Double) -> Rgb {
        let out = gui_theme_mix(
            GuiRgb(r: from.r, g: from.g, b: from.b),
            GuiRgb(r: to.r, g: to.g, b: to.b),
            amount
        )
        return Rgb(out.r, out.g, out.b)
    }

    static func tint(_ alpha: UInt8, _ color: Rgb) -> Rgba {
        let out = gui_theme_tint(alpha, GuiRgb(r: color.r, g: color.g, b: color.b))
        return Rgba(out.a, out.r, out.g, out.b)
    }

    static func over(_ top: Rgba, _ bottom: Rgba) -> Rgba {
        let out = gui_theme_over(
            GuiRgba(a: top.a, r: top.r, g: top.g, b: top.b),
            GuiRgba(a: bottom.a, r: bottom.r, g: bottom.g, b: bottom.b)
        )
        return Rgba(out.a, out.r, out.g, out.b)
    }

    static func designPalette(light: Bool) -> [Rgb] {
        var palette = [GuiRgb](repeating: GuiRgb(r: 0, g: 0, b: 0), count: 256)
        let status = palette.withUnsafeMutableBufferPointer { buffer in
            gui_theme_design_palette(light ? 1 : 0, buffer.baseAddress)
        }
        guard status == 0 else { return [Rgb](repeating: Rgb(0, 0, 0), count: 256) }
        return palette.map { Rgb($0.r, $0.g, $0.b) }
    }

    static func paletteGenerate(base: [Rgb], skipWords: [UInt64], background: Rgb, foreground: Rgb,
                                harmonious: Bool) -> [Rgb] {
        var baseColors = base.map { GuiRgb(r: $0.r, g: $0.g, b: $0.b) }
        var words = skipWords.count == 4 ? skipWords : [UInt64](repeating: 0, count: 4)
        var generated = [GuiRgb](repeating: GuiRgb(r: 0, g: 0, b: 0), count: 256)
        let status = baseColors.withUnsafeMutableBufferPointer { baseBuffer in
            words.withUnsafeMutableBufferPointer { maskBuffer in
                generated.withUnsafeMutableBufferPointer { outBuffer in
                    gui_theme_palette_generate(
                        baseBuffer.baseAddress,
                        maskBuffer.baseAddress,
                        GuiRgb(r: background.r, g: background.g, b: background.b),
                        GuiRgb(r: foreground.r, g: foreground.g, b: foreground.b),
                        harmonious ? 1 : 0,
                        outBuffer.baseAddress
                    )
                }
            }
        }
        guard status == 0 else { return base }
        return generated.map { Rgb($0.r, $0.g, $0.b) }
    }

    static func parseColor(_ text: String) -> Rgb? {
        var out = GuiRgb(r: 0, g: 0, b: 0)
        let status = text.utf8.withContiguousStorageIfAvailable { buffer -> Int32 in
            gui_color_parse(
                UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: CChar.self),
                buffer.count,
                &out
            )
        } ?? -1
        guard status == 0 else { return nil }
        return Rgb(out.r, out.g, out.b)
    }

    static func contrastLuminance(_ color: Rgb) -> Double {
        gui_mac_contrast_luminance(GuiRgb(r: color.r, g: color.g, b: color.b))
    }

    static func contrastRatio(_ first: Rgb, _ second: Rgb) -> Double {
        gui_mac_contrast_ratio(
            GuiRgb(r: first.r, g: first.g, b: first.b),
            GuiRgb(r: second.r, g: second.g, b: second.b)
        )
    }

    static func contrastEnforce(fg: Rgb, bg: Rgb, minimum: Double) -> Rgb {
        let out = gui_mac_contrast_raise(
            GuiRgb(r: fg.r, g: fg.g, b: fg.b),
            GuiRgb(r: bg.r, g: bg.g, b: bg.b),
            minimum
        )
        return Rgb(out.r, out.g, out.b)
    }

    static func configStringParseBytes(_ raw: String) -> (Data, Int32) {
        var status: Int32 = -1
        var output = Data()
        raw.utf8.withContiguousStorageIfAvailable { buffer in
            let ptr = UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: CChar.self)
            var needed = 0
            status = gui_config_string_parse_bytes(ptr, buffer.count, nil, 0, &needed)
            guard status == 0, needed > 0 else { return }
            var bytes = [UInt8](repeating: 0, count: needed)
            var written = 0
            status = bytes.withUnsafeMutableBufferPointer { out in
                gui_config_string_parse_bytes(
                    ptr, buffer.count,
                    out.baseAddress?.withMemoryRebound(to: CChar.self, capacity: out.count) { $0 },
                    out.count, &written
                )
            }
            if status == 0 {
                output = Data(bytes.prefix(min(written, bytes.count)))
            }
        }
        return (output, status)
    }

    static func configStringParseString(_ raw: String) -> (String, Int32) {
        var status: Int32 = -1
        var output = ""
        raw.utf8.withContiguousStorageIfAvailable { buffer in
            let ptr = UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: CChar.self)
            let bytes = query { dst, cap, outLen in
                status = gui_config_string_parse_string(ptr, buffer.count, dst, cap, outLen)
                return status
            }
            if status == 0 { output = String(decoding: bytes, as: UTF8.self) }
        }
        return (output, status)
    }

    static func configStringParseCodepoints(_ raw: String) -> ([UInt32], Int32) {
        var status: Int32 = -1
        var output: [UInt32] = []
        raw.utf8.withContiguousStorageIfAvailable { buffer in
            let ptr = UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: CChar.self)
            var needed = 0
            status = gui_config_string_parse_codepoints(ptr, buffer.count, nil, 0, &needed)
            guard status == 0, needed > 0 else { return }
            var values = [UInt32](repeating: 0, count: needed)
            var written = 0
            status = values.withUnsafeMutableBufferPointer { out in
                gui_config_string_parse_codepoints(ptr, buffer.count, out.baseAddress, out.count, &written)
            }
            if status == 0 { output = Array(values.prefix(min(written, values.count))) }
        }
        return (output, status)
    }

    private struct CoreProgramStatus: Decodable {
        let state: Int
        let kind: Int
        let progress: Int
        let id: String
        let app: String
        let title: String
        let message: String
    }

    static func programStatusCreate() -> UInt64 {
        gui_program_status_create()
    }

    static func programStatusDestroy(_ handle: UInt64) {
        gui_program_status_destroy(handle)
    }

    static func programStatusCount(_ handle: UInt64) -> Int {
        Int(gui_program_status_count(handle))
    }

    static func programStatusApply(_ handle: UInt64, _ info: ProgramStatusInfo) -> Bool {
        var changed: Int32 = 0
        let id = Array(info.id.utf8)
        let app = Array(info.app.utf8)
        let title = Array(info.title.utf8)
        let message = Array(info.message.utf8)
        let status = withStringPointer(id) { idPtr, idLen in
            withStringPointer(app) { appPtr, appLen in
                withStringPointer(title) { titlePtr, titleLen in
                    withStringPointer(message) { messagePtr, messageLen in
                        gui_program_status_apply(
                            handle,
                            Int32(info.state.rawValue), Int32(info.kind.rawValue), Int32(info.progress),
                            idPtr, idLen, appPtr, appLen, titlePtr, titleLen, messagePtr, messageLen,
                            &changed
                        )
                    }
                }
            }
        }
        return status == 0 && changed != 0
    }

    static func programStatusClear(_ handle: UInt64, id: String) -> Bool {
        var changed: Int32 = 0
        let bytes = Array(id.utf8)
        let status = withStringPointer(bytes) { ptr, len in
            gui_program_status_clear(handle, ptr, len, &changed)
        }
        return status == 0 && changed != 0
    }

    static func programStatusCurrent(_ handle: UInt64) -> ProgramStatusInfo? {
        var needed = 0
        let probe = gui_program_status_current_json(handle, nil, 0, &needed)
        guard probe == 0, needed > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: needed)
        var written = 0
        let status = buffer.withUnsafeMutableBufferPointer { out in
            gui_program_status_current_json(handle, out.baseAddress, out.count, &written)
        }
        guard status == 0 else { return nil }
        let data = Data(buffer.prefix(min(written, buffer.count)).map { UInt8(bitPattern: $0) })
        guard let dto = try? JSONDecoder().decode(CoreProgramStatus.self, from: data) else { return nil }
        return ProgramStatusInfo(
            state: ProgramState(rawValue: dto.state) ?? .idle,
            kind: ProgramKind(rawValue: dto.kind) ?? .none,
            progress: dto.progress,
            id: dto.id,
            app: dto.app,
            title: dto.title,
            message: dto.message
        )
    }

    private static func withStringPointer<T>(
        _ bytes: [UInt8],
        _ body: (UnsafePointer<CChar>?, Int) -> T
    ) -> T {
        if bytes.isEmpty { return body(nil, 0) }
        return bytes.withUnsafeBufferPointer { buffer in
            body(UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: CChar.self), buffer.count)
        }
    }

    private static func query(
        _ body: (UnsafeMutablePointer<CChar>?, Int, UnsafeMutablePointer<Int>?) -> Int32
    ) -> [UInt8] {
        var needed = 0
        guard body(nil, 0, &needed) == 0, needed > 0 else { return [] }
        var buffer = [CChar](repeating: 0, count: needed)
        var written = 0
        let status = buffer.withUnsafeMutableBufferPointer { out in
            body(out.baseAddress, out.count, &written)
        }
        guard status == 0 else { return [] }
        let count = min(written, buffer.count)
        return buffer.prefix(count).map { UInt8(bitPattern: $0) }
    }
}
