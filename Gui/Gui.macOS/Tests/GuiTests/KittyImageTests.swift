import Darwin
import Foundation
import GhosttyVt
import Metal
import QuartzCore
import XCTest
@testable import Gui

private enum KittyPNGFixtures {
    // Deterministic PNGs generated from explicit pixel values. Expected RGBA
    // bytes come from the PNG specification (straight alpha, top-left first,
    // 16-bit samples scaled by taking the high byte).
    static let base64: [String: String] = [
        "rgb2x2": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR42mPgEpHTMLJhcAuISsmrAAAPGAMNubnoZAAAAABJRU5ErkJggg==",
        "rgba2x2": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAGUlEQVR42mM4kWLUwPCfgQGI//9nZGJ2AAA8uQYh80K0aAAAAABJRU5ErkJggg==",
        "gray2x1": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAAAAADRSSBWAAAAC0lEQVR42mPwPQEAAWUBFuP5xtYAAAAASUVORK5CYII=",
        "grayalpha2x1": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAQAAABeK7cBAAAADUlEQVR42mOIajjxHwAFfAKi51iGwwAAAABJRU5ErkJggg==",
        "indexed8_alpha": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAMAAABFaP0WAAAACVBMVEX/AAAAgP8KFB58+TwIAAAAA3RSTlP/gAB/bWh4AAAADklEQVR42mNgYGRgYgQAAA8ABTa0KjkAAAAASUVORK5CYII=",
        "indexed4": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABBAMAAAAGDGK5AAAABlBMVEUKFB4oMjzVG7TpAAAACklEQVR42mNgBAAAAwAC5n2nZwAAAABJRU5ErkJggg==",
        "indexed4_alpha": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABBAMAAAAGDGK5AAAABlBMVEUKFB4oMjzVG7TpAAAAAnRSTlP/ZK9olQsAAAAKSURBVHjaY2AEAAADAALmfadnAAAAAElFTkSuQmCC",
        "rgb16": "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABEAIAAADA54+dAAAAD0lEQVR42mMQMll99j8DAAiIAr7feNnQAAAAAElFTkSuQmCC",
        "rgba16": "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABEAYAAABPhRjKAAAAEUlEQVR42mMQMll99j9DQwMAD4QDvlSjsaIAAAAASUVORK5CYII=",
        "gray16": "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABEAAAAABq7kcWAAAAC0lEQVR42mP4zwAAAgEBAKEeXHUAAAAASUVORK5CYII=",
        "gray1bit": "iVBORw0KGgoAAAANSUhEUgAAAAQAAAABAQAAAADRRzJgAAAACklEQVR42mNYAAAAogChcQXLQQAAAABJRU5ErkJggg==",
        "rgb3x2_multiidat": "iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAIAAAASFvFNAAAABklEQVR42mP4z8BRgIIgAAAABklEQVTAAMGMTMzJ3uJhAAAABklEQVQsrGzsHJw7iU1XAAAABUlEQVQALYwDK3FqZk0AAAAASUVORK5CYII=",
        "interlaced2x2": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAGK06rlAAAAF0lEQVR42mPgEpFj0DCyYXALiErJqwAAD1UDDaGZgw8AAAAASUVORK5CYII=",
        "quadrant4x4": "iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAGklEQVR42mP4z8AARAz/kRCMAtP//wMxKgcAyncT7YAZSdwAAAAASUVORK5CYII=",
        "too_wide": "iVBORw0KGgoAAAANSUhEUgAAJxEAAAABCAAAAACyd4DpAAAAIElEQVR42u3BAQ0AAADCoPdPbQ8HFAAAAAAAAAAAADwYJxIAAUx7L00AAAAASUVORK5CYII=",
        "truncated_idat": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR42mPgEpHTMLJhcAuI",
        "truncated_iend": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR42mPgEpHTMLJhcAuISsmrAAAPGAMNubnoZA==",
        "corrupt_crc": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR42mPgEpHTMLJhcAuISsmrAAAPGAMNubnoZAAAAAD/////rkJggg==",
        "not_png": "aGVsbG8gdGhpcyBpcyBub3QgYSBwbmcgYXQgYWxs",
        "overflow_dims": "iVBORw0KGgoAAAANSUhEUn////9/////CAYAAAAUyQtmAAAAC0lEQVR4nGNgQAUAABAAATm9j2UAAAAASUVORK5CYII=",
        "huge_dims": "iVBORw0KGgoAAAANSUhEUgAATiAAAE4gCAIAAABsEtFuAAAADElEQVR4nGNgoD0AAABkAAGGZDw1AAAAAElFTkSuQmCC",
        "corrupt_zlib": "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAABklEQVR4nP////8dynyeAAAAAElFTkSuQmCC",
    ]

    static let expected: [String: [UInt8]] = [
        "rgb2x2": [10, 20, 30, 255, 40, 50, 60, 255, 70, 80, 90, 255, 100, 110, 120, 255],
        // Straight alpha: the fully transparent pixel keeps its green RGB.
        "rgba2x2": [200, 100, 50, 128, 0, 255, 0, 0, 255, 0, 255, 255, 1, 2, 3, 64],
        "gray2x1": [77, 77, 77, 255, 200, 200, 200, 255],
        "grayalpha2x1": [90, 90, 90, 128, 200, 200, 200, 255],
        "indexed8_alpha": [255, 0, 0, 255, 0, 128, 255, 128, 10, 20, 30, 0, 0, 128, 255, 128],
        "indexed4": [10, 20, 30, 255, 40, 50, 60, 255],
        "indexed4_alpha": [10, 20, 30, 255, 40, 50, 60, 100],
        "rgb16": [0x12, 0xAB, 0xFF, 255],
        "rgba16": [0x12, 0xAB, 0xFF, 0x80],
        "gray16": [255, 255, 255, 255],
        "gray1bit": [255, 255, 255, 255, 0, 0, 0, 255, 255, 255, 255, 255, 0, 0, 0, 255],
        "rgb3x2_multiidat": [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 1, 2, 3, 255, 4, 5, 6, 255, 7, 8, 9, 255],
        "interlaced2x2": [10, 20, 30, 255, 40, 50, 60, 255, 70, 80, 90, 255, 100, 110, 120, 255],
        "quadrant4x4": [
            255, 0, 0, 255, 255, 0, 0, 255, 0, 255, 0, 255, 0, 255, 0, 255,
            255, 0, 0, 255, 255, 0, 0, 255, 0, 255, 0, 255, 0, 255, 0, 255,
            0, 0, 255, 255, 0, 0, 255, 255, 255, 255, 0, 255, 255, 255, 0, 255,
            0, 0, 255, 255, 0, 0, 255, 255, 255, 255, 0, 255, 255, 255, 0, 255,
        ],
    ]

    static let dimensions: [String: (Int, Int)] = [
        "rgb2x2": (2, 2),
        "rgba2x2": (2, 2),
        "gray2x1": (2, 1),
        "grayalpha2x1": (2, 1),
        "indexed8_alpha": (2, 2),
        "indexed4": (2, 1),
        "indexed4_alpha": (2, 1),
        "rgb16": (1, 1),
        "rgba16": (1, 1),
        "gray16": (1, 1),
        "gray1bit": (4, 1),
        "rgb3x2_multiidat": (3, 2),
        "interlaced2x2": (2, 2),
        "quadrant4x4": (4, 4),
    ]

    static let malformed = [
        "truncated_idat",
        "truncated_iend",
        "corrupt_crc",
        "not_png",
        "overflow_dims",
        "huge_dims",
        "corrupt_zlib",
        "too_wide",
    ]

    static func data(_ name: String) -> Data {
        Data(base64Encoded: base64[name]!)!
    }
}


private final class KittyPNGAllocatorTracker {
    private let lock = NSLock()
    private var live: [UInt: Int] = [:]
    private var allocCount = 0
    private var freeCount = 0
    var byteLimit = Int.max

    var liveCount: Int {
        lock.lock(); defer { lock.unlock() }
        return live.count
    }

    var allocatedLengths: [Int] {
        lock.lock(); defer { lock.unlock() }
        return live.values.sorted()
    }

    var totalAllocations: Int {
        lock.lock(); defer { lock.unlock() }
        return allocCount
    }

    var totalFrees: Int {
        lock.lock(); defer { lock.unlock() }
        return freeCount
    }

    func allocate(len: Int, alignment: Int) -> UnsafeMutableRawPointer? {
        lock.lock(); defer { lock.unlock() }
        guard len > 0, len <= byteLimit else { return nil }
        let alignmentBytes = max(16, 1 << alignment)
        var pointer: UnsafeMutableRawPointer?
        guard posix_memalign(&pointer, alignmentBytes, len) == 0, let pointer else { return nil }
        live[UInt(bitPattern: pointer)] = len
        allocCount += 1
        return pointer
    }

    func release(pointer: UnsafeMutableRawPointer, len: Int) {
        lock.lock()
        let key = UInt(bitPattern: pointer)
        if let recorded = live.removeValue(forKey: key) {
            XCTAssertEqual(recorded, len, "ghostty_free must pass the allocated length")
            freeCount += 1
        } else {
            XCTFail("free of an unknown allocation")
        }
        lock.unlock()
        Darwin.free(pointer)
    }
}

private func makeKittySession(cols: UInt16 = 20, rows: UInt16 = 6) -> GhosttySession {
    GhosttySession(cols: cols, rows: rows, theme: .createDesign(light: false))
}


#if arch(arm64)
/// Darwin marks `shm_open` unavailable in Swift because C declares it
/// variadic. On arm64 Apple's ABI passes variadic arguments on the stack
/// while fixed arguments go in registers, so calling through a 9-argument
/// fixed signature puts `mode` in the stack slot the variadic callee reads
/// it from (the intermediate arguments are ignored).
private typealias ShmOpenABI = @convention(c) (
    UnsafePointer<CChar>?, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32
) -> Int32

private func testShmOpen(_ name: String, _ flags: Int32, _ mode: Int32 = 0) -> Int32 {
    guard let handle = dlopen(nil, RTLD_NOW), let symbol = dlsym(handle, "shm_open") else {
        return -1
    }
    let fn = unsafeBitCast(symbol, to: ShmOpenABI.self)
    return name.withCString { fn($0, flags, 0, 0, 0, 0, 0, 0, mode) }
}
#else
private typealias ShmOpenABI = @convention(c) (UnsafePointer<CChar>?, Int32, Int32) -> Int32

private func testShmOpen(_ name: String, _ flags: Int32, _ mode: Int32 = 0) -> Int32 {
    guard let handle = dlopen(nil, RTLD_NOW), let symbol = dlsym(handle, "shm_open") else {
        return -1
    }
    let fn = unsafeBitCast(symbol, to: ShmOpenABI.self)
    return name.withCString { fn($0, flags, mode) }
}
#endif

private func kittyDirect(control: String, bytes: Data) -> String {
    "\u{1b}_G\(control);\(bytes.base64EncodedString())\u{1b}\\"
}

private func kittyPath(control: String, path: String) -> String {
    "\u{1b}_G\(control);\(Data(path.utf8).base64EncodedString())\u{1b}\\"
}

private func sessionText(_ session: GhosttySession) -> String {
    session.extractFrame().cellsByRow.map { $0.map(\.text).joined() }.joined(separator: "\n")
}

final class KittyImageConfigTests: XCTestCase {
    func testImageStorageLimitDefaultsAndParsing() {
        XCTAssertEqual(GuiConfig().imageStorageLimit, 320_000_000)
        XCTAssertEqual(GuiConfig().imageStorageLimit, GuiConfig.defaultImageStorageLimit)

        var config = GuiConfig()
        config.applyText("image-storage-limit = 12345")
        XCTAssertEqual(config.imageStorageLimit, 12_345)
        config.applyText("image-storage-limit = 0")
        XCTAssertEqual(config.imageStorageLimit, 0)
        config.applyText("image-storage-limit = 4294967295")
        XCTAssertEqual(config.imageStorageLimit, UInt32.max)
        config.applyText("image-storage-limit =   640000  ")
        XCTAssertEqual(config.imageStorageLimit, 640_000)

        // Invalid values (out of range, non-numeric, empty, hex) keep the
        // previous value.
        for invalid in ["-1", "4294967296", "abc", "", "12.5", "0x10", "12 34", "99999999999999999999999"] {
            config.applyText("image-storage-limit = \(invalid)")
            XCTAssertEqual(
                config.imageStorageLimit,
                640_000,
                "invalid image-storage-limit '\(invalid)' must retain the previous value"
            )
        }
    }
}

final class KittyPNGDecoderTests: XCTestCase {
    func testPNGDecoderProducesStraightRGBA8ForAllPNGColorTypes() throws {
        for name in KittyPNGFixtures.expected.keys.sorted() {
            let decoded = try XCTUnwrap(
                GhosttyPngDecoder.decode(KittyPNGFixtures.data(name)),
                "decoder rejected valid PNG \(name)"
            )
            let dims = try XCTUnwrap(KittyPNGFixtures.dimensions[name])
            XCTAssertEqual(decoded.width, dims.0, "width for \(name)")
            XCTAssertEqual(decoded.height, dims.1, "height for \(name)")
            XCTAssertEqual(decoded.rgba, KittyPNGFixtures.expected[name], "RGBA bytes for \(name)")
        }
    }


    func testPNGCallbackUsesProvidedAllocatorForSuccessAndFailure() throws {
        let tracker = KittyPNGAllocatorTracker()
        let allocFn: GhosttyAllocatorAllocFn = { ctx, len, alignment, _ in
            guard let ctx else { return nil }
            let tracker = Unmanaged<KittyPNGAllocatorTracker>.fromOpaque(ctx).takeUnretainedValue()
            return tracker.allocate(len: len, alignment: Int(alignment))
        }
        let freeFn: GhosttyAllocatorFreeFn = { ctx, memory, len, _, _ in
            guard let ctx, let memory else { return }
            let tracker = Unmanaged<KittyPNGAllocatorTracker>.fromOpaque(ctx).takeUnretainedValue()
            tracker.release(pointer: memory, len: len)
        }
        let vtable = UnsafeMutablePointer<GhosttyAllocatorVtable>.allocate(capacity: 1)
        vtable.initialize(to: GhosttyAllocatorVtable())
        vtable.pointee.alloc = allocFn
        vtable.pointee.free = freeFn
        defer { vtable.deallocate() }
        var allocator = GhosttyAllocator(
            ctx: Unmanaged.passUnretained(tracker).toOpaque(),
            vtable: vtable
        )

        func runCallback(_ data: Data) -> (ok: Bool, width: UInt32, height: UInt32, len: Int, data: UnsafeMutablePointer<UInt8>?) {
            data.withUnsafeBytes { raw in
                var out = GhosttySysImage()
                let ok = withUnsafePointer(to: &allocator) { allocPtr in
                    GhosttyPngDecoder.decodeCallback(
                        data: raw.bindMemory(to: UInt8.self).baseAddress!,
                        dataLen: raw.count,
                        allocator: allocPtr,
                        out: &out
                    )
                }
                return (ok, out.width, out.height, out.data_len, out.data)
            }
        }

        // Success: exactly one allocation of width*height*4 bytes, owned by
        // the caller through the same allocator.
        let success = runCallback(KittyPNGFixtures.data("rgba2x2"))
        XCTAssertTrue(success.ok)
        XCTAssertEqual(success.width, 2)
        XCTAssertEqual(success.height, 2)
        XCTAssertEqual(success.len, 16)
        XCTAssertEqual(tracker.liveCount, 1)
        XCTAssertEqual(tracker.allocatedLengths, [16])
        XCTAssertEqual(tracker.totalAllocations, 1)
        XCTAssertEqual(tracker.totalFrees, 0)
        let outData = try XCTUnwrap(success.data)
        XCTAssertEqual(Array(UnsafeBufferPointer(start: outData, count: 16)), KittyPNGFixtures.expected["rgba2x2"])
        withUnsafePointer(to: &allocator) { allocPtr in
            ghostty_free(allocPtr, outData, 16)
        }
        XCTAssertEqual(tracker.liveCount, 0)
        XCTAssertEqual(tracker.totalFrees, 1)

        // Malformed input fails before allocating anything and leaks nothing.
        for name in KittyPNGFixtures.malformed {
            let result = runCallback(KittyPNGFixtures.data(name))
            XCTAssertFalse(result.ok, "malformed PNG \(name) must fail")
            XCTAssertEqual(tracker.liveCount, 0)
        }
        // A PNG that passes chunk validation (corrupt zlib payload) allocates
        // before ImageIO fails; every allocation must still be freed.
        XCTAssertEqual(tracker.totalAllocations, tracker.totalFrees)
        let allocationsAfterMalformed = tracker.totalAllocations
        let freesAfterMalformed = tracker.totalFrees

        // A limited allocator refuses the buffer: the callback returns false
        // and does not leak.
        tracker.byteLimit = 8
        let refused = runCallback(KittyPNGFixtures.data("rgba2x2"))
        XCTAssertFalse(refused.ok)
        XCTAssertEqual(tracker.liveCount, 0)
        XCTAssertEqual(tracker.totalAllocations, allocationsAfterMalformed)
        XCTAssertEqual(tracker.totalFrees, freesAfterMalformed)
    }

    func testPNGDecoderRejectsMalformedAndOversizedData() {
        for name in KittyPNGFixtures.malformed {
            XCTAssertNil(
                GhosttyPngDecoder.decode(KittyPNGFixtures.data(name)),
                "malformed PNG \(name) must be rejected"
            )
        }
        XCTAssertNil(GhosttyPngDecoder.decode(Data()))
        XCTAssertNil(GhosttyPngDecoder.decode(Data([0x89, 0x50, 0x4E, 0x47])))
        let random = Data((0..<256).map { _ in UInt8.random(in: 0...255) })
        XCTAssertNil(GhosttyPngDecoder.decode(random))
    }
}

final class KittyImageSessionTests: XCTestCase {
    func testKittyPNGDirectTransmissionDecodesExactPixels() throws {
        let session = makeKittySession()
        defer { session.close() }
        session.resize(cols: 20, rows: 8, cellWidthPx: 10, cellHeightPx: 20)

        var nextID: UInt32 = 100
        for name in KittyPNGFixtures.expected.keys.sorted() {
            let id = nextID
            nextID += 1
            session.feedVT(kittyDirect(
                control: "a=T,f=100,i=\(id),c=1,r=1",
                bytes: KittyPNGFixtures.data(name)
            ))
            let stored = try XCTUnwrap(session.kittyImage(id: id), "PNG \(name) was not stored")
            let dims = try XCTUnwrap(KittyPNGFixtures.dimensions[name])
            XCTAssertEqual(stored.width, dims.0, "width for \(name)")
            XCTAssertEqual(stored.height, dims.1, "height for \(name)")
            XCTAssertEqual(stored.format, 1, "PNG \(name) must be stored as RGBA")
            XCTAssertEqual(Array(stored.pixels), KittyPNGFixtures.expected[name], "pixels for \(name)")
            let converted = try XCTUnwrap(TerminalRenderer.convertKittyPixels(stored))
            XCTAssertEqual(converted, KittyPNGFixtures.expected[name], "renderer conversion for \(name)")
        }
    }

    func testKittyPNGChunkedTransmissionReassembles() throws {
        let session = makeKittySession()
        defer { session.close() }
        let base64 = KittyPNGFixtures.base64["rgb3x2_multiidat"]!
        let chars = Array(base64)
        var pieces: [String] = []
        var index = 0
        while index < chars.count {
            let end = min(index + 40, chars.count)
            pieces.append(String(chars[index..<end]))
            index = end
        }
        XCTAssertGreaterThan(pieces.count, 1)

        session.feedVT("\u{1b}_Ga=T,f=100,i=77,m=1;\(pieces[0])\u{1b}\\")
        XCTAssertNil(session.kittyImage(id: 77), "chunked image must not appear before the final chunk")
        for piece in pieces[1..<(pieces.count - 1)] {
            session.feedVT("\u{1b}_Gm=1;\(piece)\u{1b}\\")
            XCTAssertNil(session.kittyImage(id: 77))
        }
        session.feedVT("\u{1b}_Gm=0;\(pieces[pieces.count - 1])\u{1b}\\")

        let stored = try XCTUnwrap(session.kittyImage(id: 77))
        XCTAssertEqual(stored.width, 3)
        XCTAssertEqual(stored.height, 2)
        XCTAssertEqual(stored.format, 1)
        XCTAssertEqual(Array(stored.pixels), KittyPNGFixtures.expected["rgb3x2_multiidat"])
    }

    func testKittyPNGRejectsMalformedDataAndSessionContinues() throws {
        let session = makeKittySession()
        defer { session.close() }

        var nextID: UInt32 = 300
        for name in KittyPNGFixtures.malformed {
            let id = nextID
            nextID += 1
            session.feedVT(kittyDirect(
                control: "a=t,f=100,i=\(id)",
                bytes: KittyPNGFixtures.data(name)
            ))
            XCTAssertNil(session.kittyImage(id: id), "malformed PNG \(name) must be rejected")
        }

        // Valid transmissions still work and the terminal keeps processing text.
        session.feedVT(kittyDirect(control: "a=t,f=100,i=555", bytes: KittyPNGFixtures.data("rgba2x2")))
        let stored = try XCTUnwrap(session.kittyImage(id: 555))
        XCTAssertEqual(Array(stored.pixels), KittyPNGFixtures.expected["rgba2x2"])
        session.feedVT("after-bad-png")
        XCTAssertTrue(sessionText(session).contains("after-bad-png"))
    }

    @MainActor
    func testMetalRendererDrawsKittyPNGInCorrectOrientationAndColors() throws {
        guard let device = MTLCreateSystemDefaultDevice(),
              let renderer = TerminalRenderer.make()
        else {
            throw XCTSkip("Metal is unavailable in this environment")
        }

        let theme = TerminalTheme.createDesign(light: false)
        let config = GuiConfig()
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        let viewport = CGSize(width: 640, height: 400)
        let metrics = renderer.prepare(
            config: config,
            fontSet: fonts,
            viewportPx: viewport,
            scale: 2,
            tokens: tokens
        )
        XCTAssertGreaterThanOrEqual(metrics.cols, 4)
        XCTAssertGreaterThanOrEqual(metrics.rows, 4)

        let session = GhosttySession(cols: UInt16(metrics.cols), rows: UInt16(metrics.rows), theme: theme)
        defer { session.close() }
        session.applyConfig(config, theme: theme)
        session.resize(
            cols: UInt16(metrics.cols),
            rows: UInt16(metrics.rows),
            cellWidthPx: metrics.cellWidthPx,
            cellHeightPx: metrics.cellHeightPx
        )
        session.feedVT(kittyDirect(
            control: "a=T,f=100,i=900,c=2,r=2",
            bytes: KittyPNGFixtures.data("quadrant4x4")
        ))

        let placementReader = TerminalRenderFrameReader(session: session)
        var placements: [TerminalImagePlacement] = []
        _ = try XCTUnwrap(placementReader.readFrame { meta, _ in
            placements = meta.imagePlacements
        })
        let placement = try XCTUnwrap(placements.first(where: { $0.imageID == 900 }))

        let layer = CAMetalLayer()
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.framebufferOnly = false
        layer.drawableSize = viewport
        layer.frame = CGRect(origin: .zero, size: viewport)
        let drawable1 = try XCTUnwrap(layer.nextDrawable())
        let drawable2 = try XCTUnwrap(layer.nextDrawable())

        let drawReader = TerminalRenderFrameReader(session: session)
        let state = TerminalViewRenderState(
            isFocused: true,
            cursorBlinkOn: false,
            preedit: nil
        )
        renderer.draw(
            drawable: drawable1,
            reader: drawReader,
            config: config,
            tokens: tokens,
            state: state,
            backgroundImage: nil
        )
        // The renderer waits on its in-flight semaphore at the start of a
        // draw, so after the second draw returns the first drawable's GPU
        // work is complete and can be read back deterministically.
        renderer.draw(
            drawable: drawable2,
            reader: drawReader,
            config: config,
            tokens: tokens,
            state: state,
            backgroundImage: nil
        )

        let width = drawable1.texture.width
        let height = drawable1.texture.height
        XCTAssertGreaterThan(width, 0)
        XCTAssertGreaterThan(height, 0)
        var bgra = [UInt8](repeating: 0, count: width * height * 4)
        drawable1.texture.getBytes(
            &bgra,
            bytesPerRow: width * 4,
            from: MTLRegionMake2D(0, 0, width, height),
            mipmapLevel: 0
        )

        func rgbAt(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
            let index = (y * width + x) * 4
            return (Int(bgra[index + 2]), Int(bgra[index + 1]), Int(bgra[index]))
        }
        func assertColor(_ x: Int, _ y: Int, _ expected: (r: Int, g: Int, b: Int), _ label: String) {
            let actual = rgbAt(x, y)
            XCTAssertEqual(Double(actual.r), Double(expected.r), accuracy: 4, "\(label) red at (\(x),\(y))")
            XCTAssertEqual(Double(actual.g), Double(expected.g), accuracy: 4, "\(label) green at (\(x),\(y))")
            XCTAssertEqual(Double(actual.b), Double(expected.b), accuracy: 4, "\(label) blue at (\(x),\(y))")
        }

        let padLeft = Int((CGFloat(config.paddingLeft) * 2).rounded())
        let padTop = Int((CGFloat(config.paddingTop) * 2).rounded())
        let originX = padLeft + Int(placement.viewportCol) * Int(metrics.cellWidthPx) + Int(placement.cellOffsetX)
        let originY = padTop + Int(placement.viewportRow) * Int(metrics.cellHeightPx) + Int(placement.cellOffsetY)
        let imageWidth = Int(placement.pixelWidth)
        let imageHeight = Int(placement.pixelHeight)
        XCTAssertGreaterThan(imageWidth, 1)
        XCTAssertGreaterThan(imageHeight, 1)

        let leftX = originX + imageWidth / 4
        let rightX = originX + (imageWidth * 3) / 4
        let topY = originY + imageHeight / 4
        let bottomY = originY + (imageHeight * 3) / 4
        XCTAssertGreaterThan(leftX, 0)
        XCTAssertGreaterThan(topY, 0)
        XCTAssertLessThan(rightX, width)
        XCTAssertLessThan(bottomY, height)
        // Row order and channel order come straight from the decoded PNG:
        // red/green on the top row, blue/yellow on the bottom row.
        assertColor(leftX, topY, (255, 0, 0), "top-left")
        assertColor(rightX, topY, (0, 255, 0), "top-right")
        assertColor(leftX, bottomY, (0, 0, 255), "bottom-left")
        assertColor(rightX, bottomY, (255, 255, 0), "bottom-right")
    }

    func testKittyPNGPlacementUsesDecodedGeneration() throws {
        let session = makeKittySession()
        defer { session.close() }
        session.resize(cols: 20, rows: 6, cellWidthPx: 10, cellHeightPx: 20)
        session.feedVT(kittyDirect(control: "a=T,f=100,i=42,c=2,r=1", bytes: KittyPNGFixtures.data("rgba2x2")))

        let stored = try XCTUnwrap(session.kittyImage(id: 42))
        let reader = TerminalRenderFrameReader(session: session)
        var placements: [TerminalImagePlacement] = []
        _ = try XCTUnwrap(reader.readFrame { meta, _ in
            placements = meta.imagePlacements
        })
        let placement = try XCTUnwrap(placements.first(where: { $0.imageID == 42 }))
        XCTAssertEqual(placement.generation, stored.generation)
        XCTAssertGreaterThan(placement.pixelWidth, 0)
        XCTAssertGreaterThan(placement.pixelHeight, 0)
        XCTAssertEqual(TerminalRenderer.convertKittyPixels(stored), KittyPNGFixtures.expected["rgba2x2"])
    }

    func testKittyImageStorageLimitRejectsDisablesAndReloads() throws {
        let theme = TerminalTheme.createDesign(light: false)
        let session = GhosttySession(cols: 20, rows: 6, theme: theme)
        defer { session.close() }

        var config = GuiConfig()
        config.applyText("image-storage-limit = 20")
        session.applyConfig(config, theme: theme)
        XCTAssertEqual(session.kittyImageOptionsSnapshot()?.storageLimit, 20)

        // 2x2 RGBA decodes to 16 bytes (fits 20), 3x2 RGBA is 24 bytes.
        session.feedVT(kittyDirect(control: "a=T,f=100,i=1", bytes: KittyPNGFixtures.data("rgba2x2")))
        XCTAssertEqual(session.kittyImage(id: 1)?.pixels.count, 16)
        session.feedVT(kittyDirect(control: "a=T,f=100,i=2", bytes: KittyPNGFixtures.data("rgb3x2_multiidat")))
        XCTAssertNil(session.kittyImage(id: 2), "image over the storage limit must be rejected")

        // The alternate screen gets the same limit.
        session.feedVT("\u{1b}[?1049h")
        session.feedVT(kittyDirect(control: "a=t,f=100,i=10", bytes: KittyPNGFixtures.data("rgba2x2")))
        XCTAssertEqual(session.kittyImage(id: 10)?.pixels.count, 16)
        session.feedVT(kittyDirect(control: "a=t,f=100,i=11", bytes: KittyPNGFixtures.data("rgb3x2_multiidat")))
        XCTAssertNil(session.kittyImage(id: 11))

        // Reload raises the limit while on the alternate screen; the new
        // limit applies to both screens and the medium options stay enabled.
        config.applyText("image-storage-limit = 1000")
        session.applyConfig(config, theme: theme)
        XCTAssertEqual(session.kittyImageOptionsSnapshot()?.storageLimit, 1000)
        session.feedVT(kittyDirect(control: "a=t,f=100,i=12", bytes: KittyPNGFixtures.data("rgb3x2_multiidat")))
        XCTAssertEqual(session.kittyImage(id: 12)?.pixels.count, 24)
        XCTAssertNotNil(session.kittyImage(id: 10))

        session.feedVT("\u{1b}[?1049l")
        XCTAssertEqual(session.kittyImageOptionsSnapshot()?.storageLimit, 1000)
        session.feedVT(kittyDirect(control: "a=t,f=100,i=20", bytes: KittyPNGFixtures.data("rgb3x2_multiidat")))
        XCTAssertEqual(session.kittyImage(id: 20)?.pixels.count, 24)

        let media = try XCTUnwrap(session.kittyImageOptionsSnapshot())
        XCTAssertTrue(media.fileEnabled)
        XCTAssertTrue(media.sharedMemoryEnabled)
        XCTAssertFalse(media.tempFileDirectory.isEmpty)

        // A reload to 0 disables the protocol and deletes stored images on
        // both screens.
        config.applyText("image-storage-limit = 0")
        session.applyConfig(config, theme: theme)
        XCTAssertEqual(session.kittyImageOptionsSnapshot()?.storageLimit, 0)
        XCTAssertNil(session.kittyImage(id: 1))
        XCTAssertNil(session.kittyImage(id: 20))
        session.feedVT(kittyDirect(control: "a=t,f=100,i=21", bytes: KittyPNGFixtures.data("rgba2x2")))
        XCTAssertNil(session.kittyImage(id: 21))
        session.feedVT("\u{1b}[?1049h")
        XCTAssertNil(session.kittyImage(id: 10))
        XCTAssertNil(session.kittyImage(id: 12))
        session.feedVT(kittyDirect(control: "a=t,f=100,i=22", bytes: KittyPNGFixtures.data("rgba2x2")))
        XCTAssertNil(session.kittyImage(id: 22))
        session.feedVT("\u{1b}[?1049l")

        // Raising the limit again re-enables the protocol.
        config.applyText("image-storage-limit = 1000000")
        session.applyConfig(config, theme: theme)
        session.feedVT(kittyDirect(control: "a=t,f=100,i=30", bytes: KittyPNGFixtures.data("rgb3x2_multiidat")))
        XCTAssertEqual(session.kittyImage(id: 30)?.pixels.count, 24)
        XCTAssertEqual(session.kittyImageOptionsSnapshot()?.storageLimit, 1_000_000)
    }

    func testKittyMediumOptionsMatchGhosttyDefaultsAndReload() throws {
        let session = makeKittySession()
        defer { session.close() }

        let options = try XCTUnwrap(session.kittyImageOptionsSnapshot())
        XCTAssertEqual(options.storageLimit, UInt64(GuiConfig.defaultImageStorageLimit))
        XCTAssertTrue(options.fileEnabled)
        XCTAssertTrue(options.sharedMemoryEnabled)
        XCTAssertFalse(options.tempFileDirectory.isEmpty)

        let tempDir = URL(fileURLWithPath: options.tempFileDirectory)
        XCTAssertEqual(tempDir.lastPathComponent, "gui-kitty-images")
        var isDirectory: ObjCBool = false
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: tempDir.path, isDirectory: &isDirectory),
            "temp-file medium directory must exist"
        )
        XCTAssertTrue(isDirectory.boolValue)
        let attributes = try FileManager.default.attributesOfItem(atPath: tempDir.path)
        let permissions = (attributes[.posixPermissions] as? NSNumber)?.intValue ?? 0
        XCTAssertEqual(permissions & 0o777, 0o700, "temp-file directory must be private to the user")

        var config = GuiConfig()
        config.applyText("image-storage-limit = 1234")
        session.applyConfig(config, theme: .createDesign(light: false))
        let reloaded = try XCTUnwrap(session.kittyImageOptionsSnapshot())
        XCTAssertEqual(reloaded.storageLimit, 1234)
        XCTAssertTrue(reloaded.fileEnabled)
        XCTAssertTrue(reloaded.sharedMemoryEnabled)
        XCTAssertEqual(reloaded.tempFileDirectory, options.tempFileDirectory)
    }

    func testKittyImageFileMediumLoadsPNGAndRawFromPath() throws {
        let session = makeKittySession()
        defer { session.close() }
        let fm = FileManager.default
        let directory = fm.temporaryDirectory.appendingPathComponent("gui-kitty-file-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: directory) }

        let pngURL = directory.appendingPathComponent("image.png")
        try KittyPNGFixtures.data("rgba2x2").write(to: pngURL)
        session.feedVT(kittyPath(control: "a=T,f=100,t=f,i=401", path: pngURL.path))
        let stored = try XCTUnwrap(session.kittyImage(id: 401))
        XCTAssertEqual(stored.width, 2)
        XCTAssertEqual(stored.height, 2)
        XCTAssertEqual(stored.format, 1)
        XCTAssertEqual(Array(stored.pixels), KittyPNGFixtures.expected["rgba2x2"])
        XCTAssertTrue(fm.fileExists(atPath: pngURL.path), "file medium must not delete the file")

        let raw: [UInt8] = [255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255]
        let rawURL = directory.appendingPathComponent("image.raw")
        try Data(raw).write(to: rawURL)
        session.feedVT(kittyPath(control: "a=t,f=24,t=f,i=402,s=2,v=2", path: rawURL.path))
        let storedRaw = try XCTUnwrap(session.kittyImage(id: 402))
        XCTAssertEqual(storedRaw.format, 0)
        XCTAssertEqual(Array(storedRaw.pixels), raw)

        // Missing files and non-regular files are rejected without crashing.
        session.feedVT(kittyPath(control: "a=t,f=100,t=f,i=403", path: directory.appendingPathComponent("missing.png").path))
        XCTAssertNil(session.kittyImage(id: 403))
        session.feedVT(kittyPath(control: "a=t,f=100,t=f,i=404", path: directory.path))
        XCTAssertNil(session.kittyImage(id: 404))
        // /dev/null is not a regular file and is on the blocklist side too.
        session.feedVT(kittyPath(control: "a=t,f=100,t=f,i=405", path: "/dev/null"))
        XCTAssertNil(session.kittyImage(id: 405))

        session.feedVT("still-alive")
        XCTAssertTrue(sessionText(session).contains("still-alive"))
    }

    private func makeOutsideTempDirectory() throws -> URL {
        let fm = FileManager.default
        var candidate = fm.temporaryDirectory.appendingPathComponent("gui-kitty-outside-\(UUID().uuidString)", isDirectory: true)
        let real = candidate.resolvingSymlinksInPath().path
        let builtinRoots = ["/tmp", "/private/tmp", "/dev/shm"]
        if builtinRoots.contains(where: { real == $0 || real.hasPrefix($0 + "/") }) {
            candidate = fm.homeDirectoryForCurrentUser.appendingPathComponent(".gui-kitty-test-\(UUID().uuidString)", isDirectory: true)
        }
        try fm.createDirectory(at: candidate, withIntermediateDirectories: true)
        return candidate
    }

    func testKittyImageTempFileMediumOnlyAllowsTempDirectory() throws {
        let session = makeKittySession()
        defer { session.close() }
        let allowedDirectory = try XCTUnwrap(session.kittyImageOptionsSnapshot()).tempFileDirectory
        let fm = FileManager.default

        // Inside the allowed directory with the protocol's required name
        // fragment: accepted and deleted by the library.
        let inside = URL(fileURLWithPath: allowedDirectory)
            .appendingPathComponent("tty-graphics-protocol-\(UUID().uuidString).png")
        try KittyPNGFixtures.data("rgb2x2").write(to: inside)
        session.feedVT(kittyPath(control: "a=T,f=100,t=t,i=501", path: inside.path))
        let stored = try XCTUnwrap(session.kittyImage(id: 501))
        XCTAssertEqual(stored.width, 2)
        XCTAssertEqual(stored.height, 2)
        XCTAssertEqual(Array(stored.pixels), KittyPNGFixtures.expected["rgb2x2"])
        XCTAssertFalse(fm.fileExists(atPath: inside.path), "loaded temporary file must be deleted")

        // Inside the allowed directory but without "tty-graphics-protocol":
        // rejected and left in place.
        let wrongName = URL(fileURLWithPath: allowedDirectory)
            .appendingPathComponent("image-\(UUID().uuidString).png")
        try KittyPNGFixtures.data("rgb2x2").write(to: wrongName)
        defer { try? fm.removeItem(at: wrongName) }
        session.feedVT(kittyPath(control: "a=T,f=100,t=t,i=502", path: wrongName.path))
        XCTAssertNil(session.kittyImage(id: 502))
        XCTAssertTrue(fm.fileExists(atPath: wrongName.path), "rejected temporary file must not be deleted")

        // Outside the allowed directory (and outside the built-in temp
        // roots): rejected and left in place.
        let outsideDirectory = try makeOutsideTempDirectory()
        defer { try? fm.removeItem(at: outsideDirectory) }
        let outside = outsideDirectory
            .appendingPathComponent("tty-graphics-protocol-\(UUID().uuidString).png")
        try KittyPNGFixtures.data("rgb2x2").write(to: outside)
        session.feedVT(kittyPath(control: "a=T,f=100,t=t,i=503", path: outside.path))
        XCTAssertNil(session.kittyImage(id: 503), "temporary file outside the allowed directory must be rejected")
        XCTAssertTrue(fm.fileExists(atPath: outside.path), "rejected temporary file must not be deleted")

        // A traversal path that resolves outside the allowed directory is
        // rejected as well (the library canonicalizes the opened file).
        let traversal = allowedDirectory + "/../" + outsideDirectory.lastPathComponent + "/" + outside.lastPathComponent
        session.feedVT(kittyPath(control: "a=T,f=100,t=t,i=505", path: traversal))
        XCTAssertNil(session.kittyImage(id: 505))
        XCTAssertTrue(fm.fileExists(atPath: outside.path))

        // Valid temp files keep working after rejections.
        let again = URL(fileURLWithPath: allowedDirectory)
            .appendingPathComponent("tty-graphics-protocol-\(UUID().uuidString).png")
        try KittyPNGFixtures.data("rgba2x2").write(to: again)
        session.feedVT(kittyPath(control: "a=T,f=100,t=t,i=504", path: again.path))
        let storedAgain = try XCTUnwrap(session.kittyImage(id: 504))
        XCTAssertEqual(Array(storedAgain.pixels), KittyPNGFixtures.expected["rgba2x2"])
        XCTAssertFalse(fm.fileExists(atPath: again.path))
    }

    private func writeSharedMemory(name: String, data: Data) throws {
        let fd = testShmOpen(name, O_CREAT | O_EXCL | O_RDWR, 0o600)
        guard fd >= 0 else {
            throw XCTSkip("shm_open unavailable in this environment: errno \(errno)")
        }
        guard ftruncate(fd, off_t(data.count)) == 0 else {
            let err = errno
            close(fd)
            _ = shm_unlink(name)
            XCTFail("ftruncate failed: errno \(err)")
            return
        }
        let mapped = data.withUnsafeBytes { raw -> Bool in
            guard let base = raw.baseAddress else { return false }
            guard let mem = mmap(nil, data.count, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0),
                  mem != MAP_FAILED
            else { return false }
            memcpy(mem, base, data.count)
            munmap(mem, data.count)
            return true
        }
        close(fd)
        XCTAssertTrue(mapped, "mmap of shared memory failed")
    }

    func testKittyImageSharedMemoryMediumLoadsAndUnlinks() throws {
        let session = makeKittySession()
        defer { session.close() }
        let pid = String(getpid())
        let suffix = String(UUID().uuidString.prefix(6))

        // PNG through shared memory.
        let pngName = "/gk\(pid)p\(suffix)"
        defer { _ = shm_unlink(pngName) }
        try writeSharedMemory(name: pngName, data: KittyPNGFixtures.data("rgba2x2"))
        session.feedVT(kittyPath(control: "a=T,f=100,t=s,i=601", path: pngName))
        let stored = try XCTUnwrap(session.kittyImage(id: 601))
        XCTAssertEqual(stored.width, 2)
        XCTAssertEqual(stored.height, 2)
        XCTAssertEqual(stored.format, 1)
        XCTAssertEqual(Array(stored.pixels), KittyPNGFixtures.expected["rgba2x2"])
        let probePNG = testShmOpen(pngName, O_RDONLY)
        if probePNG >= 0 { close(probePNG) }
        XCTAssertLessThan(probePNG, 0, "shared memory segment must be unlinked after loading")

        // Raw RGB through shared memory (page-rounded size must be trimmed
        // to the protocol dimensions).
        let rawName = "/gk\(pid)r\(suffix)"
        defer { _ = shm_unlink(rawName) }
        let raw: [UInt8] = [255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255]
        try writeSharedMemory(name: rawName, data: Data(raw))
        session.feedVT(kittyPath(control: "a=t,f=24,t=s,i=602,s=2,v=2", path: rawName))
        let storedRaw = try XCTUnwrap(session.kittyImage(id: 602))
        XCTAssertEqual(storedRaw.format, 0)
        XCTAssertEqual(Array(storedRaw.pixels), raw)
        let probeRaw = testShmOpen(rawName, O_RDONLY)
        if probeRaw >= 0 { close(probeRaw) }
        XCTAssertLessThan(probeRaw, 0)

        // Missing, empty, and malformed shared memory names are rejected and
        // the session keeps working.
        session.feedVT(kittyPath(control: "a=t,f=100,t=s,i=603", path: "/gk\(pid)missing\(suffix)"))
        XCTAssertNil(session.kittyImage(id: 603))
        session.feedVT(kittyPath(control: "a=t,f=100,t=s,i=604", path: "/"))
        XCTAssertNil(session.kittyImage(id: 604))
        session.feedVT(kittyPath(control: "a=t,f=100,t=s,i=605", path: ""))
        XCTAssertNil(session.kittyImage(id: 605))
        session.feedVT(kittyDirect(control: "a=t,f=100,i=606", bytes: KittyPNGFixtures.data("rgb2x2")))
        XCTAssertEqual(session.kittyImage(id: 606)?.pixels.count, 16)
    }

    func testSystemHooksInstallOnceAcrossConcurrentSessions() throws {
        GhosttySystemInterface.ensureInstalled()
        let expected = KittyPNGFixtures.expected["rgba2x2"]!
        let apc = kittyDirect(control: "a=t,f=100,i=1", bytes: KittyPNGFixtures.data("rgba2x2"))
        let group = DispatchGroup()
        let queue = DispatchQueue(label: "kitty.concurrent.sessions", attributes: .concurrent)
        let lock = NSLock()
        var successes = 0
        let iterations = 8
        for _ in 0..<iterations {
            group.enter()
            queue.async {
                let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
                defer { session.close() }
                session.feedVT(apc)
                let ok = session.kittyImage(id: 1).map { Array($0.pixels) == expected } ?? false
                lock.lock()
                if ok { successes += 1 }
                lock.unlock()
                group.leave()
            }
        }
        XCTAssertEqual(group.wait(timeout: .now() + 10), .success)
        XCTAssertEqual(successes, iterations)
    }
}
