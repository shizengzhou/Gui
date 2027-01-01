import Foundation
import GuiCore
import XCTest

final class FrameOwnershipTests: XCTestCase {
    func testAcquiredFrameRemainsReadableAfterSessionClose() throws {
        let session = try GuiCoreSession(cols: 40, rows: 8)
        try session.feedVT("FRAME_AFTER_CLOSE\r\nsecond line")
        let frame = try session.acquireFrame()
        session.close()

        XCTAssertTrue(session.isClosed)
        XCTAssertTrue(frame.fullText().contains("FRAME_AFTER_CLOSE"))
        XCTAssertTrue(frame.rowText(1).contains("second line"))

        // Copied row/cell headers carry no native pointer and stay valid after
        // the frame owner is released.
        let row = try XCTUnwrap(frame.rowInfo(at: 0))
        let cell = try XCTUnwrap(frame.cellInfo(at: 0))
        let rowY = row.viewport_y
        let cellWidth = cell.cell_width
        _ = rowY
        _ = cellWidth
    }

}
