import AppKit
import CoreGraphics
import Foundation

public struct DisplayTopology: Equatable, Sendable {
    public let builtInDisplayID: CGDirectDisplayID?
    public let builtInName: String?
    public let externalDisplayNames: [String]
    public let totalScreenCount: Int

    public var hasExternalDisplay: Bool {
        !externalDisplayNames.isEmpty
    }

    public var hasBuiltInDisplay: Bool {
        builtInDisplayID != nil
    }

    /// True when an external monitor is connected AND the Mac's built-in screen is open and available.
    public var shouldAutoShowOnBuiltIn: Bool {
        hasExternalDisplay && hasBuiltInDisplay
    }

    public var statusSummary: String {
        if shouldAutoShowOnBuiltIn {
            let ext = externalDisplayNames.joined(separator: "、")
            return "已检测到外接屏（\(ext)）· 自动显示在 Mac 原生屏"
        } else if hasExternalDisplay && !hasBuiltInDisplay {
            return "外接屏已连接（合盖模式 · 无原生屏）"
        } else {
            return "当前为单屏模式 · 静默驻留菜单栏"
        }
    }
}

public extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
            .map { CGDirectDisplayID($0.uint32Value) } ?? 0
    }

    var isBuiltInDisplay: Bool {
        CGDisplayIsBuiltin(displayID) != 0
    }
}

@MainActor
public final class DisplayMonitor {
    public private(set) var topology: DisplayTopology
    public var onTopologyChange: ((DisplayTopology) -> Void)?

    private var observer: NSObjectProtocol?

    public init() {
        self.topology = Self.inspectScreens()
        self.observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func refresh() {
        let updated = Self.inspectScreens()
        if updated != topology {
            topology = updated
            onTopologyChange?(updated)
        }
    }

    public func builtInScreen() -> NSScreen? {
        NSScreen.screens.first(where: { $0.isBuiltInDisplay })
    }

    public func previewFallbackScreen() -> NSScreen? {
        builtInScreen() ?? NSScreen.main ?? NSScreen.screens.first
    }

    private static func inspectScreens() -> DisplayTopology {
        let screens = NSScreen.screens
        let builtIn = screens.first(where: { $0.isBuiltInDisplay })
        let externals = screens.filter { !$0.isBuiltInDisplay }
        return DisplayTopology(
            builtInDisplayID: builtIn?.displayID,
            builtInName: builtIn?.localizedName,
            externalDisplayNames: externals.map(\.localizedName),
            totalScreenCount: screens.count
        )
    }
}
