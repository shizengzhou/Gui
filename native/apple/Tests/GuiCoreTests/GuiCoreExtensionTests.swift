import Foundation
import XCTest
import GuiCoreFFI

final class GuiCoreExtensionTests: XCTestCase {
    private func createSession() throws -> UInt64 {
        var handle: UInt64 = 0
        let status = gui_session_create(0, nil, 0, 80, 24, nil, &handle)
        XCTAssertEqual(status, 0)
        XCTAssertNotEqual(handle, 0)
        return handle
    }

    private func drainBytes(_ handle: UInt64) throws -> Data {
        var needed = 0
        let probe = gui_session_drain_output_bytes(handle, nil, 0, &needed)
        XCTAssertEqual(probe, 0)
        if needed == 0 { return Data() }
        var buffer = [UInt8](repeating: 0, count: needed)
        var written = 0
        let status = buffer.withUnsafeMutableBytes { raw -> Int32 in
            gui_session_drain_output_bytes(handle, raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count, &written)
        }
        XCTAssertEqual(status, 0)
        buffer.removeLast(buffer.count - written)
        return Data(buffer)
    }

    private func feed(_ handle: UInt64, _ text: String) {
        Array(text.utf8).withUnsafeBufferPointer { buffer in
            let status = gui_session_feed_vt(handle, buffer.baseAddress, buffer.count)
            XCTAssertEqual(status, 0)
        }
    }

    func testEnquiryAndColorReportFormatViaCABI() throws {
        let handle = try createSession()
        defer { gui_session_release(handle) }

        let enq = Array("ENQ_SWIFT_7".utf8)
        enq.withUnsafeBufferPointer { buf in
            XCTAssertEqual(gui_session_set_enquiry_response(handle, buf.baseAddress, buf.count), 0)
        }
        feed(handle, "\u{5}")
        XCTAssertEqual(String(data: try drainBytes(handle), encoding: .utf8), "ENQ_SWIFT_7")

        var theme = GuiTheme()
        theme.fg = 0xF5F5F7
        theme.bg = 0x07090E
        _ = withUnsafePointer(to: &theme) { ptr in gui_session_apply_theme(handle, ptr) }

        let none = Array("none".utf8)
        none.withUnsafeBufferPointer { buf in
            XCTAssertEqual(gui_session_set_osc_color_report_format(handle, buf.baseAddress, buf.count), 0)
        }
        feed(handle, "\u{1B}]10;?\u{1B}\\")
        XCTAssertEqual(try drainBytes(handle).count, 0)

        let eight = Array("8-bit".utf8)
        eight.withUnsafeBufferPointer { buf in
            XCTAssertEqual(gui_session_set_osc_color_report_format(handle, buf.baseAddress, buf.count), 0)
        }
        feed(handle, "\u{1B}]10;?\u{1B}\\")
        let reply = String(data: try drainBytes(handle), encoding: .utf8) ?? ""
        XCTAssertTrue(reply.contains("rgb:"), "expected 8-bit rgb reply, got \(reply)")
    }

    func testProgramStatusNotificationsAndResizeViaCABI() throws {
        let handle = try createSession()
        defer { gui_session_release(handle) }

        feed(handle, "\u{1B}]7501;state=working:progress=42\u{1B}\\")
        var status = GuiProgramStatus()
        XCTAssertEqual(gui_session_program_status(handle, &status), 0)
        XCTAssertEqual(status.state, 1)
        XCTAssertEqual(status.progress, 42)
        XCTAssertEqual(status.active, 1)

        feed(handle, "\u{1B}]777;notify;T;B\u{1B}\\")
        feed(handle, "\u{1B}[8;41;123t")

        var eventsHandle: UInt64 = 0
        XCTAssertEqual(gui_session_poll_events(handle, &eventsHandle), 0)
        defer { gui_events_release(eventsHandle) }
        var view = GuiEventsView()
        XCTAssertEqual(gui_events_view(eventsHandle, &view), 0)
        XCTAssertGreaterThan(view.count, 0)

        var sawStatus = false
        var sawNotification = false
        var sawResize = false
        for i in 0..<Int(view.count) {
            let event = view.events![i]
            if event.kind == GUI_EVENT_PROGRAM_STATUS { sawStatus = true }
            if event.kind == GUI_EVENT_DESKTOP_NOTIFICATION { sawNotification = true }
            if event.kind == GUI_EVENT_RESIZE_WINDOW && event.a == 123 && event.b == 41 {
                sawResize = true
            }
        }
        XCTAssertTrue(sawStatus && sawNotification && sawResize,
                      "missing expected events: \(sawStatus) \(sawNotification) \(sawResize)")
    }

    func testWave2PureCABIFromSwift() throws {
        let tagText = Array("calt".utf8)
        var tag: UInt32 = 0
        var parameter: UInt32 = 0
        var ok: Int32 = 0
        tagText.withUnsafeBufferPointer { buf in
            XCTAssertEqual(gui_font_feature_parse(buf.baseAddress, buf.count, &tag, &parameter, &ok), 0)
        }
        // DWRITE_MAKE_OPENTYPE_TAG('c','a','l','t') == 'c' | 'a'<<8 | 'l'<<16 | 't'<<24
        let expectedTag = UInt32(UInt8(ascii: "c")) | (UInt32(UInt8(ascii: "a")) << 8)
            | (UInt32(UInt8(ascii: "l")) << 16) | (UInt32(UInt8(ascii: "t")) << 24)
        XCTAssertEqual(ok, 1)
        XCTAssertEqual(tag, expectedTag)
        XCTAssertEqual(parameter, 1)

        let rules = Array("left_ctrl=alt".utf8)
        var mods: UInt32 = 0
        withUnsafeMutablePointer(to: &mods) { outPtr in
            rules.withUnsafeBufferPointer { rbuf in
                // physical bit 6 = LeftControl; remap left_ctrl -> alt yields MODS_ALT (4).
                XCTAssertEqual(gui_modifier_chord(rbuf.baseAddress, rbuf.count, UInt32(1 << 6), outPtr), 0)
            }
        }
        XCTAssertEqual(mods, 4, "left_ctrl -> alt remap on physical LeftControl should yield MODS_ALT=4")
    }
}
