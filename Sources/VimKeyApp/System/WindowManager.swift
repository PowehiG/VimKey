import AppKit
import SwiftUI

public enum CompanionDisplayStyle: String, CaseIterable, Sendable, Identifiable {
    case immersive
    case floating
    case notchIsland

    public var id: String { rawValue }

    public var chineseLabel: String {
        switch self {
        case .immersive: return "沉浸全屏"
        case .floating: return "悬浮玻璃"
        case .notchIsland: return "灵动刘海"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .immersive: return "rectangle.inset.filled"
        case .floating: return "macwindow"
        case .notchIsland: return "macbook"
        }
    }
}

public struct NotchMetrics: Equatable, Sendable {
    public let hasPhysicalNotch: Bool
    public let notchWidth: CGFloat
    public let notchHeight: CGFloat
    public let screenWidth: CGFloat

    public static let fallback = NotchMetrics(
        hasPhysicalNotch: false,
        notchWidth: 0,
        notchHeight: 34,
        screenWidth: 1440
    )

    public var collapsedTotalWidth: CGFloat {
        if hasPhysicalNotch {
            // Left wing (110pt) + exact physical notch span + Right wing (110pt)
            return notchWidth + 220
        }
        return 280
    }

    public var collapsedHeight: CGFloat {
        if hasPhysicalNotch {
            return max(34, notchHeight + 4)
        }
        return 34
    }
}

public final class CompanionPanel: NSPanel {
    public var allowsKeyFocus: Bool = false

    public override var canBecomeKey: Bool {
        allowsKeyFocus
    }

    public override var canBecomeMain: Bool {
        allowsKeyFocus
    }
}

@MainActor
public final class WindowManager {
    private var panel: CompanionPanel?
    private var currentScreen: NSScreen?
    private var currentStyle: CompanionDisplayStyle = .immersive

    public private(set) var isVisible: Bool = false
    public private(set) var topSafeInset: CGFloat = 32
    public private(set) var notchMetrics: NotchMetrics = .fallback

    public init() {}

    public func ensurePanel<Content: View>(rootView: Content) {
        if panel != nil { return }

        let newPanel = CompanionPanel(
            contentRect: NSRect(x: 0, y: 0, width: 1280, height: 760),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.hidesOnDeactivate = false
        newPanel.isReleasedWhenClosed = false
        newPanel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary
        ]
        newPanel.level = .floating
        newPanel.isMovableByWindowBackground = false
        newPanel.animationBehavior = .none

        let hosting = NSHostingView(rootView: rootView)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        newPanel.contentView = hosting

        self.panel = newPanel
    }

    public func show(
        on screen: NSScreen,
        style: CompanionDisplayStyle,
        isCollapsedInNotch: Bool,
        alwaysOnTop: Bool,
        acceptsKeyboardFocus: Bool,
        animated: Bool = true
    ) {
        guard let panel else { return }

        currentScreen = screen
        currentStyle = style

        let metrics = computeNotchMetrics(for: screen)
        notchMetrics = metrics

        let effectiveFocus = acceptsKeyboardFocus && !isCollapsedInNotch
        panel.allowsKeyFocus = effectiveFocus
        panel.isMovableByWindowBackground = (style == .floating && !isCollapsedInNotch)
        panel.hasShadow = !isCollapsedInNotch && (style != .immersive)

        // Window level:
        // - Collapsed Notch Pill sits cleanly at the menu bar / notch layer without blocking apps underneath.
        // - Expanded Floating/NotchDrop respects `alwaysOnTop` (or drops to .normal when user disables always-on-top).
        if isCollapsedInNotch {
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1)
        } else if style == .immersive {
            panel.level = alwaysOnTop ? .floating : .normal
        } else {
            panel.level = alwaysOnTop ? .floating : .normal
        }

        let targetFrame = computeFrame(
            for: screen,
            style: style,
            isCollapsedInNotch: isCollapsedInNotch,
            metrics: metrics
        )
        topSafeInset = computeTopSafeInset(for: screen, style: style)

        if !isVisible {
            panel.setFrame(targetFrame, display: true)
            panel.alphaValue = 0
            if effectiveFocus {
                NSApp.activate(ignoringOtherApps: true)
                panel.makeKeyAndOrderFront(nil)
            } else {
                panel.orderFrontRegardless()
            }
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.26
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.32, 0.72, 0.0, 1.0)
                    panel.animator().alphaValue = 1.0
                }
            } else {
                panel.alphaValue = 1.0
            }
            isVisible = true
        } else {
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = isCollapsedInNotch ? 0.28 : 0.34
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.32, 0.72, 0.0, 1.0)
                    panel.animator().setFrame(targetFrame, display: true)
                }
            } else {
                panel.setFrame(targetFrame, display: true)
            }

            if effectiveFocus {
                NSApp.activate(ignoringOtherApps: true)
                panel.makeKeyAndOrderFront(nil)
            } else {
                panel.orderFrontRegardless()
            }
        }
    }

    public func updateKeyboardFocus(_ acceptsKeyboardFocus: Bool) {
        guard let panel else { return }
        panel.allowsKeyFocus = acceptsKeyboardFocus
        if acceptsKeyboardFocus && isVisible {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        }
    }

    public func hide(animated: Bool = true) {
        guard let panel, isVisible else { return }
        isVisible = false
        if animated {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.20
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0
            }, completionHandler: {
                Task { @MainActor in
                    if !self.isVisible {
                        panel.orderOut(nil)
                    }
                }
            })
        } else {
            panel.alphaValue = 0
            panel.orderOut(nil)
        }
    }

    public func computeNotchMetrics(for screen: NSScreen) -> NotchMetrics {
        let topInset = screen.safeAreaInsets.top
        let hasNotch = topInset > 0
        var notchWidth: CGFloat = 0
        if hasNotch {
            if let leftArea = screen.auxiliaryTopLeftArea,
               let rightArea = screen.auxiliaryTopRightArea,
               rightArea.minX > leftArea.maxX {
                notchWidth = rightArea.minX - leftArea.maxX
            } else {
                notchWidth = 192
            }
        }
        return NotchMetrics(
            hasPhysicalNotch: hasNotch,
            notchWidth: notchWidth,
            notchHeight: hasNotch ? topInset : 34,
            screenWidth: screen.frame.width
        )
    }

    public func computeTopSafeInset(for screen: NSScreen, style: CompanionDisplayStyle) -> CGFloat {
        switch style {
        case .immersive:
            let menuBarHeight = max(0, screen.frame.maxY - screen.visibleFrame.maxY)
            return max(menuBarHeight + 10, 38)
        case .floating:
            return 14
        case .notchIsland:
            let notchH = max(0, screen.safeAreaInsets.top)
            return notchH > 0 ? notchH + 10 : 14
        }
    }

    private func computeFrame(
        for screen: NSScreen,
        style: CompanionDisplayStyle,
        isCollapsedInNotch: Bool,
        metrics: NotchMetrics
    ) -> NSRect {
        if isCollapsedInNotch {
            let w = min(metrics.collapsedTotalWidth, screen.frame.width - 80)
            let h = metrics.collapsedHeight
            let x = screen.frame.midX - w / 2.0
            let y = metrics.hasPhysicalNotch
                ? (screen.frame.maxY - h)
                : (screen.frame.maxY - h - 4)
            return NSRect(x: round(x), y: round(y), width: round(w), height: round(h))
        }

        switch style {
        case .immersive:
            return screen.frame

        case .floating:
            let visible = screen.visibleFrame
            let targetWidth = min(max(visible.width * 0.88, 980), min(visible.width - 36, 1380))
            let targetHeight = min(max(visible.height * 0.78, 560), min(visible.height - 36, 780))
            let x = visible.origin.x + (visible.width - targetWidth) / 2.0
            let y = visible.origin.y + (visible.height - targetHeight) * 0.44
            return NSRect(x: round(x), y: round(y), width: round(targetWidth), height: round(targetHeight))

        case .notchIsland:
            // Drops down seamlessly from the top MacBook notch bezel!
            let full = screen.frame
            let visible = screen.visibleFrame
            let targetWidth = min(max(visible.width * 0.90, 1020), min(visible.width - 32, 1400))
            let maxAvailHeight = visible.height - 16
            let targetHeight = min(max(visible.height * 0.80, 580), min(maxAvailHeight, 790))
            let x = full.midX - targetWidth / 2.0
            let topY = metrics.hasPhysicalNotch ? full.maxY : (visible.maxY - 6)
            let y = topY - targetHeight
            return NSRect(x: round(x), y: round(y), width: round(targetWidth), height: round(targetHeight))
        }
    }
}
