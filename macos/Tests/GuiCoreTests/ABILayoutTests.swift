import GuiCore
import GuiCoreFFI
import XCTest

/// Cross-checks the C ABI layouts imported into Swift against the same
/// independent clang/Rust/C# oracle values used by the other bindings.
final class ABILayoutTests: XCTestCase {
    func testPublicABIStructSizesAndKeyOffsets() {
        XCTAssertEqual(MemoryLayout<GuiTheme>.size, 1052)
        XCTAssertEqual(MemoryLayout<GuiScrollbar>.size, 24)
        XCTAssertEqual(MemoryLayout<GuiFrameRow>.size, 32)
        XCTAssertEqual(MemoryLayout<GuiCoreFFI.GuiFrameCell>.size, 32)
        XCTAssertEqual(MemoryLayout<GuiImagePlacement>.size, 88)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.size, 168)
        XCTAssertEqual(MemoryLayout<GuiEvent>.size, 40)
        XCTAssertEqual(MemoryLayout<GuiEventsView>.size, 40)
        XCTAssertEqual(MemoryLayout<GuiCallbacks>.size, 48)
        XCTAssertEqual(MemoryLayout<GuiPngDecoder>.size, 24)
        XCTAssertEqual(MemoryLayout<GuiFitRect>.size, 16)

        XCTAssertEqual(MemoryLayout<GuiCoreFFI.GuiFrameCell>.offset(of: \.style_flags), 20)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.row_count), 104)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.cell_count), 112)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.strings_len), 120)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.image_count), 128)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.row_items), 136)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.cell_items), 144)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.strings), 152)
        XCTAssertEqual(MemoryLayout<GuiFrameView>.offset(of: \.images), 160)
        XCTAssertEqual(MemoryLayout<GuiCallbacks>.offset(of: \.on_wake), 16)
        XCTAssertEqual(MemoryLayout<GuiCallbacks>.offset(of: \.write_output), 24)
        XCTAssertEqual(MemoryLayout<GuiCallbacks>.offset(of: \.clipboard_read), 32)
        XCTAssertEqual(MemoryLayout<GuiCallbacks>.offset(of: \.clipboard_write), 40)
    }
}
