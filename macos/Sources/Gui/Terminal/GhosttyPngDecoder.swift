import CoreGraphics
import Foundation
import GuiCoreFFI
import ImageIO
import zlib

private let guiPngDecodeCallback: GuiPngDecodeFn = { _, png, pngLen, outW, outH, dst, cap, outLen in
    guard let png, let outW, let outH, let outLen, pngLen > 0 else { return 1 }
    return GhosttyPngDecoder.decodeCallback(
        data: png,
        dataLen: pngLen,
        outWidth: outW,
        outHeight: outH,
        destination: dst,
        capacity: cap,
        outLength: outLen
    )
}

/// Process-global Gui core PNG decoder registration.
///
/// Registration must happen before any thread uses the terminal library, so
/// installation is a lazily initialized static that every terminal
/// construction path waits on before calling into the library.
enum GhosttySystemInterface {
    private static let installOnce: Void = {
        installPNGDecoder()
    }()

    /// Ensure the process-global hooks are installed. Safe to call from any
    /// thread and any number of times; the hook installation runs exactly once.
    static func ensureInstalled() {
        _ = installOnce
    }

    private static func installPNGDecoder() {
        var decoder = GuiPngDecoder()
        decoder.struct_size = UInt32(MemoryLayout<GuiPngDecoder>.size)
        decoder.userdata = nil
        decoder.decode = guiPngDecodeCallback
        _ = gui_sys_set_png_decoder(&decoder)
    }
}

/// Decodes PNG bytes into straight (non-premultiplied) RGBA8 pixels for the
/// Kitty Graphics Protocol, matching the `GhosttySysDecodePngFn` contract:
/// four bytes per pixel, rows top-to-bottom, no padding. The core allocates
/// the destination buffer and passes it to the decode callback.
enum GhosttyPngDecoder {
    /// Kitty rejects images wider or taller than this (graphics_image.zig
    /// `max_dimension`), so oversized headers are rejected before decoding.
    static let maxDimension = 10_000

    private struct Prepared {
        let width: Int
        let height: Int
        let byteCount: Int
        let cfData: CFData
        let source: CGImageSource
        let image: CGImage
    }

    /// Decode a complete PNG buffer into RGBA8. Exposed for tests; the C
    /// callback path uses the same validation and conversion into the
    /// allocator-provided buffer.
    static func decode(_ data: Data) -> (width: Int, height: Int, rgba: [UInt8])? {
        let count = data.count
        return data.withUnsafeBytes { raw -> (width: Int, height: Int, rgba: [UInt8])? in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress,
                  let prepared = prepare(base, count)
            else { return nil }
            var rgba = [UInt8](repeating: 0, count: prepared.byteCount)
            let ok = rgba.withUnsafeMutableBufferPointer { buf in
                guard let destination = buf.baseAddress else { return false }
                return decodeInto(
                    prepared,
                    destination: destination,
                    byteCount: prepared.byteCount
                )
            }
            guard ok else { return nil }
            return (prepared.width, prepared.height, rgba)
        }
    }

    /// C callback implementation for `GuiPngDecodeFn`. Returns 0 on success,
    /// 2 when a size probe (null destination) or too-small buffer is supplied,
    /// and 1 for invalid PNG data.
    static func decodeCallback(
        data: UnsafePointer<UInt8>,
        dataLen: Int,
        outWidth: UnsafeMutablePointer<UInt32>,
        outHeight: UnsafeMutablePointer<UInt32>,
        destination: UnsafeMutablePointer<UInt8>?,
        capacity: Int,
        outLength: UnsafeMutablePointer<Int>
    ) -> Int32 {
        guard dataLen > 0, let prepared = prepare(data, dataLen) else { return 1 }
        outWidth.pointee = UInt32(prepared.width)
        outHeight.pointee = UInt32(prepared.height)
        outLength.pointee = prepared.byteCount
        guard let destination, capacity > 0 else { return 2 }
        guard capacity >= prepared.byteCount else { return 2 }
        guard decodeInto(prepared, destination: destination, byteCount: prepared.byteCount) else {
            return 1
        }
        return 0
    }

    private static func prepare(_ data: UnsafePointer<UInt8>, _ dataLen: Int) -> Prepared? {
        guard dataLen >= 8 else { return nil }
        let buffer = UnsafeBufferPointer(start: data, count: dataLen)
        guard let header = validatePNGChunks(buffer) else { return nil }

        guard let cfData = CFDataCreateWithBytesNoCopy(
            kCFAllocatorDefault,
            data,
            dataLen,
            kCFAllocatorNull
        ) else { return nil }
        guard let source = CGImageSourceCreateWithData(cfData, nil) else { return nil }

        // Read dimensions from ImageIO before decoding anything so a hostile
        // header cannot trigger a giant allocation.
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let widthNumber = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let heightNumber = properties[kCGImagePropertyPixelHeight] as? NSNumber
        else { return nil }
        let width = widthNumber.intValue
        let height = heightNumber.intValue
        guard width > 0, height > 0,
              width <= maxDimension, height <= maxDimension,
              width == header.width, height == header.height
        else { return nil }

        let (pixelCount, pixelsOverflow) = width.multipliedReportingOverflow(by: height)
        guard !pixelsOverflow else { return nil }
        let (byteCount, bytesOverflow) = pixelCount.multipliedReportingOverflow(by: 4)
        guard !bytesOverflow, byteCount > 0 else { return nil }

        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        guard image.width == width, image.height == height else { return nil }

        return Prepared(
            width: width,
            height: height,
            byteCount: byteCount,
            cfData: cfData,
            source: source,
            image: image
        )
    }

    private static func decodeInto(
        _ prepared: Prepared,
        destination: UnsafeMutablePointer<UInt8>,
        byteCount: Int
    ) -> Bool {
        let image = prepared.image
        let width = prepared.width
        let height = prepared.height
        guard byteCount == width * height * 4 else { return false }

        guard let rawCFData = image.dataProvider?.data else { return false }
        let rawLength = CFDataGetLength(rawCFData)
        guard rawLength > 0, let rawBase = CFDataGetBytePtr(rawCFData) else { return false }

        let bitsPerComponent = image.bitsPerComponent
        guard bitsPerComponent == 8 || bitsPerComponent == 16 else { return false }
        let bitsPerPixel = image.bitsPerPixel
        guard bitsPerPixel > 0, bitsPerPixel % 8 == 0 else { return false }
        let bytesPerPixel = bitsPerPixel / 8
        let bytesPerRow = image.bytesPerRow
        let (minRowBytes, rowOverflow) = width.multipliedReportingOverflow(by: bytesPerPixel)
        guard !rowOverflow, bytesPerRow >= minRowBytes, bytesPerPixel > 0 else { return false }
        let (requiredRaw, rawOverflow) = height.multipliedReportingOverflow(by: bytesPerRow)
        guard !rawOverflow, rawLength >= requiredRaw else { return false }

        let info = image.bitmapInfo
        let order = info.rawValue & CGBitmapInfo.byteOrderMask.rawValue
        let is16 = bitsPerComponent == 16
        let littleEndian: Bool
        if is16 {
            if order == CGBitmapInfo.byteOrder16Little.rawValue {
                littleEndian = true
            } else if order == CGBitmapInfo.byteOrder16Big.rawValue || order == 0 {
                littleEndian = false
            } else {
                return false
            }
        } else {
            // ImageIO returns 8-bit PNG samples in default byte order. Reject
            // swapped layouts instead of misreading channels.
            guard order == 0 || order == CGBitmapInfo.byteOrder32Big.rawValue else { return false }
            littleEndian = false
        }

        guard let colorSpace = image.colorSpace else { return false }
        let model = colorSpace.model
        let colorSamples: Int
        let colorTable: [UInt8]
        let indexedEntryBytes: Int
        switch model {
        case .rgb:
            colorSamples = 3
            colorTable = []
            indexedEntryBytes = 0
        case .monochrome:
            colorSamples = 1
            colorTable = []
            indexedEntryBytes = 0
        case .indexed:
            guard let baseModel = colorSpace.baseColorSpace?.model else { return false }
            let baseComponents: Int
            switch baseModel {
            case .rgb: baseComponents = 3
            case .monochrome: baseComponents = 1
            default: return false
            }
            guard let table = colorSpace.colorTable, table.count >= baseComponents else { return false }
            colorSamples = 1
            colorTable = table
            indexedEntryBytes = baseComponents
        default:
            return false
        }

        let alphaInfo = image.alphaInfo
        let hasAlpha: Bool
        var premultiplied = false
        var colorStart = 0
        switch alphaInfo {
        case .none, .noneSkipLast:
            hasAlpha = false
        case .noneSkipFirst:
            hasAlpha = false
            colorStart = 1
        case .last:
            hasAlpha = true
        case .first:
            hasAlpha = true
            colorStart = 1
        case .premultipliedLast:
            hasAlpha = true
            premultiplied = true
        case .premultipliedFirst:
            hasAlpha = true
            premultiplied = true
            colorStart = 1
        case .alphaOnly:
            return false
        @unknown default:
            return false
        }
        if model == .indexed && hasAlpha { return false }

        let sampleCount = bitsPerPixel / bitsPerComponent
        let requiredSamples = colorStart + colorSamples + (hasAlpha ? 1 : 0)
        guard sampleCount >= requiredSamples else { return false }
        let alphaIndex = hasAlpha ? (colorStart == 1 && (alphaInfo == .first || alphaInfo == .premultipliedFirst) ? 0 : colorStart + colorSamples) : -1
        if hasAlpha && alphaIndex >= sampleCount { return false }

        let indexedEntries = indexedEntryBytes > 0 ? colorTable.count / indexedEntryBytes : 0

        @inline(__always)
        func sample(_ row: UnsafePointer<UInt8>, _ index: Int) -> UInt8 {
            if !is16 { return row[index] }
            let offset = index * 2
            let low = UInt16(row[offset])
            let high = UInt16(row[offset + 1])
            let value = littleEndian ? (low | (high << 8)) : ((low << 8) | high)
            return UInt8(value >> 8)
        }

        // Fast path: straight RGBA8 with no row padding is already the
        // contract's layout.
        if !is16, model == .rgb, alphaInfo == .last, colorStart == 0, sampleCount == 4 {
            if bytesPerRow == width * 4 {
                memcpy(destination, rawBase, byteCount)
                return true
            }
            for y in 0..<height {
                let srcRow = rawBase.advanced(by: y * bytesPerRow)
                memcpy(destination.advanced(by: y * width * 4), srcRow, width * 4)
            }
            return true
        }

        for y in 0..<height {
            let row = rawBase.advanced(by: y * bytesPerRow)
            var dst = destination.advanced(by: y * width * 4)
            for x in 0..<width {
                let baseIndex = x * sampleCount
                var r: UInt8
                var g: UInt8
                var b: UInt8
                var a: UInt8 = 255

                if model == .indexed {
                    let index = Int(sample(row, baseIndex + colorStart))
                    guard index < indexedEntries else { return false }
                    let entry = index * indexedEntryBytes
                    if indexedEntryBytes == 3 {
                        r = colorTable[entry]
                        g = colorTable[entry + 1]
                        b = colorTable[entry + 2]
                    } else {
                        let gray = colorTable[entry]
                        r = gray
                        g = gray
                        b = gray
                    }
                } else if model == .monochrome {
                    let gray = sample(row, baseIndex + colorStart)
                    r = gray
                    g = gray
                    b = gray
                } else {
                    r = sample(row, baseIndex + colorStart)
                    g = sample(row, baseIndex + colorStart + 1)
                    b = sample(row, baseIndex + colorStart + 2)
                }

                if hasAlpha {
                    a = sample(row, baseIndex + alphaIndex)
                    if premultiplied, a > 0, a < 255 {
                        let af = Int(a)
                        r = UInt8(min(255, (Int(r) * 255 + af / 2) / af))
                        g = UInt8(min(255, (Int(g) * 255 + af / 2) / af))
                        b = UInt8(min(255, (Int(b) * 255 + af / 2) / af))
                    }
                }

                dst[0] = r
                dst[1] = g
                dst[2] = b
                dst[3] = a
                dst = dst.advanced(by: 4)
            }
        }
        return true
    }

    // MARK: - PNG chunk validation

    /// Walk every chunk up to IEND and verify its CRC. ImageIO is lenient
    /// about truncated streams and bad checksums; the PNG specification and
    /// Wuffs are not, so malformed data is rejected here before decoding.
    /// Returns the IHDR dimensions on success.
    private static func validatePNGChunks(
        _ data: UnsafeBufferPointer<UInt8>
    ) -> (width: Int, height: Int)? {
        guard data.count >= 8,
              data[0] == 0x89, data[1] == 0x50, data[2] == 0x4E, data[3] == 0x47,
              data[4] == 0x0D, data[5] == 0x0A, data[6] == 0x1A, data[7] == 0x0A,
              let base = data.baseAddress
        else { return nil }

        var offset = 8
        var sawIHDR = false
        var sawIDAT = false
        var width = 0
        var height = 0
        let count = data.count

        while offset + 12 <= count {
            let length = Int(readUInt32BE(data, offset))
            guard length <= 0x7FFF_FFFF else { return nil }
            let typeStart = offset + 4
            let dataStart = typeStart + 4
            guard dataStart <= count, count - dataStart >= 4 + length else { return nil }
            let dataEnd = dataStart + length

            let computed = crc32(
                0,
                base.advanced(by: typeStart),
                uInt(4 + length)
            )
            let stored = readUInt32BE(data, dataEnd)
            guard UInt32(truncatingIfNeeded: computed) == stored else { return nil }

            let isIHDR = data[typeStart] == 0x49 && data[typeStart + 1] == 0x48
                && data[typeStart + 2] == 0x44 && data[typeStart + 3] == 0x52
            let isIDAT = data[typeStart] == 0x49 && data[typeStart + 1] == 0x44
                && data[typeStart + 2] == 0x41 && data[typeStart + 3] == 0x54
            let isIEND = data[typeStart] == 0x49 && data[typeStart + 1] == 0x45
                && data[typeStart + 2] == 0x4E && data[typeStart + 3] == 0x44

            if !sawIHDR {
                guard isIHDR, length == 13 else { return nil }
                let w = Int(readUInt32BE(data, dataStart))
                let h = Int(readUInt32BE(data, dataStart + 4))
                guard w > 0, h > 0 else { return nil }
                let bitDepth = data[dataStart + 8]
                let colorType = data[dataStart + 9]
                let compression = data[dataStart + 10]
                let filter = data[dataStart + 11]
                let interlace = data[dataStart + 12]
                guard compression == 0, filter == 0, interlace <= 1 else { return nil }
                guard validIHDR(bitDepth: bitDepth, colorType: colorType) else { return nil }
                width = w
                height = h
                sawIHDR = true
            } else if isIHDR {
                return nil
            }

            if isIDAT { sawIDAT = true }
            if isIEND {
                guard length == 0 else { return nil }
                guard sawIDAT else { return nil }
                return (width, height)
            }
            offset = dataEnd + 4
        }
        return nil
    }

    private static func validIHDR(bitDepth: UInt8, colorType: UInt8) -> Bool {
        switch colorType {
        case 0: return [1, 2, 4, 8, 16].contains(bitDepth)
        case 2, 4, 6: return bitDepth == 8 || bitDepth == 16
        case 3: return [1, 2, 4, 8].contains(bitDepth)
        default: return false
        }
    }

    private static func readUInt32BE(_ data: UnsafeBufferPointer<UInt8>, _ offset: Int) -> UInt32 {
        (UInt32(data[offset]) << 24)
            | (UInt32(data[offset + 1]) << 16)
            | (UInt32(data[offset + 2]) << 8)
            | UInt32(data[offset + 3])
    }
}
