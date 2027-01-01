import CoreGraphics
import Foundation
import GhosttyVt
import GuiCore
import GuiCoreFFI
import ImageIO
import XCTest

// MARK: - Helpers

private final class LockedBox<T> {
    private let lock = NSLock()
    private var storage: T

    init(_ value: T) {
        self.storage = value
    }

    func withValue<R>(_ body: (inout T) -> R) -> R {
        lock.lock(); defer { lock.unlock() }
        return body(&storage)
    }
}

/// Direct libghostty-vt reference terminal driven independently of Rust SessionCore.
private final class DirectGhosttyReference {
    let cols: Int
    let rows: Int
    var term: GhosttyTerminal?
    var rs: GhosttyRenderState?
    var ri: GhosttyRenderStateRowIterator?
    var rc: GhosttyRenderStateRowCells?

    init(cols: UInt16, rows: UInt16) {
        self.cols = Int(cols)
        self.rows = Int(rows)
        ghostty_terminal_new(nil, &term, cols, rows)
        if let term {
            ghostty_terminal_resize(term, cols, rows, 8, 16)
        }
        ghostty_render_state_new(nil, &rs)
        ghostty_render_state_row_iterator_new(nil, &ri)
        ghostty_render_state_row_cells_new(nil, &rc)
    }

    deinit {
        if let rc { ghostty_render_state_row_cells_free(rc) }
        if let ri { ghostty_render_state_row_iterator_free(ri) }
        if let rs { ghostty_render_state_free(rs) }
        if let term { ghostty_terminal_free(term) }
    }

    func feed(_ string: String) {
        feed(Data(string.utf8))
    }

    func feed(_ data: Data) {
        guard let term else { return }
        data.withUnsafeBytes { raw in
            if let ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count > 0 {
                ghostty_terminal_vt_write(term, ptr, raw.count)
            }
        }
    }

    func snapshotRowsAndCursor() -> (rows: [String], cursorX: Int, cursorY: Int) {
        guard let term, let rs, let ri, let rc else { return ([], -1, -1) }
        _ = ghostty_render_state_begin_update(rs, term)
        _ = ghostty_render_state_end_update(rs)

        var riHandle: GhosttyRenderStateRowIterator? = ri
        _ = ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR, &riHandle)

        var cx: UInt16 = 0
        var cy: UInt16 = 0
        _ = ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_X, &cx)
        _ = ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_Y, &cy)

        var lines: [String] = []
        while ghostty_render_state_row_iterator_next(ri) {
            var rcHandle: GhosttyRenderStateRowCells? = rc
            _ = ghostty_render_state_row_get(ri, GHOSTTY_RENDER_STATE_ROW_DATA_CELLS, &rcHandle)
            var rowText = String()
            guard let rcHandle else { continue }
            for x in 0..<cols {
                rowText.append(referenceCellText(rc: rcHandle, x: x))
            }
            lines.append(rowText)
        }
        _ = ghostty_render_state_clean(rs)
        if lines.count < rows {
            lines.append(contentsOf: repeatElement("", count: rows - lines.count))
        }
        return (Array(lines.prefix(rows)), Int(cx), Int(cy))
    }
}

private func referenceCellText(rc: GhosttyRenderStateRowCells, x: Int) -> String {
    guard ghostty_render_state_row_cells_select(rc, UInt16(x)) == GHOSTTY_SUCCESS else { return "" }
    for capacity in [256, 4096] {
        var buf = [UInt8](repeating: 0, count: capacity)
        var resultText = ""
        let status = buf.withUnsafeMutableBytes { raw -> GhosttyResult in
            var gb = GhosttyBuffer(ptr: raw.baseAddress?.assumingMemoryBound(to: UInt8.self), cap: raw.count, len: 0)
            let res = ghostty_render_state_row_cells_get(rc, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_UTF8, &gb)
            if res == GHOSTTY_SUCCESS, gb.len > 0, let base = raw.baseAddress {
                resultText = String(decoding: UnsafeBufferPointer(start: base.assumingMemoryBound(to: UInt8.self), count: min(gb.len, raw.count)), as: UTF8.self)
            }
            return res
        }
        if status == GHOSTTY_SUCCESS { return resultText }
        if status != GHOSTTY_OUT_OF_SPACE { return "" }
    }
    return ""
}

private func dataContains(_ data: Data, _ needle: String) -> Bool {
    guard let range = data.range(of: Data(needle.utf8)) else { return false }
    return range.lowerBound < data.count
}

private let pngDecoderCallback: GuiPngDecodeFn = { _, pngPtr, pngLen, outW, outH, rgbaDst, rgbaCap, outRgbaLen in
    guard let pngPtr, pngLen > 0, let outW, let outH, let outRgbaLen else { return 3 }
    let data = Data(bytes: pngPtr, count: pngLen)
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return 6 }
    let w = image.width
    let h = image.height
    let byteCount = w * h * 4
    outW.pointee = UInt32(w)
    outH.pointee = UInt32(h)
    outRgbaLen.pointee = byteCount
    if rgbaDst == nil { return 0 }
    guard rgbaCap >= byteCount else { return 2 }
    guard let ctx = CGContext(
        data: rgbaDst,
        width: w,
        height: h,
        bitsPerComponent: 8,
        bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    ) else { return 6 }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
    return 0
}

private func make3x2PNG() -> (png: Data, rgba: [UInt8])? {
    let w = 3
    let h = 2
    guard let ctx = CGContext(
        data: nil,
        width: w,
        height: h,
        bitsPerComponent: 8,
        bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    ) else { return nil }

    // Top row (y=0 -> context y=1): red, green, blue; bottom row (y=1 -> context y=0): yellow, cyan, magenta.
    let colors: [(CGFloat, CGFloat, CGFloat)] = [
        (1, 0, 0), (0, 1, 0), (0, 0, 1),
        (1, 1, 0), (0, 1, 1), (1, 0, 1),
    ]
    for y in 0..<h {
        for x in 0..<w {
            let c = colors[y * w + x]
            ctx.setFillColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
            ctx.fill(CGRect(x: x, y: h - 1 - y, width: 1, height: 1))
        }
    }
    guard let image = ctx.makeImage(), let ctxData = ctx.data else { return nil }
    let rgba = Array(UnsafeBufferPointer(start: ctxData.assumingMemoryBound(to: UInt8.self), count: w * h * 4))

    let mutableData = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(mutableData as CFMutableData, "public.png" as CFString, 1, nil) else {
        return nil
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { return nil }
    return (mutableData as Data, rgba)
}

// MARK: - Tests

final class GuiCoreTests: XCTestCase {

    func testConfigRoundTripAndErrors() throws {
        let config = try GuiCoreConfig(text: "font-size = 13\nscrollback-limit = 5000\n")
        XCTAssertEqual(try config.get(key: "font-size"), "13")
        try config.set(key: "font-size", value: "15")
        try config.add("keybind", "cmd+a=select_all")
        try config.add("keybind", "cmd+c=copy")
        XCTAssertEqual(try config.get(key: "font-size"), "15")
        XCTAssertEqual(try config.getAt(key: "keybind", index: 0), "cmd+a=select_all")
        XCTAssertEqual(try config.getAt(key: "keybind", index: -1), "cmd+c=copy")
        XCTAssertNil(try config.get(key: "nonexistent-key-xyz"))

        try config.applyOverrides(["font-size = 16", "cursor-style = bar"])
        XCTAssertEqual(try config.get(key: "font-size"), "16")
        let encoded = try config.encode()
        XCTAssertTrue(encoded.contains("font-size = 16"))
        XCTAssertTrue(encoded.contains("cursor-style = bar"))

        let bad = try config.get(key: "bad")
        XCTAssertNil(bad)

        let s = try GuiCoreSession(config: config)
        s.close()
        // Handle operations after close must throw invalidHandle (not crash).
        XCTAssertThrowsError(try s.feedVT("x")) { error in
            XCTAssertEqual(error as? GuiCoreError, .invalidHandle)
        }
        s.close() // idempotent
    }

    func testVTParityAgainstDirectLibghostty() throws {
        let cols: UInt16 = 80
        let rows: UInt16 = 24
        let writtenOut = LockedBox<Data>(Data())
        let session = try GuiCoreSession(cols: cols, rows: rows, onWriteOutput: { chunk in
            writtenOut.withValue { $0.append(chunk) }
        })
        let reference = DirectGhosttyReference(cols: cols, rows: rows)

        func assertParity(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            let ref = reference.snapshotRowsAndCursor()
            let frame = try! session.acquireFrame()
            XCTAssertEqual(frame.cols, Int(cols), label, file: file, line: line)
            XCTAssertEqual(frame.rows, Int(rows), label, file: file, line: line)
            for y in 0..<Int(rows) {
                XCTAssertEqual(frame.rowText(y), ref.rows[y], "\(label) row \(y)", file: file, line: line)
            }
            XCTAssertEqual(frame.cursorX, ref.cursorX, "\(label) cursorX", file: file, line: line)
            XCTAssertEqual(frame.cursorY, ref.cursorY, "\(label) cursorY", file: file, line: line)
        }

        // Rich fixture: CJK + emoji, 256-color + truecolor SGR, bold/underline, OSC 8 link, OSC 0 title, soft wrap.
        let fixture1 = "hello 世界 🚀\r\n"
            + "\u{1B}[38;5;208morange256\u{1B}[0m \u{1B}[38;2;12;34;56mtruecolor\u{1B}[0m\r\n"
            + "\u{1B}[1mBOLD\u{1B}[0m \u{1B}[4mUNDER\u{1B}[0m\r\n"
            + "\u{1B}]8;;https://example.com/swift\u{1B}\\link-text\u{1B}]8;;\u{1B}\\ end-link\r\n"
            + "\u{1B}]0;SwiftParityTitle\u{1B}\\"
            + String(repeating: "w", count: 90) + "\r\n"

        try session.feedVT(fixture1)
        reference.feed(fixture1)
        assertParity("main screen")

        let frame = try session.acquireFrame()
        XCTAssertTrue(frame.rowText(0).hasPrefix("hello 世界 🚀"))
        XCTAssertTrue(frame.rowText(1).hasPrefix("orange256 truecolor"))
        XCTAssertTrue(frame.rowText(2).hasPrefix("BOLD UNDER"))
        XCTAssertTrue(frame.rowText(4).hasPrefix("wwww"))
        // Cell-level attributes from external oracle (SGR semantics):
        let boldCell = frame.cell(x: 0, y: 2)
        XCTAssertEqual(boldCell?.isBold, true)
        try checkCellColorsAndFlags(frame: frame)
        // 256-color SGR (38;5;208) -> fg_rgb packed 0xRRGGBB; verify cell flags directly:
        let orange = frame.cell(x: 0, y: 1)
        XCTAssertTrue(orange?.isBold == false)
        XCTAssertEqual(frame.text(of: orange!), "o")
        XCTAssertEqual(try session.hyperlink(col: 0, row: 3), "https://example.com/swift")
        XCTAssertEqual(try session.hyperlink(col: 6, row: 3), "https://example.com/swift")
        XCTAssertNil(try session.hyperlink(col: 20, row: 3))
        XCTAssertEqual(frame.cell(x: 0, y: 3)?.hasHyperlink, true)

        // Selection copy & format plain/vt on selection.
        try session.setSelection(startX: 0, startY: 0, endX: 4, endY: 0)
        XCTAssertTrue(try session.hasSelection())
        let copied = try session.copySelection()
        XCTAssertTrue(copied.contains("hello"), "copied selection: \(copied)")
        let selPlain = try session.format(emit: 0, selectionOnly: true)
        XCTAssertFalse(selPlain.isEmpty)
        try session.clearSelection()
        XCTAssertFalse(try session.hasSelection())
        XCTAssertTrue(try session.format(emit: 0, selectionOnly: true).isEmpty)

        // Alt screen switch off/on parity.
        let altOn = "\u{1B}[?1049hALT-SCREEN-内容 123"
        try session.feedVT(altOn)
        reference.feed(altOn)
        assertParity("alt screen active")
        // Entering alt screen preserves cursor row; parity above already proved cell-level match.
        XCTAssertTrue(try session.acquireFrame().fullText().contains("ALT-SCREEN-内容 123"))

        let altOff = "\u{1B}[?1049l"
        try session.feedVT(altOff)
        reference.feed(altOff)
        assertParity("main screen restored")
        XCTAssertTrue(try session.acquireFrame().rowText(0).hasPrefix("hello 世界 🚀"))

        // Search total & stats.
        try session.feedVT("needle-target one\r\nfiller\r\nneedle-target two\r\nneedle-target three\r\n")
        reference.feed("needle-target one\r\nfiller\r\nneedle-target two\r\nneedle-target three\r\n")
        try session.searchSet("needle-target")
        try session.searchStep(forward: true)
        let stats = try session.searchStats()
        XCTAssertGreaterThanOrEqual(stats.total, 3, "expected at least 3 search matches, got \(stats.total)")
        XCTAssertNotNil(stats.selected)
        try session.searchSet(nil)

        // Scroll & scrollbar.
        var lines = ""
        for i in 0..<120 { lines += "scroll-line-\(i)\r\n" }
        try session.feedVT(lines)
        reference.feed(lines)
        let sbFull = try session.scrollbar()
        XCTAssertGreaterThan(sbFull.total, sbFull.len)
        try session.scrollTo(0)
        let sbTop = try session.scrollbar()
        XCTAssertEqual(sbTop.offset, 0)
        XCTAssertTrue(try session.acquireFrame().fullText().contains("scroll-line-0"))
        try session.scroll(delta: 5)
        XCTAssertGreaterThanOrEqual(try session.scrollbar().offset, 5)
        try session.scrollToBottom()
        assertParity("after scroll to bottom")

        // Mode query.
        XCTAssertTrue(try session.modeEnabled(7)) // auto-wrap on by default
        XCTAssertFalse(try session.modeEnabled(1049)) // alt screen left

        // Theme & contrast & limits smoke.
        var palette = [UInt32](repeating: 0, count: 256)
        palette[1] = 0xFF0000
        try session.applyTheme(GuiTheme(fg: 0xE0E0E0, bg: 0x101010, cursor: 0x20FF20, flags: 1, palette: palette))
        let themed = try session.acquireFrame()
        XCTAssertEqual(themed.defaultFg, 0xE0E0E0)
        XCTAssertEqual(themed.defaultBg, 0x101010)
        try session.setMinimumContrast(1.0)
        try session.setScrollbackLimits(maxBytes: 64 * 1024 * 1024, maxLines: 10000)

        // Format plain and VT on whole screen.
        let plain = try session.format(emit: 0)
        XCTAssertFalse(plain.isEmpty)
        let vt = try session.format(emit: 1)
        XCTAssertFalse(vt.isEmpty)

        // Outbound write_output callback and event polling.
        let beforeOut = writtenOut.withValue { $0.count }
        try session.paste("pasted-text")
        XCTAssertGreaterThan(writtenOut.withValue { $0.count }, beforeOut, "paste should emit PTY-bound bytes via write_output callback")
        let events = try session.pollEvents()
        XCTAssertFalse(events.isEmpty, "expected queued events such as output-dirty/title")
        XCTAssertTrue(events.contains { $0.kind == UInt32(GUI_EVENT_TITLE_CHANGED) || $0.kind == UInt32(GUI_EVENT_OUTPUT_DIRTY) })

        // Snapshot encode -> snapshotToVt -> restore into new session.
        let marker = "SNAPSHOT-MARKER-XYZ"
        try session.feedVT("\u{1B}[2J\u{1B}[H\(marker)\r\n")
        let snap = try session.snapshotEncode()
        XCTAssertFalse(snap.isEmpty)
        let vtBytes = try GuiCoreSession.snapshotToVt(snap)
        XCTAssertTrue(dataContains(vtBytes, marker), "snapshotToVt output must contain marker")

        let restored = try GuiCoreSession(snapshot: snap, cols: cols, rows: rows)
        let restoredFrame = try restored.acquireFrame()
        XCTAssertTrue(restoredFrame.fullText().contains(marker), "restored snapshot frame must contain marker")
        restored.close()

        // Retained frame survives session release/close.
        let retained = try session.acquireFrame()
        let retainedText = retained.fullText()
        let retainedRevision = retained.revision
        session.close()
        session.close()
        XCTAssertEqual(retained.fullText(), retainedText)
        XCTAssertEqual(retained.revision, retainedRevision)
        XCTAssertTrue(retained.rowText(0).contains(marker))
    }

    private func checkCellColorsAndFlags(frame: GuiCoreFrame) throws {
        // 256-color palette index 208 = (255, 135, 0) = 0xFF8700 in xterm 256 palette;
        // verify fg flag bit and that text matches, plus truecolor 0x0C2238.
        guard let orange = frame.cell(x: 0, y: 1) else { return XCTFail("missing orange cell") }
        XCTAssertEqual(orange.fgRGB, 0xFF8700)
        let trueColorX = "orange256 ".count
        guard let tc = frame.cell(x: trueColorX, y: 1) else { return XCTFail("missing truecolor cell") }
        XCTAssertEqual(tc.fgRGB, 0x0C2238)
        guard let under = frame.cell(x: 5, y: 2) else { return XCTFail("missing underline cell") }
        XCTAssertEqual(under.underlineStyle, 1)
    }

    func testPNGDecoderAndKittyGraphics() throws {
        // Register process-global PNG decoder (static C callback, no dangling userdata).
        var decoder = GuiPngDecoder(
            struct_size: UInt32(MemoryLayout<GuiPngDecoder>.size),
            userdata: nil,
            decode: pngDecoderCallback
        )
        let regStatus = withUnsafePointer(to: &decoder) { gui_sys_set_png_decoder($0) }
        XCTAssertEqual(regStatus, 0)

        guard let (pngData, expectedRGBA) = make3x2PNG() else {
            return XCTFail("failed to generate 3x2 PNG")
        }
        // Pin exact primary pixel values in expected buffer (row 0: R,G,B; row 1: Y,C,M).
        let expectedKnown: [UInt8] = [
            255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255,
            255, 255, 0, 255, 0, 255, 255, 255, 255, 0, 255, 255,
        ]
        XCTAssertEqual(expectedRGBA, expectedKnown)

        let session = try GuiCoreSession(cols: 80, rows: 24)
        let b64 = pngData.base64EncodedString()
        let apc = "\u{1B}_Ga=T,f=100,s=3,v=2,i=77;\(b64)\u{1B}\\"
        try session.feedVT(apc)

        let frame = try session.acquireFrame()
        XCTAssertFalse(frame.images.isEmpty, "expected Kitty image placement in frame")
        XCTAssertTrue(frame.images.contains { $0.image_id == 77 }, "expected placement for image_id 77, got \(frame.images.map { $0.image_id })")

        let info = try session.kittyImageInfo(77)
        XCTAssertNotNil(info)
        XCTAssertEqual(info?.w, 3)
        XCTAssertEqual(info?.h, 2)
        XCTAssertEqual(info?.format, 1) // GHOSTTY_KITTY_IMAGE_FORMAT_RGBA
        XCTAssertEqual(info?.pixelLen, 24)
        XCTAssertNil(try session.kittyImageInfo(99999))

        let pixels = try session.kittyImagePixels(77)
        XCTAssertEqual([UInt8](pixels), expectedRGBA)
        session.close()
    }

    func testRealPtyZshAndShellIntegration() throws {
        let wakeCounter = LockedBox<Int>(0)
        let session = try GuiCoreSession(cols: 80, rows: 24, onWake: { _ in
            wakeCounter.withValue { $0 += 1 }
        })

        func waitUntil(deadline: TimeInterval = 12, _ condition: () -> Bool) -> Bool {
            let end = Date().addingTimeInterval(deadline)
            while Date() < end {
                if condition() { return true }
                _ = try? session.waitChange(timeoutMs: 100)
            }
            return condition()
        }

        try session.startPty(command: "/bin/zsh -f", cols: 80, rows: 24)
        // 777 * 111 = 86247 (verified with python3).
        try session.writeInput("printf 'SWIFT_SUM=%s\\n' \"$((777*111))\"\n")
        let foundSum = waitUntil { (try? session.acquireFrame().fullText().contains("SWIFT_SUM=86247")) ?? false }
        let screenAtSum = (try? session.acquireFrame().fullText()) ?? ""
        XCTAssertTrue(foundSum, "expected SWIFT_SUM=86247 in zsh output; screen:\n\(screenAtSum)")

        try session.resize(cols: 100, rows: 30)
        XCTAssertEqual(try session.acquireFrame().cols, 100)
        XCTAssertEqual(try session.acquireFrame().rows, 30)
        try session.writeInput("stty size\n")
        let foundSize = waitUntil { (try? session.acquireFrame().fullText().contains("30 100")) ?? false }
        let screenAtSize = (try? session.acquireFrame().fullText()) ?? ""
        XCTAssertTrue(foundSize, "expected stty size '30 100'; screen:\n\(screenAtSize)")

        try session.writeInput("exit 7\n")
        let exited = waitUntil { (try? session.exitCode()) == 7 }
        let exitAfter = (try? session.exitCode()) ?? -999
        let runningAfter = (try? session.isRunning()) ?? false
        XCTAssertTrue(exited, "expected exit code 7, got \(exitAfter), running=\(runningAfter)")
        XCTAssertEqual(try session.exitCode(), 7)
        XCTAssertFalse(try session.isRunning())
        session.close()

        // Shell integration mode (OSC 133 semantic prompts) with interactive zsh.
        let integrated = try GuiCoreSession(cols: 80, rows: 24)
        try integrated.startPty(command: "/bin/zsh", cols: 80, rows: 24, integrationMode: 1)
        let gotPrompt = waitUntil { (try? integrated.atPrompt()) ?? false }
        let promptScreen = (try? integrated.acquireFrame().fullText()) ?? ""
        XCTAssertTrue(gotPrompt, "expected OSC 133 prompt ready with zsh integration; screen:\n\(promptScreen)")
        if gotPrompt {
            try integrated.writeInput("sleep 0.4\n")
            let busySeen = waitUntil(deadline: 5) { (try? integrated.commandRunning()) ?? false }
            XCTAssertTrue(busySeen, "expected commandRunning during sleep 0.4")
            let promptAgain = waitUntil { (try? integrated.atPrompt()) ?? false }
            XCTAssertTrue(promptAgain, "expected prompt again after sleep 0.4")
        }
        try? integrated.writeInput("exit\n")
        integrated.close()
    }

    func testConcurrencyAndCallbackQuiesce() throws {
        let wakeCount = LockedBox<Int>(0)
        let writeCount = LockedBox<Int>(0)
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in wakeCount.withValue { $0 += 1 } },
            onWriteOutput: { data in writeCount.withValue { $0 += data.count } }
        )

        let errors = LockedBox<[String]>([])
        let stopFlag = LockedBox<Bool>(false)
        let group = DispatchGroup()

        for worker in 0..<2 {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                defer { group.leave() }
                var iterations = 0
                while !(stopFlag.withValue { $0 }) && iterations < 5000 {
                    iterations += 1
                    do {
                        let frame = try session.acquireFrame()
                        let r = Int(worker) % max(1, frame.rows)
                        let rowStr = frame.rowText(r)
                        // String is always valid UTF-8; also verify cell slicing consistency.
                        for x in 0..<min(frame.cols, 16) {
                            if let cell = frame.cell(x: x, y: r) {
                                let t = frame.text(of: cell)
                                if cell.graphemeLen == 0 && !t.isEmpty {
                                    errors.withValue { $0.append("non-empty text with zero graphemeLen") }
                                }
                            }
                        }
                        if rowStr.utf8.count < 0 { // unreachable, keeps rowStr live
                            errors.withValue { $0.append("bad row string") }
                        }
                    } catch {
                        errors.withValue { $0.append("acquireFrame error: \(error)") }
                        break
                    }
                }
            }
        }

        for i in 0..<100 {
            try session.feedVT("\u{1B}[38;5;\(i % 256)mchunk-\(i)-中文🚀-row\u{1B}[0m\r\n")
        }

        // Let background readers see stop flag and exit cleanly.
        stopFlag.withValue { $0 = true }
        XCTAssertTrue(waitGroup(group, timeout: 10))
        XCTAssertTrue(errors.withValue { $0.isEmpty }, "concurrency errors: \(errors.withValue { $0 })")
        XCTAssertGreaterThan(wakeCount.withValue { $0 }, 0)

        // Explicit clearCallbacks stops all further callback delivery before close.
        try session.clearCallbacks()
        let afterClear = wakeCount.withValue { $0 }
        try session.feedVT("after clear callbacks\r\n")
        usleep(50_000)
        XCTAssertEqual(wakeCount.withValue { $0 }, afterClear)

        session.close()
        session.close()
        XCTAssertTrue(session.isClosed)
        let finalWakes = wakeCount.withValue { $0 }
        usleep(100_000)
        XCTAssertEqual(wakeCount.withValue { $0 }, finalWakes)
        _ = writeCount
    }

    private func waitGroup(_ group: DispatchGroup, timeout: TimeInterval) -> Bool {
        return group.wait(timeout: .now() + timeout) == .success
    }
}
