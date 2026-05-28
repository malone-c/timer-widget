import AppKit
import SwiftUI

final class DesktopWidgetWindow: NSPanel {

    init() {
        super.init(
            contentRect: Self.savedFrame(),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
        isFloatingPanel = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let host = NSHostingView(rootView: WidgetView())
        host.translatesAutoresizingMaskIntoConstraints = false
        contentView = host

        setFrameAutosaveName("DesktopWidget")
        orderFrontRegardless()
    }

    override func setFrameOrigin(_ point: NSPoint) {
        super.setFrameOrigin(point)
        saveFrame()
    }

    override func setFrame(_ frameRect: NSRect, display: Bool) {
        super.setFrame(frameRect, display: display)
        saveFrame()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private static func savedFrame() -> NSRect {
        if let str = UserDefaults.standard.string(forKey: "widgetFrame") {
            let rect = NSRectFromString(str)
            if rect != .zero { return rect }
        }
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(x: screen.maxX - 280, y: screen.minY + 40, width: 252, height: 300)
    }

    private func saveFrame() {
        UserDefaults.standard.set(NSStringFromRect(frame), forKey: "widgetFrame")
    }
}
