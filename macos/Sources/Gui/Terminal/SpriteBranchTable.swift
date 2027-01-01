extension TerminalSpriteFace {
    func drawBranch(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        switch cp {
        case 0x0F5D0:
            hlineMiddle(canvas, m, .light)
        case 0x0F5D1:
            vlineMiddle(canvas, m, .light)
        case 0x0F5D2:
            fadingLine(canvas, m, .right, .light)
        case 0x0F5D3:
            fadingLine(canvas, m, .left, .light)
        case 0x0F5D4:
            fadingLine(canvas, m, .bottom, .light)
        case 0x0F5D5:
            fadingLine(canvas, m, .top, .light)
        case 0x0F5D6:
            drawArc(canvas, m, .bottomRight, .light)
        case 0x0F5D7:
            drawArc(canvas, m, .bottomLeft, .light)
        case 0x0F5D8:
            drawArc(canvas, m, .topRight, .light)
        case 0x0F5D9:
            drawArc(canvas, m, .topLeft, .light)
        case 0x0F5DA:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topRight, .light)
        case 0x0F5DB:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .bottomRight, .light)
        case 0x0F5DC:
            drawArc(canvas, m, .topRight, .light)
            drawArc(canvas, m, .bottomRight, .light)
        case 0x0F5DD:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topLeft, .light)
        case 0x0F5DE:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .bottomLeft, .light)
        case 0x0F5DF:
            drawArc(canvas, m, .topLeft, .light)
            drawArc(canvas, m, .bottomLeft, .light)
        case 0x0F5E0:
            drawArc(canvas, m, .bottomLeft, .light)
            hlineMiddle(canvas, m, .light)
        case 0x0F5E1:
            drawArc(canvas, m, .bottomRight, .light)
            hlineMiddle(canvas, m, .light)
        case 0x0F5E2:
            drawArc(canvas, m, .bottomRight, .light)
            drawArc(canvas, m, .bottomLeft, .light)
        case 0x0F5E3:
            drawArc(canvas, m, .topLeft, .light)
            hlineMiddle(canvas, m, .light)
        case 0x0F5E4:
            drawArc(canvas, m, .topRight, .light)
            hlineMiddle(canvas, m, .light)
        case 0x0F5E5:
            drawArc(canvas, m, .topRight, .light)
            drawArc(canvas, m, .topLeft, .light)
        case 0x0F5E6:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topLeft, .light)
            drawArc(canvas, m, .topRight, .light)
        case 0x0F5E7:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .bottomLeft, .light)
            drawArc(canvas, m, .bottomRight, .light)
        case 0x0F5E8:
            hlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .bottomLeft, .light)
            drawArc(canvas, m, .topLeft, .light)
        case 0x0F5E9:
            hlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topRight, .light)
            drawArc(canvas, m, .bottomRight, .light)
        case 0x0F5EA:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topLeft, .light)
            drawArc(canvas, m, .bottomRight, .light)
        case 0x0F5EB:
            vlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topRight, .light)
            drawArc(canvas, m, .bottomLeft, .light)
        case 0x0F5EC:
            hlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topLeft, .light)
            drawArc(canvas, m, .bottomRight, .light)
        case 0x0F5ED:
            hlineMiddle(canvas, m, .light)
            drawArc(canvas, m, .topRight, .light)
            drawArc(canvas, m, .bottomLeft, .light)
        case 0x0F5EE:
            branchNode(canvas, m, up: false, right: false, down: false, left: false, filled: true)
        case 0x0F5EF:
            branchNode(canvas, m, up: false, right: false, down: false, left: false, filled: false)
        case 0x0F5F0:
            branchNode(canvas, m, up: false, right: true, down: false, left: false, filled: true)
        case 0x0F5F1:
            branchNode(canvas, m, up: false, right: true, down: false, left: false, filled: false)
        case 0x0F5F2:
            branchNode(canvas, m, up: false, right: false, down: false, left: true, filled: true)
        case 0x0F5F3:
            branchNode(canvas, m, up: false, right: false, down: false, left: true, filled: false)
        case 0x0F5F4:
            branchNode(canvas, m, up: false, right: true, down: false, left: true, filled: true)
        case 0x0F5F5:
            branchNode(canvas, m, up: false, right: true, down: false, left: true, filled: false)
        case 0x0F5F6:
            branchNode(canvas, m, up: false, right: false, down: true, left: false, filled: true)
        case 0x0F5F7:
            branchNode(canvas, m, up: false, right: false, down: true, left: false, filled: false)
        case 0x0F5F8:
            branchNode(canvas, m, up: true, right: false, down: false, left: false, filled: true)
        case 0x0F5F9:
            branchNode(canvas, m, up: true, right: false, down: false, left: false, filled: false)
        case 0x0F5FA:
            branchNode(canvas, m, up: true, right: false, down: true, left: false, filled: true)
        case 0x0F5FB:
            branchNode(canvas, m, up: true, right: false, down: true, left: false, filled: false)
        case 0x0F5FC:
            branchNode(canvas, m, up: false, right: true, down: true, left: false, filled: true)
        case 0x0F5FD:
            branchNode(canvas, m, up: false, right: true, down: true, left: false, filled: false)
        case 0x0F5FE:
            branchNode(canvas, m, up: false, right: false, down: true, left: true, filled: true)
        case 0x0F5FF:
            branchNode(canvas, m, up: false, right: false, down: true, left: true, filled: false)
        case 0x0F600:
            branchNode(canvas, m, up: true, right: true, down: false, left: false, filled: true)
        case 0x0F601:
            branchNode(canvas, m, up: true, right: true, down: false, left: false, filled: false)
        case 0x0F602:
            branchNode(canvas, m, up: true, right: false, down: false, left: true, filled: true)
        case 0x0F603:
            branchNode(canvas, m, up: true, right: false, down: false, left: true, filled: false)
        case 0x0F604:
            branchNode(canvas, m, up: true, right: true, down: true, left: false, filled: true)
        case 0x0F605:
            branchNode(canvas, m, up: true, right: true, down: true, left: false, filled: false)
        case 0x0F606:
            branchNode(canvas, m, up: true, right: false, down: true, left: true, filled: true)
        case 0x0F607:
            branchNode(canvas, m, up: true, right: false, down: true, left: true, filled: false)
        case 0x0F608:
            branchNode(canvas, m, up: false, right: true, down: true, left: true, filled: true)
        case 0x0F609:
            branchNode(canvas, m, up: false, right: true, down: true, left: true, filled: false)
        case 0x0F60A:
            branchNode(canvas, m, up: true, right: true, down: false, left: true, filled: true)
        case 0x0F60B:
            branchNode(canvas, m, up: true, right: true, down: false, left: true, filled: false)
        case 0x0F60C:
            branchNode(canvas, m, up: true, right: true, down: true, left: true, filled: true)
        case 0x0F60D:
            branchNode(canvas, m, up: true, right: true, down: true, left: true, filled: false)
        default:
            break
        }
    }
}
