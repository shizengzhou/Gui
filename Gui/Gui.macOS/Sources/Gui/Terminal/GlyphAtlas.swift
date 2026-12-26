import Foundation

enum AtlasFormat {
    case grayscale
    case color

    var bytesPerPixel: Int {
        switch self {
        case .grayscale: return 1
        case .color: return 4
        }
    }
}

struct GlyphAtlasRegion: Equatable {
    var x: Int
    var y: Int
    var width: Int
    var height: Int
}

struct AtlasDirtyRect: Equatable {
    var x: Int
    var y: Int
    var width: Int
    var height: Int
}

/// CPU-side shelf-packed glyph atlas. Glyph rects stay valid across growth
/// because existing shelves are copied into the larger texture unchanged.
final class GlyphAtlas {
    let format: AtlasFormat
    let maxSize: Int
    private(set) var size: Int
    private(set) var data: [UInt8]
    private(set) var generation: UInt64 = 0
    private(set) var dirtyRect: AtlasDirtyRect?

    private var shelfX = 0
    private var shelfY = 0
    private var shelfHeight = 0

    var bytesPerPixel: Int { format.bytesPerPixel }
    var bytesPerRow: Int { size * bytesPerPixel }

    init(format: AtlasFormat, initialSize: Int = 512, maxSize: Int = 4096) {
        self.format = format
        self.maxSize = maxSize
        self.size = initialSize
        self.data = [UInt8](repeating: 0, count: initialSize * initialSize * format.bytesPerPixel)
    }

    func reserve(width: Int, height: Int) -> GlyphAtlasRegion? {
        guard width > 0, height > 0 else { return nil }
        let paddedWidth = width + 1
        let paddedHeight = height + 1
        guard paddedWidth <= size, paddedHeight <= size else { return nil }

        if shelfX + paddedWidth > size {
            shelfY += shelfHeight
            shelfX = 0
            shelfHeight = 0
        }
        guard shelfY + paddedHeight <= size else { return nil }

        let region = GlyphAtlasRegion(x: shelfX, y: shelfY, width: width, height: height)
        shelfX += paddedWidth
        shelfHeight = max(shelfHeight, paddedHeight)
        return region
    }

    func write(region: GlyphAtlasRegion, bytes: [UInt8], bytesPerRow: Int) {
        let bpp = bytesPerPixel
        let srcRowBytes = bytesPerRow
        data.withUnsafeMutableBytes { dstRaw in
            guard let dst = dstRaw.baseAddress else { return }
            bytes.withUnsafeBytes { srcRaw in
                guard let src = srcRaw.baseAddress else { return }
                for row in 0..<region.height {
                    let dstOffset = ((region.y + row) * size + region.x) * bpp
                    let srcOffset = row * srcRowBytes
                    memcpy(dst + dstOffset, src + srcOffset, region.width * bpp)
                }
            }
        }
        markDirty(region)
    }

    private func markDirty(_ region: GlyphAtlasRegion) {
        guard let current = dirtyRect else {
            dirtyRect = AtlasDirtyRect(x: region.x, y: region.y, width: region.width, height: region.height)
            return
        }
        let minX = min(current.x, region.x)
        let minY = min(current.y, region.y)
        let maxX = max(current.x + current.width, region.x + region.width)
        let maxY = max(current.y + current.height, region.y + region.height)
        dirtyRect = AtlasDirtyRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    func clearDirty() {
        dirtyRect = nil
    }

    /// Double the atlas size when possible, preserving every previously
    /// reserved region at its original coordinates.
    func grow() -> Bool {
        guard size < maxSize else { return false }
        let newSize = min(maxSize, size * 2)
        let bpp = bytesPerPixel
        var newData = [UInt8](repeating: 0, count: newSize * newSize * bpp)
        let oldSize = size
        data.withUnsafeBytes { oldRaw in
            newData.withUnsafeMutableBytes { newRaw in
                guard let old = oldRaw.baseAddress, let new = newRaw.baseAddress else { return }
                for row in 0..<oldSize {
                    memcpy(
                        new + row * newSize * bpp,
                        old + row * oldSize * bpp,
                        oldSize * bpp
                    )
                }
            }
        }
        data = newData
        size = newSize
        return true
    }

    /// Discard every glyph. Callers must invalidate cached glyph rects when
    /// the generation changes.
    func reset() {
        data = [UInt8](repeating: 0, count: size * size * bytesPerPixel)
        shelfX = 0
        shelfY = 0
        shelfHeight = 0
        dirtyRect = nil
        generation &+= 1
    }
}
