import CoreGraphics
import Foundation
import ImageIO

/// A decoded background image snapshot passed from the UI thread to the render
/// worker. Pixels are RGBA8, premultiplied, rows top to bottom.
struct TerminalBackgroundImage: Sendable, Equatable {
    let key: String
    let width: Int
    let height: Int
    let pixels: Data
}

/// Geometry for the background image pass, matching Ghostty's
/// `bg_image_vertex` fit/position math.
struct TerminalBackgroundLayout: Equatable {
    let offsetX: Float
    let offsetY: Float
    let scaleX: Float
    let scaleY: Float

    static func make(
        viewport: CGSize,
        image: CGSize,
        fit: String,
        position: String
    ) -> TerminalBackgroundLayout? {
        let vw = Double(viewport.width)
        let vh = Double(viewport.height)
        let iw = Double(image.width)
        let ih = Double(image.height)
        guard vw > 0, vh > 0, iw > 0, ih > 0 else { return nil }

        let destW: Double
        let destH: Double
        switch fit.lowercased() {
        case "cover":
            let s = max(vw / iw, vh / ih)
            destW = iw * s
            destH = ih * s
        case "stretch":
            destW = vw
            destH = vh
        case "none":
            destW = iw
            destH = ih
        default:
            let s = min(vw / iw, vh / ih)
            destW = iw * s
            destH = ih * s
        }
        guard destW > 0, destH > 0 else { return nil }

        let startX = 0.0
        let startY = 0.0
        let midX = (vw - destW) / 2
        let midY = (vh - destH) / 2
        let endX = vw - destW
        let endY = vh - destH

        let offsetX: Double
        let offsetY: Double
        switch position.lowercased() {
        case "top-left":
            (offsetX, offsetY) = (startX, startY)
        case "top-center":
            (offsetX, offsetY) = (midX, startY)
        case "top-right":
            (offsetX, offsetY) = (endX, startY)
        case "center-left":
            (offsetX, offsetY) = (startX, midY)
        case "center-right":
            (offsetX, offsetY) = (endX, midY)
        case "bottom-left":
            (offsetX, offsetY) = (startX, endY)
        case "bottom-center":
            (offsetX, offsetY) = (midX, endY)
        case "bottom-right":
            (offsetX, offsetY) = (endX, endY)
        default:
            (offsetX, offsetY) = (midX, midY)
        }

        return TerminalBackgroundLayout(
            offsetX: Float(offsetX),
            offsetY: Float(offsetY),
            scaleX: Float(iw / destW),
            scaleY: Float(ih / destH)
        )
    }
}

/// Loads and decodes the configured background image off the main thread.
/// Call `image(for:)` from the main thread; `onReady` is invoked on the main
/// thread once a decode finishes so the view can request a new frame.
final class TerminalBackgroundImageLoader: @unchecked Sendable {
    private let lock = NSLock()
    private var loadedKey: String?
    private var loadedImage: TerminalBackgroundImage?
    private var failedKey: String?
    private var loadingKey: String?
    private let queue = DispatchQueue(label: "gui.terminal.background-image", qos: .userInitiated)

    var onReady: (() -> Void)?

    static func resolvePath(_ rawPath: String) -> String {
        var path = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return "" }
        if path.hasPrefix("~") {
            path = (path as NSString).expandingTildeInPath
        }
        if !path.hasPrefix("/") {
            path = GuiConfig.configFileURL.deletingLastPathComponent().appendingPathComponent(path).path
        }
        return path
    }

    func image(for rawPath: String) -> TerminalBackgroundImage? {
        let key = Self.resolvePath(rawPath)
        guard !key.isEmpty else {
            lock.lock()
            loadedKey = nil
            loadedImage = nil
            failedKey = nil
            loadingKey = nil
            lock.unlock()
            return nil
        }

        lock.lock()
        if loadedKey == key, let loadedImage {
            let image = loadedImage
            lock.unlock()
            return image
        }
        if failedKey == key || loadingKey == key {
            lock.unlock()
            return nil
        }
        loadedKey = nil
        loadedImage = nil
        failedKey = nil
        loadingKey = key
        lock.unlock()

        queue.async { [weak self] in
            let decoded = Self.decode(atPath: key)
            DispatchQueue.main.async {
                self?.finishLoad(key: key, image: decoded)
            }
        }
        return nil
    }

    private func finishLoad(key: String, image: TerminalBackgroundImage?) {
        lock.lock()
        guard loadingKey == key else {
            lock.unlock()
            return
        }
        loadingKey = nil
        if let image {
            loadedKey = key
            loadedImage = image
            failedKey = nil
        } else {
            loadedKey = nil
            loadedImage = nil
            failedKey = key
        }
        lock.unlock()
        onReady?()
    }

    static func decode(atPath path: String) -> TerminalBackgroundImage? {
        let url = URL(fileURLWithPath: path)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0, width <= 16384, height <= 16384 else { return nil }
        let bytesPerRow = width * 4
        var pixels = Data(count: bytesPerRow * height)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress,
                  let ctx = CGContext(
                      data: base,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: bytesPerRow,
                      space: colorSpace,
                      bitmapInfo: bitmapInfo
                  )
            else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        // The shader samples the background image through an sRGB texture,
        // where the GPU linearizes straight (non-premultiplied) colors. The
        // CoreGraphics context above premultiplies, so undo that here.
        pixels.withUnsafeMutableBytes { buffer in
            guard let base = buffer.bindMemory(to: UInt8.self).baseAddress else { return }
            for i in 0..<(width * height) {
                let offset = i * 4
                let alpha = Int(base[offset + 3])
                if alpha > 0 && alpha < 255 {
                    base[offset] = UInt8(min(255, (Int(base[offset]) * 255 + alpha / 2) / alpha))
                    base[offset + 1] = UInt8(min(255, (Int(base[offset + 1]) * 255 + alpha / 2) / alpha))
                    base[offset + 2] = UInt8(min(255, (Int(base[offset + 2]) * 255 + alpha / 2) / alpha))
                }
            }
        }
        return TerminalBackgroundImage(key: path, width: width, height: height, pixels: pixels)
    }
}
