import Foundation
import GuiCoreFFI

enum CoreConfigBridge {
    private static func data(_ body: (UnsafeMutablePointer<CChar>?, Int, UnsafeMutablePointer<Int>?) -> Int32) -> Data {
        var needed = 0
        guard body(nil, 0, &needed) == 0, needed > 0 else { return Data() }
        var buffer = [CChar](repeating: 0, count: needed)
        var written = 0
        let status = buffer.withUnsafeMutableBufferPointer { out in
            body(out.baseAddress, out.count, &written)
        }
        guard status == 0 else { return Data() }
        return Data(buffer.prefix(min(written, buffer.count)).map { UInt8(bitPattern: $0) })
    }

    private static func withUtf8<T>(_ value: String?, _ body: (UnsafePointer<CChar>?, Int) -> T) -> T {
        guard let value else { return body(nil, 0) }
        let bytes = Array(value.utf8)
        if bytes.isEmpty { return body(nil, 0) }
        return bytes.withUnsafeBufferPointer { buffer in
            body(UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: CChar.self), buffer.count)
        }
    }

    private static func themeDirectoriesJSON(_ directories: [String]?) -> String? {
        guard let directories, !directories.isEmpty else { return nil }
        guard let data = try? JSONEncoder().encode(directories) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func parse(text: String, baseDirectory: String?, file: String?,
                      themeDirectories: [String]?, baseConfig: CoreConfigDTO?) -> CoreConfigParseResultDTO? {
        let dirs = themeDirectoriesJSON(themeDirectories)
        let base = baseConfig.flatMap { try? JSONEncoder().encode($0) }
            .flatMap { String(data: $0, encoding: .utf8) }
        let raw = data { dst, cap, outLen in
            withUtf8(text) { textPtr, textLen in
                withUtf8(baseDirectory) { dirPtr, dirLen in
                    withUtf8(file) { filePtr, fileLen in
                        withUtf8(dirs) { dirsPtr, dirsLen in
                            withUtf8(base) { basePtr, baseLen in
                                gui_mac_config_parse(
                                    textPtr, textLen,
                                    dirPtr, dirLen,
                                    filePtr, fileLen,
                                    dirsPtr, dirsLen,
                                    basePtr, baseLen,
                                    dst, cap, outLen
                                )
                            }
                        }
                    }
                }
            }
        }
        guard !raw.isEmpty else { return nil }
        return try? JSONDecoder().decode(CoreConfigParseResultDTO.self, from: raw)
    }

    static func load(path: String, themeDirectories: [String]?) -> CoreConfigParseResultDTO? {
        let dirs = themeDirectoriesJSON(themeDirectories)
        let raw = data { dst, cap, outLen in
            withUtf8(path) { pathPtr, pathLen in
                withUtf8(dirs) { dirsPtr, dirsLen in
                    gui_mac_config_load(pathPtr, pathLen, dirsPtr, dirsLen, dst, cap, outLen)
                }
            }
        }
        guard !raw.isEmpty else { return nil }
        return try? JSONDecoder().decode(CoreConfigParseResultDTO.self, from: raw)
    }
}
