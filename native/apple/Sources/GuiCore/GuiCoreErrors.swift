import Foundation
import GuiCoreFFI

public enum GuiCoreError: Error, Equatable {
    case failure(status: Int32, message: String)
    case invalidHandle
    case empty

    public var status: Int32 {
        switch self {
        case .failure(let status, _): return status
        case .invalidHandle: return 4 // GUI_STATUS_INVALID_HANDLE
        case .empty: return 1 // GUI_STATUS_EMPTY
        }
    }
}

extension GuiCoreError: CustomStringConvertible {
    public var description: String {
        switch self {
        case .failure(let status, let message):
            return "GuiCoreError.failure(status: \(status), message: \(message))"
        case .invalidHandle:
            return "GuiCoreError.invalidHandle"
        case .empty:
            return "GuiCoreError.empty"
        }
    }
}

@inline(__always)
func guiLastErrorText() -> String {
    var needed = 0
    let probe = gui_last_error_copy(nil, 0, &needed)
    guard probe == 0 || probe == 2, needed > 0 else { return "" }
    var bytes = [UInt8](repeating: 0, count: needed)
    var written = 0
    let status = bytes.withUnsafeMutableBytes { raw in
        gui_last_error_copy(raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count, &written)
    }
    guard status == 0, written > 0 else { return "" }
    return String(decoding: bytes.prefix(written), as: UTF8.self)
}

@inline(__always)
func makeGuiError(_ status: Int32) -> GuiCoreError {
    switch status {
    case 1: return .empty
    case 4: return .invalidHandle
    default: return .failure(status: status, message: guiLastErrorText())
    }
}

@inline(__always)
func checkStatus(_ status: Int32) throws {
    if status != 0 { throw makeGuiError(status) }
}

/// Two-phase read helper for the Rust FFI buffer convention.
/// `body` receives `(dst, cap, out_len)`.
@inline(__always)
func readGuiBuffer(_ body: (UnsafeMutablePointer<UInt8>?, Int, UnsafeMutablePointer<Int>?) -> Int32) throws -> Data {
    var attempt = 0
    while true {
        attempt += 1
        var needed = 0
        let probe = body(nil, 0, &needed)
        if probe == 1 { throw GuiCoreError.empty }
        guard probe == 0 || probe == 2 else { throw makeGuiError(probe) }
        if needed <= 0 { return Data() }

        var buffer = [UInt8](repeating: 0, count: needed)
        var written = 0
        let status = buffer.withUnsafeMutableBytes { raw -> Int32 in
            let ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self)
            return body(ptr, raw.count, &written)
        }
        if status == 2 && attempt < 4 {
            continue
        }
        if status == 1 { throw GuiCoreError.empty }
        guard status == 0 else { throw makeGuiError(status) }
        return Data(buffer.prefix(min(written, buffer.count)))
    }
}

@inline(__always)
func readGuiString(_ body: (UnsafeMutablePointer<UInt8>?, Int, UnsafeMutablePointer<Int>?) -> Int32) throws -> String {
    let data = try readGuiBuffer(body)
    return String(decoding: data, as: UTF8.self)
}
